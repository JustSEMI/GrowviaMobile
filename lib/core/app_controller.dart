import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../data/api_client.dart';
import '../data/app_updater.dart';
import '../data/backup_import_bridge.dart';
import '../data/device_notification.dart';
import '../data/mqtt_service.dart';
import '../data/notification_bridge.dart';
import '../data/reading.dart';
import '../data/workspace_models.dart';
import 'preferences.dart';

class _Access {
  const _Access(this.api, this.session, this.generation);
  final GrowviaApi api;
  final AccountSession session;
  final int generation;
}

class AppController extends ChangeNotifier {
  AppController({
    http.Client? client,
    FlutterSecureStorage? storage,
    this.liveServiceFactory,
    AppUpdateController? updater,
    this.autoCheckUpdates = false,
    this.notificationBridge = const DeviceNotificationBridge(),
    this.backupImportBridge = const BackupImportBridge(),
  }) : client = client ?? http.Client(),
       _ownsClient = client == null,
       storage = storage ?? const FlutterSecureStorage(),
       _ownsUpdater = updater == null {
    this.updater = updater ?? AppUpdateController(client: this.client);
  }

  final AppPreferences preferences = AppPreferences();
  final http.Client client;
  final bool _ownsClient;
  final bool _ownsUpdater;
  final bool autoCheckUpdates;
  final DeviceNotificationBridge notificationBridge;
  final BackupImportBridge backupImportBridge;
  late final AppUpdateController updater;
  final FlutterSecureStorage storage;
  AccountSession? session;
  GrowviaApi? _api;
  String? _sessionBase;
  List<Reading> readings = const [];
  WorkspaceData? workspace;
  List<DeviceNotificationItem> notifications = const [];
  int unreadNotifications = 0;
  Map<String, bool> notificationTriggers = const {};
  bool loadingNotifications = false;
  String? notificationsError;
  bool? androidNotificationsEnabled;
  bool preview = false;
  bool loadingReadings = false;
  bool loadingWorkspace = false;
  bool initializing = true;
  bool authenticating = false;
  bool _silentRefreshing = false;
  String? dataError;

  /// Jeda sinkronisasi latar belakang REST agar data tetap ter-update
  /// otomatis meski sambungan WebSocket MQTT sedang tidak aktif.
  static const Duration autoRefreshInterval = Duration(seconds: 15);
  String? workspaceError;
  String? message;
  MqttLiveService? _live;
  bool liveConnected = false;
  String? liveError;
  final Set<String> _controllingActuators = <String>{};
  final Map<String, bool> _pendingActuatorStates = <String, bool>{};
  final Map<String, ({String message, bool isError})> _actuatorFeedback =
      <String, ({String message, bool isError})>{};

  bool isControllingActuator(String node, String actuator) =>
      _controllingActuators.contains('$node:$actuator');

  ({String message, bool isError})? actuatorFeedback(
    String node,
    String actuator,
  ) => _actuatorFeedback['$node:$actuator'];

  /// Mengembalikan target manual sementara bila perintah terakhir belum
  /// terkonfirmasi oleh pembacaan sensor terbaru dari perangkat.
  bool? pendingActuatorTarget(
    String node,
    String actuator, {
    Reading? latestReading,
  }) {
    final key = '$node:$actuator';
    final target = _pendingActuatorStates[key];
    if (target == null) return null;
    final telemetryOn = latestReading != null && latestReading.value >= 0.5;
    if (latestReading != null && telemetryOn == target) {
      return null;
    }
    return target;
  }

  /// Pabrik sambungan MQTT live. Null mematikan langganan langsung:
  /// dipasang di `main()` untuk produksi dan diganti palsu di test.
  MqttLiveServiceFactory? liveServiceFactory;
  bool _disposed = false;
  int _generation = 0;
  int _workspaceRequest = 0;
  int _notificationsRequest = 0;
  int? _lastNotifiedAlertId;
  bool? _lastLivePumpOn;
  bool? _lastLiveTankLow;
  Future<void> _storageTail = Future<void>.value();

  bool get workspaceOpen => preview || session != null;
  bool get isAdmin => session?.isAdmin ?? false;
  static const _cancelled = ApiException(
    'Sesi telah berubah. Silakan masuk kembali.',
    status: 401,
  );

  // Serialisasi operasi penulisan DAN penghapusan secure storage. Operasi yang
  // dibatalkan harus selesai bersih sebelum akun baru menyimpan kredensialnya.
  Future<T> _store<T>(Future<T> Function() operation) {
    final result = _storageTail.then((_) => operation());
    _storageTail = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return result;
  }

  bool _current(_Access access) =>
      !_disposed &&
      access.generation == _generation &&
      identical(access.api, _api) &&
      session?.token == access.session.token &&
      session?.userId == access.session.userId;

  _Access _access() {
    final account = session;
    final api = _api;
    if (_disposed || account == null || api == null) throw _cancelled;
    return _Access(api, account, _generation);
  }

  void _check(_Access access) {
    if (!_current(access)) throw _cancelled;
  }

  void _clearPrivate() {
    stopLive();
    session = null;
    _api = null;
    _sessionBase = null;
    preview = false;
    readings = const [];
    workspace = null;
    dataError = null;
    workspaceError = null;
    loadingReadings = false;
    loadingWorkspace = false;
    notifications = const [];
    unreadNotifications = 0;
    notificationTriggers = const {};
    loadingNotifications = false;
    notificationsError = null;
    _controllingActuators.clear();
    _pendingActuatorStates.clear();
    _actuatorFeedback.clear();
    _workspaceRequest++;
    _notificationsRequest++;
    _lastNotifiedAlertId = null;
    _lastLivePumpOn = null;
    _lastLiveTankLow = null;
  }

  Future<void> _invalidate(_Access access) async {
    if (!_current(access)) return;
    final generation = ++_generation;
    _clearPrivate();
    message = 'Sesi berakhir atau akses akun dicabut. Silakan masuk kembali.';
    final deletion = _store(() => storage.delete(key: 'growvia.session'));
    _notify(); // Beri tahu UI sebelum operasi secure storage selesai atau gagal.
    try {
      await deletion;
    } catch (_) {
      if (!_disposed && generation == _generation) {
        message =
            'Sesi ditutup. Penyimpanan sesi lokal belum dapat dibersihkan.';
        _notify();
      }
    }
  }

  Future<T> _read<T>(_Access access, Future<T> Function() operation) async {
    _check(access);
    try {
      final result = await operation();
      _check(access);
      return result;
    } on ApiException catch (error) {
      _check(access);
      if (error.status == 401) await _invalidate(access);
      rethrow;
    }
  }

  Future<void> _revoke(GrowviaApi api, String token) async {
    try {
      await api.logout(token);
    } catch (_) {
      // Jangan pernah memulihkan akun yang dibatalkan jika pembersihan remote tidak tersedia.
    }
  }

  Future<void> initialize() async {
    final generation = _generation;
    unawaited(updater.loadInstalledVersion());
    if (autoCheckUpdates) {
      unawaited(updater.checkForUpdate(silent: true));
    }
    try {
      await preferences.load();
      if (_disposed ||
          generation != _generation ||
          preferences.apiUrl.isEmpty) {
        return;
      }
      final saved = await _store(() => storage.read(key: 'growvia.session'));
      if (_disposed || generation != _generation || saved == null) return;
      final data = jsonDecode(saved);
      if (data is! Map<String, dynamic> ||
          data['base_url'] != preferences.apiUrl ||
          data['token'] is! String ||
          (data['token'] as String).trim().isEmpty ||
          (data['token'] as String).contains(RegExp(r'[\r\n]'))) {
        await _store(() => storage.delete(key: 'growvia.session'));
        return;
      }
      final base = preferences.apiUrl;
      final api = GrowviaApi(baseUrl: base, client: client);
      final verified = await api.me(data['token'] as String);
      if (_disposed || generation != _generation) return;
      _api = api;
      _sessionBase = base;
      session = verified;
      await refresh();
      startLive();
    } on ApiException catch (error) {
      if (_disposed || generation != _generation) return;
      message = 'Sesi belum dapat dipulihkan. ${error.message}';
      if (error.status == 401) {
        _clearPrivate();
        try {
          await _store(() => storage.delete(key: 'growvia.session'));
        } catch (_) {
          /* Closed. */
        }
      }
    } catch (_) {
      if (!_disposed && generation == _generation) {
        message = 'Penyimpanan sesi tidak dapat dibaca. Silakan masuk kembali.';
      }
    } finally {
      if (!_disposed) {
        initializing = false;
        _notify();
      }
    }
  }

  void enterPreview() {
    if (session != null || initializing || authenticating || _disposed) return;
    preview = true;
    readings = const [];
    workspace = null;
    dataError = null;
    workspaceError = null;
    _notify();
  }

  Future<void> login(String email, String password) async {
    if (initializing || authenticating || _disposed) {
      throw const ApiException('Tunggu proses akun sebelumnya selesai.');
    }
    final base = preferences.apiUrl;
    if (base.isEmpty) {
      throw const ApiException('Atur alamat API sebelum masuk.');
    }
    final api = GrowviaApi(baseUrl: base, client: client);
    final generation = ++_generation;
    _clearPrivate();
    authenticating = true;
    _notify();
    AccountSession? next;
    var adopted = false;
    try {
      next = await api.login(email, password);
      if (_disposed || generation != _generation) return;
      final credential = next;
      // Buka ruang kerja SEKETIKA: UI tidak boleh menunggu secure storage,
      // yang bisa lambat atau macet di perangkat nyata. Persist tetap
      // terserialisasi di bawah; bila gagal, sesi dicabut di `finally`.
      _api = api;
      _sessionBase = base;
      session = credential;
      preview = false;
      message = null;
      _notify();
      adopted = await _store(() async {
        if (_disposed || generation != _generation) return false;
        try {
          await storage.write(
            key: 'growvia.session',
            value: jsonEncode({'base_url': base, 'token': credential.token}),
          );
        } catch (_) {
          try {
            await storage.delete(key: 'growvia.session');
          } catch (_) {
            /* Closed. */
          }
          throw const ApiException(
            'Sesi tidak dapat disimpan dengan aman. Silakan masuk kembali.',
          );
        }
        return true;
        // Antrean storage tidak boleh menggantung alur login selamanya:
        // operasi platform yang tak selesai dalam 10 detik dianggap gagal.
      }).timeout(const Duration(seconds: 10), onTimeout: () => false);
      if (!adopted) {
        if (generation == _generation && message == null) {
          message =
              'Sesi tidak dapat disimpan dengan aman. Silakan masuk kembali.';
        }
        return;
      }
      await refresh(); // Pertahankan urutan alur request login asli.
      startLive();
    } finally {
      if (!adopted && next != null) {
        // Simpan gagal/dibatalkan: cabut kredensial baru. Bersihkan sesi
        // optimistis hanya bila sesi ini masih yang aktif.
        if (generation == _generation && session == next) {
          _clearPrivate();
        }
        await _revoke(api, next.token);
      }
      authenticating = false;
      _notify();
    }
  }

  Future<void> refresh({bool silent = false}) async {
    if (session == null || _api == null || loadingReadings || _disposed) return;
    if (silent && _silentRefreshing) return;
    final access = _access();
    if (silent) {
      _silentRefreshing = true;
    } else {
      loadingReadings = true;
      dataError = null;
      _notify();
    }
    try {
      final next = await _read(
        access,
        // Batas atas API (/v1/readings) supaya rentang grafik 7 hari tidak
        // terpotong di 300 pembacaan bawaan.
        () => access.api.readings(access.session.token, limit: 1000),
      );
      _check(access);
      if (silent && liveConnected && next.isNotEmpty && readings.isNotEmpty) {
        final cutoff = next.first.recordedAt;
        final fresher = readings
            .where((r) => r.recordedAt.isAfter(cutoff))
            .toList();
        readings = next;
        if (fresher.isNotEmpty) {
          applyLiveReadings(fresher);
        }
      } else {
        readings = next;
      }
      _reconcileActuatorPending();
      dataError = null;
    } on ApiException catch (error) {
      if (_current(access) && (!silent || readings.isEmpty)) {
        if (!silent) readings = const [];
        dataError = error.message;
      }
    } finally {
      if (silent) {
        _silentRefreshing = false;
        if (_current(access)) _notify();
      } else if (_current(access)) {
        loadingReadings = false;
        _notify();
      }
    }
  }

  /// Mulai langganan MQTT langsung (dipanggil saat sesi terbuka).
  void startLive() {
    if (_disposed || preview || session == null || _live != null) return;
    final factory = liveServiceFactory;
    if (factory == null) return;
    final service = factory.call(
      onReadings: applyLiveReadings,
      onStatus: (connected, error) {
        if (_disposed) return;
        liveConnected = connected;
        liveError = error;
        _notify();
      },
    );
    _live = service;
    service.connect();
  }

  /// Tutup langganan MQTT langsung (sesi ditutup, keluar, atau ganti akun).
  void stopLive() {
    _live?.dispose();
    _live = null;
    liveConnected = false;
    liveError = null;
  }

  /// Gabungkan pembacaan MQTT langsung ke daftar tersimpan:
  /// urut terbaru dulu, satu timestamp per (node, metric), maksimum 120
  /// pembacaan per metric supaya daftar tidak tumbuh tanpa batas.
  void applyLiveReadings(List<Reading> incoming) {
    if (_disposed || incoming.isEmpty) return;
    final previousReadings = readings;
    final merged = [...readings, ...incoming];
    merged.sort((a, b) {
      final byTime = b.recordedAt.compareTo(a.recordedAt);
      return byTime != 0 ? byTime : b.id.compareTo(a.id);
    });
    const perMetric = 120;
    final counted = <String, int>{};
    final seenStamps = <String>{};
    final kept = <Reading>[];
    for (final reading in merged) {
      final stampKey =
          '${reading.node}|${reading.metric}|'
          '${reading.recordedAt.millisecondsSinceEpoch}';
      if (!seenStamps.add(stampKey)) continue;
      final count = counted.putIfAbsent(
        '${reading.node}|${reading.metric}',
        () => 0,
      );
      if (count >= perMetric) continue;
      counted['${reading.node}|${reading.metric}'] = count + 1;
      kept.add(reading);
    }
    readings = kept;
    _reconcileActuatorPending();
    _evaluateLiveAlertNotifications(previousReadings, kept);
    _notify();
  }

  Reading? _latestReadingIn(
    List<Reading> list,
    String node,
    String metric,
  ) {
    for (final item in list) {
      if (item.node == node && item.metric == metric) {
        return item;
      }
    }
    return null;
  }

  void _evaluateLiveAlertNotifications(
    List<Reading> previous,
    List<Reading> current,
  ) {
    if (preview || session == null) return;

    final prevPump = _latestReadingIn(previous, 'node2', 'pump');
    final currPump = _latestReadingIn(current, 'node2', 'pump');
    if (currPump != null) {
      final baselinePump =
          _lastLivePumpOn ?? (prevPump != null ? prevPump.value >= 0.5 : null);
      final pumpOn = currPump.value >= 0.5;
      final pumpEnabled =
          notificationTriggers['notif_pompa'] ??
          (workspace?.settings['notif_pompa'] != '0');
      if (baselinePump != null && baselinePump != pumpOn && pumpEnabled) {
        unawaited(
          notificationBridge.showNotification(
            id: 9101,
            title: pumpOn ? 'Pompa penyiraman menyala' : 'Pompa penyiraman berhenti',
            body: pumpOn
                ? 'Device 2 mulai mengalirkan air ke bedengan cabai rawit.'
                : 'Device 2 menutup aliran pompa penyiraman.',
          ),
        );
      }
      _lastLivePumpOn = pumpOn;
    }

    final prevTank = _latestReadingIn(previous, 'node2', 'water_level');
    final currTank = _latestReadingIn(current, 'node2', 'water_level');
    if (currTank != null) {
      final tankMin =
          double.tryParse(workspace?.settings['tank_min'] ?? '') ?? 20.0;
      final baselineTankLow =
          _lastLiveTankLow ?? (prevTank != null ? prevTank.value < tankMin : null);
      final tankLow = currTank.value < tankMin;
      final tankEnabled =
          notificationTriggers['notif_tandon'] ??
          (workspace?.settings['notif_tandon'] != '0');
      if (baselineTankLow == false && tankLow && tankEnabled) {
        unawaited(
          notificationBridge.showNotification(
            id: 9102,
            title: 'Persediaan air tandon rendah',
            body:
                'Level air ${currTank.value.toStringAsFixed(0)}% di bawah ambang ${tankMin.toStringAsFixed(0)}%.',
          ),
        );
      }
      _lastLiveTankLow = tankLow;
    }
  }

  void _reconcileActuatorPending() {
    if (_pendingActuatorStates.isEmpty) return;
    final resolved = <String>[];
    for (final entry in _pendingActuatorStates.entries) {
      final parts = entry.key.split(':');
      final node = parts[0];
      final actuator = parts[1];
      Reading? latest;
      for (final r in readings) {
        if (r.node == node && r.metric == actuator) {
          latest = r;
          break;
        }
      }
      if (latest != null && (latest.value >= 0.5) == entry.value) {
        resolved.add(entry.key);
      }
    }
    for (final key in resolved) {
      _pendingActuatorStates.remove(key);
      _actuatorFeedback.remove(key);
    }
  }

  Future<void> loadWorkspace() async {
    final access = _access();
    final request = ++_workspaceRequest;
    loadingWorkspace = true;
    workspaceError = null;
    _notify();
    try {
      final next = await _read(
        access,
        () => access.api.workspace(access.session.token),
      );
      _check(access);
      if (request == _workspaceRequest) workspace = next;
    } on ApiException catch (error) {
      if (_current(access) && request == _workspaceRequest) {
        workspaceError = error.message;
      }
      rethrow;
    } finally {
      if (_current(access) && request == _workspaceRequest) {
        loadingWorkspace = false;
        _notify();
      }
    }
  }

  Future<ApiPage<UserAccount>> loadUsers({
    String q = '',
    String role = '',
    String status = '',
    String sort = 'newest',
    int page = 1,
  }) async {
    final access = _access();
    return _read(
      access,
      () => access.api.users(
        access.session.token,
        q: q,
        role: role,
        status: status,
        sort: sort,
        page: page,
      ),
    );
  }

  Future<ApiPage<ActivityEntry>> loadActivities({
    String q = '',
    String action = '',
    String from = '',
    String to = '',
    int page = 1,
  }) async {
    final access = _access();
    return _read(
      access,
      () => access.api.activities(
        access.session.token,
        q: q,
        action: action,
        from: from,
        to: to,
        page: page,
      ),
    );
  }

  Future<Map<String, String>> loadSystemSettings() async {
    final access = _access();
    return _read(access, () => access.api.systemSettings(access.session.token));
  }

  Future<BackupData> loadBackups() async {
    final access = _access();
    return _read(access, () => access.api.backups(access.session.token));
  }

  Future<({BackupFile backup, String message})> createBackup() async {
    final access = _access();
    return _read(access, () => access.api.createBackup(access.session.token));
  }

  Future<void> deleteBackup(String name) async {
    final access = _access();
    return _read(access, () async {
      await access.api.deleteBackup(access.session.token, name);
    });
  }

  Future<List<int>> downloadBackup(String name, String format) async {
    final access = _access();
    return _read(
      access,
      () => access.api.downloadBackup(access.session.token, name, format),
    );
  }

  Future<PickedBackupFile?> pickBackupFile() =>
      backupImportBridge.pickBackupFile();

  Future<({BackupFile? backup, String message})> importBackup({
    required String fileName,
    required List<int> bytes,
  }) async {
    final access = _access();
    final result = await _read(
      access,
      () => access.api.importBackup(
        access.session.token,
        fileName: fileName,
        bytes: bytes,
      ),
    );
    unawaited(_refreshWorkspaceAfterWrite());
    return result;
  }

  Future<String> restoreBackup(String name) async {
    final access = _access();
    return _read(
      access,
      () => access.api.restoreBackup(access.session.token, name),
    );
  }

  Future<ApiPage<DeviceSession>> loadSessions({int page = 1}) async {
    final access = _access();
    return _read(
      access,
      () => access.api.sessions(access.session.token, page: page),
    );
  }

  Future<void> _refreshWorkspaceAfterWrite() async {
    if (workspace == null && !loadingWorkspace) return;
    try {
      await loadWorkspace();
    } on ApiException catch (error) {
      // Penulisan yang berhasil tidak boleh dianggap gagal hanya karena pembacaan
      // lanjutannya gagal. Error pembacaan diekspos workspace secara terpisah.
      if (error.status == 401) rethrow;
    }
  }

  Future<void> _adopt(
    _Access access,
    AccountMutation result, {
    bool requireRotation = false,
  }) async {
    final rotated =
        result.token != null && result.token != access.session.token;
    var adopted = false;
    try {
      _check(access);
      if (result.user.id != access.session.userId ||
          !result.user.isActive ||
          ((requireRotation || result.user.email != access.session.email) &&
              !rotated)) {
        await _invalidate(access);
        await _revoke(access.api, access.session.token);
        throw const ApiException(
          'Sesi tidak dapat diperbarui dengan aman. Silakan masuk kembali.',
          status: 401,
        );
      }
      if (rotated) {
        await _store(() async {
          _check(access);
          try {
            await storage.write(
              key: 'growvia.session',
              value: jsonEncode({
                'base_url': _sessionBase,
                'token': result.token,
              }),
            );
          } catch (_) {
            if (_current(access)) {
              ++_generation;
              _clearPrivate();
              message = 'Sesi tidak dapat disimpan dengan aman. Silakan masuk kembali.';
              _notify();
            }
            try {
              await storage.delete(key: 'growvia.session');
            } catch (_) {
              /* Closed. */
            }
            throw const ApiException(
              'Sesi tidak dapat disimpan dengan aman. Silakan masuk kembali.',
            );
          }
          if (!_current(access)) {
            try {
              await storage.delete(key: 'growvia.session');
            } catch (_) {
              /* Closed. */
            }
            throw _cancelled;
          }
          session = result.session(access.session.token);
          ++_generation;
          loadingReadings = false;
          loadingWorkspace = false;
          adopted = true;
        });
      } else {
        _check(access);
        session = result.session(access.session.token);
        adopted = true;
      }
      _notify();
    } finally {
      if (rotated && !adopted) await _revoke(access.api, result.token!);
    }
  }

  Future<void> _accountWrite(
    Future<AccountMutation> Function(_Access) operation, {
    bool self = true,
    bool requireRotation = false,
  }) async {
    final access = _access();
    AccountMutation result;
    try {
      result = await operation(access);
    } on ApiException catch (error) {
      _check(access);
      if (error.status == 401) await _invalidate(access);
      rethrow;
    }
    // Periksa/terapkan secara mandiri alih-alih via _read: respons kedaluwarsa
    // sekalipun bisa membawa token baru yang wajib dicabut sebelum dibuang.
    if (self) {
      await _adopt(access, result, requireRotation: requireRotation);
    } else {
      if (result.token != null) {
        await _revoke(access.api, result.token!);
        _check(access);
        throw const ApiException(
          'Respons akun tidak sesuai kontrak API mobile.',
        );
      }
      _check(access);
    }
    final current = _access();
    await _refreshWorkspaceAfterWrite();
    _check(current);
  }

  Future<void> saveUser({
    int? id,
    required String name,
    required String email,
    required String role,
    String? password,
    String? adminPassword,
  }) => _accountWrite(
    (a) => a.api.saveUser(
      a.session.token,
      id: id,
      name: name,
      email: email,
      role: role,
      password: password,
      adminPassword: adminPassword,
    ),
    self: id != null && id == session?.userId,
    requireRotation: password != null && password.isNotEmpty,
  );

  Future<void> setUserActive(int id, bool active) => _accountWrite(
    (a) => a.api.setUserActive(a.session.token, id, active),
    self: id == session?.userId,
  );

  Future<void> deleteUser(int id) async {
    final access = _access();
    await _read(access, () => access.api.deleteUser(access.session.token, id));
    _check(access);
    await _refreshWorkspaceAfterWrite();
    _check(access);
  }

  Future<SystemSettingsSaveResult> saveSystemSettings(
    String section,
    Map<String, dynamic> values,
  ) async {
    final access = _access();
    final result = await _read(
      access,
      () =>
          access.api.saveSystemSettings(access.session.token, section, values),
    );
    _check(access);
    await _refreshWorkspaceAfterWrite();
    _check(access);
    return result;
  }

  /// Mengirim perintah manual atau mode otomatis ke aktuator perangkat via MQTT.
  Future<bool> controlActuator({
    required String node,
    required String actuator,
    String mode = 'manual',
    bool? state,
  }) async {
    final key = '$node:$actuator';
    if (_controllingActuators.contains(key)) return false;
    final access = _access();
    _controllingActuators.add(key);
    _actuatorFeedback.remove(key);
    _notify();
    try {
      final result = await _read(
        access,
        () => access.api.controlDevice(
          access.session.token,
          node: node,
          actuator: actuator,
          mode: mode,
          state: state,
        ),
      );
      _check(access);
      if (result.mode == 'manual' && result.state != null) {
        _pendingActuatorStates[key] = result.state!;
      } else {
        _pendingActuatorStates.remove(key);
      }
      _actuatorFeedback[key] = (message: result.message, isError: false);
      final modeKey = actuator == 'fan1' ? 'fan_mode' : 'pump_mode';
      if (((node == 'node2' && actuator == 'pump') ||
              (node == 'node1' && actuator == 'fan1')) &&
          workspace != null) {
        workspace = WorkspaceData(
          settings: Map.unmodifiable({
            ...workspace!.settings,
            modeKey: result.mode,
          }),
          counts: workspace!.counts,
          recentActivities: workspace!.recentActivities,
          telemetryAvailable: workspace!.telemetryAvailable,
        );
      }
      _reconcileActuatorPending();
      _notify();
      unawaited(refresh(silent: true));
      unawaited(_refreshWorkspaceAfterWrite());
      return true;
    } on ApiException catch (error) {
      if (_current(access)) {
        _actuatorFeedback[key] = (message: error.message, isError: true);
        _notify();
      }
      return false;
    } finally {
      _controllingActuators.remove(key);
      if (_current(access)) _notify();
    }
  }

  Future<void> loadNotifications({
    bool triggerSystemAlerts = true,
    bool surfaceErrors = false,
  }) async {
    if (preview || session == null) return;
    final access = _access();
    final request = ++_notificationsRequest;
    if (surfaceErrors) {
      loadingNotifications = true;
      notificationsError = null;
      _notify();
    }
    try {
      final feed = await access.api.notifications(access.session.token);
      if (!_current(access) || request != _notificationsRequest) return;

      final baseline = _lastNotifiedAlertId;
      var highestId = baseline ?? 0;
      final freshAlerts = <DeviceNotificationItem>[];
      for (final item in feed.items) {
        if (item.id > highestId) highestId = item.id;
        if (!item.read && (baseline == null || item.id > baseline)) {
          freshAlerts.add(item);
        }
      }
      _lastNotifiedAlertId = highestId;

      if (triggerSystemAlerts && freshAlerts.isNotEmpty) {
        for (final alert in freshAlerts.take(2)) {
          unawaited(
            notificationBridge.showNotification(
              id: alert.id,
              title: alert.title,
              body: alert.message,
            ),
          );
        }
      }

      notifications = feed.items;
      unreadNotifications = feed.unreadCount;
      if (feed.triggers.isNotEmpty) {
        notificationTriggers = feed.triggers;
      }
      notificationsError = null;
      loadingNotifications = false;
      _notify();
    } on ApiException catch (error) {
      if (!_current(access) || request != _notificationsRequest) return;
      loadingNotifications = false;
      if (error.status == 401) {
        await _invalidate(access);
        return;
      }
      if (surfaceErrors) {
        notificationsError = error.status == 404
            ? 'Riwayat notifikasi server belum tersedia (perbarui backend Laravel & jalankan php artisan migrate). Notifikasi langsung Android tetap aktif saat data live diterima.'
            : error.message;
        _notify();
      }
    }
  }

  Future<void> markNotificationsRead() async {
    if (preview || session == null) return;
    final access = _access();
    try {
      await access.api.markNotificationsRead(access.session.token);
      if (!_current(access)) return;
      unreadNotifications = 0;
      notifications = List.unmodifiable(
        notifications.map((item) => item.copyWith(read: true)),
      );
      notificationsError = null;
      _notify();
    } on ApiException catch (error) {
      if (!_current(access)) return;
      if (error.status == 401) {
        await _invalidate(access);
        return;
      }
      notificationsError = error.message;
      _notify();
    }
  }

  Future<bool> areAndroidNotificationsEnabled() async {
    final enabled = await notificationBridge.areNotificationsEnabled();
    if (!_disposed && androidNotificationsEnabled != enabled) {
      androidNotificationsEnabled = enabled;
      _notify();
    }
    return enabled;
  }

  Future<bool> requestAndroidNotificationPermission() async {
    final granted = await notificationBridge.requestPermission();
    final enabled = granted
        ? true
        : await notificationBridge.areNotificationsEnabled();
    if (!_disposed && androidNotificationsEnabled != enabled) {
      androidNotificationsEnabled = enabled;
      _notify();
    }
    return enabled;
  }

  Future<bool> sendTestNotification() async {
    var allowed = await areAndroidNotificationsEnabled();
    if (!allowed) {
      allowed = await requestAndroidNotificationPermission();
    }
    final sent = await notificationBridge.showNotification(
      id: 9000,
      title: 'Notifikasi Growvia aktif',
      body:
          'Peringatan perubahan pompa, batas tandon air, dan status node akan tampil langsung di perangkat ini.',
    );
    if (sent && !_disposed && androidNotificationsEnabled != true) {
      androidNotificationsEnabled = true;
      _notify();
    }
    return sent;
  }

  Future<void> updateProfile({
    required String name,
    required String email,
    String? currentPassword,
  }) => _accountWrite(
    (a) => a.api.updateProfile(
      a.session.token,
      name: name,
      email: email,
      currentPassword: currentPassword,
    ),
  );

  Future<void> changePassword({
    required String currentPassword,
    required String password,
    required String confirmation,
  }) => _accountWrite(
    (a) => a.api.changePassword(
      a.session.token,
      currentPassword: currentPassword,
      password: password,
      confirmation: confirmation,
    ),
    requireRotation: true,
  );

  Future<void> revokeOtherSessions(String currentPassword) => _accountWrite(
    (a) => a.api.revokeOtherSessions(a.session.token, currentPassword),
    requireRotation: true,
  );

  GrowviaApi _anonymousApi() =>
      GrowviaApi(baseUrl: preferences.apiUrl, client: client);

  Future<void> requestPasswordReset(String email) async {
    await _anonymousApi().requestPasswordReset(email);
  }

  Future<void> resetPassword({
    required String email,
    required String token,
    required String password,
    required String confirmation,
    String? expectedBaseUrl,
  }) async {
    if (expectedBaseUrl != null && expectedBaseUrl != preferences.apiUrl) {
      throw const ApiException(
        'Alamat API berubah. Baca ulang tautan pemulihan.',
      );
    }
    await _anonymousApi().resetPassword(
      email: email,
      token: token,
      password: password,
      confirmation: confirmation,
    );
  }

  Future<void> logout() async {
    final current = session;
    final api = _api;
    final generation = ++_generation;
    _clearPrivate();
    final deletion = _store(() => storage.delete(key: 'growvia.session'));
    _notify();
    var localDeleted = true;
    var remoteRevoked = true;
    try {
      await deletion;
    } catch (_) {
      localDeleted = false;
    }
    if (current != null && api != null) {
      try {
        await api.logout(current.token);
      } catch (_) {
        remoteRevoked = false;
      }
    }
    if (_disposed || generation != _generation) return;
    message = !localDeleted
        ? 'Keluar dari tampilan. Penyimpanan sesi lokal belum dapat dibersihkan.'
        : !remoteRevoked
        ? 'Keluar dari perangkat ini. Pencabutan token di server belum dapat dikonfirmasi.'
        : null;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _clearPrivate();
    if (_ownsUpdater) updater.dispose();
    preferences.dispose();
    if (_ownsClient) client.close();
    super.dispose();
  }
}
