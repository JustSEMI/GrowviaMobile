import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../core/app_controller.dart';
import '../core/time_format.dart';
import '../core/tokens.dart';
import '../data/workspace_models.dart';
import '../ui/components.dart';
import '../ui/growvia_components.dart';
import '../ui/growvia_icon.dart';
import '../ui/management_components.dart';

const _scheduleLabels = {
  'off': 'Nonaktif',
  'daily': 'Harian',
  'every': 'Interval',
};
const _formatMime = {
  'sql': 'application/sql',
  'sql.gz': 'application/gzip',
  'tgz': 'application/gzip',
};

String _formatSize(int size) {
  if (size >= 1024 * 1024) {
    return '${(size / 1024 / 1024).toStringAsFixed(1)} MB';
  }
  return '${(size / 1024).toStringAsFixed(1)} KB';
}

String _formatScheduleLabel(String schedule) {
  if (schedule.startsWith('daily@')) {
    return 'Harian pada ${schedule.substring(6)} UTC';
  }
  if (schedule.startsWith('every:')) {
    return 'Setiap ${schedule.substring(6)} detik';
  }
  return 'Nonaktif';
}

String _downloadName(BackupFile file, String format) =>
    file.name.replaceFirst('.sql', '.$format');

class BackupPage extends StatefulWidget {
  const BackupPage({
    required this.controller,
    this.embedded = false,
    this.active = true,
    super.key,
  });
  final AppController controller;
  final bool embedded;
  final bool active;
  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends ProtectedManagementState<BackupPage> {
  @override
  AppController get controller => widget.controller;
  @override
  bool get adminOnly => true;

  BackupData? data;
  ManagementFailure? loadFailure;
  bool loading = false;
  int readGeneration = 0;
  String mode = 'off';
  String downloadFormat = 'sql';
  final time = TextEditingController();
  final interval = TextEditingController();
  final keepDays = TextEditingController();

  @override
  void initializeProtected() {
    if (widget.active) load();
  }

  @override
  void didUpdateWidget(covariant BackupPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.active &&
        widget.active &&
        authorized &&
        data == null &&
        !loading &&
        loadFailure == null) {
      load();
    }
  }

  @override
  void clearPrivateData() {
    readGeneration++;
    data = null;
    loadFailure = null;
    mode = 'off';
    for (final field in [time, interval, keepDays]) {
      field.clear();
    }
  }

  void _apply(BackupData next) {
    data = next;
    final raw = next.schedule;
    if (raw.startsWith('daily@')) {
      mode = 'daily';
      time.text = raw.substring(6);
    } else if (raw.startsWith('every:')) {
      mode = 'every';
      interval.text = raw.substring(6);
    } else {
      mode = 'off';
    }
    keepDays.text = next.keepDays;
  }

  Future<void> load() async {
    if (!authorized) return;
    final ticket = generation, read = ++readGeneration;
    setState(() {
      loading = true;
      loadFailure = null;
    });
    try {
      final next = await controller.loadBackups();
      if (!current(ticket) || read != readGeneration) return;
      setState(() => _apply(next));
    } catch (error) {
      if (current(ticket) && read == readGeneration) {
        setState(() {
          data = null;
          loadFailure = ManagementFailure.from(error);
        });
      }
    } finally {
      if (current(ticket) && read == readGeneration) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  Future<void> saveSchedule() async {
    final errors = <String, List<String>>{};
    final schedule = switch (mode) {
      'daily' when time.text.trim().isEmpty => '',
      'daily' => RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(time.text.trim())
          ? 'daily@${time.text.trim()}'
          : null,
      'every' => () {
        final value = int.tryParse(interval.text.trim());
        if (value == null || value < 60 || value > 999999) return null;
        return 'every:$value';
      }(),
      _ => '',
    };
    if (mode == 'daily' && schedule == null) {
      errors['backup_time'] = ['Gunakan format jam 24 jam, contoh 02:30.'];
    }
    if (mode == 'every' && schedule == null) {
      errors['backup_interval'] = ['Interval harus 60-999999 detik.'];
    }
    final keep = int.tryParse(keepDays.text.trim());
    if (keep == null || keep < 1 || keep > 90) {
      errors['backup_keep_days'] = ['Umur simpan harus 1-90 hari.'];
    }
    if (errors.isNotEmpty) {
      setState(() {
        failure = ManagementFailure('Jadwal belum disimpan.', errors);
        receipt = null;
      });
      return;
    }
    if (await write(
      () => controller.saveSystemSettings('backup', {
        'backup_schedule': schedule,
        'backup_keep_days': keep,
      }),
      'Jadwal backup disimpan di server.',
    )) {
      await load();
    }
  }

  Future<void> runNow() async {
    if (await write(
      () => controller.createBackup(),
      'Backup dibuat dan tersimpan di server.',
    )) {
      await load();
    }
  }

  Future<void> importFromFile() async {
    if (busy || !authorized) return;
    final picked = await () async {
      try {
        return await controller.pickBackupFile();
      } on PlatformException catch (error) {
        if (mounted) {
          setState(() {
            failure = ManagementFailure(
              error.message ?? 'Gagal membaca berkas yang dipilih.',
            );
            receipt = null;
          });
        }
        return null;
      }
    }();
    if (!mounted || !authorized || picked == null) return;

    final confirmed = await confirmManagement(
      context,
      title: 'Impor database sekarang?',
      message:
          'Unggah dan jalankan ${picked.name} (${_formatSize(picked.bytes.length)})? Tabel database aktif akan ditimpa oleh isi berkas cadangan ini.',
      confirm: 'Impor & pulihkan',
    );
    if (!mounted || !authorized || !confirmed) return;

    String successMsg = 'Database berhasil diimpor dan dipulihkan.';
    final ok = await write(() async {
      final res = await controller.importBackup(
        fileName: picked.name,
        bytes: picked.bytes,
      );
      successMsg = res.message;
    }, successMsg);
    if (ok && mounted) {
      setState(() => receipt = successMsg);
      await load();
    }
  }

  Future<void> restoreStored(BackupFile file) async {
    final approved = await confirmManagement(
      context,
      title: 'Pulihkan database?',
      message:
          'Gunakan ${file.name} untuk menimpa isi database saat ini. Pastikan data terbaru sudah dicadangkan jika diperlukan.',
      confirm: 'Pulihkan',
    );
    if (!approved || !mounted || !authorized) return;
    String successMsg = 'Database dipulihkan dari ${file.name}.';
    final ok = await write(() async {
      successMsg = await controller.restoreBackup(file.name);
    }, successMsg);
    if (ok && mounted) {
      setState(() => receipt = successMsg);
      await load();
    }
  }

  Future<void> remove(BuildContext context, BackupFile file) async {
    final approved = await confirmManagement(
      context,
      title: 'Hapus berkas backup',
      message:
          'Hapus ${file.name}? Berkas cadangan ini tidak bisa dikembalikan.',
      confirm: 'Hapus',
    );
    if (!approved || !mounted) return;
    if (await write(
      () => controller.deleteBackup(file.name),
      'Berkas backup dihapus.',
    )) {
      await load();
    }
  }

  Future<void> download(BuildContext buttonContext, BackupFile file) async {
    if (busy) return;
    final ticket = generation;
    final box = buttonContext.findRenderObject() as RenderBox?;
    setState(() {
      busy = true;
      failure = null;
      receipt = null;
    });
    try {
      final bytes = await controller.downloadBackup(file.name, downloadFormat);
      if (!current(ticket)) return;
      final result = await SharePlus.instance.share(
        ShareParams(
          title: file.name,
          files: [
            XFile.fromData(
              Uint8List.fromList(bytes),
              mimeType: _formatMime[downloadFormat] ?? 'application/octet-stream',
            ),
          ],
          fileNameOverrides: [_downloadName(file, downloadFormat)],
          sharePositionOrigin: box == null
              ? null
              : box.localToGlobal(Offset.zero) & box.size,
          downloadFallbackEnabled: true,
        ),
      );
      if (!current(ticket)) return;
      setState(() {
        receipt = result.status == ShareResultStatus.dismissed
            ? 'Unduhan dibatalkan.'
            : 'Berkas ${_downloadName(file, downloadFormat)} disiapkan. Penyimpanan akhir mengikuti aplikasi tujuan yang kamu pilih.';
      });
    } catch (error) {
      if (current(ticket)) {
        setState(() {
          failure = ManagementFailure.from(error);
        });
      }
    } finally {
      if (current(ticket)) {
        setState(() {
          busy = false;
        });
      }
    }
  }

  Widget _statusBadge() {
    final status = data?.state.lastStatus;
    return switch (status) {
      'ok' => const GrowviaBadge('Sehat', tone: 'green', dot: true),
      'failed' => const GrowviaBadge('Gagal', tone: 'red', dot: true),
      'running' => const GrowviaBadge('Berjalan', tone: 'amber', dot: true),
      _ => const GrowviaBadge('Belum ada'),
    };
  }

  (String, String) _headerStatus() {
    return switch (data?.state.lastStatus) {
      'ok' => ('Sehat', 'green'),
      'failed' => ('Gagal', 'red'),
      'running' => ('Berjalan', 'amber'),
      _ => ('SQL', 'neutral'),
    };
  }

  Widget _buildScheduleFields(BuildContext context, {bool showHeading = true}) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showHeading) managementHeading(context, 'Jadwal backup'),
          ManagementSelector(
            id: 'backup-mode',
            label: 'Mode jadwal',
            value: mode,
            options: _scheduleLabels,
            enabled: !busy && !loading,
            onChanged: (v) => setState(() {
              mode = v;
              failure = null;
              receipt = null;
            }),
          ),
          if (mode == 'daily')
            ManagementField(
              id: 'backup-time',
              label: 'Jam backup (UTC)',
              controller: time,
              enabled: !busy && !loading,
              error: failure?.field('backup_time'),
              hint: 'Format 24 jam, contoh 02:30.',
            ),
          if (mode == 'every')
            ManagementField(
              id: 'backup-interval',
              label: 'Interval (detik)',
              controller: interval,
              enabled: !busy && !loading,
              error: failure?.field('backup_interval'),
              keyboard: const TextInputType.numberWithOptions(),
              hint: 'Minimum 60 detik.',
            ),
          ManagementField(
            id: 'backup-keep-days',
            label: 'Simpan berapa hari',
            controller: keepDays,
            enabled: !busy && !loading,
            error: failure?.field('backup_keep_days'),
            keyboard: const TextInputType.numberWithOptions(),
            hint: 'Berkas lebih tua dari umur ini dihapus otomatis (1-90).',
          ),
          FilledButton(
            key: const Key('backup-schedule-save'),
            onPressed: busy || loading ? null : saveSchedule,
            child: const Text('Simpan jadwal'),
          ),
        ],
      );

  Widget _buildStatusContent(BuildContext context, {bool showHeading = true}) {
    final t = GrowviaTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showHeading) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const GrowviaIconTile(icon: 'archive', tone: 'blue', size: 38),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Status & aksi cepat',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: t.ink,
                          ),
                        ),
                        _statusBadge(),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _formatScheduleLabel(data!.schedule),
                      style: TextStyle(fontSize: 12.5, color: t.secondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
        ] else ...[
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(_formatScheduleLabel(data!.schedule), softWrap: true),
              _statusBadge(),
            ],
          ),
          const SizedBox(height: 12),
        ],
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: t.soft,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: t.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Terakhir dijalankan: ${formatApiTimestamp(data!.state.lastRun) ?? 'belum pernah'}',
                style: TextStyle(fontSize: 12.5, color: t.ink),
              ),
              if (data!.state.lastFile != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Berkas terakhir: ${data!.state.lastFile}',
                  style: TextStyle(fontSize: 12.5, color: t.secondary),
                ),
              ],
              if (data!.state.lastError != null) ...[
                const SizedBox(height: 6),
                Text(
                  data!.state.lastError!,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton.icon(
              key: const Key('backup-run'),
              onPressed: busy || loading ? null : runNow,
              icon: const GrowviaIcon('refresh', size: 17),
              label: const Text('Buat backup sekarang'),
            ),
            OutlinedButton.icon(
              key: const Key('backup-import-btn'),
              onPressed: busy || loading ? null : importFromFile,
              icon: const GrowviaIcon('upload', size: 17),
              label: const Text('Impor database'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Impor mendukung berkas .sql, .sql.gz, atau .tgz (maks. 50 MB) dan langsung memulihkan tabel di server.',
          style: TextStyle(fontSize: 12, color: t.muted, height: 1.4),
        ),
      ],
    );
  }

  Widget _buildBackupFileTile(
    BuildContext context,
    BackupFile file, {
    bool nested = false,
  }) {
    final t = GrowviaTokens.of(context);
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const GrowviaIconTile(icon: 'archive', tone: 'blue', size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    file.name,
                    key: Key('backup-file-${file.name}'),
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: t.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      GrowviaBadge(
                        _formatSize(file.size),
                        tone: 'neutral',
                        uppercase: false,
                      ),
                      Text(
                        formatApiTimestamp(file.createdAt) ?? file.createdAt,
                        style: TextStyle(fontSize: 12, color: t.secondary),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Divider(height: 1, color: t.line),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            OutlinedButton.icon(
              key: Key('backup-download-${file.name}'),
              onPressed: busy || loading ? null : () => download(context, file),
              icon: const GrowviaIcon('download', size: 15),
              label: Text('Unduh .$downloadFormat'),
            ),
            OutlinedButton.icon(
              key: Key('backup-restore-${file.name}'),
              onPressed: busy || loading ? null : () => restoreStored(file),
              icon: const GrowviaIcon('upload', size: 15),
              label: const Text('Pulihkan'),
            ),
            TextButton.icon(
              key: Key('backup-delete-${file.name}'),
              onPressed: busy || loading ? null : () => remove(context, file),
              icon: GrowviaIcon('trash', size: 15, color: t.red),
              label: Text('Hapus', style: TextStyle(color: t.red)),
            ),
          ],
        ),
      ],
    );
    if (nested) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: t.soft,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: t.line),
        ),
        child: body,
      );
    }
    return Panel(padding: 16, child: body);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.embedded) {
      if (!authorized) return const SizedBox.shrink();
      final t = GrowviaTokens.of(context);
      final (badgeLabel, badgeTone) = _headerStatus();
      return Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ManagementSectionHeader(
              eyebrow: 'Cadangan data',
              title: 'Backup & impor database',
              subtitle:
                  'Buat cadangan SQL, atur jadwal otomatis, atau impor dan pulihkan database dari berkas.',
              icon: 'archive',
              tone: 'neutral',
              badge: badgeLabel,
              badgeTone: badgeTone,
            ),
            for (final item in feedback)
              Padding(padding: const EdgeInsets.only(bottom: 14), child: item),
            if (loading)
              const Padding(
                padding: EdgeInsets.only(bottom: 14),
                child: LinearProgressIndicator(semanticsLabel: 'Memuat backup'),
              ),
            if (loadFailure != null)
              ManagementError(failure: loadFailure!, retry: load),
            if (data != null) ...[
              Text(
                'Status & impor database',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              _buildStatusContent(context, showHeading: false),
              Divider(height: 32, color: t.line),
              Text(
                'Jadwal backup',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              _buildScheduleFields(context, showHeading: false),
              Divider(height: 32, color: t.line),
              Text(
                'Cadangan tersimpan (${data!.files.length})',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              ManagementSelector(
                id: 'backup-format',
                label: 'Format unduhan',
                value: downloadFormat,
                options: {
                  for (final format in data!.formats) format: '.$format',
                },
                enabled: !busy && !loading,
                onChanged: (v) => setState(() {
                  downloadFormat = v;
                }),
              ),
              if (data!.files.isEmpty)
                const Notice(
                  title: 'Belum ada berkas',
                  message:
                      'Jalankan backup manual, nyalakan jadwalnya, atau impor berkas SQL.',
                )
              else
                for (final file in data!.files) ...[
                  _buildBackupFileTile(context, file, nested: true),
                  const SizedBox(height: 12),
                ],
              const SizedBox(height: 4),
              const Text(
                'Format .sql adalah berkas master; .sql.gz dan .tgz dikonversi saat diunduh atau diekstrak saat impor.',
              ),
            ],
          ],
        ),
      );
    }
    return protectedPage(
      'Backup database',
      () => [
        const PageIntro(
          eyebrow: 'Kelola / Backup',
          title: 'Backup & impor database',
          description:
              'Cadangkan dump SQL otomatis, impor berkas cadangan dari perangkat ini, atau pulihkan database dari arsip tersimpan.',
        ),
        ...feedback,
        if (loading)
          const LinearProgressIndicator(semanticsLabel: 'Memuat backup'),
        if (loadFailure != null)
          ManagementError(failure: loadFailure!, retry: load),
        if (data != null) ...[
          Panel(padding: 16, child: _buildScheduleFields(context)),
          Panel(padding: 16, child: _buildStatusContent(context)),
          GrowviaSectionHeading(
            eyebrow: 'Arsip',
            title: 'Cadangan tersimpan (${data!.files.length})',
          ),
          ManagementSelector(
            id: 'backup-format',
            label: 'Format unduhan',
            value: downloadFormat,
            options: {
              for (final format in data!.formats) format: '.$format',
            },
            enabled: !busy && !loading,
            onChanged: (v) => setState(() {
              downloadFormat = v;
            }),
          ),
          if (data!.files.isEmpty)
            const Notice(
              title: 'Belum ada berkas',
              message:
                  'Jalankan backup manual, nyalakan jadwalnya, atau impor berkas SQL untuk memulai.',
            )
          else
            ...data!.files.map(
              (file) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildBackupFileTile(context, file),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          const Text(
            'Format .sql adalah berkas master; .sql.gz dan .tgz dikonversi saat diunduh atau diekstrak saat impor.',
          ),
        ],
      ],
    );
  }

  @override
  void dispose() {
    for (final field in [time, interval, keepDays]) {
      field.dispose();
    }
    super.dispose();
  }
}
