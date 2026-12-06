import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:growvia_mobile/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({'growvia.api_url': ''});
    FlutterSecureStorage.setMockInitialValues({});
  });

  testWidgets('authenticated shell opens climate detail without granting access', (
    tester,
  ) async {
    const base = 'https://growvia.example/api/v1';
    SharedPreferences.setMockInitialValues({'growvia.api_url': base});
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/auth/login')) {
        return http.Response(
          jsonEncode({
            'token': 'isolated-shell-token',
            'user': {
              'id': 1,
              'name': 'Pengelola Kebun Uji',
              'email': 'kebun@example.test',
              'role': 'user',
              'is_active': true,
            },
          }),
          200,
          headers: {'Content-Type': 'application/json'},
        );
      }
      if (request.url.path.endsWith('/auth/me')) {
        return http.Response(
          jsonEncode({
            'user': {
              'id': 1,
              'name': 'Pengelola Kebun Uji',
              'email': 'kebun@example.test',
              'role': 'user',
              'is_active': true,
            },
          }),
          200,
          headers: {'Content-Type': 'application/json'},
        );
      }
      if (request.url.path.endsWith('/workspace')) {
        return http.Response(
          jsonEncode({
            'settings': {'th_suhu_min': '25', 'th_suhu_max': '30'},
            'counts': null,
            'recent_activities': [],
            'telemetry_available': false,
          }),
          200,
          headers: {'Content-Type': 'application/json'},
        );
      }
      return http.Response(
        jsonEncode({'data': []}),
        200,
        headers: {'Content-Type': 'application/json'},
      );
    });
    addTearDown(client.close);
    await tester.pumpWidget(MainApp(client: client));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('login-email')),
      'kebun@example.test',
    );
    await tester.enterText(
      find.byKey(const Key('login-password')),
      'rahasia',
    );
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    final climate = find.byKey(const Key('open-climate'));
    expect(climate, findsOneWidget);
    await tester.ensureVisible(climate);
    await tester.tap(climate);
    await tester.pumpAndSettle();
    expect(find.text('Iklim rumah kaca'), findsWidgets);
    expect(find.text('Target lingkungan'), findsOneWidget);
    expect(find.text('Pengguna'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('guide includes the same six learning topics as the website', (
    tester,
  ) async {
    const base = 'https://growvia.example/api/v1';
    SharedPreferences.setMockInitialValues({'growvia.api_url': base});
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/auth/login')) {
        return http.Response(
          jsonEncode({
            'token': 'isolated-shell-token',
            'user': {
              'id': 1,
              'name': 'Pengelola Kebun Uji',
              'email': 'kebun@example.test',
              'role': 'user',
              'is_active': true,
            },
          }),
          200,
          headers: {'Content-Type': 'application/json'},
        );
      }
      if (request.url.path.endsWith('/auth/me')) {
        return http.Response(
          jsonEncode({
            'user': {
              'id': 1,
              'name': 'Pengelola Kebun Uji',
              'email': 'kebun@example.test',
              'role': 'user',
              'is_active': true,
            },
          }),
          200,
          headers: {'Content-Type': 'application/json'},
        );
      }
      if (request.url.path.endsWith('/workspace')) {
        return http.Response(
          jsonEncode({
            'settings': {'th_suhu_min': '25', 'th_suhu_max': '30'},
            'counts': null,
            'recent_activities': [],
            'telemetry_available': false,
          }),
          200,
          headers: {'Content-Type': 'application/json'},
        );
      }
      return http.Response(
        jsonEncode({'data': []}),
        200,
        headers: {'Content-Type': 'application/json'},
      );
    });
    addTearDown(client.close);
    await tester.pumpWidget(MainApp(client: client));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('login-email')),
      'kebun@example.test',
    );
    await tester.enterText(
      find.byKey(const Key('login-password')),
      'rahasia',
    );
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edukasi').last);
    await tester.pumpAndSettle();
    expect(find.text('Panduan Cabai Rawit'), findsOneWidget);
    expect(find.text('CABAI RAWIT · SNI'), findsOneWidget);
    for (final topic in [
      'Suhu Udara & Ventilasi',
      'Kelembapan Udara & OPT',
      'Kelembapan Media, pH & Irigasi',
      'Cahaya Penuh & Tandon Pompa',
      'Kelas Mutu & Ukuran SNI 4480:2016',
      'Keamanan Pangan, Kemasan & Admin',
    ]) {
      expect(find.text(topic), findsOneWidget);
    }

    final filterBar = find.byKey(const Key('guide-category-filter'));
    final mutuTab = find.descendant(of: filterBar, matching: find.text('Mutu SNI'));
    await tester.ensureVisible(mutuTab);
    await tester.tap(mutuTab);
    await tester.pumpAndSettle();
    expect(find.text('Suhu Udara & Ventilasi'), findsNothing);
    expect(find.text('Kelas Mutu & Ukuran SNI 4480:2016'), findsOneWidget);
    expect(find.text('Kode 1 (<= 2 cm) & Kode 2 (2 < 4 cm)'), findsOneWidget);

    final semuaTab = find.descendant(of: filterBar, matching: find.text('Semua'));
    await tester.ensureVisible(semuaTab);
    await tester.tap(semuaTab);
    await tester.pumpAndSettle();
    expect(find.text('Suhu Udara & Ventilasi'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final role in ['admin', 'user']) {
    for (final size in [
      const Size(375, 812),
      const Size(812, 375),
      const Size(1100, 800),
    ]) {
      for (final scale in [1.0, 2.0]) {
        for (final dark in [false, true]) {
          testWidgets(
            'authenticated $role shell at $size scale $scale dark $dark',
            (tester) async {
              const base = 'https://growvia.example/api/v1';
              SharedPreferences.setMockInitialValues({
                'growvia.api_url': base,
                'growvia.theme': dark ? 'dark' : 'light',
              });
              FlutterSecureStorage.setMockInitialValues({
                'growvia.session': jsonEncode({
                  'base_url': base,
                  'token': 'isolated-shell-token',
                }),
              });
              final calls = <String>[];
              final client = MockClient((request) async {
                calls.add(request.url.path);
                Object response;
                if (request.url.path.endsWith('/auth/me')) {
                  response = {
                    'user': {
                      'id': 1,
                      'name': 'Pengelola Kebun Uji',
                      'email': 'kebun@example.test',
                      'role': role,
                      'is_active': true,
                    },
                  };
                } else if (request.url.path.endsWith('/workspace')) {
                  response = {
                    'settings': {'th_suhu_min': '25', 'th_suhu_max': '30'},
                    'counts': role == 'admin'
                        ? {
                            'users_total': 4,
                            'users_active': 3,
                            'users_inactive': 1,
                            'admins': 1,
                          }
                        : null,
                    'recent_activities': [],
                    'telemetry_available': false,
                  };
                } else {
                  response = {'data': []};
                }
                return http.Response(
                  jsonEncode(response),
                  200,
                  headers: {'Content-Type': 'application/json'},
                );
              });
              addTearDown(client.close);
              tester.view.physicalSize = size;
              tester.view.devicePixelRatio = 1;
              tester.platformDispatcher.textScaleFactorTestValue = scale;
              tester.platformDispatcher.accessibilityFeaturesTestValue =
                  const FakeAccessibilityFeatures(disableAnimations: true);
              addTearDown(tester.view.resetPhysicalSize);
              addTearDown(tester.view.resetDevicePixelRatio);
              addTearDown(
                tester.platformDispatcher.clearTextScaleFactorTestValue,
              );
              addTearDown(
                tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
              );
              await tester.pumpWidget(MainApp(client: client));
              await tester.pumpAndSettle();
              expect(
                calls.where((path) => path.endsWith('/workspace')),
                hasLength(1),
              );
              expect(
                find.byKey(const Key('open-users')),
                role == 'admin' ? findsOneWidget : findsNothing,
              );
              expect(find.byKey(const Key('open-account')), findsOneWidget);
              expect(tester.takeException(), isNull);
              for (final tab in ['Riwayat', 'Edukasi', 'Pengaturan']) {
                await tester.tap(find.text(tab).last);
                await tester.pumpAndSettle();
                expect(
                  tester.takeException(),
                  isNull,
                  reason: '$tab $role $size $scale',
                );
              }
            },
          );
        }
      }
    }
  }

  testWidgets(
    'workspace connection failure stays visible without an uncaught async error',
    (tester) async {
      const base = 'https://growvia.example/api/v1';
      SharedPreferences.setMockInitialValues({'growvia.api_url': base});
      FlutterSecureStorage.setMockInitialValues({
        'growvia.session': jsonEncode({
          'base_url': base,
          'token': 'isolated-shell-token',
        }),
      });
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/auth/me')) {
          return http.Response(
            jsonEncode({
              'user': {
                'id': 1,
                'name': 'Kebun Uji',
                'email': 'kebun@example.test',
                'role': 'user',
                'is_active': true,
              },
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/workspace')) {
          return http.Response('{}', 503);
        }
        return http.Response('{"data":[]}', 200);
      });
      addTearDown(client.close);
      await tester.pumpWidget(MainApp(client: client));
      await tester.pumpAndSettle();
      expect(find.text('Ringkasan server belum dimuat'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('password recovery is reachable from the login screen', (
    tester,
  ) async {
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    expect(find.text('Lupa kata sandi?'), findsOneWidget);
  });

  testWidgets(
    'settings tab displays inline sections 01-08 for admin and 01-03 for user',
    (tester) async {
      const base = 'https://growvia.example/api/v1';
      for (final role in ['admin', 'user']) {
        SharedPreferences.setMockInitialValues({'growvia.api_url': base});
        FlutterSecureStorage.setMockInitialValues({
          'growvia.session': jsonEncode({
            'base_url': base,
            'token': 'isolated-shell-token',
          }),
        });
        final client = MockClient((request) async {
          Object response;
          if (request.url.path.endsWith('/auth/me')) {
            response = {
              'user': {
                'id': 1,
                'name': 'Pengelola Kebun Uji',
                'email': 'kebun@example.test',
                'role': role,
                'is_active': true,
              },
            };
          } else if (request.url.path.endsWith('/workspace')) {
            response = {
              'settings': {'th_suhu_min': '25', 'th_suhu_max': '30'},
              'counts': role == 'admin'
                  ? {
                      'users_total': 4,
                      'users_active': 3,
                      'users_inactive': 1,
                      'admins': 1,
                    }
                  : null,
              'recent_activities': [],
              'telemetry_available': false,
            };
          } else if (request.url.path.endsWith('/account/sessions')) {
            response = {
              'data': [
                {
                  'kind': 'mobile',
                  'label': 'Perangkat Emulator',
                  'device': 'Growvia Mobile',
                  'ip': '127.0.0.1',
                  'current': true,
                  'last_active': '2026-09-17T08:30:00+07:00',
                  'expires_at': null,
                },
              ],
              'current_page': 1,
              'last_page': 1,
              'total': 1,
              'web_supported': true,
            };
          } else if (request.url.path.endsWith('/settings')) {
            response = {
              'settings': {
                'update_interval': '10',
                'th_suhu_min': '25',
                'th_suhu_max': '30',
                'th_hum_min': '60',
                'th_hum_max': '80',
                'soil_on': '30',
                'soil_off': '60',
                'tank_min': '20',
                'pump_max_run': '15',
                'pump_mode': 'auto',
                'notif_pompa': '1',
                'notif_tandon': '1',
                'notif_offline': '1',
              },
            };
          } else if (request.url.path.endsWith('/backups')) {
            response = {
              'backups': [
                {
                  'name': 'growvia-20261112-063000.sql',
                  'size': 24576,
                  'created_at': '2026-11-12T06:30:00+00:00',
                },
              ],
              'state': {
                'last_run': '2026-11-12T06:30:00+00:00',
                'last_status': 'ok',
                'last_error': null,
                'last_file': 'growvia-20261112-063000.sql',
              },
              'schedule': {
                'backup_schedule': 'daily@02:30',
                'backup_keep_days': '7',
              },
              'formats': ['sql', 'sql.gz', 'tgz'],
            };
          } else if (request.url.path.endsWith('/account/profile') &&
              request.method == 'PATCH') {
            response = {
              'user': {
                'id': 1,
                'name': 'Petani Baru',
                'email': 'kebun@example.test',
                'role': role,
                'is_active': true,
              },
              'message': 'Profil diperbarui.',
            };
          } else {
            response = {'data': []};
          }
          return http.Response(
            jsonEncode(response),
            200,
            headers: {'Content-Type': 'application/json'},
          );
        });
        addTearDown(client.close);
        await tester.pumpWidget(MainApp(client: client));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Pengaturan').last);
        await tester.pumpAndSettle();

        expect(find.text('Akun & keamanan'), findsNothing);
        expect(find.text('AKUN'), findsOneWidget);
        expect(find.text('KEAMANAN AKUN'), findsOneWidget);
        expect(find.text('AKTIVITAS AKUN'), findsOneWidget);
        expect(find.textContaining('01 ·'), findsNothing);
        expect(find.byKey(const Key('account-save')), findsOneWidget);
        expect(find.byKey(const Key('account-change-password')), findsOneWidget);
        expect(find.byKey(const Key('sessions-revoke')), findsOneWidget);

        if (role == 'admin') {
          expect(find.text('NODE & KONEKSI'), findsOneWidget);
          expect(find.text('IKLIM GREENHOUSE'), findsOneWidget);
          expect(find.text('TANAH & IRIGASI'), findsOneWidget);
          expect(find.text('PEMBERITAHUAN'), findsOneWidget);
          expect(find.text('CADANGAN DATA'), findsOneWidget);
          expect(find.byKey(const Key('backup-schedule-save')), findsOneWidget);
        } else {
          expect(find.text('NODE & KONEKSI'), findsNothing);
          expect(find.text('CADANGAN DATA'), findsNothing);
        }

        if (role == 'admin') {
          await tester.enterText(
            find.byKey(const Key('account-name')),
            'Petani Baru',
          );
          final saveBtn = find.byKey(const Key('account-save'));
          await tester.ensureVisible(saveBtn);
          await tester.tap(saveBtn);
          await tester.pumpAndSettle();
          expect(find.text('Profil berhasil disimpan.'), findsOneWidget);

          final scaffold = tester.firstState<ScaffoldState>(
            find.byType(Scaffold),
          );
          scaffold.openDrawer();
          await tester.pumpAndSettle();
          final drawer = find.byType(Drawer);
          expect(
            find.descendant(of: drawer, matching: find.text('Device 1')),
            findsOneWidget,
          );
          expect(
            find.descendant(of: drawer, matching: find.text('Device 2')),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: drawer,
              matching: find.text('Iklim · Device 1'),
            ),
            findsNothing,
          );
          expect(
            find.descendant(
              of: drawer,
              matching: find.text('Tanah & air · Device 2'),
            ),
            findsNothing,
          );
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
    },
  );
}
