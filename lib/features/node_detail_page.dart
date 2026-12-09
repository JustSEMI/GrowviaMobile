import 'package:flutter/material.dart';

import '../core/app_controller.dart';
import '../core/time_format.dart';
import '../core/tokens.dart';
import '../data/reading.dart';
import '../ui/charts.dart';
import '../ui/components.dart';
import '../ui/dashboard_components.dart';
import '../ui/growvia_components.dart';
import 'guide_page.dart';
import 'system_settings_page.dart';

class NodeDetailPage extends StatefulWidget {
  const NodeDetailPage({
    required this.controller,
    required this.node,
    this.nowOverride,
    super.key,
  });

  final AppController controller;
  final String node;

  /// Hanya untuk pengujian: mengunci "sekarang" agar rentang deterministik.
  final DateTime? nowOverride;

  @override
  State<NodeDetailPage> createState() => _NodeDetailPageState();
}

class _NodeMetricMeta {
  const _NodeMetricMeta({
    required this.metric,
    required this.label,
    required this.tabLabel,
    required this.unit,
    required this.icon,
    required this.tone,
  });

  final String metric;
  final String label;
  final String tabLabel;
  final String unit;
  final String icon;
  final String tone;
}

class _NodeDetailPageState extends State<NodeDetailPage> {
  static const _climateSensors = <_NodeMetricMeta>[
    _NodeMetricMeta(
      metric: 'temperature',
      label: 'Suhu udara',
      tabLabel: 'Suhu 1',
      unit: '°C',
      icon: 'thermometer',
      tone: 'amber',
    ),
    _NodeMetricMeta(
      metric: 'humidity',
      label: 'Kelembapan udara',
      tabLabel: 'Udara 1',
      unit: '%',
      icon: 'drop',
      tone: 'blue',
    ),
    _NodeMetricMeta(
      metric: 'temperature2',
      label: 'Suhu udara 2',
      tabLabel: 'Suhu 2',
      unit: '°C',
      icon: 'thermometer',
      tone: 'amber',
    ),
    _NodeMetricMeta(
      metric: 'humidity2',
      label: 'Kelembapan udara 2',
      tabLabel: 'Udara 2',
      unit: '%',
      icon: 'drop',
      tone: 'blue',
    ),
  ];

  static const _soilSensors = <_NodeMetricMeta>[
    _NodeMetricMeta(
      metric: 'soil_moisture',
      label: 'Kelembapan tanah',
      tabLabel: 'Tanah 1',
      unit: '%',
      icon: 'leaf',
      tone: 'green',
    ),
    _NodeMetricMeta(
      metric: 'soil_moisture2',
      label: 'Kelembapan tanah 2',
      tabLabel: 'Tanah 2',
      unit: '%',
      icon: 'leaf',
      tone: 'green',
    ),
    _NodeMetricMeta(
      metric: 'soil_moisture3',
      label: 'Kelembapan tanah 3',
      tabLabel: 'Tanah 3',
      unit: '%',
      icon: 'leaf',
      tone: 'green',
    ),
    _NodeMetricMeta(
      metric: 'water_level',
      label: 'Isi tandon',
      tabLabel: 'Tandon',
      unit: '%',
      icon: 'tank',
      tone: 'blue',
    ),
  ];

  /// Rentang grafik & ringkasan aktif, dalam jam (24 jam / 7 hari).
  int _rangeHours = 24;
  late String _chartMetric;

  @override
  void initState() {
    super.initState();
    _chartMetric = widget.node == 'node1' ? 'temperature' : 'soil_moisture';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          widget.controller.session != null &&
          widget.controller.workspace == null) {
        loadWorkspaceForDisplay(widget.controller);
      }
    });
  }

  Future<void> _refresh() async {
    await Future.wait([
      widget.controller.refresh(),
      loadWorkspaceForDisplay(widget.controller),
    ]);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.controller,
    builder: (context, _) {
      final c = widget.controller;
      final t = GrowviaTokens.of(context);
      final climate = widget.node == 'node1';
      final settings = c.session == null ? null : c.workspace?.settings;
      final pumpModeLabel = settings?['pump_mode'] == 'manual'
          ? 'Manual'
          : settings?['pump_mode'] == 'auto'
          ? 'Otomatis'
          : null;
      final fanModeLabel = settings?['fan_mode'] == 'manual'
          ? 'Manual'
          : settings?['fan_mode'] == 'auto'
          ? 'Otomatis'
          : null;
      final targetRows = climate
          ? <String, String>{
              'Mode kipas': fanModeLabel ?? '—',
              'Suhu maksimum':
                  '${settings?['th_suhu_max'] ?? '—'} °C',
              'Kelembapan udara':
                  '${settings?['th_hum_min'] ?? '—'}–${settings?['th_hum_max'] ?? '—'}%',
            }
          : <String, String>{
              'Mode pompa': pumpModeLabel ?? '—',
              'Ambang mulai menyiram': '< ${settings?['soil_on'] ?? '—'}%',
              'Tandon minimum': '${settings?['tank_min'] ?? '—'}%',
              'Durasi maksimum': '${settings?['pump_max_run'] ?? '—'} menit',
            };
      final baseSensors = climate ? _climateSensors : _soilSensors;
      final title = climate ? 'Iklim rumah kaca' : 'Tanah & air';
      final deviceName = climate ? 'Device 1' : 'Device 2';
      final now = (widget.nowOverride ?? DateTime.now()).toUtc();
      final cutoff = now.subtract(Duration(hours: _rangeHours));
      final rangeLabel = _rangeHours == 24 ? '24 jam' : '7 hari';
      final inRange = c.session == null
          ? const <Reading>[]
          : c.readings
                .where(
                  (r) => r.node == widget.node && r.recordedAt.isAfter(cutoff),
                )
                .toList();
      final byMetric = <String, List<Reading>>{};
      for (final reading in inRange) {
        (byMetric[reading.metric] ??= []).add(reading);
      }

      // Metrik status (pompa/kipas) bernilai 0/1, tampil sebagai baris aktuator.
      const stateMetrics = {'pump', 'fan1'};
      final extraSensors = <_NodeMetricMeta>[
        for (final entry in byMetric.entries)
          if (!baseSensors.any((m) => m.metric == entry.key) &&
              !stateMetrics.contains(entry.key) &&
              entry.key != 'fan2')
            _NodeMetricMeta(
              metric: entry.key,
              label: entry.value.first.label,
              tabLabel: entry.value.first.label,
              unit: entry.value.first.unit,
              icon: _iconFor(entry.key),
              tone: _toneFor(entry.key),
            ),
      ];
      final allSensors = [...baseSensors, ...extraSensors];
      final metricCells = [
        for (final meta in allSensors)
          MetricCellData(
            label: meta.label,
            unit: meta.unit,
            icon: meta.icon,
            tone: meta.tone,
            reading: _metricReading(c, meta.metric, meta.unit),
          ),
      ];

      final actuatorKey = climate ? 'fan1' : 'pump';
      final actuatorReading = _metricReading(c, actuatorKey, '');
      final latestNodeReading = inRange.isEmpty
          ? null
          : inRange.reduce(
              (a, b) => a.recordedAt.isAfter(b.recordedAt) ? a : b,
            );
      final selectedMeta = allSensors.firstWhere(
        (m) => m.metric == _chartMetric,
        orElse: () => allSensors.first,
      );
      final selectedSeries = byMetric[selectedMeta.metric] ?? const <Reading>[];
      final summaryRows = <(String, String)>[
        for (final meta in allSensors)
          if ((byMetric[meta.metric] ?? const <Reading>[]).isNotEmpty)
            (
              meta.label,
              'Min ${_fmt(_min(byMetric[meta.metric]!))} · '
                  'Rata ${_fmt(_avg(byMetric[meta.metric]!))} · '
                  'Maks ${_fmt(_max(byMetric[meta.metric]!))} ${meta.unit}',
            ),
      ];

      return Scaffold(
        appBar: AppBar(title: Text(title)),
        body: SafeArea(
          top: false,
          child: RefreshIndicator(
            onRefresh: c.session == null ? () async {} : _refresh,
            child: PageBody(
              children: [
                GrowviaLiveHeader(
                  title: deviceName,
                  subtitle: c.session == null
                      ? 'Mode pratinjau tanpa akun'
                      : inRange.isEmpty
                      ? 'Belum ada pembacaan dalam $rangeLabel'
                      : '${inRange.length} pembacaan · $rangeLabel · REST & MQTT',
                  preview: c.session == null,
                  liveConnected: c.liveConnected,
                  loading: c.loadingReadings || c.loadingWorkspace,
                  stampText: latestNodeReading != null
                      ? formatCompactStamp(latestNodeReading.recordedAt)
                      : null,
                  fallbackChipText: 'Perbarui',
                  onRefresh: _refresh,
                ),
                if (c.loadingWorkspace)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: LinearProgressIndicator(),
                  ),
                const SizedBox(height: 12),

                // Kartu terpadu semua kanal sensor + status aktuator.
                FlatCardContainer(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                        child: Row(
                          children: [
                            GrowviaIconTile(
                              icon: climate ? 'sun' : 'drop',
                              tone: climate ? 'amber' : 'blue',
                              size: 30,
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Pembacaan terkini',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                  Text(
                                    climate
                                        ? 'Dua titik suhu, udara & kipas'
                                        : 'Media tanam, tandon & pompa',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: t.secondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(height: 1, color: t.line),
                      FlatMetricPairGrid(
                        metrics: metricCells,
                        showTimestamp: true,
                      ),
                      Container(height: 1, color: t.line),
                      NodeActuatorControlSection(
                        controller: c,
                        node: widget.node,
                        actuator: actuatorKey,
                        label: climate ? 'Kipas' : 'Status pompa',
                        reading: actuatorReading,
                        actionKey: Key('control-$actuatorKey'),
                        modeKey: climate
                            ? const Key('control-fan1-mode')
                            : const Key('control-pump-mode'),
                        supportsAutoMode: true,
                      ),
                    ],
                  ),
                ),

                if (inRange.isEmpty && c.session != null) ...[
                  const SizedBox(height: 12),
                  GrowviaConnectionNotice(
                    onTap: c.isAdmin
                        ? () => _open(
                            context,
                            SystemSettingsPage(controller: c),
                          )
                        : null,
                  ),
                ] else if (c.session == null) ...[
                  const SizedBox(height: 12),
                  const Notice(
                    title: 'Integrasi sensor belum aktif',
                    message:
                        'Angka sensor dan status perangkat belum tersedia. Target di bawah adalah konfigurasi, bukan hasil pengukuran.',
                  ),
                ],
                const SizedBox(height: 16),

                // Bagian grafik dengan pemilih rentang & kanal metrik datar.
                LayoutBuilder(
                  builder: (context, constraints) {
                    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
                    final rangePills = _RangePills(
                      value: _rangeHours,
                      onChanged: (hours) => setState(() => _rangeHours = hours),
                    );
                    if (scale > 1.35 || constraints.maxWidth < 310) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Grafik pembacaan',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          rangePills,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Grafik pembacaan',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        const SizedBox(width: 8),
                        rangePills,
                      ],
                    );
                  },
                ),
                const SizedBox(height: 10),
                MetricTabBar(
                  tabs: [
                    for (final meta in allSensors)
                      MetricTabItem(
                        id: meta.metric,
                        label: meta.tabLabel,
                        icon: meta.icon,
                        tone: meta.tone,
                      ),
                  ],
                  selected: selectedMeta.metric,
                  onSelect: (metric) => setState(() => _chartMetric = metric),
                ),
                const SizedBox(height: 8),
                if (selectedSeries.isEmpty)
                  GrowviaEmptyChart(
                    key: Key('node-chart-${selectedMeta.metric}'),
                    title: 'Tren ${selectedMeta.label}',
                    subtitle: 'Riwayat pembacaan sensor',
                    node: deviceName,
                    period: rangeLabel,
                    cta: c.session == null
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
                    key: Key('node-chart-${selectedMeta.metric}'),
                    title: '${selectedMeta.label} · $rangeLabel',
                    readings: selectedSeries,
                    accentColor: t.tone(selectedMeta.tone).foreground,
                  ),

                if (summaryRows.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  FlatCardContainer(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 11, 14, 10),
                          child: Text(
                            'Ringkasan $rangeLabel',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        Container(height: 1, color: t.line),
                        for (var i = 0; i < summaryRows.length; i++) ...[
                          if (i > 0) Container(height: 1, color: t.line),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  summaryRows[i].$1,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: t.ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  summaryRows[i].$2,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: t.secondary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),

                // Kartu Target lingkungan / Rencana penyiraman.
                FlatCardContainer(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                        child: Row(
                          children: [
                            GrowviaIconTile(
                              icon: 'settings',
                              tone: climate ? 'amber' : 'blue',
                              size: 30,
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                climate
                                    ? 'Target lingkungan'
                                    : 'Rencana penyiraman',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                            if (c.isAdmin && settings != null)
                              GrowviaTextLink(
                                label: 'Atur',
                                onTap: () => _open(
                                  context,
                                  SystemSettingsPage(controller: c),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Container(height: 1, color: t.line),
                      if (c.session == null)
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: Text(
                            'Masuk untuk membaca konfigurasi target yang tersimpan di server.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: t.secondary,
                            ),
                          ),
                        )
                      else if (c.workspaceError != null && settings == null)
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                c.workspaceError!,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                              const SizedBox(height: 8),
                              GrowviaTextLink(
                                label: 'Coba lagi',
                                icon: 'refresh',
                                onTap: c.loadingWorkspace
                                    ? null
                                    : () => loadWorkspaceForDisplay(c),
                              ),
                            ],
                          ),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: GrowviaDefinitionList(entries: targetRows),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Satu tautan panduan ringkas menuju modul edukasi SNI cabai rawit.
                GrowviaLinkTile(
                  title: climate
                      ? 'Panduan iklim cabai rawit'
                      : 'Panduan media & irigasi cabai rawit',
                  subtitle: climate
                      ? 'Target 25–30 °C & 60–80% RH serta ventilasi greenhouse.'
                      : 'Lembap 60–80%, pH 6,0–6,8 & mutu panen SNI 4480:2016.',
                  icon: 'book',
                  onTap: () => _open(
                    context,
                    Scaffold(
                      appBar: AppBar(title: const Text('Edukasi Cabai Rawit')),
                      body: const SafeArea(top: false, child: GuidePage()),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  void _open(BuildContext context, Widget page) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

  Reading? _metricReading(AppController c, String metric, String unit) {
    if (c.session == null) return null;
    for (final r in c.readings) {
      if (r.node == widget.node &&
          r.metric == metric &&
          (unit.isEmpty || r.unit == unit)) {
        return unit.isEmpty
            ? Reading(
                id: r.id,
                node: r.node,
                metric: r.metric,
                value: r.value,
                unit: '',
                recordedAt: r.recordedAt,
              )
            : r;
      }
    }
    return null;
  }

  static double _min(List<Reading> list) =>
      list.map((r) => r.value).reduce((a, b) => a < b ? a : b);

  static double _max(List<Reading> list) =>
      list.map((r) => r.value).reduce((a, b) => a > b ? a : b);

  static double _avg(List<Reading> list) =>
      list.map((r) => r.value).reduce((a, b) => a + b) / list.length;

  static String _fmt(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);

  static String _iconFor(String metric) => switch (metric) {
    'temperature' || 'temperature2' => 'thermometer',
    'humidity' || 'humidity2' => 'drop',
    'water_level' => 'tank',
    final m when m.startsWith('fan') || m == 'pump' => 'power',
    _ => 'leaf',
  };

  static String _toneFor(String metric) => switch (metric) {
    'temperature' || 'temperature2' => 'amber',
    'humidity' || 'humidity2' || 'water_level' => 'blue',
    _ => 'green',
  };
}

class _RangePills extends StatelessWidget {
  const _RangePills({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  static const _options = <(int, String)>[(24, '24 jam'), (168, '7 hari')];

  @override
  Widget build(BuildContext context) {
    final t = GrowviaTokens.of(context);
    return Wrap(
      spacing: 6,
      children: [
        for (final (hours, label) in _options)
          Semantics(
            button: true,
            selected: hours == value,
            child: Material(
              color: hours == value ? t.paleGreen : t.surface,
              borderRadius: BorderRadius.circular(999),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onChanged(hours),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 40),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: hours == value ? t.successLine : t.line,
                      width: hours == value ? 1.3 : 1,
                    ),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: hours == value
                          ? FontWeight.w700
                          : FontWeight.w600,
                      color: hours == value ? t.green : t.secondary,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
