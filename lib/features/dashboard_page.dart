import 'package:flutter/material.dart';

import '../core/app_controller.dart';
import '../core/time_format.dart';
import '../core/tokens.dart';
import '../data/reading.dart';
import '../ui/charts.dart';
import '../ui/components.dart';
import '../ui/dashboard_components.dart';
import '../ui/growvia_components.dart';
import '../ui/growvia_icon.dart';
import 'account_page.dart';
import 'activity_page.dart';
import 'node_detail_page.dart';
import 'system_settings_page.dart';
import 'users_page.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({required this.controller, super.key});
  final AppController controller;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  String _chartMetric = 'temperature';

  void _open(BuildContext context, Widget page) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

  Future<void> _refresh() async {
    await Future.wait([
      widget.controller.refresh(),
      loadWorkspaceForDisplay(widget.controller),
    ]);
  }

  /// Waktu pencatatan terbaru di seluruh pembacaan, format `dd/MM HH:mm GMT+7`.
  static String _latestStamp(List<Reading> readings) => formatCompactStamp(
    readings.map((r) => r.recordedAt).reduce((a, b) => a.isAfter(b) ? a : b),
  );

  Reading? _latestMetric(
    AppController c,
    String node,
    String metric,
    String unit,
  ) {
    for (final r in c.readings) {
      if (r.node == node &&
          r.metric == metric &&
          (unit.isEmpty || r.unit == unit)) {
        return unit.isEmpty ? r.asStateReading() : r;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final t = GrowviaTokens.of(context);
    final hasTelemetry =
        c.readings.isNotEmpty || (c.workspace?.telemetryAvailable ?? false);
    final tempSeries = c.readings
        .where(
          (r) => r.metric == 'temperature' && r.node == 'node1' && r.unit == '°C',
        )
        .toList();
    final humSeries = c.readings
        .where(
          (r) => r.metric == 'humidity' && r.node == 'node1' && r.unit == '%',
        )
        .toList();
    final soilSeries = c.readings
        .where(
          (r) =>
              r.metric == 'soil_moisture' && r.node == 'node2' && r.unit == '%',
        )
        .toList();
    final tankSeries = c.readings
        .where(
          (r) =>
              r.metric == 'water_level' && r.node == 'node2' && r.unit == '%',
        )
        .toList();

    final (chartTitle, chartNode, chartSeries, chartColor) = switch (_chartMetric) {
      'humidity' => ('Kelembapan udara · Device 1', 'Device 1', humSeries, t.blue),
      'soil_moisture' => ('Kelembapan tanah · Device 2', 'Device 2', soilSeries, t.green),
      'water_level' => ('Isi tandon · Device 2', 'Device 2', tankSeries, t.blue),
      _ => ('Suhu udara · Device 1', 'Device 1', tempSeries, t.amber),
    };

    final pumpReading = _latestMetric(c, 'node2', 'pump', '');
    final fanReading = _latestMetric(c, 'node1', 'fan1', '');

    return RefreshIndicator(
      onRefresh: c.preview ? () async {} : _refresh,
      child: PageBody(
        children: [
          GrowviaLiveHeader(
            title: c.isAdmin ? 'Ringkasan' : 'Kebun saya',
            subtitle: c.preview
                ? 'Mode pratinjau tanpa akun'
                : 'Halo, ${c.session!.name}',
            emptyNote: !c.preview && c.readings.isEmpty
                ? 'Belum ada pembacaan'
                : null,
            preview: c.preview,
            liveConnected: c.liveConnected,
            loading: c.loadingReadings || c.loadingWorkspace,
            stampText: c.readings.isNotEmpty ? _latestStamp(c.readings) : null,
            onRefresh: _refresh,
          ),
          if (c.loadingWorkspace)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(),
            ),
          if (c.workspaceError != null) ...[
            const SizedBox(height: 10),
            Notice(
              title: 'Ringkasan server belum dimuat',
              message: c.workspaceError!,
              error: true,
            ),
          ],
          if (c.dataError != null) ...[
            const SizedBox(height: 10),
            Notice(
              title: 'Data belum dapat dimuat',
              message: c.dataError!,
              error: true,
            ),
          ],
          const SizedBox(height: 12),

          // Bagian 1 (Above the fold): Ringkasan cepat Device 1 & Device 2.
          _DeviceSummaryCard(
            panelKey: const Key('open-climate'),
            title: 'Device 1',
            icon: 'sun',
            tone: 'amber',
            badge: _ActuatorBadge(label: 'Kipas', reading: fanReading),
            onDetail: () =>
                _open(context, NodeDetailPage(controller: c, node: 'node1')),
            footer: c.session == null
                ? null
                : CompactActuatorBar(
                    controller: c,
                    node: 'node1',
                    actuator: 'fan1',
                    reading: fanReading,
                    actionKey: const Key('quick-control-fan1'),
                    autoKey: const Key('quick-control-fan1-auto'),
                    supportsAutoMode: true,
                  ),
            metrics: [
              MetricCellData(
                label: 'Suhu',
                unit: '°C',
                icon: 'thermometer',
                tone: 'amber',
                reading: _latestMetric(c, 'node1', 'temperature', '°C'),
              ),
              MetricCellData(
                label: 'Udara',
                unit: '%',
                icon: 'drop',
                tone: 'blue',
                reading: _latestMetric(c, 'node1', 'humidity', '%'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _DeviceSummaryCard(
            panelKey: const Key('open-soil'),
            title: 'Device 2',
            icon: 'drop',
            tone: 'blue',
            badge: _ActuatorBadge(label: 'Pompa', reading: pumpReading),
            onDetail: () =>
                _open(context, NodeDetailPage(controller: c, node: 'node2')),
            footer: c.session == null
                ? null
                : CompactActuatorBar(
                    controller: c,
                    node: 'node2',
                    actuator: 'pump',
                    reading: pumpReading,
                    actionKey: const Key('quick-control-pump'),
                    autoKey: const Key('quick-control-pump-auto'),
                    supportsAutoMode: true,
                  ),
            metrics: [
              MetricCellData(
                label: 'Tanah',
                unit: '%',
                icon: 'leaf',
                tone: 'green',
                reading: _latestMetric(c, 'node2', 'soil_moisture', '%'),
              ),
              MetricCellData(
                label: 'Tandon',
                unit: '%',
                icon: 'tank',
                tone: 'blue',
                reading: _latestMetric(c, 'node2', 'water_level', '%'),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Bagian 2: Grafik tren multi-metrik interaktif.
          MetricTabBar(
            tabs: const [
              MetricTabItem(
                id: 'temperature',
                label: 'Suhu',
                icon: 'thermometer',
                tone: 'amber',
              ),
              MetricTabItem(
                id: 'humidity',
                label: 'Udara',
                icon: 'drop',
                tone: 'blue',
              ),
              MetricTabItem(
                id: 'soil_moisture',
                label: 'Tanah',
                icon: 'leaf',
                tone: 'green',
              ),
              MetricTabItem(
                id: 'water_level',
                label: 'Tandon',
                icon: 'tank',
                tone: 'blue',
              ),
            ],
            selected: _chartMetric,
            onSelect: (metric) => setState(() => _chartMetric = metric),
          ),
          const SizedBox(height: 8),
          if (chartSeries.isEmpty)
            GrowviaEmptyChart(
              key: _chartMetric == 'temperature'
                  ? const Key('dashboard-temperature-chart')
                  : null,
              title: 'Tren $chartTitle',
              subtitle: 'Riwayat pembacaan sensor',
              node: chartNode,
              period: '24 jam',
              cta: c.preview
                  ? null
                  : GrowviaTextLink(
                      label: 'Perbarui data',
                      icon: 'refresh',
                      onTap: c.loadingReadings || c.loadingWorkspace
                          ? null
                          : _refresh,
                    ),
            )
          else
            ReadingChart(
              key: _chartMetric == 'temperature'
                  ? const Key('dashboard-temperature-chart')
                  : ValueKey('dashboard-chart-$_chartMetric'),
              title: chartTitle,
              readings: chartSeries,
              accentColor: chartColor,
            ),

          if (c.preview) ...[
            const SizedBox(height: 12),
            const Notice(
              title: 'Mode pratinjau',
              message:
                  'Jelajahi tampilan kebun tanpa akun. Data sensor dan pengelolaan server tidak tersedia dalam pratinjau.',
            ),
          ] else if (!hasTelemetry && !c.liveConnected) ...[
            const SizedBox(height: 12),
            GrowviaConnectionNotice(
              onTap: c.isAdmin
                  ? () => _open(context, SystemSettingsPage(controller: c))
                  : null,
            ),
          ],

          if (c.session != null) ...[
            const SizedBox(height: 14),
            _AccountManagementCard(
              isAdmin: c.isAdmin,
              counts: c.workspace?.counts,
              actions: [
                if (c.isAdmin) ...[
                  _AccountActionItem(
                    actionKey: const Key('open-users'),
                    label: 'Pengguna',
                    subtitle: 'Atur akun petani dan admin',
                    icon: 'users',
                    tone: 'green',
                    onTap: () => _open(context, UsersPage(controller: c)),
                  ),
                  _AccountActionItem(
                    actionKey: const Key('open-activities'),
                    label: 'Aktivitas',
                    subtitle: 'Jejak aksi akun dan pengaturan',
                    icon: 'clock',
                    tone: 'blue',
                    onTap: () => _open(context, ActivityPage(controller: c)),
                  ),
                ],
                _AccountActionItem(
                  actionKey: const Key('open-account'),
                  label: 'Akun',
                  subtitle: 'Profil saya dan kata sandi',
                  icon: 'shield',
                  tone: 'neutral',
                  onTap: () => _open(context, AccountPage(controller: c)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _DeviceSummaryCard extends StatelessWidget {
  const _DeviceSummaryCard({
    required this.panelKey,
    required this.title,
    required this.icon,
    required this.tone,
    required this.badge,
    required this.onDetail,
    required this.metrics,
    this.footer,
  });

  final Key panelKey;
  final String title;
  final String icon;
  final String tone;
  final Widget badge;
  final VoidCallback onDetail;
  final List<MetricCellData> metrics;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final t = GrowviaTokens.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final detailLink = InkWell(
      key: panelKey,
      borderRadius: BorderRadius.circular(10),
      onTap: onDetail,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Detail',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: t.green,
                ),
              ),
              const SizedBox(width: 3),
              GrowviaIcon('arrow', size: 13, color: t.green),
            ],
          ),
        ),
      ),
    );
    return FlatCardContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final inlineBadge = scale <= 1.3 && constraints.maxWidth >= 290;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        GrowviaIconTile(icon: icon, tone: tone, size: 30),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Wrap(
                            spacing: 7,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                title,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              if (inlineBadge) badge,
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        detailLink,
                      ],
                    ),
                    if (!inlineBadge) ...[
                      const SizedBox(height: 8),
                      Wrap(spacing: 6, runSpacing: 6, children: [badge]),
                    ],
                  ],
                );
              },
            ),
          ),
          Container(height: 1, color: t.line),
          FlatMetricPairGrid(metrics: metrics),
          if (footer != null) ...[
            Container(height: 1, color: t.line),
            footer!,
          ],
        ],
      ),
    );
  }
}

class _AccountActionItem {
  const _AccountActionItem({
    required this.actionKey,
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.tone,
    required this.onTap,
  });

  final Key actionKey;
  final String label;
  final String subtitle;
  final String icon;
  final String tone;
  final VoidCallback onTap;
}

class _AccountManagementCard extends StatelessWidget {
  const _AccountManagementCard({
    required this.isAdmin,
    required this.counts,
    required this.actions,
  });

  final bool isAdmin;
  final Map<String, int>? counts;
  final List<_AccountActionItem> actions;

  @override
  Widget build(BuildContext context) {
    final t = GrowviaTokens.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final statItems = counts == null
        ? const <(String, String)>[]
        : <(String, String)>[
            ('Total', '${counts!['users_total'] ?? '—'}'),
            ('Aktif', '${counts!['users_active'] ?? '—'}'),
            ('Nonaktif', '${counts!['users_inactive'] ?? '—'}'),
            ('Admin', '${counts!['admins'] ?? '—'}'),
          ];

    return Container(
      decoration: BoxDecoration(
        color: t.surface,
        border: Border.all(color: t.line),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: t.scrim.withValues(alpha: 0.05),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: t.surface,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
              child: Text(
                isAdmin ? 'Kelola & akun' : 'Akun',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (isAdmin && statItems.isNotEmpty) ...[
              Container(height: 1, color: t.line),
              LayoutBuilder(
                builder: (context, constraints) {
                  Widget statsRow(List<(String, String)> items) =>
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < items.length; i++) ...[
                              if (i > 0) Container(width: 1, color: t.line),
                              Expanded(
                                child: _FlatStatCell(
                                  label: items[i].$1,
                                  value: items[i].$2,
                                ),
                              ),
                            ],
                          ],
                        ),
                      );

                  if (constraints.maxWidth >= 280 && scale < 1.45) {
                    return statsRow(statItems);
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      statsRow(statItems.sublist(0, 2)),
                      Container(height: 1, color: t.line),
                      statsRow(statItems.sublist(2, 4)),
                    ],
                  );
                },
              ),
            ],
            Container(height: 1, color: t.line),
            for (var i = 0; i < actions.length; i++) ...[
              if (i > 0)
                Container(
                  height: 1,
                  margin: const EdgeInsets.only(left: 57),
                  color: t.line,
                ),
              _AccountActionRow(
                item: actions[i],
                maxLines: scale > 1.35 ? 2 : 1,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FlatStatCell extends StatelessWidget {
  const _FlatStatCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = GrowviaTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              height: 1.15,
              color: t.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: t.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountActionRow extends StatelessWidget {
  const _AccountActionRow({required this.item, required this.maxLines});

  final _AccountActionItem item;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final t = GrowviaTokens.of(context);
    return Semantics(
      button: true,
      child: InkWell(
        key: item.actionKey,
        onTap: item.onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                GrowviaIconTile(icon: item.icon, tone: item.tone, size: 32),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.label,
                        maxLines: maxLines,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: t.ink,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        item.subtitle,
                        maxLines: maxLines,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: t.secondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.chevron_right_rounded, size: 18, color: t.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActuatorBadge extends StatelessWidget {
  const _ActuatorBadge({required this.label, required this.reading});
  final String label;
  final Reading? reading;

  @override
  Widget build(BuildContext context) {
    if (reading == null) {
      return GrowviaBadge('$label · Belum ada');
    }
    final on = reading!.value >= 0.5;
    return GrowviaBadge(
      '$label · ${on ? 'Menyala' : 'Mati'}',
      tone: on ? 'green' : 'neutral',
      dot: true,
    );
  }
}

// Compact stats and actions use _AccountManagementCard above.

/// Metrik status (pompa) bernilai 0/1 dengan unit `state`; kartu butuh
/// unit kosong supaya dianggap valid dan teks status yang terbaca.
extension _StatusReading on Reading {
  Reading asStateReading() => Reading(
    id: id,
    node: node,
    metric: metric,
    value: value,
    unit: '',
    recordedAt: recordedAt,
  );
}
