import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_controller.dart';
import '../core/tokens.dart';
import '../ui/components.dart';
import '../ui/dashboard_components.dart';
import '../ui/growvia_components.dart';
import '../ui/growvia_icon.dart';
import '../ui/update_components.dart';
import 'account_page.dart';
import 'activity_page.dart';
import 'backup_page.dart';
import 'dashboard_page.dart';
import 'guide_page.dart';
import 'history_page.dart';
import 'node_detail_page.dart';
import 'notifications_page.dart';
import 'sessions_page.dart';
import 'settings_page.dart';
import 'system_settings_page.dart';
import 'users_page.dart';

class WorkspacePage extends StatefulWidget {
  const WorkspacePage({
    required this.controller,
    this.autoRefresh = false,
    super.key,
  });
  final AppController controller;
  final bool autoRefresh;
  @override
  State<WorkspacePage> createState() => _WorkspacePageState();
}

class _WorkspacePageState extends State<WorkspacePage>
    with WidgetsBindingObserver {
  int _tab = 0;
  Timer? _autoRefreshTimer;
  bool _foreground = true;
  static const _labels = ['Kebun', 'Riwayat', 'Edukasi', 'Pengaturan'];
  // Ikon Growvia yang sama dengan <x-icon> di web.
  static const _icons = ['grid', 'chart', 'book', 'settings'];

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    WidgetsBinding.instance.addObserver(this);
    _syncAutoRefreshTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.controller.session != null) {
        loadWorkspaceForDisplay(widget.controller);
        if (widget.autoRefresh) {
          unawaited(
            widget.controller.loadNotifications(triggerSystemAlerts: false),
          );
        }
      }
    });
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant WorkspacePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
    }
    if (oldWidget.autoRefresh != widget.autoRefresh ||
        oldWidget.controller != widget.controller) {
      _syncAutoRefreshTimer();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    if (active == _foreground) return;
    _foreground = active;
    _syncAutoRefreshTimer();
    final c = widget.controller;
    if (active && widget.autoRefresh && !c.preview && c.session != null) {
      c.refresh(silent: true);
      unawaited(c.loadNotifications(triggerSystemAlerts: true));
    }
  }

  void _syncAutoRefreshTimer() {
    _autoRefreshTimer?.cancel();
    _autoRefreshTimer = null;
    if (!widget.autoRefresh || !_foreground) return;
    _autoRefreshTimer = Timer.periodic(AppController.autoRefreshInterval, (_) {
      final c = widget.controller;
      if (!mounted || !_foreground || c.preview || c.session == null) return;
      c.refresh(silent: true);
      unawaited(c.loadNotifications(triggerSystemAlerts: true));
    });
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _autoRefreshTimer = null;
    widget.controller.removeListener(_onControllerChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _open(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  Future<void> _exit() async {
    if (widget.controller.preview) {
      await widget.controller.logout();
      return;
    }
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Center(
          child: GrowviaIconTile(icon: 'logout', tone: 'red', size: 42),
        ),
        title: const Text('Keluar dari akun?'),
        content: const Text(
          'Data akun akan dihapus dari tampilan perangkat ini. Token sesi juga akan dicabut di server jika koneksi tersedia.',
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (approved == true) await widget.controller.logout();
  }

  Widget _drawer() {
    final c = widget.controller;
    final t = GrowviaTokens.of(context);
    Widget link(
      String title,
      String icon,
      VoidCallback action, {
      bool selected = false,
    }) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Material(
        color: selected ? t.paleGreen : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            Navigator.pop(context);
            action();
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 46),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  GrowviaIcon(
                    icon,
                    size: 18,
                    color: selected ? t.green : t.secondary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: selected ? t.navActive : t.ink,
                      ),
                    ),
                  ),
                  if (selected)
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: t.green,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    Widget label(String text, {bool spaced = false}) => Padding(
      padding: EdgeInsets.fromLTRB(24, spaced ? 16 : 10, 24, 6),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
          color: t.muted,
        ),
      ),
    );

    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: t.line)),
              ),
              child: Row(
                children: [
                  const Expanded(child: Brand()),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: t.soft,
                      border: Border.all(color: t.line),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      c.isAdmin ? 'ADMIN' : 'PETANI',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                        color: t.secondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            label('Ruang kerja'),
            link(
              'Ringkasan',
              'grid',
              () => setState(() => _tab = 0),
              selected: _tab == 0,
            ),
            link(
              'Device 1',
              'sun',
              () => _open(NodeDetailPage(controller: c, node: 'node1')),
            ),
            link(
              'Device 2',
              'drop',
              () => _open(NodeDetailPage(controller: c, node: 'node2')),
            ),
            link(
              'Riwayat sensor',
              'chart',
              () => setState(() => _tab = 1),
              selected: _tab == 1,
            ),
            link(
              'Edukasi',
              'book',
              () => setState(() => _tab = 2),
              selected: _tab == 2,
            ),
            if (c.isAdmin) ...[
              label('Kelola', spaced: true),
              link('Pengguna', 'users', () => _open(UsersPage(controller: c))),
              link(
                'Aktivitas',
                'clock',
                () => _open(ActivityPage(controller: c)),
              ),
              link(
                'Pengaturan sistem',
                'settings',
                () => _open(SystemSettingsPage(controller: c)),
              ),
              link(
                'Backup database',
                'archive',
                () => _open(BackupPage(controller: c)),
              ),
            ],
            label('Akun & perangkat', spaced: true),
            if (c.session != null) ...[
              link(
                'Profil & keamanan',
                'shield',
                () => _open(AccountPage(controller: c)),
              ),
              link(
                'Sesi perangkat',
                'display',
                () => _open(SessionsPage(controller: c)),
              ),
            ],
            link(
              'Preferensi perangkat',
              'settings',
              () => setState(() => _tab = 3),
              selected: _tab == 3,
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
              child: _accountDock(c),
            ),
          ],
        ),
      ),
    );
  }

  /// Dock akun + keluar di bagian bawah drawer, cerminan `.sidebar-userbar` web.
  Widget _accountDock(AppController c) {
    final t = GrowviaTokens.of(context);
    final name = c.session?.name ?? 'Pratinjau';
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: t.soft,
        border: Border.all(color: t.line),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          if (c.session != null)
            Expanded(
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    Navigator.pop(context);
                    _open(AccountPage(controller: c));
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: t.surface,
                            shape: BoxShape.circle,
                            border: Border.all(color: t.avatarLine),
                          ),
                          child: Center(
                            child: Text(
                              name.isEmpty
                                  ? '?'
                                  : name.characters.first.toUpperCase(),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: t.avatarInk,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: t.ink,
                                ),
                              ),
                              Text(
                                c.isAdmin ? 'Administrator' : 'Petani',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 11, color: t.muted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            )
          else
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  'Mode pratinjau',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: t.secondary,
                  ),
                ),
              ),
            ),
          Tooltip(
            message: c.preview ? 'Keluar pratinjau' : 'Keluar akun',
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () {
                Navigator.pop(context);
                _exit();
              },
              child: SizedBox(
                width: 44,
                height: 44,
                child: Center(
                  child: GrowviaIcon('logout', size: 18, color: t.secondary),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = GrowviaTokens.of(context);
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _tab != 0) setState(() => _tab = 0);
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide =
              constraints.maxWidth >= 1000 &&
              MediaQuery.textScalerOf(context).scale(14) < 25;
          final c = widget.controller;
          final pages = [
            DashboardPage(controller: c),
            HistoryPage(controller: c),
            const GuidePage(),
            _PreferencesPage(controller: c, active: _tab == 3),
          ];
          return Scaffold(
            drawer: _drawer(),
            appBar: AppBar(
              leading: Builder(
                builder: (context) => IconButton(
                  tooltip: MaterialLocalizations.of(context).openAppDrawerTooltip,
                  onPressed: () => Scaffold.of(context).openDrawer(),
                  icon: const GrowviaIcon('menu', size: 20),
                ),
              ),
              title: const Brand(compact: true),
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(1),
                child: Container(height: 1, color: t.line),
              ),
              actions: [
                if (c.session != null)
                  Tooltip(
                    message: 'Profil & keamanan',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => _open(AccountPage(controller: c)),
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: Center(
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: t.avatarSurface,
                              shape: BoxShape.circle,
                              border: Border.all(color: t.avatarLine),
                            ),
                            child: Center(
                              child: Text(
                                c.session!.name.isEmpty
                                    ? '?'
                                    : c.session!.name.characters.first
                                          .toUpperCase(),
                                textScaler: TextScaler.noScaling,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: t.avatarInk,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                IconButton(
                  tooltip: c.preview ? 'Keluar pratinjau' : 'Keluar akun',
                  onPressed: _exit,
                  icon: const GrowviaIcon('logout', size: 20),
                ),
                const SizedBox(width: 6),
              ],
            ),
            body: SafeArea(
              top: false,
              child: Row(
                children: [
                  if (wide) ...[
                    NavigationRail(
                      selectedIndex: _tab,
                      labelType: NavigationRailLabelType.all,
                      onDestinationSelected: (value) =>
                          setState(() => _tab = value),
                      destinations: [
                        for (var i = 0; i < _labels.length; i++)
                          NavigationRailDestination(
                            icon: GrowviaIcon(_icons[i]),
                            selectedIcon: GrowviaIcon(
                              _icons[i],
                              color: t.navActive,
                            ),
                            label: Text(_labels[i]),
                          ),
                      ],
                    ),
                    const VerticalDivider(width: 1),
                  ],
                  Expanded(
                    child: Column(
                      children: [
                        ListenableBuilder(
                          listenable: c.updater,
                          builder: (context, _) => AppUpdateBanner(
                            updater: c.updater,
                            onOpenUpdate: () =>
                                showAppUpdateSheet(context, c.updater),
                          ),
                        ),
                        Expanded(
                          child: IndexedStack(index: _tab, children: pages),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            bottomNavigationBar: wide
                ? null
                : Builder(
                    builder: (context) {
                      final navScale =
                          MediaQuery.textScalerOf(context).scale(12) / 12;
                      return DecoratedBox(
                        decoration: BoxDecoration(
                          color: t.surface,
                          border: Border(top: BorderSide(color: t.line)),
                        ),
                        child: NavigationBar(
                          height: navScale <= 1.2
                              ? 74
                              : 74 + (navScale - 1) * 44,
                          selectedIndex: _tab,
                          onDestinationSelected: (value) =>
                              setState(() => _tab = value),
                          destinations: [
                            for (var i = 0; i < _labels.length; i++)
                              NavigationDestination(
                                icon: GrowviaIcon(
                                  _icons[i],
                                  color: t.secondary,
                                ),
                                selectedIcon: GrowviaIcon(
                                  _icons[i],
                                  color: t.navActive,
                                ),
                                label: _labels[i],
                              ),
                          ],
                        ),
                      );
                    },
                  ),
          );
        },
      ),
    );
  }
}

class _PreferencesPage extends StatelessWidget {
  const _PreferencesPage({required this.controller, required this.active});
  final AppController controller;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final session = c.session;
    final showForms = session != null && !c.preview;

    return PageBody(
      children: [
        PageIntro(
          eyebrow: c.isAdmin
              ? 'Kelola / Pengaturan'
              : 'Panel petani / Pengaturan',
          title: showForms ? 'Atur-atur kebunmu.' : 'Preferensi aplikasi.',
          description: showForms
              ? 'Urus akun, koneksi, dan settingan tempat tumbuh langsung di sini.'
              : 'Atur koneksi server, tema tampilan, dan informasi versi aplikasi.',
        ),
        const SizedBox(height: 16),
        if (!showForms) ...[
          const Notice(
            title: 'Mode pratinjau',
            message:
                'Profil, sesi perangkat, dan konfigurasi kebun tersedia setelah masuk dengan akun.',
          ),
          const SizedBox(height: 16),
        ] else ...[
          _AccountSummaryCard(
            name: session.name,
            email: session.email,
            isAdmin: c.isAdmin,
          ),
          const SizedBox(height: 14),
          AccountPage(controller: c, embedded: true),
          const SizedBox(height: 14),
          SessionsPage(controller: c, embedded: true, active: active),
          if (c.isAdmin) ...[
            const SizedBox(height: 14),
            SystemSettingsPage(
              controller: c,
              embedded: true,
              active: active,
            ),
            const SizedBox(height: 14),
            BackupPage(controller: c, embedded: true, active: active),
          ] else ...[
            const SizedBox(height: 14),
            _FarmerNotificationsCard(controller: c),
          ],
          const SizedBox(height: 14),
          const _SecurityTipsCard(),
          const SizedBox(height: 20),
        ],
        SettingsPage(
          preferences: c.preferences,
          updater: c.updater,
          embedded: true,
        ),
      ],
    );
  }
}

class _FarmerNotificationsCard extends StatefulWidget {
  const _FarmerNotificationsCard({required this.controller});

  final AppController controller;

  @override
  State<_FarmerNotificationsCard> createState() =>
      _FarmerNotificationsCardState();
}

class _FarmerNotificationsCardState extends State<_FarmerNotificationsCard> {
  bool _testing = false;
  String? _note;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.controller.areAndroidNotificationsEnabled();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final t = GrowviaTokens.of(context);
    final enabled = c.androidNotificationsEnabled == true;
    final unread = c.unreadNotifications;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const GrowviaIconTile(icon: 'bell', tone: 'green', size: 38),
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
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: t.ink,
                          ),
                        ),
                        GrowviaBadge(
                          enabled ? 'Siap tampil' : 'Perlu izin',
                          tone: enabled ? 'green' : 'amber',
                          uppercase: false,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Peringatan pompa, batas tandon, dan node offline tampil otomatis di perangkat ini.',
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
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!enabled)
                FilledButton(
                  onPressed: () async {
                    final ok = await c.requestAndroidNotificationPermission();
                    if (!mounted) return;
                    setState(() {
                      _note = ok
                          ? 'Notifikasi perangkat Android aktif.'
                          : 'Izin notifikasi belum diberikan.';
                    });
                  },
                  child: const Text('Aktifkan notifikasi Android'),
                ),
              OutlinedButton(
                onPressed: _testing
                    ? null
                    : () async {
                        setState(() => _testing = true);
                        final ok = await c.sendTestNotification();
                        if (!mounted) return;
                        setState(() {
                          _testing = false;
                          _note = ok
                              ? 'Notifikasi uji dikirim ke perangkat ini.'
                              : 'Izin notifikasi perangkat belum diberikan.';
                        });
                      },
                child: Text(_testing ? 'Mengirim...' : 'Uji notifikasi'),
              ),
              TextButton(
                key: const Key('farmer-notif-center'),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => NotificationsPage(controller: c),
                    ),
                  );
                },
                child: Text(
                  unread > 0
                      ? 'Lihat pusat notifikasi ($unread baru)'
                      : 'Lihat pusat notifikasi',
                ),
              ),
            ],
          ),
          if (_note != null) ...[
            const SizedBox(height: 8),
            Text(
              _note!,
              style: TextStyle(
                fontSize: 12,
                color: enabled ? t.green : t.secondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AccountSummaryCard extends StatelessWidget {
  const _AccountSummaryCard({
    required this.name,
    required this.email,
    required this.isAdmin,
  });

  final String name;
  final String email;
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    final t = GrowviaTokens.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final initial = name.isEmpty ? '?' : name.characters.first.toUpperCase();
    final roleBadge = GrowviaBadge(
      isAdmin ? 'Administrator' : 'Petani',
      tone: isAdmin ? 'green' : 'blue',
      dot: true,
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: t.avatarSurface,
                  shape: BoxShape.circle,
                  border: Border.all(color: t.avatarLine, width: 1.5),
                ),
                child: Center(
                  child: Text(
                    initial,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: t.avatarInk,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            'AKUN AKTIF',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.9,
                              color: t.muted,
                            ),
                          ),
                        ),
                        if (scale <= 1.3) ...[
                          const SizedBox(width: 8),
                          roleBadge,
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: t.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        GrowviaIcon('mail', size: 13, color: t.muted),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: t.secondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (scale > 1.3) ...[
            const SizedBox(height: 10),
            Align(alignment: Alignment.centerLeft, child: roleBadge),
          ],
        ],
      ),
    );
  }
}

class _SecurityTipsCard extends StatelessWidget {
  const _SecurityTipsCard();

  @override
  Widget build(BuildContext context) {
    final t = GrowviaTokens.of(context);
    const tips = <(String, String)>[
      ('shield', 'Pakai kata sandi unik yang tidak digunakan di layanan lain.'),
      (
        'clock',
        'Periksa daftar sesi secara berkala dan keluarkan perangkat tak dikenal.',
      ),
      ('mail', 'Email aktif dipakai untuk kirim tautan pemulihan kata sandi.'),
    ];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.soft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GrowviaIcon('leaf', size: 16, color: t.green),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Jaga akunmu tetap aman',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: t.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < tips.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: GrowviaIcon(tips[i].$1, size: 14, color: t.muted),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tips[i].$2,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: t.secondary,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
