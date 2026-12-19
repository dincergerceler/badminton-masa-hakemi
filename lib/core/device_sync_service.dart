import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'live_broadcast_models.dart';
import 'live_broadcast_service.dart';
import 'local_database.dart';
import 'school_sports_mode.dart';

enum DeviceSyncStateKind {
  disabled,
  needsConfig,
  needsSecret,
  idle,
  syncing,
  synced,
  offline,
  error,
}

class DeviceSyncStatus {
  final DeviceSyncStateKind state;
  final int localRevision;
  final int remoteRevision;
  final DateTime? lastPushedAt;
  final DateTime? lastPulledAt;
  final String lastRemoteDevice;
  final String? lastError;

  const DeviceSyncStatus({
    this.state = DeviceSyncStateKind.disabled,
    this.localRevision = 0,
    this.remoteRevision = 0,
    this.lastPushedAt,
    this.lastPulledAt,
    this.lastRemoteDevice = '',
    this.lastError,
  });

  DeviceSyncStatus copyWith({
    DeviceSyncStateKind? state,
    int? localRevision,
    int? remoteRevision,
    DateTime? lastPushedAt,
    DateTime? lastPulledAt,
    String? lastRemoteDevice,
    String? lastError,
    bool clearError = false,
  }) {
    return DeviceSyncStatus(
      state: state ?? this.state,
      localRevision: localRevision ?? this.localRevision,
      remoteRevision: remoteRevision ?? this.remoteRevision,
      lastPushedAt: lastPushedAt ?? this.lastPushedAt,
      lastPulledAt: lastPulledAt ?? this.lastPulledAt,
      lastRemoteDevice: lastRemoteDevice ?? this.lastRemoteDevice,
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }
}

class DeviceSyncActionResult {
  final bool ok;
  final String message;

  const DeviceSyncActionResult({
    required this.ok,
    required this.message,
  });
}

/// Telefon <-> Bilgisayar arasında Supabase (`public.device_sync_state`)
/// üzerinden çift yönlü eşzamanlama servisi.
///
/// Güvenlik:
/// - Hakem TC, IBAN ve telefon bilgileri içerdiği için `device_sync_state`
///   tablosu RLS ile kilitlidir.
/// - Yalnızca aynı "Yayın Gizli Anahtarı"na sahip cihazlar aynı
///   `x-device-sync-token` başlığını üretebilir ve veriyi okuyup yazabilir.
class DeviceSyncService {
  static const String _kvDeviceIdKey = 'device_sync_device_id';
  static const String _kvSyncMetaKey = 'device_sync_meta';

  static final DeviceSyncService instance = DeviceSyncService();

  final LocalDatabase _db;
  final LiveBroadcastService _broadcast;
  final http.Client _httpClient;
  final Duration _pollInterval;
  final Duration _pushDebounce;
  final Duration _requestTimeout;

  final ValueNotifier<DeviceSyncStatus> statusNotifier =
      ValueNotifier<DeviceSyncStatus>(const DeviceSyncStatus());

  String _deviceId = '';
  String _deviceLabel = '';
  int _localRevision = 0;
  String _lastSyncedHash = '';
  String _lastSyncKey = '';
  bool _initialized = false;
  bool _applyingRemote = false;
  Future<void>? _activeOp;
  Timer? _pollTimer;
  Timer? _pushDebounceTimer;

  Future<Map<String, dynamic>> Function()? _payloadBuilder;
  TournamentMode Function()? _modeProvider;
  Future<void> Function(
    Map<String, dynamic> payload,
    String remoteDeviceLabel,
    int revision,
  )? _onRemotePayload;

  DeviceSyncService({
    LocalDatabase? localDb,
    LiveBroadcastService? broadcastService,
    http.Client? httpClient,
    Duration pollInterval = const Duration(seconds: 4),
    Duration pushDebounce = const Duration(milliseconds: 700),
    Duration requestTimeout = const Duration(seconds: 10),
    String? deviceIdOverride,
    String? deviceLabelOverride,
  })  : _db = localDb ?? LocalDatabase.instance,
        _broadcast = broadcastService ?? LiveBroadcastService.instance,
        _httpClient = httpClient ?? http.Client(),
        _pollInterval = pollInterval,
        _pushDebounce = pushDebounce,
        _requestTimeout = requestTimeout {
    if (deviceIdOverride != null && deviceIdOverride.trim().isNotEmpty) {
      _deviceId = deviceIdOverride.trim();
    }
    if (deviceLabelOverride != null && deviceLabelOverride.trim().isNotEmpty) {
      _deviceLabel = deviceLabelOverride.trim();
    }
  }

  DeviceSyncStatus get status => statusNotifier.value;
  String get deviceLabel => _deviceLabel;

  static String _detectDeviceLabel() {
    try {
      if (Platform.isIOS) return 'iPhone';
      if (Platform.isAndroid) return 'Android';
      if (Platform.isWindows) return 'Windows PC';
      if (Platform.isMacOS) return 'Mac';
      if (Platform.isLinux) return 'Linux PC';
    } catch (_) {}
    return 'Cihaz';
  }

  static bool get _isFlutterTestEnv {
    try {
      return Platform.environment.containsKey('FLUTTER_TEST');
    } catch (_) {
      return false;
    }
  }

  Future<void> init({
    required Future<Map<String, dynamic>> Function() payloadBuilder,
    required TournamentMode Function() modeProvider,
    required Future<void> Function(
      Map<String, dynamic> payload,
      String remoteDeviceLabel,
      int revision,
    ) onRemotePayload,
  }) async {
    _payloadBuilder = payloadBuilder;
    _modeProvider = modeProvider;
    _onRemotePayload = onRemotePayload;

    if (!_initialized) {
      _initialized = true;
      if (_deviceLabel.isEmpty) {
        _deviceLabel = _detectDeviceLabel();
      }
      if (_deviceId.isEmpty) {
        await _loadOrCreateDeviceId();
      }
      await _loadMeta();
      _broadcast.configNotifier.addListener(_onConfigChanged);
    }

    _updateStateFromConfig();
    if (!_isFlutterTestEnv) {
      _restartPollingTimer();
    }
  }

  Future<void> _loadOrCreateDeviceId() async {
    try {
      final existing = await _db.getKvJson(_kvDeviceIdKey);
      final id = (existing?['id'] ?? '').toString().trim();
      if (id.isNotEmpty) {
        _deviceId = id;
        return;
      }
    } catch (_) {}

    final rng = Random.secure();
    final chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final buf = StringBuffer('dev-');
    for (int i = 0; i < 16; i++) {
      buf.write(chars[rng.nextInt(chars.length)]);
    }
    _deviceId = buf.toString();
    try {
      await _db.setKvJson(_kvDeviceIdKey, <String, dynamic>{'id': _deviceId});
    } catch (_) {}
  }

  Future<void> _loadMeta() async {
    try {
      final meta = await _db.getKvJson(_kvSyncMetaKey);
      if (meta != null) {
        _localRevision = (meta['localRevision'] is num)
            ? (meta['localRevision'] as num).toInt()
            : 0;
        _lastSyncedHash = (meta['lastSyncedHash'] ?? '').toString();
        _lastSyncKey = (meta['lastSyncKey'] ?? '').toString();
      }
    } catch (_) {}
  }

  Future<void> _saveMeta() async {
    try {
      await _db.setKvJson(_kvSyncMetaKey, <String, dynamic>{
        'localRevision': _localRevision,
        'lastSyncedHash': _lastSyncedHash,
        'lastSyncKey': _lastSyncKey,
      });
    } catch (_) {}
  }

  String _currentSyncKey() {
    final cfg = _broadcast.config;
    final mode = _modeProvider?.call() ?? TournamentMode.ilBirinciligi;
    return '${mode.name}::${cfg.normalizedTournamentCode}';
  }

  Map<String, String> _headers(LiveBroadcastConfig cfg) => <String, String>{
        'apikey': cfg.supabaseAnonKey.trim(),
        'Authorization': 'Bearer ${cfg.supabaseAnonKey.trim()}',
        'Content-Type': 'application/json',
        'x-device-sync-token': cfg.deviceSyncToken,
      };

  /// Deterministik içerik özeti: zaman damgası (`exportedAt`) hash'i etkilemez.
  static String computePayloadHash(Map<String, dynamic> payload) {
    final copy = Map<String, dynamic>.from(payload)..remove('exportedAt');
    return BroadcastSecretHasher.sha256Hex(jsonEncode(copy));
  }

  void _onConfigChanged() {
    final key = _currentSyncKey();
    if (key != _lastSyncKey) {
      _lastSyncKey = key;
      _localRevision = 0;
      _lastSyncedHash = '';
      unawaited(_saveMeta());
    }
    _updateStateFromConfig();
    if (!_isFlutterTestEnv) {
      _restartPollingTimer();
    }
  }

  void _updateStateFromConfig() {
    final cfg = _broadcast.config;
    if (!cfg.deviceSyncEnabled) {
      statusNotifier.value = status.copyWith(
        state: DeviceSyncStateKind.disabled,
        clearError: true,
      );
      return;
    }
    if (!cfg.isConfigured) {
      statusNotifier.value = status.copyWith(
        state: DeviceSyncStateKind.needsConfig,
        clearError: true,
      );
      return;
    }
    if (!cfg.hasBroadcastSecret) {
      statusNotifier.value = status.copyWith(
        state: DeviceSyncStateKind.needsSecret,
        clearError: true,
      );
      return;
    }
    if (status.state == DeviceSyncStateKind.disabled ||
        status.state == DeviceSyncStateKind.needsConfig ||
        status.state == DeviceSyncStateKind.needsSecret) {
      statusNotifier.value = status.copyWith(
        state: DeviceSyncStateKind.idle,
        localRevision: _localRevision,
        clearError: true,
      );
    }
  }

  void _restartPollingTimer() {
    _pollTimer?.cancel();
    _pollTimer = null;
    if (!_broadcast.config.isDeviceSyncReady) return;
    _pollTimer = Timer.periodic(_pollInterval, (_) {
      unawaited(pullNow());
    });
  }

  /// Yerel bir değişiklik (skor, kura, sporcu, hakem, ayar) yapıldığında çağrılır.
  /// Uzak cihazdan gelen veriyi uygularken yankı (echo) yapmaz.
  void notifyLocalChanged() {
    if (_applyingRemote) return;
    if (!_broadcast.config.isDeviceSyncReady) return;
    _pushDebounceTimer?.cancel();
    _pushDebounceTimer = Timer(_pushDebounce, () {
      unawaited(pushNow());
    });
  }

  /// Devam eden başka bir push/pull işlemi varsa kısa süre bekler; böylece
  /// kullanıcı butona bastığında "devam ediyor" diyip boşa düşmez.
  Future<void> _waitForActiveOp() async {
    final op = _activeOp;
    if (op == null) return;
    try {
      await op.timeout(const Duration(seconds: 4));
    } catch (_) {}
  }

  Future<int> _fetchCurrentRemoteRevision(
    LiveBroadcastConfig cfg,
    String syncKey,
  ) async {
    try {
      final encodedKey = Uri.encodeQueryComponent(syncKey);
      final uri = Uri.parse(
        '${cfg.normalizedBaseUrl}/rest/v1/device_sync_state?sync_key=eq.$encodedKey&select=revision',
      );
      final resp = await _httpClient
          .get(uri, headers: _headers(cfg))
          .timeout(_requestTimeout);
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        final rows = jsonDecode(utf8.decode(resp.bodyBytes));
        if (rows is List && rows.isNotEmpty) {
          final rev = (rows.first as Map)['revision'];
          if (rev is num) return rev.toInt();
        }
      }
    } catch (_) {}
    return 0;
  }

  /// Yerel turnuva durumunu Supabase `device_sync_state` tablosuna gönderir.
  Future<DeviceSyncActionResult> pushNow({bool force = false}) async {
    if (force) {
      _pushDebounceTimer?.cancel();
      await _waitForActiveOp();
    } else if (_activeOp != null) {
      return const DeviceSyncActionResult(
        ok: true,
        message: 'Eşzamanlama devam ediyor.',
      );
    }

    final completer = Completer<void>();
    _activeOp = completer.future;
    try {
      return await _runPush(force: force);
    } finally {
      if (!completer.isCompleted) completer.complete();
      if (identical(_activeOp, completer.future)) {
        _activeOp = null;
      }
    }
  }

  Future<DeviceSyncActionResult> _runPush({required bool force}) async {
    final cfg = _broadcast.config;
    if (!cfg.deviceSyncEnabled) {
      return const DeviceSyncActionResult(
        ok: false,
        message: 'Cihazlar arası eşzamanlama kapalı.',
      );
    }
    if (!cfg.isConfigured) {
      return const DeviceSyncActionResult(
        ok: false,
        message: 'Önce Supabase URL, Key ve Turnuva Yayın Kodunu girin.',
      );
    }
    if (!cfg.hasBroadcastSecret) {
      return const DeviceSyncActionResult(
        ok: false,
        message:
            'Güvenlik için önce "Yayın Gizli Anahtarı" alanını doldurup kaydedin.',
      );
    }
    if (_payloadBuilder == null) {
      return const DeviceSyncActionResult(
        ok: false,
        message: 'Veri kaynağı hazır değil.',
      );
    }

    statusNotifier.value = status.copyWith(
      state: DeviceSyncStateKind.syncing,
      clearError: true,
    );

    try {
      final payload = await _payloadBuilder!();
      final hash = computePayloadHash(payload);
      final syncKey = _currentSyncKey();

      if (!force && hash == _lastSyncedHash && syncKey == _lastSyncKey) {
        statusNotifier.value = status.copyWith(
          state: DeviceSyncStateKind.synced,
          localRevision: _localRevision,
          clearError: true,
        );
        return const DeviceSyncActionResult(
          ok: true,
          message: 'Veriler zaten güncel.',
        );
      }

      // Buluttaki mevcut sürümü okuyup her zaman daha büyük sürüm numarası yaz
      final currentRemoteRev = await _fetchCurrentRemoteRevision(cfg, syncKey);
      final nextRev = max(_localRevision, currentRemoteRev) + 1;
      final mode = _modeProvider?.call() ?? TournamentMode.ilBirinciligi;
      final body = <String, dynamic>{
        'sync_key': syncKey,
        'tournament_code': cfg.normalizedTournamentCode,
        'mode': mode.name,
        'revision': nextRev,
        'device_id': _deviceId,
        'device_label': _deviceLabel,
        'payload': payload,
        'payload_hash': hash,
        'sync_token': cfg.deviceSyncToken,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

      final uri = Uri.parse(
        '${cfg.normalizedBaseUrl}/rest/v1/device_sync_state?on_conflict=sync_key',
      );
      final resp = await _httpClient
          .post(
            uri,
            headers: <String, String>{
              ..._headers(cfg),
              'Prefer': 'resolution=merge-duplicates,return=minimal',
            },
            body: jsonEncode(body),
          )
          .timeout(_requestTimeout);

      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        _localRevision = nextRev;
        _lastSyncedHash = hash;
        _lastSyncKey = syncKey;
        await _saveMeta();
        statusNotifier.value = status.copyWith(
          state: DeviceSyncStateKind.synced,
          localRevision: _localRevision,
          remoteRevision: _localRevision,
          lastPushedAt: DateTime.now(),
          clearError: true,
        );
        return DeviceSyncActionResult(
          ok: true,
          message: 'Buluta gönderildi (Sürüm #$_localRevision).',
        );
      }

      if (resp.statusCode == 401 || resp.statusCode == 403) {
        final msg =
            'Eşzamanlama reddedildi (HTTP ${resp.statusCode}). Gizli anahtar diğer cihazla aynı olmayabilir veya SQL şeması eksik.';
        statusNotifier.value = status.copyWith(
          state: DeviceSyncStateKind.error,
          lastError: msg,
        );
        return DeviceSyncActionResult(ok: false, message: msg);
      }

      final msg = 'Gönderim başarısız (HTTP ${resp.statusCode}).';
      statusNotifier.value = status.copyWith(
        state: DeviceSyncStateKind.error,
        lastError: msg,
      );
      return DeviceSyncActionResult(ok: false, message: msg);
    } on TimeoutException {
      statusNotifier.value = status.copyWith(
        state: DeviceSyncStateKind.offline,
        lastError: 'Bağlantı zaman aşımına uğradı.',
      );
      return const DeviceSyncActionResult(
        ok: false,
        message: 'Bağlantı zaman aşımına uğradı.',
      );
    } on SocketException {
      statusNotifier.value = status.copyWith(
        state: DeviceSyncStateKind.offline,
        lastError: 'İnternet bağlantısı yok.',
      );
      return const DeviceSyncActionResult(
        ok: false,
        message: 'İnternet bağlantısı yok.',
      );
    } catch (e) {
      final msg = 'Eşzamanlama hatası: $e';
      statusNotifier.value = status.copyWith(
        state: DeviceSyncStateKind.error,
        lastError: msg,
      );
      return DeviceSyncActionResult(ok: false, message: msg);
    }
  }

  /// Supabase `device_sync_state` tablosunda diğer cihazdan gelen değişiklik varsa çeker ve uygular.
  Future<DeviceSyncActionResult> pullNow({bool force = false}) async {
    if (force) {
      await _waitForActiveOp();
    } else if (_activeOp != null || _applyingRemote) {
      return const DeviceSyncActionResult(
        ok: true,
        message: 'Eşzamanlama devam ediyor.',
      );
    }

    final completer = Completer<void>();
    _activeOp = completer.future;
    try {
      return await _runPull(force: force);
    } finally {
      if (!completer.isCompleted) completer.complete();
      if (identical(_activeOp, completer.future)) {
        _activeOp = null;
      }
    }
  }

  Future<DeviceSyncActionResult> _runPull({required bool force}) async {
    final cfg = _broadcast.config;
    if (!cfg.isDeviceSyncReady) {
      return const DeviceSyncActionResult(
        ok: false,
        message: 'Eşzamanlama hazır değil.',
      );
    }

    try {
      final syncKey = _currentSyncKey();
      final encodedKey = Uri.encodeQueryComponent(syncKey);

      // 1) Önce hafif meta veriyi çek
      final metaUri = Uri.parse(
        '${cfg.normalizedBaseUrl}/rest/v1/device_sync_state?sync_key=eq.$encodedKey&select=sync_key,revision,device_id,device_label,payload_hash,updated_at',
      );
      final metaResp = await _httpClient
          .get(metaUri, headers: _headers(cfg))
          .timeout(_requestTimeout);

      if (metaResp.statusCode == 401 || metaResp.statusCode == 403) {
        final msg =
            'Okuma reddedildi (HTTP ${metaResp.statusCode}). SQL şemasını ve gizli anahtarı kontrol edin.';
        statusNotifier.value = status.copyWith(
          state: DeviceSyncStateKind.error,
          lastError: msg,
        );
        return DeviceSyncActionResult(ok: false, message: msg);
      }

      if (metaResp.statusCode < 200 || metaResp.statusCode >= 300) {
        return DeviceSyncActionResult(
          ok: false,
          message: 'Kontrol başarısız (HTTP ${metaResp.statusCode}).',
        );
      }

      final rows = jsonDecode(utf8.decode(metaResp.bodyBytes));
      if (rows is! List || rows.isEmpty) {
        return const DeviceSyncActionResult(
          ok: true,
          message: 'Bulutta henüz eşzamanlama kaydı yok.',
        );
      }

      final meta = Map<String, dynamic>.from(rows.first as Map);
      final remoteRev = (meta['revision'] is num)
          ? (meta['revision'] as num).toInt()
          : 0;
      final remoteDeviceId = (meta['device_id'] ?? '').toString();
      final remoteDeviceLabel =
          (meta['device_label'] ?? 'Diğer Cihaz').toString();
      final remoteHash = (meta['payload_hash'] ?? '').toString();

      // Başka cihazdan farklı bir içerik geldiyse (veya manuel çekme istendiyse) indir
      final shouldPull = force ||
          (remoteDeviceId != _deviceId &&
              remoteHash.isNotEmpty &&
              remoteHash != _lastSyncedHash);

      if (!shouldPull) {
        statusNotifier.value = status.copyWith(
          state: DeviceSyncStateKind.synced,
          remoteRevision: remoteRev,
          localRevision: _localRevision,
          clearError: true,
        );
        return const DeviceSyncActionResult(
          ok: true,
          message: 'Cihaz zaten güncel.',
        );
      }

      // 2) Yeni sürümü indir ve uygula
      statusNotifier.value = status.copyWith(
        state: DeviceSyncStateKind.syncing,
        clearError: true,
      );

      final fullUri = Uri.parse(
        '${cfg.normalizedBaseUrl}/rest/v1/device_sync_state?sync_key=eq.$encodedKey&select=sync_key,revision,device_id,device_label,payload,payload_hash,updated_at',
      );
      final fullResp = await _httpClient
          .get(fullUri, headers: _headers(cfg))
          .timeout(_requestTimeout);

      if (fullResp.statusCode < 200 || fullResp.statusCode >= 300) {
        return DeviceSyncActionResult(
          ok: false,
          message: 'Veri indirilemedi (HTTP ${fullResp.statusCode}).',
        );
      }

      final fullRows = jsonDecode(utf8.decode(fullResp.bodyBytes));
      if (fullRows is! List || fullRows.isEmpty) {
        return const DeviceSyncActionResult(
          ok: false,
          message: 'Bulut kaydı boş.',
        );
      }

      final row = Map<String, dynamic>.from(fullRows.first as Map);
      final rawPayload = row['payload'];
      final payload = rawPayload is Map
          ? Map<String, dynamic>.from(rawPayload)
          : (rawPayload is String
              ? Map<String, dynamic>.from(jsonDecode(rawPayload) as Map)
              : null);

      if (payload == null) {
        return const DeviceSyncActionResult(
          ok: false,
          message: 'Bulut verisi okunamadı.',
        );
      }

      _applyingRemote = true;
      try {
        if (_onRemotePayload != null) {
          await _onRemotePayload!(payload, remoteDeviceLabel, remoteRev);
        }
      } finally {
        _applyingRemote = false;
      }

      _localRevision = remoteRev;
      _lastSyncedHash = remoteHash;
      _lastSyncKey = syncKey;
      await _saveMeta();

      statusNotifier.value = status.copyWith(
        state: DeviceSyncStateKind.synced,
        localRevision: _localRevision,
        remoteRevision: remoteRev,
        lastPulledAt: DateTime.now(),
        lastRemoteDevice: remoteDeviceLabel,
        clearError: true,
      );

      return DeviceSyncActionResult(
        ok: true,
        message: '$remoteDeviceLabel cihazından güncellendi (Sürüm #$remoteRev).',
      );
    } on TimeoutException {
      statusNotifier.value = status.copyWith(
        state: DeviceSyncStateKind.offline,
        lastError: 'Bağlantı zaman aşımına uğradı.',
      );
      return const DeviceSyncActionResult(
        ok: false,
        message: 'Bağlantı zaman aşımına uğradı.',
      );
    } on SocketException {
      statusNotifier.value = status.copyWith(
        state: DeviceSyncStateKind.offline,
        lastError: 'İnternet bağlantısı yok.',
      );
      return const DeviceSyncActionResult(
        ok: false,
        message: 'İnternet bağlantısı yok.',
      );
    } catch (e) {
      final msg = 'Çekme hatası: $e';
      statusNotifier.value = status.copyWith(
        state: DeviceSyncStateKind.error,
        lastError: msg,
      );
      return DeviceSyncActionResult(ok: false, message: msg);
    }
  }

  void dispose() {
    _pollTimer?.cancel();
    _pushDebounceTimer?.cancel();
    _broadcast.configNotifier.removeListener(_onConfigChanged);
    statusNotifier.dispose();
  }
}
