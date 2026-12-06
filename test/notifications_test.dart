import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:growvia_mobile/core/app_controller.dart';
import 'package:growvia_mobile/core/theme.dart';
import 'package:growvia_mobile/data/device_notification.dart';
import 'package:growvia_mobile/data/notification_bridge.dart';
import 'package:growvia_mobile/data/reading.dart';
import 'package:growvia_mobile/features/notifications_page.dart';
import 'package:growvia_mobile/features/system_settings_page.dart';
import 'package:growvia_mobile/features/workspace_page.dart';

class _RecordingNotificationBridge implements DeviceNotificationBridge {
  _RecordingNotificationBridge({this.enabled = true});

  bool enabled;
  final List<({int id, String title, String body})> shown = [];
  int permissionRequests = 0;

  @override
  Future<bool> areNotificationsEnabled() async => enabled;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    enabled = true;
    return true;
  }

  @override
  Future<bool> showNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    shown.add((id: id, title: title, body: body));
    return enabled;
  }
}

const _sampleSettings = <String, String>{
  'update_interval': '10',
  'th_suhu_min': '25',
  'th_suhu_max': '30',
  'th_hum_min': '60',
  'th_hum_max': '80',
  'th_light_min': '20',
  'th_co2_min': '800',
  'th_co2_max': '1200',
  'soil_on': '30',
  'soil_off': '60',
  'tank_min': '20',
  'pump_max_run': '15',
  'pump_mode': 'auto',
  'notif_pompa': '1',
  'notif_cahaya': '1',
  'notif_tandon': '1',
  'notif_offline': '1',
};

http.Response _jsonRes(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

Future<AppController> _createSignedInController({
  required Future<http.Response> Function(http.Request request) handler,
  DeviceNotificationBridge bridge = const DeviceNotificationBridge(),
}) async {
  SharedPreferences.setMockInitialValues({
    'api_url': 'https://growvia.test',
    'theme_mode': 'light',
  });
  FlutterSecureStorage.setMockInitialValues({});

  final client = MockClient((request) async {
    if (request.url.path == '/api/v1/auth/login') {
      return _jsonRes({
        'token': 'token-1',
        'user': {
          'id': 1,
          'name': 'Admin Kebun',
          'email': 'admin@growvia.test',
          'role': 'admin',
          'is_active': true,
          'created_at': '2026-10-01T00:00:00Z',
        },
        'settings': _sampleSettings,
      });
    }
    if (request.url.path == '/api/v1/readings') {
      return _jsonRes({'data': <Object>[]});
    }
    if (request.url.path == '/api/v1/workspace') {
      return _jsonRes({
        'settings': _sampleSettings,
        'counts': {
          'users_total': 1,
          'users_active': 1,
          'users_inactive': 0,
          'admins': 1,
        },
        'recent_activities': <Object>[],
        'telemetry_available': true,
      });
    }
    return handler(request);
  });

  final app = AppController(client: client, notificationBridge: bridge);
  await app.initialize();
  await app.login('admin@growvia.test', 'secret-password');
  return app;
}

void main() {
  test('NotificationFeed parses API payload', () {
    final feed = NotificationFeed.fromJson({
      'data': [
        {
          'id': 7,
          'type': 'tank',
          'node': 'node2',
          'severity': 'warning',
          'title': 'Air tandon rendah',
          'message': 'Level air tandon Device 2 turun ke 12.0%.',
          'read': false,
          'triggered_at': '2026-12-05T03:30:00Z',
        },
      ],
      'unread_count': 1,
      'triggers': {
        'notif_pompa': true,
        'notif_tandon': true,
        'notif_offline': false,
      },
    });

    expect(feed.unreadCount, 1);
    expect(feed.items, hasLength(1));
    expect(feed.items.first.title, 'Air tandon rendah');
    expect(feed.items.first.read, false);
    expect(feed.triggers['notif_offline'], false);
  });

  test(
    'AppController tracks baseline notifications, fires on new alerts, and evaluates live MQTT transitions',
    () async {
      final bridge = _RecordingNotificationBridge();
      var pollCount = 0;

      final app = await _createSignedInController(
        bridge: bridge,
        handler: (request) async {
          if (request.url.path == '/api/v1/notifications') {
            pollCount++;
            if (pollCount == 1) {
              return _jsonRes({
                'data': [
                  {
                    'id': 1,
                    'type': 'pump',
                    'node': 'node2',
                    'severity': 'info',
                    'title': 'Pompa menyala',
                    'message': 'Pompa irigasi Device 2 aktif.',
                    'read': false,
                    'triggered_at': '2026-12-05T03:00:00Z',
                  },
                ],
                'unread_count': 1,
                'triggers': {
                  'notif_pompa': true,
                  'notif_tandon': true,
                  'notif_offline': true,
                },
              });
            }
            return _jsonRes({
              'data': [
                {
                  'id': 2,
                  'type': 'tank',
                  'node': 'node2',
                  'severity': 'warning',
                  'title': 'Air tandon rendah',
                  'message': 'Level tandon turun ke 12%.',
                  'read': false,
                  'triggered_at': '2026-12-05T03:05:00Z',
                },
                {
                  'id': 1,
                  'type': 'pump',
                  'node': 'node2',
                  'severity': 'info',
                  'title': 'Pompa menyala',
                  'message': 'Pompa irigasi Device 2 aktif.',
                  'read': false,
                  'triggered_at': '2026-12-05T03:00:00Z',
                },
              ],
              'unread_count': 2,
              'triggers': {
                'notif_pompa': true,
                'notif_tandon': true,
                'notif_offline': true,
              },
            });
          }
          if (request.url.path == '/api/v1/notifications/read') {
            return _jsonRes({'unread_count': 0});
          }
          return _jsonRes({});
        },
      );
      addTearDown(app.dispose);

      // Baseline load sets watermark without popping tray notifications.
      await app.loadNotifications(triggerSystemAlerts: false);
      expect(app.unreadNotifications, 1);
      expect(bridge.shown, isEmpty);

      // Next poll detects id=2 > baseline and delivers system alert.
      await app.loadNotifications(triggerSystemAlerts: true);
      expect(app.unreadNotifications, 2);
      expect(bridge.shown.map((e) => e.id), [2]);

      // Mark read zeroes badge locally and marks loaded items read.
      await app.markNotificationsRead();
      expect(app.unreadNotifications, 0);
      expect(app.notifications.every((n) => n.read), isTrue);

      // Live MQTT telemetry transition on pump (0 -> 1) and water_level (50 -> 10)
      app.applyLiveReadings([
        Reading(
          id: 1,
          node: 'node2',
          metric: 'pump',
          value: 0,
          unit: 'state',
          recordedAt: DateTime.utc(2026, 12, 5, 4, 0, 0),
        ),
        Reading(
          id: 2,
          node: 'node2',
          metric: 'water_level',
          value: 50,
          unit: '%',
          recordedAt: DateTime.utc(2026, 12, 5, 4, 0, 0),
        ),
      ]);
      expect(bridge.shown.length, 1);

      app.applyLiveReadings([
        Reading(
          id: 3,
          node: 'node2',
          metric: 'pump',
          value: 1,
          unit: 'state',
          recordedAt: DateTime.utc(2026, 12, 5, 4, 0, 10),
        ),
        Reading(
          id: 4,
          node: 'node2',
          metric: 'water_level',
          value: 10,
          unit: '%',
          recordedAt: DateTime.utc(2026, 12, 5, 4, 0, 10),
        ),
      ]);
      expect(bridge.shown.length, 3);
      expect(bridge.shown[1].title, 'Pompa penyiraman menyala');
      expect(bridge.shown[2].title, 'Persediaan air tandon rendah');

      final sent = await app.sendTestNotification();
      expect(sent, isTrue);
      expect(bridge.shown.last.id, 9000);
    },
  );

  testWidgets(
    'WorkspacePage keeps notifications inside Settings only (no drawer/topbar tab) and opens NotificationsPage from Settings',
    (tester) async {
      final bridge = _RecordingNotificationBridge(enabled: false);
      var unread = 1;

      final app = await _createSignedInController(
        bridge: bridge,
        handler: (request) async {
          if (request.url.path == '/api/v1/settings') {
            return _jsonRes({'settings': _sampleSettings});
          }
          if (request.url.path == '/api/v1/notifications') {
            return _jsonRes({
              'data': [
                {
                  'id': 11,
                  'type': 'offline',
                  'node': 'node1',
                  'severity': 'danger',
                  'title': 'Device 1 tidak terhubung',
                  'message': 'Device 1 belum mengirim data selama 4 menit.',
                  'read': unread == 0,
                  'triggered_at': '2026-12-05T03:00:00Z',
                },
              ],
              'unread_count': unread,
              'triggers': {
                'notif_pompa': true,
                'notif_tandon': true,
                'notif_offline': true,
              },
            });
          }
          if (request.url.path == '/api/v1/notifications/read') {
            unread = 0;
            return _jsonRes({'unread_count': 0});
          }
          return _jsonRes({'data': <Object>[]});
        },
      );
      addTearDown(app.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: GrowviaTheme.light(),
          home: WorkspacePage(controller: app, autoRefresh: true),
        ),
      );
      await tester.pumpAndSettle();

      // Tidak ada ikon lonceng di bilah atas atau item Notifikasi di drawer.
      expect(
        find.byKey(const Key('workspace-notifications-btn')),
        findsNothing,
      );
      final scaffold = tester.firstState<ScaffoldState>(find.byType(Scaffold));
      scaffold.openDrawer();
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(Drawer),
          matching: find.text('Notifikasi'),
        ),
        findsNothing,
      );
      Navigator.of(scaffold.context).pop();
      await tester.pumpAndSettle();

      // Buka tab Pengaturan -> gulir ke kotak notifikasi.
      await tester.tap(find.text('Pengaturan').last);
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('settings-notif-center')),
        350,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.text('Lihat pusat notifikasi (1 baru)'), findsOneWidget);
      await tester.tap(find.byKey(const Key('settings-notif-center')));
      await tester.pumpAndSettle();

      expect(find.byType(NotificationsPage), findsOneWidget);
      expect(find.text('Device 1 tidak terhubung'), findsOneWidget);
      expect(find.textContaining('2026-12-05 10:00 GMT+7'), findsOneWidget);

      await tester.tap(find.byKey(const Key('notifications-enable-android')));
      await tester.pumpAndSettle();
      expect(bridge.permissionRequests, 1);

      await tester.tap(find.byKey(const Key('notifications-test-btn')));
      await tester.pumpAndSettle();
      expect(bridge.shown.last.id, 9000);

      await tester.tap(find.byKey(const Key('notifications-mark-read')));
      await tester.pumpAndSettle();
      expect(app.unreadNotifications, 0);
      expect(find.byKey(const Key('notifications-mark-read')), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'SystemSettingsPage notifications section shows Aktif status and Android test action',
    (tester) async {
      final bridge = _RecordingNotificationBridge(enabled: true);
      final app = await _createSignedInController(
        bridge: bridge,
        handler: (request) async {
          if (request.url.path == '/api/v1/settings') {
            return _jsonRes({'settings': _sampleSettings});
          }
          if (request.url.path == '/api/v1/notifications') {
            return _jsonRes({
              'data': <Object>[],
              'unread_count': 0,
              'triggers': {
                'notif_pompa': true,
                'notif_tandon': true,
                'notif_offline': true,
              },
            });
          }
          return _jsonRes({});
        },
      );
      addTearDown(app.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: GrowviaTheme.light(),
          home: SystemSettingsPage(
            controller: app,
            initialSection: 'notifications',
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('settings-notif-test')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.text('AKTIF'), findsOneWidget);
      expect(find.text('Belum aktif'), findsNothing);
      expect(find.text('Notifikasi perangkat Android'), findsOneWidget);

      await tester.tap(find.byKey(const Key('settings-notif-test')));
      await tester.pumpAndSettle();
      expect(bridge.shown.last.id, 9000);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
