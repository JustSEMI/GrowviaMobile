import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_controller.dart';
import '../core/tokens.dart';
import '../data/workspace_models.dart';
import '../ui/components.dart';
import '../ui/growvia_components.dart';
import '../ui/growvia_icon.dart';
import '../ui/management_components.dart';

class SessionsPage extends StatefulWidget {
  const SessionsPage({
    required this.controller,
    this.embedded = false,
    this.active = true,
    super.key,
  });
  final AppController controller;
  final bool embedded;
  final bool active;
  @override
  State<SessionsPage> createState() => _SessionsPageState();
}

class _SessionsPageState extends ProtectedManagementState<SessionsPage> {
  @override
  AppController get controller => widget.controller;
  final password = TextEditingController();
  ApiPage<DeviceSession>? result;
  ManagementFailure? loadFailure;
  bool loading = false;
  int readGeneration = 0;
  @override
  void initializeProtected() {
    if (widget.active) load();
  }

  @override
  void didUpdateWidget(covariant SessionsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.active &&
        widget.active &&
        authorized &&
        result == null &&
        !loading &&
        loadFailure == null) {
      load();
    }
  }

  @override
  void clearPrivateData() {
    readGeneration++;
    result = null;
    loadFailure = null;
    password.clear();
  }

  Future<void> load([int page = 1]) async {
    if (!authorized) return;
    final ticket = generation, read = ++readGeneration;
    setState(() {
      loading = true;
      // Daftar lama tetap tampil selama halaman berikutnya dimuat; jangan
      // kosongkan dulu supaya layar tidak berkedip.
      loadFailure = null;
    });
    try {
      final next = await controller.loadSessions(page: page);
      if (current(ticket) && read == readGeneration) {
        setState(() {
          result = next;
        });
      }
    } catch (error) {
      if (current(ticket) && read == readGeneration) {
        setState(() {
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

  Future<void> revoke() async {
    if (password.text.isEmpty) {
      setState(() {
        receipt = null;
        failure = const ManagementFailure('Verifikasi diperlukan.', {
          'current_password': ['Masukkan kata sandi saat ini.'],
        });
      });
      return;
    }
    final confirmed = await confirmManagement(
      context,
      title: 'Keluar dari sesi lain?',
      message: 'Semua sesi web dan mobile lain akan dicabut. Perangkat ini tetap masuk setelah token baru disimpan dengan aman.',
      confirm: 'Keluar sesi lain',
    );
    if (!mounted || !authorized || !confirmed) return;
    if (await write(
      () => controller.revokeOtherSessions(password.text),
      'Sesi lain berhasil dicabut. Perangkat ini tetap masuk.',
    )) {
      password.clear();
      TextInput.finishAutofillContext(shouldSave: false);
      await load();
    }
  }

  Widget deviceCard(DeviceSession device, {bool nested = false}) {
    final t = GrowviaTokens.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final stackBadge =
                device.current &&
                (scale > 1.35 || constraints.maxWidth < 290);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    GrowviaIconTile(
                      icon: device.kind == 'web' ? 'connection' : 'display',
                      tone: device.current ? 'green' : 'neutral',
                      size: 36,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        device.label,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    if (device.current && !stackBadge) ...[
                      const SizedBox(width: 8),
                      const GrowviaBadge(
                        'Perangkat ini',
                        tone: 'green',
                        dot: true,
                      ),
                    ],
                  ],
                ),
                if (stackBadge) ...[
                  const SizedBox(height: 10),
                  const GrowviaBadge(
                    'Perangkat ini',
                    tone: 'green',
                    dot: true,
                  ),
                ],
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        Divider(height: 1, color: t.line),
        const SizedBox(height: 10),
        Text(
          device.device,
          style: TextStyle(fontWeight: FontWeight.w500, color: t.ink),
        ),
        const SizedBox(height: 4),
        Text(
          'Jenis: ${device.kind == 'web' ? 'Web' : 'Mobile'}',
          style: TextStyle(fontSize: 13, color: t.secondary),
        ),
        Text(
          'IP: ${device.ip ?? 'Tidak tersedia'}',
          style: TextStyle(fontSize: 13, color: t.secondary),
        ),
        Text(
          'Aktif terakhir: ${displayTimestampLabel(device.lastActive)}',
          style: TextStyle(fontSize: 13, color: t.secondary),
        ),
        Text(
          'Kedaluwarsa: ${displayTimestampLabel(device.expiresAt)}',
          style: TextStyle(fontSize: 13, color: t.secondary),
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
    return Panel(child: body);
  }

  Widget _buildRevokeGroup({bool showHeading = true}) => AutofillGroup(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showHeading) managementHeading(context, 'Amankan akun'),
        ManagementField(
          id: 'sessions-password',
          label: 'Kata sandi saat ini',
          controller: password,
          secret: true,
          enabled: !busy,
          error: failure?.field('current_password'),
          autofill: const [AutofillHints.password],
        ),
        FilledButton(
          key: const Key('sessions-revoke'),
          onPressed: busy ? null : revoke,
          child: const Text('Keluar dari sesi lain'),
        ),
      ],
    ),
  );

  List<Widget> _buildSessionListWidgets({bool nested = false}) => [
    if (loading) const LinearProgressIndicator(semanticsLabel: 'Memuat sesi'),
    if (loadFailure != null)
      ManagementError(failure: loadFailure!, retry: () => load()),
    if (result != null) ...[
      if (!result!.webSupported)
        const Notice(
          title: 'Daftar sesi web tidak tersedia',
          message:
              'Penyimpanan sesi web server tidak mendukung daftar perangkat. Ini tidak berarti tidak ada sesi web.',
        ),
      if (result!.data.isEmpty)
        const Notice(
          title: 'Tidak ada sesi yang ditampilkan',
          message: 'Muat ulang untuk memeriksa daftar sesi akun Anda.',
        ),
      ManagementPagination(
        page: result!.currentPage,
        lastPage: result!.lastPage,
        total: result!.total,
        onPage: load,
        busy: loading || busy,
      ),
      for (final device in result!.data)
        nested
            ? Padding(
                padding: const EdgeInsets.only(top: 12),
                child: deviceCard(device, nested: true),
              )
            : deviceCard(device),
    ],
  ];

  @override
  Widget build(BuildContext context) {
    if (widget.embedded) {
      if (!authorized) return const SizedBox.shrink();
      final t = GrowviaTokens.of(context);
      return Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ManagementSectionHeader(
              eyebrow: 'Aktivitas akun',
              title: 'Sesi perangkat',
              subtitle:
                  'Cek perangkat yang terhubung dan keluarkan sesi lain bila perlu.',
              icon: 'clock',
              tone: 'neutral',
              badge: result != null ? '${result!.total} aktif' : 'Sesi',
            ),
            for (final item in feedback)
              Padding(padding: const EdgeInsets.only(bottom: 14), child: item),
            _buildRevokeGroup(showHeading: false),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: loading || busy ? null : () => load(),
              icon: const GrowviaIcon('refresh'),
              label: const Text('Muat ulang sesi'),
            ),
            const SizedBox(height: 16),
            Divider(height: 1, color: t.line),
            const SizedBox(height: 16),
            ..._buildSessionListWidgets(nested: true),
          ],
        ),
      );
    }
    return protectedPage(
      'Perangkat & sesi',
      () => [
        const PageIntro(
          eyebrow: 'Akun saya',
          title: 'Sesi masuk',
          description:
              'Hanya sesi akun Anda. Semua waktu ditampilkan dalam GMT+7; tidak ada ID atau token sesi yang ditampilkan.',
        ),
        ...feedback,
        Panel(child: _buildRevokeGroup()),
        OutlinedButton.icon(
          onPressed: loading || busy ? null : () => load(),
          icon: const GrowviaIcon('refresh'),
          label: const Text('Muat ulang sesi'),
        ),
        ..._buildSessionListWidgets(),
      ],
    );
  }
  @override
  void dispose() {
    password.dispose();
    super.dispose();
  }
}
