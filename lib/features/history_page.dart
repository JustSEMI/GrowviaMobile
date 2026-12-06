import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../core/app_controller.dart';
import '../core/time_format.dart';
import '../core/tokens.dart';
import '../data/history.dart';
import '../data/reading.dart';
import '../ui/charts.dart';
import '../ui/components.dart';
import '../ui/dashboard_components.dart';
import '../ui/growvia_components.dart';
import '../ui/growvia_icon.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({required this.controller, super.key});
  final AppController controller;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  static const int _initialLogRows = 10;
  static const int _maxLogRows = 100;

  String _node = 'all';
  String _metric = 'temperature';
  int _visibleLimit = _initialLogRows;
  bool _exporting = false;
  String? _exportMessage;

  List<Reading> get _filtered => widget.controller.readings
      .where((r) => _node == 'all' || r.node == _node)
      .toList();

  Future<void> _export(BuildContext buttonContext) async {
    final rows = _filtered;
    if (_exporting || rows.isEmpty) return;
    final box = buttonContext.findRenderObject() as RenderBox?;
    setState(() {
      _exporting = true;
      _exportMessage = null;
    });
    try {
      final result = await SharePlus.instance.share(
        ShareParams(
          title: 'Riwayat Growvia',
          files: [
            XFile.fromData(
              Uint8List.fromList(utf8.encode(readingsToCsv(rows))),
              mimeType: 'text/csv',
            ),
          ],
          fileNameOverrides: ['growvia-riwayat.csv'],
          sharePositionOrigin: box == null
              ? null
              : box.localToGlobal(Offset.zero) & box.size,
          downloadFallbackEnabled: true,
        ),
      );
      if (!mounted) return;
      setState(
        () => _exportMessage = result.status == ShareResultStatus.dismissed
            ? 'Ekspor dibatalkan.'
            : 'Berkas CSV disiapkan. Penyimpanan akhir mengikuti aplikasi tujuan yang kamu pilih.',
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => _exportMessage = 'CSV belum dapat dibagikan. Coba kembali.',
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  static const _nodeMetrics = <String, List<(String, String)>>{
    'node1': [
      ('temperature', 'Suhu 1'),
      ('humidity', 'Lembap 1'),
      ('temperature2', 'Suhu 2'),
      ('humidity2', 'Lembap 2'),
    ],
    'node2': [
      ('soil_moisture', 'Tanah 1'),
      ('soil_moisture2', 'Tanah 2'),
      ('soil_moisture3', 'Tanah 3'),
      ('water_level', 'Tandon'),
    ],
  };

  List<(String, String)> _metricsForNode(String node) => switch (node) {
    'node1' => _nodeMetrics['node1']!,
    'node2' => _nodeMetrics['node2']!,
    _ => [..._nodeMetrics['node1']!, ..._nodeMetrics['node2']!],
  };

  String _nodeLabel(String node) => switch (node) {
    'node1' => 'Device 1',
    'node2' => 'Device 2',
    _ => node,
  };

  void _selectNode(String id) {
    final allowed = _metricsForNode(id);
    setState(() {
      _node = id;
      _visibleLimit = _initialLogRows;
      _exportMessage = null;
      if (!allowed.any((item) => item.$1 == _metric)) {
        _metric = allowed.first.$1;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final t = GrowviaTokens.of(context);
    final records = _filtered;
    final allMetricOptions = _metricsForNode(_node);
    final availableMetrics = allMetricOptions
        .where((item) => records.any((r) => r.metric == item.$1))
        .toList();
    final metricOptions = availableMetrics.isNotEmpty
        ? availableMetrics
        : allMetricOptions;
    final activeMetric = metricOptions.any((item) => item.$1 == _metric)
        ? _metric
        : metricOptions.first.$1;

    final matching = records.where((r) => r.metric == activeMetric).toList();
    final seriesNode = matching.isNotEmpty ? matching.first.node : null;
    final series = matching.where((r) => r.node == seriesNode).toList();
    const nodeOptions = <(String, String)>[
      ('all', 'Semua'),
      ('node1', 'Device 1'),
      ('node2', 'Device 2'),
    ];
    final visible = records.take(_visibleLimit).toList();
    final maxCap = math.min(records.length, _maxLogRows);
    final canShowMore = visible.length < maxCap;
    final canCollapse = _visibleLimit > _initialLogRows;
    final remaining = maxCap - visible.length;
    final nextStep = math.min(_initialLogRows, remaining);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final subtitle = records.isEmpty
        ? 'Data pembacaan tersimpan dari server'
        : '${records.length} pembacaan · terbaru dulu';

    final exportButton = Builder(
      builder: (buttonContext) => OutlinedButton.icon(
        onPressed: records.isEmpty || _exporting
            ? null
            : () => _export(buttonContext),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          backgroundColor: t.surface,
          foregroundColor: t.ink,
          side: BorderSide(color: t.line),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
        ),
        icon: GrowviaIcon(
          'arrow-up',
          size: 14.5,
          color: records.isEmpty || _exporting ? t.muted : t.green,
        ),
        label: Text(_exporting ? 'Menyiapkan…' : 'Ekspor CSV'),
      ),
    );

    return RefreshIndicator(
      onRefresh: controller.preview ? () async {} : controller.refresh,
      child: PageBody(
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final stacked = scale > 1.35 || constraints.maxWidth < 300;
              final heading = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Riwayat sensor',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      height: 1.15,
                      letterSpacing: -0.5,
                      color: t.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12.5, color: t.secondary),
                  ),
                ],
              );
              if (stacked) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    heading,
                    const SizedBox(height: 10),
                    exportButton,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: heading),
                  const SizedBox(width: 10),
                  exportButton,
                ],
              );
            },
          ),
          if (controller.loadingReadings)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(),
            ),
          if (_exportMessage != null) ...[
            const SizedBox(height: 8),
            Text(
              _exportMessage!,
              semanticsLabel: _exportMessage,
              style: TextStyle(fontSize: 12.5, color: t.secondary),
            ),
          ],
          const SizedBox(height: 12),

          // Switch segmen perangkat terpadu, lalu grid tab metrik seimbang di bawahnya.
          _NodeSegmentedBar(
            key: const Key('history-node-filter'),
            options: nodeOptions,
            selected: _node,
            onSelect: _selectNode,
          ),
          if (metricOptions.isNotEmpty) ...[
            const SizedBox(height: 10),
            _MetricTabGrid(
              key: const Key('history-metric-filter'),
              options: [
                for (final (key, label) in metricOptions)
                  (
                    id: key,
                    label: label,
                    tone: _toneForMetric(key),
                    icon: _iconForMetric(key),
                  ),
              ],
              selected: activeMetric,
              onSelect: (key) => setState(() => _metric = key),
            ),
          ],
          const SizedBox(height: 12),

          if (controller.dataError != null) ...[
            Notice(
              title: 'Riwayat belum dapat dimuat',
              message: controller.dataError!,
              error: true,
            ),
            const SizedBox(height: 12),
          ],

          ReadingChart(
            key: const Key('history-chart'),
            readings: series,
            accentColor: t.tone(_toneForMetric(activeMetric)).foreground,
          ),
          const SizedBox(height: 12),

          if (records.isEmpty)
            FlatCardContainer(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    GrowviaIcon('chart', size: 32, color: t.green),
                    const SizedBox(height: 10),
                    Text(
                      'Belum ada riwayat sensor',
                      style: Theme.of(context).textTheme.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Data berasal dari REST API. Tarik ke bawah untuk memuat ulang.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, color: t.secondary),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            FlatCardContainer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 11, 14, 10),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final countText = visible.length < records.length
                            ? '${visible.length} terbaru dari ${records.length}'
                            : '${records.length} data';
                        if (scale > 1.35 || constraints.maxWidth < 260) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Log pembacaan',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                countText,
                                style: TextStyle(fontSize: 11.5, color: t.muted),
                              ),
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Log pembacaan',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                            Text(
                              countText,
                              style: TextStyle(fontSize: 12, color: t.muted),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  Container(height: 1, color: t.line),
                  for (var i = 0; i < visible.length; i++) ...[
                    if (i > 0)
                      Container(
                        height: 1,
                        margin: const EdgeInsets.only(left: 55),
                        color: t.line,
                      ),
                    _HistoryLogRow(
                      reading: visible[i],
                      nodeLabel: _nodeLabel(visible[i].node),
                      icon: _iconForMetric(visible[i].metric),
                      tone: _toneForMetric(visible[i].metric),
                      compactScale: scale > 1.35,
                    ),
                  ],
                  if (canShowMore || canCollapse) ...[
                    Container(height: 1, color: t.line),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 8,
                        children: [
                          if (canShowMore)
                            TextButton(
                              key: const Key('history-show-more'),
                              onPressed: () => setState(
                                () => _visibleLimit = math.min(
                                  _visibleLimit + _initialLogRows,
                                  _maxLogRows,
                                ),
                              ),
                              child: Text('Tampilkan $nextStep lagi'),
                            ),
                          if (canCollapse)
                            TextButton(
                              key: const Key('history-show-less'),
                              onPressed: () => setState(
                                () => _visibleLimit = _initialLogRows,
                              ),
                              child: Text(
                                'Ringkas',
                                style: TextStyle(color: t.secondary),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (visible.length < records.length)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Ekspor CSV tetap mencakup seluruh ${records.length} data termuat.',
                  style: TextStyle(fontSize: 11.5, color: t.muted),
                ),
              ),
          ],
        ],
      ),
    );
  }

  static String _iconForMetric(String metric) => switch (metric) {
    'temperature' || 'temperature2' => 'thermometer',
    'humidity' || 'humidity2' => 'drop',
    'water_level' => 'tank',
    'pump' || 'fan1' => 'power',
    _ => 'leaf',
  };

  static String _toneForMetric(String metric) => switch (metric) {
    'temperature' || 'temperature2' => 'amber',
    'humidity' || 'humidity2' || 'water_level' => 'blue',
    'pump' || 'fan1' => 'neutral',
    _ => 'green',
  };
}

class _HistoryLogRow extends StatelessWidget {
  const _HistoryLogRow({
    required this.reading,
    required this.nodeLabel,
    required this.icon,
    required this.tone,
    required this.compactScale,
  });

  final Reading reading;
  final String nodeLabel;
  final String icon;
  final String tone;
  final bool compactScale;

  @override
  Widget build(BuildContext context) {
    final t = GrowviaTokens.of(context);
    final valueText = reading.unit == 'state'
        ? (reading.value >= 0.5 ? 'Menyala' : 'Mati')
        : '${reading.value} ${reading.unit}';
    final valueColor = reading.unit == 'state' && reading.value >= 0.5
        ? t.green
        : t.ink;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          GrowviaIconTile(icon: icon, tone: tone, size: 30),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${reading.label} · $nodeLabel',
                  maxLines: compactScale ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: t.ink,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  formatFullTimestamp(reading.recordedAt, withSeconds: true),
                  maxLines: compactScale ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: t.muted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            valueText,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: valueColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _NodeSegmentedBar extends StatelessWidget {
  const _NodeSegmentedBar({
    required this.options,
    required this.selected,
    required this.onSelect,
    super.key,
  });

  final List<(String, String)> options;
  final String selected;
  final ValueChanged<String> onSelect;

  String _toneForNode(String id) => switch (id) {
    'node1' => 'amber',
    'node2' => 'blue',
    _ => 'green',
  };

  @override
  Widget build(BuildContext context) {
    final t = GrowviaTokens.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;

    Widget segment(String id, String label) {
      final active = selected == id;
      final colors = t.tone(_toneForNode(id));
      return Semantics(
        button: true,
        selected: active,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(8.5),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onSelect(id),
            borderRadius: BorderRadius.circular(8.5),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOut,
              constraints: const BoxConstraints(minHeight: 38),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: active ? t.surface : Colors.transparent,
                borderRadius: BorderRadius.circular(8.5),
                border: Border.all(
                  color: active
                      ? colors.foreground.withValues(alpha: 0.42)
                      : Colors.transparent,
                ),
                boxShadow: active
                    ? [
                        BoxShadow(
                          color: t.scrim.withValues(alpha: 0.06),
                          blurRadius: 6,
                          offset: const Offset(0, 1),
                        ),
                      ]
                    : null,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: active
                          ? colors.foreground
                          : colors.foreground.withValues(alpha: 0.35),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                        color: active ? colors.foreground : t.secondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: t.soft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.line),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stacked = scale > 1.35 || constraints.maxWidth < 280;
          if (stacked) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < options.length; i++) ...[
                  if (i > 0) const SizedBox(height: 4),
                  segment(options[i].$1, options[i].$2),
                ],
              ],
            );
          }
          return Row(
            children: [
              for (var i = 0; i < options.length; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(child: segment(options[i].$1, options[i].$2)),
              ],
            ],
          );
        },
      ),
    );
  }
}

typedef _MetricOption = ({String id, String label, String tone, String icon});

class _MetricTabGrid extends StatelessWidget {
  const _MetricTabGrid({
    required this.options,
    required this.selected,
    required this.onSelect,
    super.key,
  });

  final List<_MetricOption> options;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = scale > 1.4 || constraints.maxWidth < 250
            ? 1
            : options.length <= 3 && constraints.maxWidth >= 320 && scale <= 1.2
            ? options.length
            : constraints.maxWidth >= 560 && scale <= 1.25
            ? math.min(4, options.length)
            : 2;

        if (columns == 1) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < options.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                _MetricTabButton(
                  option: options[i],
                  selected: selected == options[i].id,
                  onTap: () => onSelect(options[i].id),
                ),
              ],
            ],
          );
        }

        final rows = <Widget>[];
        for (var start = 0; start < options.length; start += columns) {
          if (rows.isNotEmpty) rows.add(const SizedBox(height: 8));
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var col = 0; col < columns; col++) ...[
                    if (col > 0) const SizedBox(width: 8),
                    Expanded(
                      child: start + col < options.length
                          ? _MetricTabButton(
                              option: options[start + col],
                              selected: selected == options[start + col].id,
                              onTap: () => onSelect(options[start + col].id),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rows,
        );
      },
    );
  }
}

class _MetricTabButton extends StatelessWidget {
  const _MetricTabButton({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final _MetricOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = GrowviaTokens.of(context);
    final colors = t.tone(option.tone);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final activeBg = Color.lerp(t.surface, colors.background, 0.78)!;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? activeBg : t.surface,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOut,
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected
                    ? colors.foreground.withValues(alpha: 0.45)
                    : t.line,
                width: selected ? 1.4 : 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: selected
                        ? colors.foreground.withValues(alpha: 0.14)
                        : t.soft,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Center(
                    child: GrowviaIcon(
                      option.icon,
                      size: 13.5,
                      color: selected ? colors.foreground : t.muted,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    option.label,
                    maxLines: scale > 1.35 ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      color: selected ? colors.foreground : t.secondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
