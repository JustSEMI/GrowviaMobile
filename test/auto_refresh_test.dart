import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:growvia_mobile/main.dart';

void main() {
  testWidgets(
    'workspace auto-refreshes readings every 15s in foreground and on resume',
    (tester) async {
      const base = 'https://growvia.example/api/v1';
      SharedPreferences.setMockInitialValues({'growvia.api_url': base});
      FlutterSecureStorage.setMockInitialValues({
        'growvia.session': jsonEncode({
          'base_url': base,
          'token': 'auto-refresh-token',
        }),
      });

      http.Response jsonOk(Object body) => http.Response(
        jsonEncode(body),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

      var readingPoll = 0;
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
            'settings': {'th_suhu_min': '25', 'th_suhu_max': '30'},
            'counts': {
              'users_total': 1,
              'users_active': 1,
              'users_inactive': 0,
              'admins': 1,
            },
            'recent_activities': [],
            'telemetry_available': true,
          });
        }
        if (request.url.path.endsWith('/readings')) {
          readingPoll++;
          final temp = switch (readingPoll) {
            1 => 26.5,
            2 => 29.2,
            _ => 30.1,
          };
          return jsonOk({
            'data': [
              {
                'id': readingPoll,
                'node': 'node1',
                'metric': 'temperature',
                'value': temp,
                'unit': '°C',
                'recorded_at': '2026-12-05T01:55:00Z',
              },
            ],
          });
        }
        return jsonOk(<String, dynamic>{});
      });
      addTearDown(client.close);

      await tester.pumpWidget(MainApp(client: client, autoRefresh: true));
      await tester.pumpAndSettle();

      expect(find.textContaining('26.5', findRichText: true), findsWidgets);
      expect(readingPoll, 1);

      await tester.pump(const Duration(seconds: 15));
      await tester.pumpAndSettle();

      expect(readingPoll, 2);
      expect(find.textContaining('29.2', findRichText: true), findsWidgets);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(seconds: 30));
      expect(readingPoll, 2);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(readingPoll, 3);
      expect(find.textContaining('30.1', findRichText: true), findsWidgets);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
