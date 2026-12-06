import 'package:flutter/material.dart';

import '../core/app_controller.dart';
import '../core/tokens.dart';
import '../data/workspace_models.dart';
import '../ui/components.dart';
import '../ui/growvia_components.dart';
import '../ui/management_components.dart';

class ActivityPage extends StatefulWidget {
  const ActivityPage({required this.controller, super.key});
  final AppController controller;
  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends ProtectedManagementState<ActivityPage> {
  @override
  AppController get controller => widget.controller;
  @override
  bool get adminOnly => true;
  final q = TextEditingController(),
      from = TextEditingController(),
      to = TextEditingController();
  String action = '',
      appliedQ = '',
      appliedAction = '',
      appliedFrom = '',
      appliedTo = '';
  Map<String, String> actions = {};
  ApiPage<ActivityEntry>? result;
  bool loading = false;
  int readGeneration = 0;
  ManagementFailure? loadFailure;
  @override
  void initializeProtected() {
    load();
  }

  @override
  void clearPrivateData() {
    readGeneration++;
    result = null;
    actions = {};
    q.clear();
    from.clear();
    to.clear();
    loadFailure = null;
  }

  bool validDate(String text) {
    if (text.isEmpty) return true;
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text)) return false;
    final parsed = DateTime.tryParse('${text}T00:00:00Z');
    return parsed != null && parsed.toIso8601String().substring(0, 10) == text;
  }

  void apply() {
    final errors = <String, List<String>>{};
    if (!validDate(from.text.trim())) {
      errors['from'] = ['Gunakan tanggal valid YYYY-MM-DD.'];
    }
    if (!validDate(to.text.trim())) {
      errors['to'] = ['Gunakan tanggal valid YYYY-MM-DD.'];
    }
    if (errors.isEmpty &&
        from.text.isNotEmpty &&
        to.text.isNotEmpty &&
        from.text.trim().compareTo(to.text.trim()) > 0) {
      errors['to'] = ['Tanggal akhir tidak boleh sebelum tanggal awal.'];
    }
    setState(() {
      failure = errors.isEmpty
          ? null
          : ManagementFailure('Filter belum diterapkan.', errors);
    });
    if (errors.isNotEmpty) return;
    appliedQ = q.text.trim();
    appliedAction = action;
    appliedFrom = from.text.trim();
    appliedTo = to.text.trim();
    load();
  }

  Future<void> load([int page = 1]) async {
    if (!authorized) return;
    final ticket = generation, read = ++readGeneration;
    setState(() {
      loading = true;
      loadFailure = null;
      result = null;
    });
    try {
      final next = await controller.loadActivities(
        q: appliedQ,
        action: appliedAction,
        from: appliedFrom,
        to: appliedTo,
        page: page,
      );
      if (current(ticket) && read == readGeneration) {
        setState(() {
          result = next;
          actions = next.actions;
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

  (String icon, String tone) _visualForAction(String actionCode) {
    final tone = switch (actionCode) {
      'auth.failed' ||
      'user.deleted' ||
      'user.deactivated' ||
      'readings.cleared' => 'red',
      'auth.login' ||
      'user.created' ||
      'user.activated' ||
      'backup.created' ||
      'backup.imported' => 'green',
      'settings.updated' ||
      'account.password_changed' ||
      'account.password_reset' ||
      'account.email_changed' => 'amber',
      _ => 'neutral',
    };
    final icon = switch (actionCode.split('.').first) {
      'backup' => 'archive',
      'user' => 'users',
      'settings' => 'settings',
      'readings' => 'chart',
      _ => 'shield',
    };
    return (icon, tone);
  }

  Widget _filterPanel(BuildContext context) {
    final t = GrowviaTokens.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final hasFilter =
        appliedQ.isNotEmpty ||
        appliedAction.isNotEmpty ||
        appliedFrom.isNotEmpty ||
        appliedTo.isNotEmpty;

    return Panel(
      padding: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const GrowviaIconTile(icon: 'clock', tone: 'neutral', size: 34),
              const SizedBox(width: 10),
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
                          'Saring riwayat aktivitas',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: t.ink,
                          ),
                        ),
                        if (hasFilter)
                          const GrowviaBadge(
                            'Aktif',
                            tone: 'blue',
                            uppercase: false,
                          ),
                      ],
                    ),
                    Text(
                      'Filter kata kunci, tindakan, atau rentang tanggal UTC.',
                      style: TextStyle(fontSize: 12, color: t.secondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ManagementField(
            id: 'activity-q',
            label: 'Cari aktivitas',
            controller: q,
            error: failure?.field('q') ?? loadFailure?.field('q'),
          ),
          ManagementSelector(
            id: 'activity-action',
            label: 'Tindakan',
            value: action,
            options: {'': 'Semua tindakan', ...actions},
            onChanged: (v) => setState(() {
              action = v;
            }),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final twoCols = constraints.maxWidth >= 420 && scale <= 1.3;
              final fromField = ManagementField(
                id: 'activity-from',
                label: 'Dari tanggal (UTC)',
                hint: 'YYYY-MM-DD, misalnya 2026-09-01',
                controller: from,
                keyboard: TextInputType.datetime,
                error: failure?.field('from') ?? loadFailure?.field('from'),
              );
              final toField = ManagementField(
                id: 'activity-to',
                label: 'Sampai tanggal (UTC)',
                hint: 'YYYY-MM-DD; kosongkan untuk tanpa batas.',
                controller: to,
                keyboard: TextInputType.datetime,
                error: failure?.field('to') ?? loadFailure?.field('to'),
              );
              if (!twoCols) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [fromField, toField],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: fromField),
                  const SizedBox(width: 10),
                  Expanded(child: toField),
                ],
              );
            },
          ),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton(
                key: const Key('activity-apply'),
                onPressed: loading ? null : apply,
                child: const Text('Terapkan filter'),
              ),
              OutlinedButton(
                key: const Key('activity-reset'),
                onPressed: loading
                    ? null
                    : () {
                        setState(() {
                          q.clear();
                          from.clear();
                          to.clear();
                          action = '';
                        });
                        apply();
                      },
                child: const Text('Reset filter'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget activityCard(ActivityEntry entry) {
    final t = GrowviaTokens.of(context);
    final (icon, tone) = _visualForAction(entry.action);

    return Panel(
      padding: 16,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GrowviaIconTile(icon: icon, tone: tone, size: 36),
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
                    GrowviaBadge(entry.label, tone: tone, uppercase: false),
                    Text(
                      displayTimestampLabel(entry.createdAt),
                      style: TextStyle(fontSize: 11.5, color: t.muted),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: t.soft,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: t.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Oleh: ${entry.actorName}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: t.ink,
                        ),
                      ),
                      if (entry.subjectName != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          'Subjek: ${entry.subjectName}',
                          style: TextStyle(fontSize: 12.5, color: t.secondary),
                        ),
                      ],
                      if (entry.fields.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          'Kolom: ${entry.fields.join(', ')}',
                          style: TextStyle(fontSize: 12, color: t.secondary),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => protectedPage(
    'Aktivitas',
    () => [
      const PageIntro(
        eyebrow: 'Kelola / Aktivitas',
        title: 'Jejak aktivitas',
        description:
            'Audit perubahan akun, sesi, pengaturan, serta backup dan impor database dalam waktu GMT+7.',
      ),
      ...feedback,
      _filterPanel(context),
      if (loading)
        const LinearProgressIndicator(semanticsLabel: 'Memuat aktivitas'),
      if (loadFailure != null)
        ManagementError(failure: loadFailure!, retry: () => load()),
      if (result != null) ...[
        if (result!.data.isEmpty)
          const Notice(
            title: 'Belum ada aktivitas',
            message:
                'Tidak ada aktivitas yang cocok. Ubah filter atau coba lagi nanti.',
          ),
        ManagementPagination(
          page: result!.currentPage,
          lastPage: result!.lastPage,
          total: result!.total,
          onPage: load,
          busy: loading,
        ),
        ...result!.data.map(activityCard),
      ],
    ],
  );
  @override
  void dispose() {
    q.dispose();
    from.dispose();
    to.dispose();
    super.dispose();
  }
}
