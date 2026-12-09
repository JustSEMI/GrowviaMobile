import 'package:flutter/material.dart';

import '../core/app_controller.dart';
import '../core/time_format.dart';
import '../core/tokens.dart';
import '../data/api_client.dart';
import '../data/reading.dart';
import 'growvia_components.dart';
import 'growvia_icon.dart';

Future<void> loadWorkspaceForDisplay(AppController controller) async {
  try {
    await controller.loadWorkspace();
  } on ApiException {
    // Controller mempertahankan pesan error atau menutup sesi yang tidak valid.
  }
}

/// Data terstruktur untuk satu sel metrik datar pada kartu perangkat.
class MetricCellData {
  const MetricCellData({
    required this.label,
    required this.unit,
    required this.icon,
    required this.tone,
    this.reading,
  });

  final String label;
  final String unit;
  final String icon;
  final String tone;
  final Reading? reading;
}

/// Pembungkus kartu datar khas Growvia (sudut `16`, garis tipis `t.line`).
class FlatCardContainer extends StatelessWidget {
  const FlatCardContainer({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = GrowviaTokens.of(context);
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
      child: Material(color: t.surface, child: child),
    );
  }
}

class _ActuatorViewState {
  const _ActuatorViewState({
    required this.telemetryKnown,
    required this.telemetryOn,
    required this.pendingTarget,
    required this.effectiveOn,
    required this.isPending,
    required this.isAuto,
    required this.busy,
    required this.feedback,
  });

  final bool telemetryKnown;
  final bool telemetryOn;
  final bool? pendingTarget;
  final bool effectiveOn;
  final bool isPending;
  final bool isAuto;
  final bool busy;
  final ({String message, bool isError})? feedback;

  factory _ActuatorViewState.from(
    AppController controller, {
    required String node,
    required String actuator,
    required Reading? reading,
    required bool supportsAutoMode,
  }) {
    final telemetryKnown = reading != null;
    final telemetryOn = telemetryKnown && reading.value >= 0.5;
    final pendingTarget = controller.pendingActuatorTarget(
      node,
      actuator,
      latestReading: reading,
    );
    final effectiveOn = pendingTarget ?? telemetryOn;
    final isPending =
        pendingTarget != null &&
        (!telemetryKnown || pendingTarget != telemetryOn);
    final modeKey = actuator == 'fan1' ? 'fan_mode' : 'pump_mode';
    final isAuto =
        supportsAutoMode &&
        (controller.workspace?.settings[modeKey] != 'manual');
    return _ActuatorViewState(
      telemetryKnown: telemetryKnown,
      telemetryOn: telemetryOn,
      pendingTarget: pendingTarget,
      effectiveOn: effectiveOn,
      isPending: isPending,
      isAuto: isAuto,
      busy: controller.isControllingActuator(node, actuator),
      feedback: controller.actuatorFeedback(node, actuator),
    );
  }
}

class _ActuatorStatusBadge extends StatelessWidget {
  const _ActuatorStatusBadge({required this.state});

  final _ActuatorViewState state;

  @override
  Widget build(BuildContext context) {
    final label = state.isPending
        ? (state.pendingTarget! ? 'Mengirim…' : 'Mematikan…')
        : !state.telemetryKnown
        ? 'Belum ada'
        : state.telemetryOn
        ? 'Menyala'
        : 'Mati';
    final tone = state.isPending
        ? 'amber'
        : state.telemetryOn
        ? 'green'
        : 'neutral';
    return GrowviaBadge(
      label,
      tone: tone,
      dot: state.telemetryKnown || state.isPending,
    );
  }
}

class _ActuatorPowerButton extends StatelessWidget {
  const _ActuatorPowerButton({
    required this.buttonKey,
    required this.turnOn,
    required this.busy,
    required this.compact,
    required this.onPressed,
  });

  final Key buttonKey;
  final bool turnOn;
  final bool busy;
  final bool compact;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final t = GrowviaTokens.of(context);
    final label = compact
        ? (turnOn ? 'Nyalakan' : 'Matikan')
        : (turnOn ? 'Nyalakan manual' : 'Matikan manual');
    final fillColor = turnOn
        ? (compact ? t.paleGreen : t.action)
        : t.paleRed;
    final borderColor = turnOn
        ? (compact ? t.successLine : t.action)
        : t.dangerLine;
    final fgColor = turnOn ? (compact ? t.green : t.onAction) : t.red;

    return Semantics(
      button: true,
      enabled: onPressed != null && !busy,
      child: Material(
        color: fillColor,
        borderRadius: BorderRadius.circular(compact ? 999 : 11),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: buttonKey,
          onTap: busy ? null : onPressed,
          child: Container(
            constraints: BoxConstraints(minHeight: compact ? 38 : 44),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 12 : 14,
              vertical: compact ? 7 : 10,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(compact ? 999 : 11),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (busy)
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: fgColor,
                    ),
                  )
                else
                  GrowviaIcon('power', size: compact ? 13.5 : 15, color: fgColor),
                SizedBox(width: compact ? 5 : 7),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: compact ? 12 : 13,
                      fontWeight: FontWeight.w700,
                      color: fgColor,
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

class _ActuatorModeButton extends StatelessWidget {
  const _ActuatorModeButton({
    required this.buttonKey,
    required this.isAuto,
    required this.busy,
    required this.compact,
    required this.onPressed,
  });

  final Key buttonKey;
  final bool isAuto;
  final bool busy;
  final bool compact;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final t = GrowviaTokens.of(context);
    final bg = isAuto ? t.paleGreen : t.surface;
    final border = isAuto ? t.successLine : t.controlLine;
    final fg = isAuto ? t.green : t.ink;
    final label = compact
        ? 'Auto'
        : isAuto
        ? 'Mode otomatis'
        : 'Kembali ke otomatis';
    return Semantics(
      button: true,
      enabled: onPressed != null && !busy,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(compact ? 999 : 11),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: buttonKey,
          onTap: busy ? null : onPressed,
          child: Container(
            constraints: BoxConstraints(minHeight: compact ? 38 : 44),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 11 : 13,
              vertical: compact ? 7 : 10,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(compact ? 999 : 11),
              border: Border.all(color: border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (isAuto) ...[
                  GrowviaIcon('check', size: 13.5, color: fg),
                  const SizedBox(width: 5),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: compact ? 11.5 : 12.5,
                      fontWeight: FontWeight.w600,
                      color: fg,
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

/// Baris kontrol manual ringkas untuk kartu Device 1 & 2 di halaman Ringkasan.
class CompactActuatorBar extends StatelessWidget {
  const CompactActuatorBar({
    required this.controller,
    required this.node,
    required this.actuator,
    required this.reading,
    required this.actionKey,
    this.autoKey,
    this.supportsAutoMode = false,
    super.key,
  });

  final AppController controller;
  final String node;
  final String actuator;
  final Reading? reading;
  final Key actionKey;
  final Key? autoKey;
  final bool supportsAutoMode;

  @override
  Widget build(BuildContext context) {
    final t = GrowviaTokens.of(context);
    final state = _ActuatorViewState.from(
      controller,
      node: node,
      actuator: actuator,
      reading: reading,
      supportsAutoMode: supportsAutoMode,
    );
    final statusNote = state.feedback?.isError == true
        ? state.feedback!.message
        : state.isPending
        ? (state.pendingTarget! ? 'Perintah nyala terkirim' : 'Perintah mati terkirim')
        : supportsAutoMode
        ? (state.isAuto ? 'Mode Otomatis' : 'Mode Manual')
        : 'Kontrol manual';
    final statusColor = state.feedback?.isError == true
        ? t.red
        : state.isPending
        ? t.amber
        : t.secondary;

    final controls = Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (supportsAutoMode && !state.isAuto && autoKey != null)
          _ActuatorModeButton(
            buttonKey: autoKey!,
            isAuto: false,
            busy: state.busy,
            compact: true,
            onPressed: () => controller.controlActuator(
              node: node,
              actuator: actuator,
              mode: 'auto',
            ),
          ),
        _ActuatorPowerButton(
          buttonKey: actionKey,
          turnOn: !state.effectiveOn,
          busy: state.busy,
          compact: true,
          onPressed: () => controller.controlActuator(
            node: node,
            actuator: actuator,
            mode: 'manual',
            state: !state.effectiveOn,
          ),
        ),
      ],
    );

    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 9, 14, 10),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stacked = scale > 1.35 || constraints.maxWidth < 250;
          final noteText = Text(
            statusNote,
            maxLines: state.feedback?.isError == true ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: statusColor,
            ),
          );
          if (stacked) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                noteText,
                const SizedBox(height: 8),
                controls,
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: noteText),
              const SizedBox(width: 8),
              controls,
            ],
          );
        },
      ),
    );
  }
}

/// Seksi status + kontrol manual & otomatis aktuator di halaman Detail Node.
class NodeActuatorControlSection extends StatelessWidget {
  const NodeActuatorControlSection({
    required this.controller,
    required this.node,
    required this.actuator,
    required this.label,
    required this.reading,
    required this.actionKey,
    this.modeKey,
    this.supportsAutoMode = false,
    super.key,
  });

  final AppController controller;
  final String node;
  final String actuator;
  final String label;
  final Reading? reading;
  final Key actionKey;
  final Key? modeKey;
  final bool supportsAutoMode;

  @override
  Widget build(BuildContext context) {
    final t = GrowviaTokens.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final state = _ActuatorViewState.from(
      controller,
      node: node,
      actuator: actuator,
      reading: reading,
      supportsAutoMode: supportsAutoMode,
    );
    final canControl = controller.session != null;
    final subtitleParts = <String>[
      if (supportsAutoMode) state.isAuto ? 'Mode Otomatis' : 'Mode Manual',
      if (state.isPending)
        state.pendingTarget!
            ? 'Menunggu konfirmasi nyala'
            : 'Menunggu konfirmasi mati'
      else if (state.telemetryKnown)
        'Terakhir ${formatClockStamp(reading!.recordedAt)}'
      else
        'Menunggu status perangkat',
    ];

    final powerBtn = _ActuatorPowerButton(
      buttonKey: actionKey,
      turnOn: !state.effectiveOn,
      busy: state.busy,
      compact: false,
      onPressed: () => controller.controlActuator(
        node: node,
        actuator: actuator,
        mode: 'manual',
        state: !state.effectiveOn,
      ),
    );
    final modeBtn = supportsAutoMode && modeKey != null
        ? _ActuatorModeButton(
            buttonKey: modeKey!,
            isAuto: state.isAuto,
            busy: state.busy,
            compact: false,
            onPressed: () => controller.controlActuator(
              node: node,
              actuator: actuator,
              mode: state.isAuto ? 'manual' : 'auto',
              state: state.isAuto ? state.effectiveOn : null,
            ),
          )
        : null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              GrowviaIconTile(
                icon: 'power',
                tone: state.telemetryOn
                    ? 'green'
                    : state.isPending
                    ? 'amber'
                    : 'neutral',
                size: 32,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: t.ink,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitleParts.join(' · '),
                      maxLines: scale > 1.35 ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: t.secondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _ActuatorStatusBadge(state: state),
            ],
          ),
          if (canControl) ...[
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                if (modeBtn == null) return powerBtn;
                final stacked = scale > 1.3 || constraints.maxWidth < 340;
                if (stacked) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      powerBtn,
                      const SizedBox(height: 8),
                      modeBtn,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: powerBtn),
                    const SizedBox(width: 8),
                    Flexible(child: modeBtn),
                  ],
                );
              },
            ),
            if (state.feedback != null) ...[
              const SizedBox(height: 8),
              Text(
                state.feedback!.message,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: state.feedback!.isError ? t.red : t.green,
                ),
              ),
            ],
          ] else ...[
            const SizedBox(height: 8),
            Text(
              'Masuk untuk menyalakan atau mematikan $label secara manual.',
              style: TextStyle(fontSize: 12, color: t.muted),
            ),
          ],
        ],
      ),
    );
  }
}

/// Sel metrik datar tanpa kotak dalam kartu, dipakai pada Ringkasan & Detail.
class FlatMetricCell extends StatelessWidget {
  const FlatMetricCell({
    required this.data,
    this.showTimestamp = false,
    super.key,
  });

  final MetricCellData data;
  final bool showTimestamp;

  @override
  Widget build(BuildContext context) {
    final t = GrowviaTokens.of(context);
    final colors = t.tone(data.tone);
    final reading = data.reading;
    final valid =
        reading != null && reading.value.isFinite && reading.unit == data.unit;
    final fraction = !valid
        ? null
        : data.unit == '%'
        ? (reading.value / 100).clamp(0.0, 1.0)
        : data.unit == '°C'
        ? (reading.value / 50).clamp(0.0, 1.0)
        : null;
    final primaryText = valid ? reading.value.toStringAsFixed(1) : '—';

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              GrowviaIcon(data.icon, size: 15, color: colors.foreground),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  data.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: t.secondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: primaryText,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontSize: 23,
                    fontWeight: FontWeight.w700,
                    height: 1.08,
                    letterSpacing: -0.6,
                    color: valid ? t.ink : t.muted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                TextSpan(
                  text: ' ${data.unit}',
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: t.secondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 9),
          if (fraction != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: SizedBox(
                height: 4,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: t.chartGrid),
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: fraction,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.foreground,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (showTimestamp && reading != null) ...[
              const SizedBox(height: 6),
              Text(
                formatClockStamp(reading.recordedAt),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: t.muted),
              ),
            ],
          ] else
            Text(
              'Menunggu data',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: t.muted),
            ),
        ],
      ),
    );
  }
}

/// Pasangan sel metrik dua kolom dengan pemisah tipis `1px`.
class FlatMetricPairGrid extends StatelessWidget {
  const FlatMetricPairGrid({
    required this.metrics,
    this.showTimestamp = false,
    super.key,
  });

  final List<MetricCellData> metrics;
  final bool showTimestamp;

  @override
  Widget build(BuildContext context) {
    final t = GrowviaTokens.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return LayoutBuilder(
      builder: (context, constraints) {
        final twoCols = scale < 1.5 && constraints.maxWidth >= 260;
        if (!twoCols) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < metrics.length; i++) ...[
                if (i > 0) Container(height: 1, color: t.line),
                FlatMetricCell(
                  data: metrics[i],
                  showTimestamp: showTimestamp,
                ),
              ],
            ],
          );
        }
        final rows = <Widget>[];
        for (var i = 0; i < metrics.length; i += 2) {
          if (i > 0) rows.add(Container(height: 1, color: t.line));
          final left = metrics[i];
          final right = i + 1 < metrics.length ? metrics[i + 1] : null;
          rows.add(
            right == null
                ? FlatMetricCell(data: left, showTimestamp: showTimestamp)
                : IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: FlatMetricCell(
                            data: left,
                            showTimestamp: showTimestamp,
                          ),
                        ),
                        Container(width: 1, color: t.line),
                        Expanded(
                          child: FlatMetricCell(
                            data: right,
                            showTimestamp: showTimestamp,
                          ),
                        ),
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

/// Definisi satu tab metrik pada bilah pil pemilih grafik.
class MetricTabItem {
  const MetricTabItem({
    required this.id,
    required this.label,
    required this.icon,
    required this.tone,
  });

  final String id;
  final String label;
  final String icon;
  final String tone;
}

/// Bilah pil metrik tonal terpisah dengan ikon & fallback responsif.
class MetricTabBar extends StatelessWidget {
  const MetricTabBar({
    required this.tabs,
    required this.selected,
    required this.onSelect,
    super.key,
  });

  final List<MetricTabItem> tabs;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final t = GrowviaTokens.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(12) / 12;

    Widget tabButton(MetricTabItem item) {
      final active = selected == item.id;
      final colors = t.tone(item.tone);
      return Semantics(
        button: true,
        selected: active,
        child: Material(
          color: active ? colors.background : t.surface,
          borderRadius: BorderRadius.circular(999),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onSelect(item.id),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOut,
              alignment: Alignment.center,
              constraints: const BoxConstraints(minHeight: 40),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: active
                      ? colors.foreground.withValues(alpha: 0.5)
                      : t.line,
                  width: active ? 1.4 : 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  GrowviaIcon(
                    item.icon,
                    size: 13.5,
                    color: active ? colors.foreground : t.muted,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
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

    return LayoutBuilder(
      builder: (context, constraints) {
        if (tabs.length != 4 || constraints.maxWidth < 330 || scale > 1.35) {
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final item in tabs) IntrinsicWidth(child: tabButton(item)),
            ],
          );
        }
        return Row(
          children: [
            for (var i = 0; i < tabs.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(child: tabButton(tabs[i])),
            ],
          ],
        );
      },
    );
  }
}

/// Header halaman ringkas dengan pill status live/sinkronisasi & tombol refresh.
class GrowviaLiveHeader extends StatelessWidget {
  const GrowviaLiveHeader({
    required this.title,
    required this.subtitle,
    required this.preview,
    required this.liveConnected,
    required this.loading,
    required this.onRefresh,
    this.emptyNote,
    this.stampText,
    this.fallbackChipText = 'Auto 15d',
    super.key,
  });

  final String title;
  final String subtitle;
  final String? emptyNote;
  final bool preview;
  final bool liveConnected;
  final bool loading;
  final String? stampText;
  final String fallbackChipText;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final t = GrowviaTokens.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final statusChip = preview
        ? const GrowviaBadge('Pratinjau', tone: 'neutral', dot: true)
        : InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: loading ? null : onRefresh,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: liveConnected ? t.paleGreen : t.surface,
                border: Border.all(
                  color: liveConnected ? t.successLine : t.line,
                ),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (liveConnected && !loading) ...[
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: t.green,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                  ] else ...[
                    GrowviaIcon('refresh', size: 12.5, color: t.secondary),
                    const SizedBox(width: 5),
                  ],
                  Flexible(
                    child: Text(
                      loading
                          ? 'Memuat…'
                          : liveConnected
                          ? (stampText != null ? 'Live · $stampText' : 'Live')
                          : (stampText ?? fallbackChipText),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: liveConnected ? t.green : t.secondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );

    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked = scale > 1.35 || constraints.maxWidth < 300;
        final heading = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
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
            if (emptyNote != null) ...[
              const SizedBox(height: 2),
              Text(emptyNote!, style: TextStyle(fontSize: 11.5, color: t.muted)),
            ],
          ],
        );
        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              heading,
              const SizedBox(height: 8),
              statusChip,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: heading),
            const SizedBox(width: 10),
            statusChip,
          ],
        );
      },
    );
  }
}

/// Grid sederhana yang menumpuk saat ruang atau text scale tidak cukup.
class ResponsiveTiles extends StatelessWidget {
  const ResponsiveTiles({
    required this.children,
    this.minimumWidth = 240,
    super.key,
  });
  final List<Widget> children;
  final double minimumWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final columns = constraints.maxWidth >= minimumWidth * 2 && scale < 1.5
          ? 2
          : 1;
      final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}

/// Padanan `components/metric-tile.blade.php`.
class MetricCard extends StatelessWidget {
  const MetricCard({
    required this.label,
    required this.icon,
    this.unit = '',
    this.valueText,
    this.tone = 'green',
    this.reading,
    this.note = 'Menunggu sensor',
    super.key,
  });
  final String label;

  /// Nama ikon Growvia, sama dengan `<x-icon name="...">` di web.
  final String icon;

  final String unit;

  /// `green`, `blue`, `amber`, atau `neutral` (`.icon-tile--*`).
  final String tone;

  final Reading? reading;
  final String note;

  /// Teks nilai manual untuk metrik status (pompa/kipas). Kalau diisi,
  /// angka mentah tidak ditampilkan.
  final String? valueText;

  @override
  Widget build(BuildContext context) {
    final tokens = GrowviaTokens.of(context);
    final valid =
        reading != null && reading!.value.isFinite && reading!.unit == unit;
    final colors = tokens.tone(tone);
    final double? fraction = !valid
        ? null
        : unit == '%'
        ? (reading!.value / 100).clamp(0.0, 1.0)
        : unit == '°C'
        ? (reading!.value / 50).clamp(0.0, 1.0)
        : null;
    final primaryText = valid
        ? (valueText ?? reading!.value.toStringAsFixed(1))
        : '—';
    final stamp = valid ? formatClockStamp(reading!.recordedAt) : null;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tokens.surface,
        border: Border.all(color: tokens.line),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: tokens.scrim.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              GrowviaIconTile(icon: icon, tone: tone, size: 32),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontSize: 12.5,
                    height: 1.25,
                    color: tokens.secondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: primaryText,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                    letterSpacing: -0.6,
                    color: valid ? tokens.ink : colors.foreground,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (unit.isNotEmpty)
                  TextSpan(
                    text: ' $unit',
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: tokens.secondary,
                    ),
                  ),
              ],
            ),
          ),
          if (fraction != null) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: SizedBox(
                height: 5,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: tokens.chartGrid),
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: fraction,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.foreground,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            valid ? 'Terakhir $stamp' : note,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.35,
              color: tokens.muted,
            ),
          ),
        ],
      ),
    );
  }
}
