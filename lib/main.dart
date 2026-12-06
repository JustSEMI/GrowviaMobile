import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:http/http.dart' as http;

import 'core/app_controller.dart';
import 'core/theme.dart';
import 'data/mqtt_service.dart';
import 'features/login_page.dart';
import 'features/workspace_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const MainApp(
      liveServiceFactory: defaultMqttLiveFactory,
      autoCheckUpdates: true,
      autoRefresh: true,
    ),
  );
}

/// Skala tampilan global aplikasi agar kerapatan antarmuka lebih proporsional
/// di layar berdensitas tinggi (~0.85x dari dp bawaan sistem).
const double _appUiScale = 0.85;

class MainApp extends StatefulWidget {
  const MainApp({
    this.client,
    this.liveServiceFactory,
    this.autoCheckUpdates = false,
    this.autoRefresh = false,
    super.key,
  });
  final http.Client? client;

  /// Pabrik MQTT live; null mematikan langganan langsung (dipakai di test).
  final MqttLiveServiceFactory? liveServiceFactory;

  /// Cek rilis GitHub otomatis di latar belakang (aktif di produksi, mati di test).
  final bool autoCheckUpdates;

  /// Segarkan data pembacaan secara berkala saat aplikasi aktif di foreground.
  final bool autoRefresh;
  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> {
  late final AppController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AppController(
      client: widget.client,
      liveServiceFactory: widget.liveServiceFactory,
      autoCheckUpdates: widget.autoCheckUpdates,
    );
    _controller.addListener(_updated);
    _controller.preferences.addListener(_updated);
    _controller.initialize();
  }

  void _updated() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_updated);
    _controller.preferences.removeListener(_updated);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Growvia',
    debugShowCheckedModeBanner: false,
    locale: const Locale('id'),
    supportedLocales: const [Locale('id')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: GrowviaTheme.light(),
    darkTheme: GrowviaTheme.dark(),
    themeMode: _controller.preferences.themeMode,
    builder: (context, child) {
      final mq = MediaQuery.maybeOf(context);
      if (child == null || mq == null || mq.size.isEmpty) {
        return child ?? const SizedBox.shrink();
      }
      final scaledSize = mq.size / _appUiScale;
      return FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: scaledSize.width,
          height: scaledSize.height,
          child: MediaQuery(
            data: mq.copyWith(
              size: scaledSize,
              devicePixelRatio: mq.devicePixelRatio * _appUiScale,
              padding: mq.padding / _appUiScale,
              viewPadding: mq.viewPadding / _appUiScale,
              viewInsets: mq.viewInsets / _appUiScale,
              systemGestureInsets: mq.systemGestureInsets / _appUiScale,
            ),
            child: child,
          ),
        ),
      );
    },
    home: _controller.initializing
        ? const Scaffold(
            body: SafeArea(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 20),
                    Text('Menyiapkan ruang kerja…'),
                  ],
                ),
              ),
            ),
          )
        : _controller.workspaceOpen
        ? WorkspacePage(
            controller: _controller,
            autoRefresh: widget.autoRefresh,
          )
        : LoginPage(controller: _controller),
  );
}
