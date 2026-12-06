import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_controller.dart';
import '../core/time_format.dart';
import '../core/tokens.dart';
import '../data/device_notification.dart';
import '../ui/components.dart';
import '../ui/growvia_components.dart';
import '../ui/growvia_icon.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({required this.controller, super.key});

  final AppController controller;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  bool? _androidEnabled;
  bool _testing = false;
  String? _bannerMessage;
  bool _bannerSuccess = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _refreshAll();
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _refreshAll() async {
    await widget.controller.loadNotifications(
      triggerSystemAlerts: false,
      surfaceErrors: true,
    );
    final enabled = await widget.controller.areAndroidNotificationsEnabled();
    if (mounted) {
      setState(() => _androidEnabled = enabled);
    }
  }

  Future<void> _enableAndroidNotifications() async {
    final granted = await widget.controller
        .requestAndroidNotificationPermission();
    final enabled = granted
        ? true
        : await widget.controller.areAndroidNotificationsEnabled();
    if (!mounted) return;
    setState(() {
      _androidEnabled = enabled;
      _bannerMessage = enabled
          ? 'Notifikasi perangkat Android aktif.'
          : 'Izin notifikasi Android ditolak. Buka pengaturan aplikasi jika ingin mengaktifkannya.';
      _bannerSuccess = enabled;
    });
  }

  Future<void> _sendTestNotification() async {
    if (_testing) return;
    setState(() => _testing = true);
    final delivered = await widget.controller.sendTestNotification();
    final enabled = await widget.controller.areAndroidNotificationsEnabled();
    if (!mounted) return;
    setState(() {
      _testing = false;
      _androidEnabled = enabled || delivered;
      _bannerMessage = delivered
          ? 'Notifikasi uji dikirim ke baki notifikasi perangkat ini.'
          : 'Izin notifikasi perangkat belum diberikan atau tidak tersedia.';
      _bannerSuccess = delivered;
    });
  }

  String _nodeLabel(String node) => switch (node) {
    'node1' => 'Device 1',
    'node2' => 'Device 2',
    _ => 'Sistem',
  };

  String _typeIcon(String type) => switch (type) {
    'pump' || 'pump_change' => 'power',
    'tank' || 'low_tank' => 'drop',
    'offline' || 'node_offline' => 'connection',
    _ => 'bell',
  };

  String _severityTone(String severity) => switch (severity) {
    'danger' || 'red' => 'red',
    'warning' || 'amber' => 'amber',
    'success' || 'green' => 'green',
    _ => 'blue',
  };

  Widget _triggerChip(BuildContext context, String key, String label) {
    final enabled = widget.controller.notificationTriggers[key] ?? true;
    return GrowviaBadge(
      '$label: ${enabled ? 'Aktif' : 'Nonaktif'}',
      tone: enabled ? 'green' : 'neutral',
      dot: enabled,
      uppercase: false,
    );
  }

  Widget _notificationCard(
    BuildContext context,
    GrowviaTokens t,
    DeviceNotificationItem item,
  ) {
    final tone = _severityTone(item.severity);
    return Panel(
      padding: 16,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GrowviaIconTile(icon: _typeIcon(item.type), tone: tone, size: 38),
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
                    GrowviaBadge(
                      _nodeLabel(item.node),
                      tone: tone,
                      uppercase: false,
                    ),
                    if (!item.read)
                      const GrowviaBadge(
                        'Baru',
                        tone: 'green',
                        dot: true,
                        uppercase: false,
                      ),
                    Text(
                      formatFullTimestamp(item.triggeredAt),
                      style: TextStyle(fontSize: 11.5, color: t.muted),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  item.title,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: item.read ? FontWeight.w600 : FontWeight.w700,
                    color: t.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  item.message,
                  style: TextStyle(
                    fontSize: 13,
                    color: t.secondary,
                    height: 1.45,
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
  Widget build(BuildContext context) {
    final c = widget.controller;
    final t = GrowviaTokens.of(context);
    final items = c.notifications;
    final androidEnabled = c.androidNotificationsEnabled ?? _androidEnabled;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifikasi'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: t.line),
        ),
        actions: [
          if (c.unreadNotifications > 0)
            TextButton(
              key: const Key('notifications-mark-read'),
              onPressed: c.markNotificationsRead,
              child: const Text('Tandai dibaca'),
            ),
          IconButton(
            tooltip: 'Muat ulang notifikasi',
            onPressed: c.loadingNotifications ? null : _refreshAll,
            icon: const GrowviaIcon('refresh', size: 20),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: _refreshAll,
          child: PageBody(
            children: [
              const PageIntro(
                eyebrow: 'Pemberitahuan',
                title: 'Pusat notifikasi kebun',
                description:
                    'Pantau perubahan status pompa, level air tandon di bawah batas minimum, dan node yang berhenti mengirim data.',
              ),
              const SizedBox(height: 16),
              Panel(
                padding: 16,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GrowviaIconTile(
                          icon: 'bell',
                          tone: androidEnabled == true ? 'green' : 'amber',
                          size: 38,
                        ),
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
                                    'Notifikasi perangkat Android',
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                      color: t.ink,
                                    ),
                                  ),
                                  GrowviaBadge(
                                    androidEnabled == true
                                        ? 'Aktif'
                                        : 'Perlu izin',
                                    tone: androidEnabled == true
                                        ? 'green'
                                        : 'amber',
                                    dot: true,
                                    uppercase: false,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Saat aplikasi terbuka, pembaruan pompa, batas tandon, dan node offline juga dikirim langsung ke notifikasi Android.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: t.secondary,
                                  height: 1.45,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _triggerChip(context, 'notif_pompa', 'Pompa'),
                        _triggerChip(context, 'notif_tandon', 'Tandon'),
                        _triggerChip(context, 'notif_offline', 'Offline'),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        if (androidEnabled != true)
                          FilledButton(
                            key: const Key('notifications-enable-android'),
                            onPressed: _enableAndroidNotifications,
                            child: const Text('Aktifkan notifikasi'),
                          ),
                        OutlinedButton(
                          key: const Key('notifications-test-btn'),
                          onPressed: _testing ? null : _sendTestNotification,
                          child: Text(
                            _testing ? 'Mengirim...' : 'Kirim uji notifikasi',
                          ),
                        ),
                      ],
                    ),
                    if (_bannerMessage != null) ...[
                      const SizedBox(height: 12),
                      Notice(
                        title: _bannerSuccess ? 'Berhasil' : 'Informasi',
                        message: _bannerMessage!,
                        success: _bannerSuccess,
                      ),
                    ],
                  ],
                ),
              ),
              if (c.notificationsError != null) ...[
                const SizedBox(height: 14),
                Notice(
                  title: 'Gagal memuat notifikasi',
                  message: c.notificationsError!,
                  error: true,
                ),
              ],
              const SizedBox(height: 14),
              if (c.loadingNotifications && items.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (items.isEmpty)
                Panel(
                  padding: 20,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const GrowviaIconTile(
                        icon: 'bell',
                        tone: 'neutral',
                        size: 38,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Belum ada notifikasi',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: t.ink,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Peringatan akan muncul otomatis saat pompa berubah status, air tandon di bawah ambang minimum, atau node berhenti mengirim data.',
                              style: TextStyle(
                                fontSize: 13,
                                color: t.secondary,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              else
                for (final item in items) ...[
                  _notificationCard(context, t, item),
                  const SizedBox(height: 12),
                ],
            ],
          ),
        ),
      ),
    );
  }
}
