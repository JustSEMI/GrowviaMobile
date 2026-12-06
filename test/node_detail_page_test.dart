import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:growvia_mobile/core/app_controller.dart';
import 'package:growvia_mobile/core/theme.dart';
import 'package:growvia_mobile/features/node_detail_page.dart';

void main() {
  Future<AppController> buildController(
    WidgetTester tester, {
    List<Map<String, dynamic>>? controlBodies,
    int Function(Map<String, dynamic> body)? controlStatus,
  }) async {
    const base = 'https://growvia.example/api/v1';
    SharedPreferences.setMockInitialValues({'growvia.api_url': base});
    FlutterSecureStorage.setMockInitialValues({
      'growvia.session': jsonEncode({
        'base_url': base,
        'token': 'node-detail-token',
      }),
    });

    http.Response jsonOk(Object body) => http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

    var pumpMode = 'auto';
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/auth/me')) {
        return jsonOk({
          'user': {
            'id': 1,
            'name': 'Admin Uji',
            'email': 'admin@example.test',
            'role': 'admin',
            'is_active': true,
          },
        });
      }
      if (request.url.path.endsWith('/workspace')) {
        return jsonOk({
          'settings': {
            'th_suhu_min': '24',
            'th_suhu_max': '30',
            'th_hum_min': '55',
            'th_hum_max': '80',
            'pump_mode': pumpMode,
            'soil_on': '30',
            'soil_off': '60',
            'tank_min': '20',
            'pump_max_run': '15',
          },
          'counts': {
            'users_total': 2,
            'users_active': 2,
            'users_inactive': 0,
            'admins': 1,
          },
          'recent_activities': [],
          'telemetry_available': true,
        });
      }
      if (request.url.path.endsWith('/readings')) {
        return jsonOk({
          'data': [
            {
              'id': 1,
              'node': 'node1',
              'metric': 'temperature',
              'value': 27.4,
              'unit': '°C',
              'recorded_at': '2026-12-05T03:30:00Z',
            },
            {
              'id': 2,
              'node': 'node1',
              'metric': 'humidity',
              'value': 68.2,
              'unit': '%',
              'recorded_at': '2026-12-05T03:30:00Z',
            },
            {
              'id': 3,
              'node': 'node1',
              'metric': 'temperature2',
              'value': 28.0,
              'unit': '°C',
              'recorded_at': '2026-12-05T03:30:00Z',
            },
            {
              'id': 4,
              'node': 'node1',
              'metric': 'fan1',
              'value': 1,
              'unit': 'state',
              'recorded_at': '2026-12-05T03:30:00Z',
            },
            {
              'id': 5,
              'node': 'node2',
              'metric': 'soil_moisture',
              'value': 24.8,
              'unit': '%',
              'recorded_at': '2026-12-05T03:30:00Z',
            },
            {
              'id': 6,
              'node': 'node2',
              'metric': 'water_level',
              'value': 77.9,
              'unit': '%',
              'recorded_at': '2026-12-03T03:30:00Z',
            },
            {
              'id': 7,
              'node': 'node2',
              'metric': 'pump',
              'value': 0,
              'unit': 'state',
              'recorded_at': '2026-12-05T03:30:00Z',
            },
          ],
        });
      }
      if (request.url.path.endsWith('/devices/control')) {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        controlBodies?.add(body);
        final status = controlStatus?.call(body) ?? 200;
        if (status == 503) {
          return http.Response(
            jsonEncode({
              'message':
                  'Broker MQTT tidak terhubung. Perintah tidak terkirim ke perangkat.',
              'published': false,
              'control': body,
            }),
            503,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (body['node'] == 'node2' &&
            body['actuator'] == 'pump' &&
            body['mode'] is String) {
          pumpMode = body['mode'] as String;
        }
        return jsonOk({
          'message': body['mode'] == 'auto'
              ? 'Mode perangkat dikembalikan ke otomatis.'
              : 'Perintah perangkat dikirim ke broker MQTT.',
          'published': true,
          'control': {
            'node': body['node'],
            'actuator': body['actuator'],
            'mode': body['mode'],
            'state': body['mode'] == 'auto' ? null : body['state'],
          },
        });
      }
      return jsonOk(<String, dynamic>{});
    });

    final controller = AppController(client: client);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      client.close();
    });
    await controller.initialize();
    await controller.refresh();
    await controller.loadWorkspace();
    return controller;
  }

  Future<void> mountNode(
    WidgetTester tester,
    AppController controller,
    String node, {
    double scale = 1.0,
    bool dark = false,
  }) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      MaterialApp(
        theme: dark ? GrowviaTheme.dark() : GrowviaTheme.light(),
        home: NodeDetailPage(
          controller: controller,
          node: node,
          nowOverride: DateTime.utc(2026, 12, 5, 4),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Device 1 detail displays flat climate cells, fan row, and switches chart metric', (
    tester,
  ) async {
    final controller = await buildController(tester);
    await mountNode(tester, controller, 'node1');

    expect(find.text('Iklim rumah kaca'), findsOneWidget);
    expect(find.text('Device 1'), findsOneWidget);
    expect(find.text('Suhu udara'), findsWidgets);
    expect(find.text('Kelembapan udara'), findsWidgets);
    expect(find.text('Suhu udara 2'), findsWidgets);
    expect(find.text('Kelembapan udara 2'), findsWidgets);
    expect(find.text('Kipas'), findsOneWidget);
    expect(find.text('MENYALA'), findsOneWidget);
    expect(find.byKey(const Key('node-chart-temperature')), findsOneWidget);

    await tester.ensureVisible(find.text('Udara 1'));
    await tester.tap(find.text('Udara 1'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('node-chart-humidity')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Device 2 detail renders balanced grid, pump mode, and range toggle without overflow', (
    tester,
  ) async {
    final controller = await buildController(tester);
    await mountNode(tester, controller, 'node2', scale: 2.0, dark: true);

    expect(find.text('Tanah & air'), findsOneWidget);
    expect(find.text('Device 2'), findsOneWidget);
    expect(find.text('Kelembapan tanah'), findsWidgets);
    expect(find.text('Kelembapan tanah 2'), findsWidgets);
    expect(find.text('Kelembapan tanah 3'), findsWidgets);
    expect(find.text('Isi tandon'), findsWidgets);
    expect(find.text('Status pompa'), findsOneWidget);
    expect(find.text('MATI'), findsOneWidget);
    expect(find.textContaining('Mode Otomatis'), findsOneWidget);
    expect(find.byKey(const Key('node-chart-soil_moisture')), findsOneWidget);

    await tester.ensureVisible(find.text('7 hari'));
    await tester.tap(find.text('7 hari'));
    await tester.pumpAndSettle();
    expect(find.text('Ringkasan 7 hari'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Device 1 manual fan toggle sends control request and shows pending status', (
    tester,
  ) async {
    final sent = <Map<String, dynamic>>[];
    final controller = await buildController(tester, controlBodies: sent);
    await mountNode(tester, controller, 'node1');

    expect(find.text('Matikan manual'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('control-fan1')));
    await tester.tap(find.byKey(const Key('control-fan1')));
    await tester.pumpAndSettle();

    expect(sent, [
      {'node': 'node1', 'actuator': 'fan1', 'mode': 'manual', 'state': false},
    ]);
    expect(find.text('Nyalakan manual'), findsOneWidget);
    expect(find.text('MEMATIKAN…'), findsOneWidget);
    expect(find.text('Perintah perangkat dikirim ke broker MQTT.'), findsOneWidget);
  });

  testWidgets('Device 2 manual pump control turns on, switches mode, and surfaces 503 failure', (
    tester,
  ) async {
    final sent = <Map<String, dynamic>>[];
    var failControl = false;
    final controller = await buildController(
      tester,
      controlBodies: sent,
      controlStatus: (_) => failControl ? 503 : 200,
    );
    await mountNode(tester, controller, 'node2');

    expect(find.text('Nyalakan manual'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('control-pump')));
    await tester.tap(find.byKey(const Key('control-pump')));
    await tester.pumpAndSettle();

    expect(sent.last, {
      'node': 'node2',
      'actuator': 'pump',
      'mode': 'manual',
      'state': true,
    });
    expect(find.text('Matikan manual'), findsOneWidget);
    expect(find.text('Kembali ke otomatis'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('control-pump-mode')));
    await tester.tap(find.byKey(const Key('control-pump-mode')));
    await tester.pumpAndSettle();
    expect(sent.last, {'node': 'node2', 'actuator': 'pump', 'mode': 'auto'});
    expect(find.text('Mode otomatis'), findsOneWidget);

    failControl = true;
    await tester.ensureVisible(find.byKey(const Key('control-pump')));
    await tester.tap(find.byKey(const Key('control-pump')));
    await tester.pumpAndSettle();
    expect(
      find.text('Broker MQTT tidak terhubung. Perintah tidak terkirim ke perangkat.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
