import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:growvia_mobile/core/app_controller.dart';
import 'package:growvia_mobile/core/theme.dart';
import 'package:growvia_mobile/features/history_page.dart';

void main() {
  Future<AppController> buildController(
    WidgetTester tester,
    List<Map<String, dynamic>> rawReadings,
  ) async {
    const base = 'https://growvia.example/api/v1';
    SharedPreferences.setMockInitialValues({'growvia.api_url': base});
    FlutterSecureStorage.setMockInitialValues({
      'growvia.session': jsonEncode({
        'base_url': base,
        'token': 'history-test-token',
      }),
    });

    http.Response jsonOk(Object body) => http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

    final client = MockClient((request) async {
      if (request.url.path.endsWith('/auth/me')) {
        return jsonOk({
          'user': {
            'id': 1,
            'name': 'Petani Uji',
            'email': 'petani@example.test',
            'role': 'user',
            'is_active': true,
          },
        });
      }
      if (request.url.path.endsWith('/readings')) {
        return jsonOk({'data': rawReadings});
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
    return controller;
  }

  Future<void> mountHistory(
    WidgetTester tester,
    AppController controller, {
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
        home: Scaffold(body: HistoryPage(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('automatically focuses available metric, formats state logs in GMT+7, and filters by device', (
    tester,
  ) async {
    final controller = await buildController(tester, [
      {
        'id': 1,
        'node': 'node2',
        'metric': 'soil_moisture',
        'value': 25.4,
        'unit': '%',
        'recorded_at': '2026-12-05T03:30:00Z',
      },
      {
        'id': 2,
        'node': 'node2',
        'metric': 'water_level',
        'value': 62.1,
        'unit': '%',
        'recorded_at': '2026-12-05T03:30:00Z',
      },
      {
        'id': 3,
        'node': 'node2',
        'metric': 'pump',
        'value': 0,
        'unit': 'state',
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
    ]);

    await mountHistory(tester, controller);

    expect(find.text('Riwayat sensor'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Ekspor CSV'), findsOneWidget);
    expect(find.text('Log pembacaan'), findsOneWidget);
    // Suhu 1 kosong -> otomatis memilih Tanah 1 yang punya data.
    expect(find.text('Kelembapan tanah · Device 2'), findsWidgets);
    expect(find.text('2026-12-05 10:30:00 GMT+7'), findsWidgets);
    expect(find.text('Mati'), findsOneWidget);
    expect(find.text('Menyala'), findsOneWidget);

    await tester.tap(find.text('Device 1'));
    await tester.pumpAndSettle();
    expect(find.text('1 pembacaan · terbaru dulu'), findsOneWidget);
    expect(find.text('Mati'), findsNothing);
    expect(find.text('Menyala'), findsOneWidget);

    await tester.tap(find.text('Device 2'));
    await tester.pumpAndSettle();
    expect(find.text('3 pembacaan · terbaru dulu'), findsOneWidget);
    await tester.tap(find.text('Tandon'));
    await tester.pumpAndSettle();
    expect(find.text('Isi tandon · Device 2'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('streamlined history layout avoids overflow at text scale 2.0 in dark mode', (
    tester,
  ) async {
    final controller = await buildController(tester, [
      {
        'id': 1,
        'node': 'node1',
        'metric': 'temperature',
        'value': 27.8,
        'unit': '°C',
        'recorded_at': '2026-12-05T03:30:00Z',
      },
    ]);

    await mountHistory(tester, controller, scale: 2.0, dark: true);
    expect(find.text('Riwayat sensor'), findsOneWidget);
    expect(find.text('Log pembacaan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('caps initial log list to 10 items and expands/collapses on demand', (
    tester,
  ) async {
    final readings = [
      for (var i = 0; i < 16; i++)
        {
          'id': i + 1,
          'node': 'node2',
          'metric': 'soil_moisture',
          'value': 20.0 + i,
          'unit': '%',
          'recorded_at': DateTime.utc(2026, 12, 5, 3, 59 - i).toIso8601String(),
        },
    ];
    final controller = await buildController(tester, readings);
    await mountHistory(tester, controller);

    expect(find.text('10 terbaru dari 16'), findsOneWidget);
    expect(find.text('Tampilkan 6 lagi'), findsOneWidget);
    expect(find.byKey(const Key('history-show-less')), findsNothing);
    expect(find.text('29.0 %'), findsOneWidget);
    expect(find.text('35.0 %'), findsNothing);

    await tester.ensureVisible(find.byKey(const Key('history-show-more')));
    await tester.tap(find.byKey(const Key('history-show-more')));
    await tester.pumpAndSettle();
    expect(find.text('16 data'), findsOneWidget);
    expect(find.text('35.0 %'), findsOneWidget);
    expect(find.byKey(const Key('history-show-more')), findsNothing);
    expect(find.byKey(const Key('history-show-less')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('history-show-less')));
    await tester.tap(find.byKey(const Key('history-show-less')));
    await tester.pumpAndSettle();
    expect(find.text('10 terbaru dari 16'), findsOneWidget);
    expect(find.text('35.0 %'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('metric buttons form a balanced 2x2 grid on phone width without orphan wrap', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = await buildController(tester, [
      {
        'id': 1,
        'node': 'node1',
        'metric': 'temperature',
        'value': 29.1,
        'unit': '°C',
        'recorded_at': '2026-12-05T03:30:00Z',
      },
      {
        'id': 2,
        'node': 'node1',
        'metric': 'humidity',
        'value': 65.0,
        'unit': '%',
        'recorded_at': '2026-12-05T03:30:00Z',
      },
      {
        'id': 3,
        'node': 'node1',
        'metric': 'temperature2',
        'value': 29.4,
        'unit': '°C',
        'recorded_at': '2026-12-05T03:30:00Z',
      },
      {
        'id': 4,
        'node': 'node1',
        'metric': 'humidity2',
        'value': 64.0,
        'unit': '%',
        'recorded_at': '2026-12-05T03:30:00Z',
      },
      {
        'id': 5,
        'node': 'node2',
        'metric': 'soil_moisture',
        'value': 24.1,
        'unit': '%',
        'recorded_at': '2026-12-05T03:30:00Z',
      },
      {
        'id': 6,
        'node': 'node2',
        'metric': 'soil_moisture2',
        'value': 25.0,
        'unit': '%',
        'recorded_at': '2026-12-05T03:30:00Z',
      },
      {
        'id': 7,
        'node': 'node2',
        'metric': 'soil_moisture3',
        'value': 18.2,
        'unit': '%',
        'recorded_at': '2026-12-05T03:30:00Z',
      },
      {
        'id': 8,
        'node': 'node2',
        'metric': 'water_level',
        'value': 90.9,
        'unit': '%',
        'recorded_at': '2026-12-05T03:30:00Z',
      },
    ]);

    await mountHistory(tester, controller);

    // Semua / Device 1 / Device 2 sejajar dalam 1 baris terpadu di ponsel 375px.
    final semuaY = tester.getCenter(find.text('Semua')).dy;
    final dev1Y = tester.getCenter(find.text('Device 1')).dy;
    final dev2Y = tester.getCenter(find.text('Device 2')).dy;
    expect(dev1Y, moreOrLessEquals(semuaY, epsilon: 1.0));
    expect(dev2Y, moreOrLessEquals(semuaY, epsilon: 1.0));

    await tester.tap(find.text('Device 1'));
    await tester.pumpAndSettle();

    // 4 metrik Device 1 tersusun simetris 2x2, tidak ada tombol menggantung sendirian di baris ke-3.
    final suhu1Y = tester.getCenter(find.text('Suhu 1')).dy;
    final lembap1Y = tester.getCenter(find.text('Lembap 1')).dy;
    final suhu2Y = tester.getCenter(find.text('Suhu 2')).dy;
    final lembap2Y = tester.getCenter(find.text('Lembap 2')).dy;
    expect(lembap1Y, moreOrLessEquals(suhu1Y, epsilon: 1.0));
    expect(lembap2Y, moreOrLessEquals(suhu2Y, epsilon: 1.0));
    expect(suhu2Y, greaterThan(suhu1Y + 20));

    await tester.tap(find.text('Device 2'));
    await tester.pumpAndSettle();

    final tanah1Y = tester.getCenter(find.text('Tanah 1')).dy;
    final tanah2Y = tester.getCenter(find.text('Tanah 2')).dy;
    final tanah3Y = tester.getCenter(find.text('Tanah 3')).dy;
    final tandonY = tester.getCenter(find.text('Tandon')).dy;
    expect(tanah2Y, moreOrLessEquals(tanah1Y, epsilon: 1.0));
    expect(tandonY, moreOrLessEquals(tanah3Y, epsilon: 1.0));
    expect(tester.takeException(), isNull);
  });
}
