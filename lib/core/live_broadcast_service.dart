import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'badminton_core.dart';
import 'live_broadcast_models.dart';
import 'local_database.dart';
import 'school_sports_mode.dart';

/// Bağlantı testi sonucu.
class LiveConnectionTestResult {
  final bool ok;
  final String message;
  final int? statusCode;

  const LiveConnectionTestResult({
    required this.ok,
    required this.message,
    this.statusCode,
  });
}

/// Supabase üzerinde yayınlanmış bir turnuvanın özet kaydı (yönetim/temizleme için).
class CloudTournamentSummary {
  final String tournamentCode;
  final String tournamentName;
  final String eventDate;
  final int categoryCount;
  final DateTime? updatedAt;

  const CloudTournamentSummary({
    required this.tournamentCode,
    required this.tournamentName,
    required this.eventDate,
    required this.categoryCount,
    this.updatedAt,
  });
}

/// Yerel SQLite öncelikli (offline-first) Supabase Canlı Yayın Servisi.
///
/// Çalışma prensibi:
/// 1. Maç skorları veya grup tabloları değiştiğinde veri ÖNCE yerel SQLite
///    veritabanına (`tournaments`, `matches_live`, `group_standings_live`)
///    ve `cloud_sync_queue` kuyruğuna kaydedilir.
/// 2. İnternet yoksa veya Supabase erişilemezse hata fırlatmaz; uygulama
///    kesintisiz çalışmaya devam eder ve durum `offlinePending` olarak görünür.
/// 3. Arka plan zamanlayıcısı bağlantı geri geldiğinde kuyruktaki tüm güncel
///    kategorileri Supabase'e (`live_tournaments`, `live_matches`,
///    `live_group_standings`) otomatik olarak aktarır.
class LiveBroadcastService {
  static const String _kvConfigKey = 'live_broadcast_config';
  static const int _upsertBatchSize = 200;

  static final LiveBroadcastService instance = LiveBroadcastService();

  final LocalDatabase _db;
  final http.Client _httpClient;
  final bool _ownsClient;
  final Duration _debounceDuration;
  final Duration _requestTimeout;
  final Future<bool> Function()? _connectivityProbe;

  final ValueNotifier<LiveSyncStatus> statusNotifier =
      ValueNotifier<LiveSyncStatus>(const LiveSyncStatus());
  final ValueNotifier<LiveBroadcastConfig> configNotifier =
      ValueNotifier<LiveBroadcastConfig>(const LiveBroadcastConfig());

  bool _initialized = false;
  bool _disposed = false;
  bool _flushing = false;
  bool _flushRequestedAgain = false;
  Timer? _debounceTimer;
  Timer? _retryTimer;

  LiveBroadcastService({
    LocalDatabase? localDb,
    http.Client? httpClient,
    Duration debounceDuration = const Duration(milliseconds: 650),
    Duration requestTimeout = const Duration(seconds: 9),
    Future<bool> Function()? connectivityProbe,
  })  : _db = localDb ?? LocalDatabase.instance,
        _httpClient = httpClient ?? http.Client(),
        _ownsClient = httpClient == null,
        _debounceDuration = debounceDuration,
        _requestTimeout = requestTimeout,
        _connectivityProbe = connectivityProbe;

  LiveBroadcastConfig get config => configNotifier.value;
  LiveSyncStatus get status => statusNotifier.value;

  static bool get _isFlutterTestEnv {
    try {
      return Platform.environment.containsKey('FLUTTER_TEST');
    } catch (_) {
      return false;
    }
  }

  /// Servisi başlatır, yerel SQLite veritabanını açar, kayıtlı canlı yayın
  /// ayarlarını okur ve varsa bekleyen çevrimdışı kayıtları arka planda gönderir.
  Future<void> init({bool enableBackgroundTimer = true}) async {
    if (_initialized || _disposed) return;
    _initialized = true;

    final opened = await _db.database();
    final sqliteReady = opened != null;

    LiveBroadcastConfig loadedConfig = const LiveBroadcastConfig();
    try {
      final raw = await _db.getKvJson(_kvConfigKey);
      if (raw != null) {
        loadedConfig = LiveBroadcastConfig.fromJson(raw);
      }
    } catch (_) {}

    configNotifier.value = loadedConfig;
    await _refreshStatusFromDb(sqliteReady: sqliteReady);

    if (enableBackgroundTimer && !_isFlutterTestEnv) {
      _restartRetryTimer();
    }

    if (loadedConfig.enabled &&
        loadedConfig.isConfigured &&
        status.pendingCount > 0) {
      unawaited(flushPending());
    }
  }

  /// Canlı yayın ayarlarını yerel SQLite'a kaydeder ve arka plan döngüsünü günceller.
  Future<void> updateConfig(
    LiveBroadcastConfig next, {
    bool triggerSyncIfEnabled = true,
  }) async {
    if (_disposed) return;
    final previous = configNotifier.value;
    configNotifier.value = next;

    try {
      await _db.setKvJson(_kvConfigKey, next.toJson());
    } catch (_) {}

    final targetChanged =
        previous.normalizedBaseUrl != next.normalizedBaseUrl ||
            previous.normalizedTournamentCode != next.normalizedTournamentCode;
    if (targetChanged) {
      try {
        await _db.clearSyncQueue();
      } catch (_) {}
    }

    await _refreshStatusFromDb(sqliteReady: _db.isReady);
    if (!_isFlutterTestEnv) {
      _restartRetryTimer();
    }

    if (triggerSyncIfEnabled &&
        next.enabled &&
        next.isConfigured &&
        status.pendingCount > 0) {
      unawaited(flushPending());
    }
  }

  /// Bir kategoride maç skoru, fikstür veya grup tablosu değiştiğinde çağrılır.
  ///
  /// Önce güncel anlık görüntüyü yerel SQLite `cloud_sync_queue` tablosuna yazar,
  /// ardından canlı yayın etkinse debounced arka plan gönderimi başlatır.
  /// İnternet yoksa asla hata fırlatmaz.
  Future<void> notifyCategoryChanged({
    required Tournament tournament,
    required TournamentMode mode,
    bool forceQueue = false,
    bool immediateFlush = false,
  }) async {
    if (_disposed) return;
    final now = DateTime.now();
    final cfg = configNotifier.value;

    if (!cfg.enabled) {
      _emitStatus(
        status.copyWith(
          state: LiveSyncConnectionState.disabled,
          lastLocalSavedAt: now,
          sqliteReady: _db.isReady,
          clearLastError: true,
        ),
      );
      return;
    }

    if (!cfg.isConfigured) {
      _emitStatus(
        status.copyWith(
          state: LiveSyncConnectionState.unconfigured,
          lastLocalSavedAt: now,
          sqliteReady: _db.isReady,
        ),
      );
      return;
    }

    try {
      final snapshot = LiveBroadcastPayloadBuilder.build(
        tournament: tournament,
        mode: mode,
        tournamentCode: cfg.normalizedTournamentCode,
      );

      final queued = await _db.enqueueSyncSnapshot(snapshot, force: forceQueue);
      final pending = await _db.countPendingSyncItems();

      _emitStatus(
        status.copyWith(
          pendingCount: pending,
          lastLocalSavedAt: now,
          sqliteReady: _db.isReady,
          lastBroadcastKey: snapshot.broadcastKey,
          state: pending > 0
              ? (status.state == LiveSyncConnectionState.offlinePending
                  ? LiveSyncConnectionState.offlinePending
                  : LiveSyncConnectionState.syncing)
              : LiveSyncConnectionState.online,
        ),
      );

      if (queued || pending > 0) {
        if (immediateFlush) {
          await flushPending();
        } else if (cfg.autoSync) {
          _scheduleDebouncedFlush();
        }
      }
    } catch (_) {
      // Yerel akışı asla kesintiye uğratma
    }
  }

  /// Aktif moddaki tüm kategorileri kuyruğa alır ve anında buluta aktarır.
  Future<void> publishAllCategories({
    required Map<String, Tournament> categoriesMap,
    required TournamentMode mode,
    bool force = true,
  }) async {
    if (_disposed) return;
    final cfg = configNotifier.value;
    if (!cfg.enabled || !cfg.isConfigured) {
      await _refreshStatusFromDb(sqliteReady: _db.isReady);
      return;
    }

    final activeBroadcastKeys = <String>{};
    for (final t in categoriesMap.values) {
      try {
        final snapshot = LiveBroadcastPayloadBuilder.build(
          tournament: t,
          mode: mode,
          tournamentCode: cfg.normalizedTournamentCode,
        );
        activeBroadcastKeys.add(snapshot.broadcastKey);
        await _db.enqueueSyncSnapshot(snapshot, force: force);
      } catch (_) {}
    }

    final flushedOk = await flushPending();
    if (flushedOk && activeBroadcastKeys.isNotEmpty) {
      await _pruneStaleCloudCategories(
        cfg: cfg,
        tournamentCode: cfg.normalizedTournamentCode,
        activeBroadcastKeys: activeBroadcastKeys,
      );
    }
  }

  /// Aynı [tournamentCode] altında bulutta kalmış ancak güncel gönderilen
  /// [activeBroadcastKeys] listesinde yer almayan eski/fazla kategori satırlarını
  /// (örneğin önceki turnuva modundan kalan OKUL SPORLARI kategorilerini) temizler.
  Future<void> _pruneStaleCloudCategories({
    required LiveBroadcastConfig cfg,
    required String tournamentCode,
    required Set<String> activeBroadcastKeys,
  }) async {
    final cleanCode = tournamentCode.trim();
    if (cleanCode.isEmpty || activeBroadcastKeys.isEmpty) return;

    try {
      final base = cfg.normalizedBaseUrl;
      final headers = _supabaseHeaders(cfg);
      final encCode = Uri.encodeQueryComponent(cleanCode);
      final listUri = Uri.parse(
        '$base/rest/v1/live_tournaments?select=broadcast_key&tournament_code=eq.$encCode',
      );
      final listResp = await _httpClient
          .get(listUri, headers: headers)
          .timeout(_requestTimeout);
      if (listResp.statusCode < 200 || listResp.statusCode >= 300) return;

      final decoded = jsonDecode(listResp.body);
      if (decoded is! List) return;

      for (final item in decoded) {
        if (item is! Map) continue;
        final existingKey = (item['broadcast_key'] ?? '').toString().trim();
        if (existingKey.isEmpty || activeBroadcastKeys.contains(existingKey)) {
          continue;
        }
        final encKey = Uri.encodeQueryComponent(existingKey);
        final delUri = Uri.parse(
          '$base/rest/v1/live_tournaments?broadcast_key=eq.$encKey',
        );
        await _httpClient
            .delete(delUri, headers: headers)
            .timeout(_requestTimeout);
      }
    } catch (_) {
      // Budama sırasında ağ hatası olursa yerel/ana gönderim akışını bozma
    }
  }

  void _scheduleDebouncedFlush() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(_debounceDuration, () {
      if (!_disposed) {
        unawaited(flushPending());
      }
    });
  }

  void _restartRetryTimer() {
    _retryTimer?.cancel();
    _retryTimer = null;
    final cfg = configNotifier.value;
    if (!cfg.enabled || !cfg.isConfigured) return;

    final interval = Duration(seconds: cfg.retryIntervalSeconds.clamp(5, 120));
    _retryTimer = Timer.periodic(interval, (_) {
      if (_disposed) return;
      unawaited(_periodicCheckAndFlush());
    });
  }

  Future<void> _periodicCheckAndFlush() async {
    if (_disposed || _flushing) return;
    final cfg = configNotifier.value;
    if (!cfg.enabled || !cfg.isConfigured) return;

    final pending = await _db.countPendingSyncItems();
    if (pending <= 0) {
      if (status.state != LiveSyncConnectionState.online) {
        await _refreshStatusFromDb(sqliteReady: _db.isReady);
      }
      return;
    }

    await flushPending();
  }

  /// SQLite `cloud_sync_queue` kuyruğundaki tüm bekleyen maç skorlarını ve
  /// grup tablolarını Supabase'e gönderir. İnternet yoksa sessizce bekler.
  Future<bool> flushPending() async {
    if (_disposed) return false;
    final cfg = configNotifier.value;
    if (!cfg.enabled) {
      await _refreshStatusFromDb(sqliteReady: _db.isReady);
      return false;
    }
    if (!cfg.isConfigured) {
      _emitStatus(
        status.copyWith(
          state: LiveSyncConnectionState.unconfigured,
          sqliteReady: _db.isReady,
        ),
      );
      return false;
    }

    if (_flushing) {
      _flushRequestedAgain = true;
      return false;
    }

    _flushing = true;
    bool allSucceeded = true;

    try {
      do {
        _flushRequestedAgain = false;
        final items = await _db.getPendingSyncItems(limit: 30);
        if (items.isEmpty) {
          final lastSynced = await _db.getLastSyncedAt();
          _emitStatus(
            status.copyWith(
              state: LiveSyncConnectionState.online,
              pendingCount: 0,
              lastSyncedAt: lastSynced,
              sqliteReady: _db.isReady,
              clearLastError: true,
            ),
          );
          break;
        }

        _emitStatus(
          status.copyWith(
            state: LiveSyncConnectionState.syncing,
            pendingCount: items.length,
            sqliteReady: _db.isReady,
          ),
        );

        // Opsiyonel ağ erişilebilirlik kontrolü (test veya çevrimdışı hızlı çıkış)
        final probe = _connectivityProbe;
        if (probe != null) {
          final reachable = await probe();
          if (!reachable) {
            for (final item in items) {
              await _db.markSyncFailure(
                syncKey: item.syncKey,
                errorMessage: 'İnternet bağlantısı yok — bağlantı gelince otomatik gönderilecek',
                isOffline: true,
              );
            }
            _emitStatus(
              status.copyWith(
                state: LiveSyncConnectionState.offlinePending,
                pendingCount: items.length,
                lastError: 'İnternet bağlantısı yok — veriler yerel SQLite veritabanında güvende.',
                sqliteReady: _db.isReady,
              ),
            );
            allSucceeded = false;
            break;
          }
        }

        for (final item in items) {
          try {
            final decoded = jsonDecode(item.payloadJson) as Map<String, dynamic>;
            final snapshot = LiveCategorySnapshot.fromQueuePayload(decoded);

            await _uploadSnapshotToSupabase(snapshot, cfg);

            await _db.markSyncSuccess(
              syncKey: item.syncKey,
              payloadHash: item.payloadHash,
            );

            final remaining = await _db.countPendingSyncItems();
            _emitStatus(
              status.copyWith(
                state: remaining == 0
                    ? LiveSyncConnectionState.online
                    : LiveSyncConnectionState.syncing,
                pendingCount: remaining,
                lastSyncedAt: DateTime.now(),
                lastBroadcastKey: snapshot.broadcastKey,
                sqliteReady: _db.isReady,
                clearLastError: true,
              ),
            );
          } catch (e) {
            allSucceeded = false;
            final offline = isLikelyOfflineError(e);
            final errText = _friendlyErrorMessage(e, offline: offline);

            await _db.markSyncFailure(
              syncKey: item.syncKey,
              errorMessage: errText,
              isOffline: offline,
            );

            final remaining = await _db.countPendingSyncItems();
            _emitStatus(
              status.copyWith(
                state: offline
                    ? LiveSyncConnectionState.offlinePending
                    : LiveSyncConnectionState.errorPending,
                pendingCount: remaining,
                lastError: errText,
                sqliteReady: _db.isReady,
              ),
            );

            // İnternet kesikse veya yayın gizli anahtarı uyuşmuyorsa kuyruktaki
            // diğer öğeleri gereksiz yere deneme.
            if (offline || e is _BroadcastSecretMismatchException) {
              _flushRequestedAgain = false;
              break;
            }
          }
        }
      } while (_flushRequestedAgain && !_disposed);
    } finally {
      _flushing = false;
    }

    return allSucceeded;
  }

  /// Mevcut turnuvanın Supabase üzerindeki `broadcast_secret_hash` değerini
  /// tek tıkla günceller (şifre ekleme, değiştirme veya tamamen kaldırma).
  ///
  /// Buluttaki yayın zaten bir gizli anahtarla korunuyorsa yalnızca
  /// [previousSecret] veya [nextConfig.broadcastSecret] bu anahtarla
  /// eşleştiğinde güncellemeye izin verilir; aksi halde üzerine yazma engellenir.
  Future<LiveConnectionTestResult> syncTournamentSecret({
    required LiveBroadcastConfig nextConfig,
    String? previousSecret,
  }) async {
    final slug = nextConfig.normalizedTournamentCode;
    if (!nextConfig.hasValidUrl ||
        nextConfig.supabaseAnonKey.trim().isEmpty ||
        slug.isEmpty) {
      return const LiveConnectionTestResult(
        ok: true,
        message: 'Bulut bağlantısı yapılandırılmadığı için yalnızca yerel ayar kaydedildi.',
      );
    }

    try {
      final prevClean = (previousSecret ?? '').trim();
      final prevHash = BroadcastSecretHasher.sha256Hex(prevClean).toLowerCase();
      final nextHash = nextConfig.broadcastSecretHash.toLowerCase();

      final base = nextConfig.normalizedBaseUrl;
      final encCode = Uri.encodeQueryComponent(slug);
      final checkUri = Uri.parse(
        '$base/rest/v1/live_tournaments'
        '?select=broadcast_key,broadcast_secret_hash'
        '&tournament_code=eq.$encCode',
      );
      final checkResp = await _httpClient
          .get(checkUri, headers: _supabaseHeaders(nextConfig))
          .timeout(_requestTimeout);

      if (checkResp.statusCode == 400 &&
          (checkResp.body.contains('broadcast_secret_hash') ||
              checkResp.body.contains('42703') ||
              checkResp.body.contains('PGRST204'))) {
        if (nextHash.isEmpty) {
          return const LiveConnectionTestResult(
            ok: true,
            message: 'Ayar kaydedildi (yayın herkese açık).',
          );
        }
        return const LiveConnectionTestResult(
          ok: false,
          statusCode: 400,
          message:
              'Supabase tablosunda "broadcast_secret_hash" sütunu bulunamadı. '
              'Dinamik şifre koruması için "SQL Tablo Şemasını Kopyala" ile güncel '
              'SQL şemasını Supabase SQL Editor içinde bir kez çalıştırın.',
        );
      }

      _assertHttpSuccess(checkResp, 'live_tournaments_secret_check');

      final body = checkResp.body.trim();
      final decoded = body.isEmpty ? const <dynamic>[] : jsonDecode(body);
      if (decoded is! List || decoded.isEmpty) {
        return LiveConnectionTestResult(
          ok: true,
          message: nextHash.isEmpty
              ? 'Yayın gizli anahtarı kaldırıldı.'
              : 'Yayın gizli anahtarı kaydedildi; ilk gönderimde buluta uygulanacak.',
        );
      }

      String existingHash = '';
      for (final item in decoded) {
        if (item is! Map) continue;
        final h =
            (item['broadcast_secret_hash'] ?? '').toString().trim().toLowerCase();
        if (h.isNotEmpty) {
          existingHash = h;
          break;
        }
      }

      if (existingHash == nextHash) {
        return LiveConnectionTestResult(
          ok: true,
          message: nextHash.isEmpty
              ? 'Yayın herkese açık durumda.'
              : 'Yayın gizli anahtarı bulutla zaten senkron.',
        );
      }

      // Bulutta mevcut bir gizli anahtar varsa, çağıranın mevcut anahtarı bildiğini doğrula
      String authSecretForPatch = nextConfig.broadcastSecret;
      if (existingHash.isNotEmpty) {
        if (prevHash.isNotEmpty && prevHash == existingHash) {
          authSecretForPatch = prevClean;
        } else {
          return LiveConnectionTestResult(
            ok: false,
            statusCode: 403,
            message:
                'Buluttaki "$slug" yayını farklı bir gizli anahtarla korunuyor. '
                'Şifreyi değiştirmek veya kaldırmak için önce mevcut geçerli anahtarla oturum açık olmalıdır.',
          );
        }
      }

      final patchUri = Uri.parse(
        '$base/rest/v1/live_tournaments?tournament_code=eq.$encCode',
      );
      final patchResp = await _httpClient
          .patch(
            patchUri,
            headers: _supabaseHeaders(
              nextConfig,
              authSecretOverride: authSecretForPatch,
            ),
            body: jsonEncode(<String, dynamic>{
              'broadcast_secret_hash': nextHash,
            }),
          )
          .timeout(_requestTimeout);
      _assertHttpSuccess(patchResp, 'live_tournaments_secret_update');

      return LiveConnectionTestResult(
        ok: true,
        statusCode: patchResp.statusCode,
        message: nextHash.isEmpty
            ? 'Yayın gizli anahtarı kaldırıldı — izleyici sayfası anında herkese açık hale geldi!'
            : 'Yayın gizli anahtarı Supabase üzerinde güncellendi — izleyicilerden anında yeni anahtar istenecek!',
      );
    } catch (e) {
      final offline = isLikelyOfflineError(e);
      return LiveConnectionTestResult(
        ok: false,
        message: _friendlyErrorMessage(e, offline: offline),
      );
    }
  }

  /// Supabase URL, API anahtarı ve tablo şemasının hazır olup olmadığını test eder.
  Future<LiveConnectionTestResult> testConnection(LiveBroadcastConfig cfg) async {
    if (!cfg.hasValidUrl) {
      return const LiveConnectionTestResult(
        ok: false,
        message: 'Geçerli bir Supabase Proje URL adresi girin (örn. https://xxxx.supabase.co).',
      );
    }
    if (cfg.supabaseAnonKey.trim().isEmpty) {
      return const LiveConnectionTestResult(
        ok: false,
        message: 'Supabase Anon / Publishable API anahtarını girin.',
      );
    }

    try {
      final uri = Uri.parse(
        '${cfg.normalizedBaseUrl}/rest/v1/live_tournaments?select=broadcast_key&limit=1',
      );
      final resp = await _httpClient
          .get(uri, headers: _supabaseHeaders(cfg))
          .timeout(_requestTimeout);

      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        // Turnuva kodu girilmişse mevcut bulut yayınının gizli anahtarını da doğrula
        final slug = cfg.normalizedTournamentCode;
        if (slug.isNotEmpty) {
          try {
            await _verifyTournamentWriteSecret(
              cfg: cfg,
              tournamentCode: slug,
            );
          } on _BroadcastSecretMismatchException catch (secErr) {
            return LiveConnectionTestResult(
              ok: false,
              statusCode: 403,
              message: secErr.message,
            );
          }
        }
        return LiveConnectionTestResult(
          ok: true,
          statusCode: resp.statusCode,
          message: cfg.hasBroadcastSecret
              ? 'Bağlantı başarılı! Supabase canlı yayın tabloları ve gizli anahtar doğrulaması hazır.'
              : 'Bağlantı başarılı! Supabase canlı yayın tabloları hazır.',
        );
      }

      if (resp.statusCode == 401 || resp.statusCode == 403) {
        final detail = _shorten(resp.body);
        return LiveConnectionTestResult(
          ok: false,
          statusCode: resp.statusCode,
          message: detail.isNotEmpty
              ? 'API anahtarı veya RLS yetkisi reddedildi (HTTP ${resp.statusCode}): $detail'
              : 'API anahtarı veya RLS yetkisi reddedildi (HTTP ${resp.statusCode}).',
        );
      }

      if (resp.statusCode == 404 || resp.body.contains('42P01') || resp.body.contains('PGRST205')) {
        return LiveConnectionTestResult(
          ok: false,
          statusCode: resp.statusCode,
          message:
              'Supabase sunucusuna ulaşıldı ancak canlı yayın tabloları bulunamadı. '
              'SQL şemasını kopyalayıp Supabase SQL Editor üzerinde çalıştırın.',
        );
      }

      return LiveConnectionTestResult(
        ok: false,
        statusCode: resp.statusCode,
        message: 'Supabase yanıt hatası (HTTP ${resp.statusCode}): ${_shorten(resp.body)}',
      );
    } catch (e) {
      final offline = isLikelyOfflineError(e);
      return LiveConnectionTestResult(
        ok: false,
        message: _friendlyErrorMessage(e, offline: offline),
      );
    }
  }

  /// Supabase üzerindeki tüm yayınlanmış turnuvaları kod bazında gruplayarak listeler.
  Future<List<CloudTournamentSummary>> fetchCloudTournaments(
    LiveBroadcastConfig cfg,
  ) async {
    if (!cfg.hasValidUrl || cfg.supabaseAnonKey.trim().isEmpty) {
      return const [];
    }
    final uri = Uri.parse(
      '${cfg.normalizedBaseUrl}/rest/v1/live_tournaments'
      '?select=tournament_code,tournament_name,event_date,category,updated_at'
      '&order=updated_at.desc',
    );
    final resp = await _httpClient
        .get(uri, headers: _supabaseHeaders(cfg))
        .timeout(_requestTimeout);
    _assertHttpSuccess(resp, 'live_tournaments_list');

    final decoded = jsonDecode(resp.body);
    if (decoded is! List) return const [];

    final grouped = <String, _CloudGroupAcc>{};
    for (final item in decoded) {
      if (item is! Map) continue;
      final code = (item['tournament_code'] ?? '').toString().trim();
      if (code.isEmpty) continue;
      final name = (item['tournament_name'] ?? '').toString().trim();
      final date = (item['event_date'] ?? '').toString().trim();
      final updatedRaw = (item['updated_at'] ?? '').toString().trim();
      final updatedAt = DateTime.tryParse(updatedRaw)?.toLocal();

      final acc = grouped.putIfAbsent(
        code,
        () => _CloudGroupAcc(
          code: code,
          name: name.isNotEmpty ? name : code,
          date: date,
          updatedAt: updatedAt,
        ),
      );
      acc.categoryCount++;
      if (acc.date.isEmpty && date.isNotEmpty) {
        acc.date = date;
      }
      if (updatedAt != null &&
          (acc.updatedAt == null || updatedAt.isAfter(acc.updatedAt!))) {
        acc.updatedAt = updatedAt;
      }
    }

    return grouped.values
        .map(
          (g) => CloudTournamentSummary(
            tournamentCode: g.code,
            tournamentName: g.name,
            eventDate: g.date,
            categoryCount: g.categoryCount,
            updatedAt: g.updatedAt,
          ),
        )
        .toList();
  }

  /// Belirtilen [tournamentCode] değerine ait tüm canlı yayın kayıtlarını
  /// Supabase'den (`live_tournaments`, cascade ile `live_matches` ve
  /// `live_group_standings`) siler.
  Future<LiveConnectionTestResult> deleteCloudTournament({
    required LiveBroadcastConfig cfg,
    required String tournamentCode,
  }) async {
    final cleanCode = tournamentCode.trim();
    if (!cfg.hasValidUrl || cfg.supabaseAnonKey.trim().isEmpty) {
      return const LiveConnectionTestResult(
        ok: false,
        message: 'Önce geçerli Supabase URL ve API anahtarını girin.',
      );
    }
    if (cleanCode.isEmpty) {
      return const LiveConnectionTestResult(
        ok: false,
        message: 'Silinecek turnuva yayın kodu boş olamaz.',
      );
    }

    try {
      await _verifyTournamentWriteSecret(
        cfg: cfg,
        tournamentCode: cleanCode,
      );

      final enc = Uri.encodeQueryComponent(cleanCode);
      final uri = Uri.parse(
        '${cfg.normalizedBaseUrl}/rest/v1/live_tournaments?tournament_code=eq.$enc',
      );
      final resp = await _httpClient
          .delete(uri, headers: _supabaseHeaders(cfg))
          .timeout(_requestTimeout);
      _assertHttpSuccess(resp, 'live_tournaments_delete');

      // Aynı koda ait yerel kuyruk kaydı varsa temizle
      if (configNotifier.value.normalizedTournamentCode == cleanCode) {
        await _db.clearSyncQueue();
        await _refreshStatusFromDb(sqliteReady: _db.isReady);
      }

      return LiveConnectionTestResult(
        ok: true,
        statusCode: resp.statusCode,
        message: '"$cleanCode" yayını Supabase veritabanından temizlendi.',
      );
    } catch (e) {
      final offline = isLikelyOfflineError(e);
      return LiveConnectionTestResult(
        ok: false,
        message: _friendlyErrorMessage(e, offline: offline),
      );
    }
  }

  /// Bulutta aynı [tournamentCode] için kayıtlı bir yayın varsa
  /// `broadcast_secret_hash` değerini yerel ayarla karşılaştırır.
  ///
  /// Dönen `bool`, Supabase `live_tournaments` tablosunda `broadcast_secret_hash`
  /// sütununun mevcut olup olmadığını belirtir (eski kurulumlarla geriye dönük uyum).
  Future<bool> _verifyTournamentWriteSecret({
    required LiveBroadcastConfig cfg,
    required String tournamentCode,
  }) async {
    final cleanCode = tournamentCode.trim();
    if (cleanCode.isEmpty) return true;

    final base = cfg.normalizedBaseUrl;
    final encCode = Uri.encodeQueryComponent(cleanCode);
    final checkUri = Uri.parse(
      '$base/rest/v1/live_tournaments'
      '?select=broadcast_key,broadcast_secret_hash'
      '&tournament_code=eq.$encCode',
    );
    final resp = await _httpClient
        .get(checkUri, headers: _supabaseHeaders(cfg))
        .timeout(_requestTimeout);

    if (resp.statusCode == 400 &&
        (resp.body.contains('broadcast_secret_hash') ||
            resp.body.contains('42703') ||
            resp.body.contains('PGRST204'))) {
      if (cfg.hasBroadcastSecret) {
        throw const _BroadcastSecretMismatchException(
          'Supabase tablosunda "broadcast_secret_hash" sütunu bulunamadı. '
          'Gizli anahtar koruması için "SQL Tablo Şemasını Kopyala" butonuna basıp '
          'güncel SQL şemasını Supabase SQL Editor içinde çalıştırın.',
        );
      }
      return false;
    }

    _assertHttpSuccess(resp, 'live_tournaments_secret_check');

    final body = resp.body.trim();
    if (body.isEmpty) return true;

    final decoded = jsonDecode(body);
    if (decoded is! List) return true;

    final localHash = cfg.broadcastSecretHash.toLowerCase();
    for (final item in decoded) {
      if (item is! Map) continue;
      final existingHash =
          (item['broadcast_secret_hash'] ?? '').toString().trim().toLowerCase();
      if (existingHash.isEmpty) continue;

      if (localHash.isEmpty) {
        throw _BroadcastSecretMismatchException(
          'Bu turnuva yayını ("$cleanCode") gizli anahtar ile korunuyor. '
          'Üzerine yazabilmek için doğru "Yayın Gizli Anahtarı" değerini girin.',
        );
      }
      if (localHash != existingHash) {
        throw _BroadcastSecretMismatchException(
          'Yayın Gizli Anahtarı uyuşmuyor! Buluttaki mevcut "$cleanCode" yayını '
          'farklı bir gizli anahtarla korunuyor; üzerine yazma engellendi.',
        );
      }
    }

    return true;
  }

  /// Supabase'e 3 tabloyu (live_tournaments, live_matches, live_group_standings)
  /// PostgREST upsert + eski satır temizliği ile yazar.
  Future<void> _uploadSnapshotToSupabase(
    LiveCategorySnapshot snapshot,
    LiveBroadcastConfig cfg,
  ) async {
    final base = cfg.normalizedBaseUrl;
    final upsertHeaders = _supabaseHeaders(cfg, upsert: true);
    final plainHeaders = _supabaseHeaders(cfg);
    final encodedKey = Uri.encodeQueryComponent(snapshot.broadcastKey);

    // 0) Buluttaki mevcut yayın farklı bir gizli anahtarla korunuyorsa yazmayı engelle
    final hasSecretColumn = await _verifyTournamentWriteSecret(
      cfg: cfg,
      tournamentCode: snapshot.tournamentCode,
    );

    final tournamentPayload = Map<String, dynamic>.from(snapshot.tournamentRow);
    if (hasSecretColumn) {
      tournamentPayload['broadcast_secret_hash'] = cfg.broadcastSecretHash;
    }

    // 1) Kategori özet ve anlık görüntü satırı (live_tournaments)
    final tournamentUri = Uri.parse(
      '$base/rest/v1/live_tournaments?on_conflict=broadcast_key',
    );
    final tResp = await _httpClient
        .post(
          tournamentUri,
          headers: upsertHeaders,
          body: jsonEncode([tournamentPayload]),
        )
        .timeout(_requestTimeout);
    _assertHttpSuccess(tResp, 'live_tournaments');

    // 2) Normalize edilmiş maç skorları (live_matches)
    if (snapshot.matchRows.isNotEmpty) {
      final matchUri = Uri.parse(
        '$base/rest/v1/live_matches?on_conflict=match_id',
      );
      for (int i = 0; i < snapshot.matchRows.length; i += _upsertBatchSize) {
        final end = (i + _upsertBatchSize < snapshot.matchRows.length)
            ? i + _upsertBatchSize
            : snapshot.matchRows.length;
        final batch = snapshot.matchRows.sublist(i, end);
        final mResp = await _httpClient
            .post(
              matchUri,
              headers: upsertHeaders,
              body: jsonEncode(batch),
            )
            .timeout(_requestTimeout);
        _assertHttpSuccess(mResp, 'live_matches');
      }

      // Fikstür küçüldüyse fazla eski maç satırlarını temizle
      final maxMatchNo = snapshot.matchRows
          .map((r) => (r['match_no'] as num?)?.toInt() ?? 0)
          .fold<int>(0, (prev, el) => el > prev ? el : prev);
      final pruneMatchesUri = Uri.parse(
        '$base/rest/v1/live_matches?broadcast_key=eq.$encodedKey&match_no=gt.$maxMatchNo',
      );
      final pmResp = await _httpClient
          .delete(pruneMatchesUri, headers: plainHeaders)
          .timeout(_requestTimeout);
      _assertHttpSuccess(pmResp, 'live_matches_prune');
    } else {
      final clearMatchesUri = Uri.parse(
        '$base/rest/v1/live_matches?broadcast_key=eq.$encodedKey',
      );
      final cmResp = await _httpClient
          .delete(clearMatchesUri, headers: plainHeaders)
          .timeout(_requestTimeout);
      _assertHttpSuccess(cmResp, 'live_matches_clear');
    }

    // 3) Normalize edilmiş grup puan tabloları (live_group_standings)
    if (snapshot.standingRows.isNotEmpty) {
      final standingUri = Uri.parse(
        '$base/rest/v1/live_group_standings?on_conflict=standing_id',
      );
      for (int i = 0; i < snapshot.standingRows.length; i += _upsertBatchSize) {
        final end = (i + _upsertBatchSize < snapshot.standingRows.length)
            ? i + _upsertBatchSize
            : snapshot.standingRows.length;
        final batch = snapshot.standingRows.sublist(i, end);
        final sResp = await _httpClient
            .post(
              standingUri,
              headers: upsertHeaders,
              body: jsonEncode(batch),
            )
            .timeout(_requestTimeout);
        _assertHttpSuccess(sResp, 'live_group_standings');
      }

      // Grup sayısı veya grup boyutu küçüldüyse eski kura satırlarını temizle
      final activeKuras = snapshot.standingRows
          .map((r) => (r['kura'] ?? '').toString().trim())
          .where((k) => RegExp(r'^[A-Za-z0-9_]+$').hasMatch(k))
          .toSet()
          .toList();
      if (activeKuras.isNotEmpty) {
        final inClause = activeKuras.join(',');
        final pruneStandingsUri = Uri.parse(
          '$base/rest/v1/live_group_standings?broadcast_key=eq.$encodedKey&kura=not.in.($inClause)',
        );
        final psResp = await _httpClient
            .delete(pruneStandingsUri, headers: plainHeaders)
            .timeout(_requestTimeout);
        _assertHttpSuccess(psResp, 'live_group_standings_prune');
      }
    } else {
      // Direkt eleme moduna geçildiyse grup puan tablosu satırlarını temizle
      final clearStandingsUri = Uri.parse(
        '$base/rest/v1/live_group_standings?broadcast_key=eq.$encodedKey',
      );
      final csResp = await _httpClient
          .delete(clearStandingsUri, headers: plainHeaders)
          .timeout(_requestTimeout);
      _assertHttpSuccess(csResp, 'live_group_standings_clear');
    }
  }

  static bool _isLegacyJwtKey(String key) {
    final trimmed = key.trim();
    if (trimmed.isEmpty) return false;
    if (trimmed.startsWith('sb_publishable_') ||
        trimmed.startsWith('sb_secret_')) {
      return false;
    }
    return trimmed.split('.').length == 3;
  }

  Map<String, String> _supabaseHeaders(
    LiveBroadcastConfig cfg, {
    bool upsert = false,
    String? authSecretOverride,
  }) {
    final key = cfg.supabaseAnonKey.trim();
    final secret = (authSecretOverride ?? cfg.broadcastSecret).trim();
    final secretHash = BroadcastSecretHasher.sha256Hex(secret);
    final isJwt = _isLegacyJwtKey(key);
    return <String, String>{
      'apikey': key,
      // Yeni nesil `sb_publishable_...` / `sb_secret_...` anahtarları JWT değildir;
      // bunları Authorization: Bearer ile göndermek PostgREST'te HTTP 401 verir.
      if (isJwt) HttpHeaders.authorizationHeader: 'Bearer $key',
      HttpHeaders.acceptHeader: 'application/json',
      HttpHeaders.contentTypeHeader: 'application/json; charset=UTF-8',
      if (upsert) 'Prefer': 'resolution=merge-duplicates,return=minimal',
      if (secret.isNotEmpty) 'x-broadcast-secret': secret,
      if (secretHash.isNotEmpty) 'x-broadcast-secret-hash': secretHash,
    };
  }

  void _assertHttpSuccess(http.Response response, String tableLabel) {
    if (response.statusCode >= 200 && response.statusCode < 300) return;
    throw _SupabaseHttpException(
      statusCode: response.statusCode,
      table: tableLabel,
      body: response.body,
    );
  }

  Future<void> _refreshStatusFromDb({required bool sqliteReady}) async {
    final cfg = configNotifier.value;
    final pending = await _db.countPendingSyncItems();
    final lastSynced = await _db.getLastSyncedAt();

    final LiveSyncConnectionState state;
    if (!cfg.enabled) {
      state = LiveSyncConnectionState.disabled;
    } else if (!cfg.isConfigured) {
      state = LiveSyncConnectionState.unconfigured;
    } else if (pending > 0) {
      state = status.state == LiveSyncConnectionState.errorPending
          ? LiveSyncConnectionState.errorPending
          : LiveSyncConnectionState.offlinePending;
    } else {
      state = LiveSyncConnectionState.online;
    }

    _emitStatus(
      status.copyWith(
        state: state,
        pendingCount: pending,
        lastSyncedAt: lastSynced,
        sqliteReady: sqliteReady,
        clearLastError: pending == 0 || !cfg.enabled,
      ),
    );
  }

  void _emitStatus(LiveSyncStatus next) {
    if (!_disposed) {
      statusNotifier.value = next;
    }
  }

  static bool isLikelyOfflineError(Object error) {
    if (error is _BroadcastSecretMismatchException) {
      return false;
    }
    if (error is SocketException ||
        error is TimeoutException ||
        error is HandshakeException) {
      return true;
    }
    if (error is _SupabaseHttpException) {
      return false;
    }
    final msg = error.toString().toLowerCase();
    return msg.contains('socketexception') ||
        msg.contains('failed host lookup') ||
        msg.contains('no address associated') ||
        msg.contains('network is unreachable') ||
        msg.contains('connection refused') ||
        msg.contains('connection reset') ||
        msg.contains('connection closed') ||
        msg.contains('timed out') ||
        msg.contains('clientexception');
  }

  static String _friendlyErrorMessage(Object error, {required bool offline}) {
    if (error is _BroadcastSecretMismatchException) {
      return error.message;
    }
    if (offline) {
      return 'İnternet bağlantısı yok — kayıt yerel SQLite veritabanına işlendi, bağlantı gelince otomatik aktarılacak.';
    }
    if (error is _SupabaseHttpException) {
      if (error.statusCode == 401 || error.statusCode == 403) {
        if (error.body.contains('42501') ||
            error.body.toLowerCase().contains('row-level security')) {
          return 'Supabase yazma yetkisi reddedildi (HTTP ${error.statusCode}) — '
              'Yayın Gizli Anahtarı mevcut yayınla uyuşmuyor veya RLS yetkisi eksik.';
        }
        return 'Supabase yetki hatası (HTTP ${error.statusCode}) — API anahtarını, Yayın Gizli Anahtarını veya RLS kurallarını kontrol edin.';
      }
      if (error.statusCode == 404 ||
          error.body.contains('42P01') ||
          error.body.contains('PGRST205')) {
        return 'Supabase canlı yayın tabloları bulunamadı (${error.table}) — SQL şemasını çalıştırın.';
      }
      return 'Supabase aktarım hatası (${error.table}, HTTP ${error.statusCode}): ${_shorten(error.body)}';
    }
    return 'Bulut senkronizasyon beklemede: ${_shorten(error.toString())}';
  }

  static String _shorten(String text) {
    final clean = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (clean.length <= 160) return clean;
    return '${clean.substring(0, 157)}...';
  }

  /// Supabase SQL Editor'de tek tıkla çalıştırılacak hazır şema metni.
  static const String supabaseSchemaSql = r'''
-- ============================================================================
-- BADMİNTON MASA HAKEMİ — SUPABASE CANLI YAYIN TABLO ŞEMASI (PostgreSQL)
-- Supabase Dashboard > SQL Editor içine yapıştırıp "Run" tuşuna basın.
-- ============================================================================

-- 1) Turnuva ve Kategori Özeti (Tek sorguda canlı pano ve son durum)
CREATE TABLE IF NOT EXISTS public.live_tournaments (
  broadcast_key         TEXT PRIMARY KEY,
  tournament_code       TEXT NOT NULL,
  tournament_name       TEXT NOT NULL,
  mode                  TEXT NOT NULL,
  mode_label            TEXT NOT NULL,
  category              TEXT NOT NULL,
  category_slug         TEXT NOT NULL,
  venue                 TEXT NOT NULL DEFAULT '',
  event_date            TEXT NOT NULL DEFAULT '',
  head_referee          TEXT NOT NULL DEFAULT '',
  organization          TEXT NOT NULL DEFAULT '',
  n_groups              INTEGER NOT NULL DEFAULT 1,
  group_size            INTEGER NOT NULL DEFAULT 4,
  is_direct_knockout    BOOLEAN NOT NULL DEFAULT FALSE,
  direct_knockout_stage TEXT NOT NULL DEFAULT '',
  total_matches         INTEGER NOT NULL DEFAULT 0,
  completed_matches     INTEGER NOT NULL DEFAULT 0,
  final_ranking         JSONB NOT NULL DEFAULT '[]'::jsonb,
  groups_snapshot       JSONB NOT NULL DEFAULT '{}'::jsonb,
  matches_snapshot      JSONB NOT NULL DEFAULT '[]'::jsonb,
  payload_hash          TEXT NOT NULL DEFAULT '',
  broadcast_secret_hash TEXT NOT NULL DEFAULT '',
  updated_at            TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Mevcut kurulumlarda eksikse yayın gizli anahtarı hash sütununu ekle
ALTER TABLE public.live_tournaments
  ADD COLUMN IF NOT EXISTS broadcast_secret_hash TEXT NOT NULL DEFAULT '';

CREATE INDEX IF NOT EXISTS idx_live_tournaments_code
  ON public.live_tournaments (tournament_code, mode);

-- 2) Normalize Edilmiş Maç Skorları (Kort / Eleme / Takım alt maçları)
CREATE TABLE IF NOT EXISTS public.live_matches (
  match_id          TEXT PRIMARY KEY,
  broadcast_key     TEXT NOT NULL REFERENCES public.live_tournaments(broadcast_key) ON DELETE CASCADE,
  tournament_code   TEXT NOT NULL,
  mode              TEXT NOT NULL,
  category          TEXT NOT NULL,
  match_no          INTEGER NOT NULL,
  stage             TEXT NOT NULL,
  stage_label       TEXT NOT NULL DEFAULT '',
  group_code        TEXT NOT NULL DEFAULT '',
  side_a_code       TEXT NOT NULL DEFAULT '',
  side_a_name       TEXT NOT NULL DEFAULT '',
  side_a_club       TEXT NOT NULL DEFAULT '',
  side_b_code       TEXT NOT NULL DEFAULT '',
  side_b_name       TEXT NOT NULL DEFAULT '',
  side_b_club       TEXT NOT NULL DEFAULT '',
  sets              JSONB NOT NULL DEFAULT '[]'::jsonb,
  score_text        TEXT NOT NULL DEFAULT '',
  winner_side       TEXT,
  winner_name       TEXT,
  is_bye            BOOLEAN NOT NULL DEFAULT FALSE,
  is_walkover       BOOLEAN NOT NULL DEFAULT FALSE,
  status            TEXT NOT NULL DEFAULT 'pending',
  court             TEXT NOT NULL DEFAULT '',
  referee           TEXT NOT NULL DEFAULT '',
  start_time        TEXT NOT NULL DEFAULT '',
  end_time          TEXT NOT NULL DEFAULT '',
  team_sub_matches  JSONB,
  updated_at        TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_live_matches_lookup
  ON public.live_matches (tournament_code, mode, category, match_no);

-- 3) Normalize Edilmiş Grup Puan Tabloları
CREATE TABLE IF NOT EXISTS public.live_group_standings (
  standing_id       TEXT PRIMARY KEY,
  broadcast_key     TEXT NOT NULL REFERENCES public.live_tournaments(broadcast_key) ON DELETE CASCADE,
  tournament_code   TEXT NOT NULL,
  mode              TEXT NOT NULL,
  category          TEXT NOT NULL,
  group_code        TEXT NOT NULL,
  rank_order        INTEGER NOT NULL,
  kura              TEXT NOT NULL,
  player_name       TEXT NOT NULL,
  club_name         TEXT NOT NULL DEFAULT '',
  played            INTEGER NOT NULL DEFAULT 0,
  won               INTEGER NOT NULL DEFAULT 0,
  lost              INTEGER NOT NULL DEFAULT 0,
  set_diff          INTEGER NOT NULL DEFAULT 0,
  point_diff        INTEGER NOT NULL DEFAULT 0,
  points            INTEGER NOT NULL DEFAULT 0,
  group_done        BOOLEAN NOT NULL DEFAULT FALSE,
  updated_at        TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_live_standings_lookup
  ON public.live_group_standings (tournament_code, mode, category, group_code, rank_order);

-- 4) Supabase Realtime (Web / Mobil seyirci ekranları için anlık yayın)
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'live_tournaments'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.live_tournaments;
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'live_matches'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.live_matches;
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'live_group_standings'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.live_group_standings;
  END IF;
END $$;

-- 5) Data API Rol İzinleri (anon & authenticated için açık GRANT)
GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE
  public.live_tournaments,
  public.live_matches,
  public.live_group_standings
TO anon, authenticated;

-- 6) Row Level Security (RLS) Politikaları
ALTER TABLE public.live_tournaments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.live_matches ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.live_group_standings ENABLE ROW LEVEL SECURITY;

-- Seyirci / Web panosu için herkese açık okuma (SELECT)
DROP POLICY IF EXISTS "live_tournaments_public_read" ON public.live_tournaments;
CREATE POLICY "live_tournaments_public_read"
  ON public.live_tournaments FOR SELECT TO anon, authenticated USING (true);

DROP POLICY IF EXISTS "live_matches_public_read" ON public.live_matches;
CREATE POLICY "live_matches_public_read"
  ON public.live_matches FOR SELECT TO anon, authenticated USING (true);

DROP POLICY IF EXISTS "live_standings_public_read" ON public.live_group_standings;
CREATE POLICY "live_standings_public_read"
  ON public.live_group_standings FOR SELECT TO anon, authenticated USING (true);

-- Masa Hakemi uygulamasından yazma (INSERT / UPDATE / DELETE)
-- Yayın Gizli Anahtarı Doğrulaması:
--   * Turnuva gizli anahtarsız yayınlandıysa (broadcast_secret_hash = '') güncelleme serbesttir.
--   * Turnuva gizli anahtarla yayınlandıysa yalnızca eşleşen `x-broadcast-secret-hash`
--     başlığını gönderen istemci güncelleme veya silme yapabilir.
DROP POLICY IF EXISTS "live_tournaments_write" ON public.live_tournaments;
DROP POLICY IF EXISTS "live_tournaments_insert" ON public.live_tournaments;
DROP POLICY IF EXISTS "live_tournaments_update" ON public.live_tournaments;
DROP POLICY IF EXISTS "live_tournaments_delete" ON public.live_tournaments;

CREATE POLICY "live_tournaments_insert"
  ON public.live_tournaments FOR INSERT TO anon, authenticated
  WITH CHECK (
    NOT EXISTS (
      SELECT 1 FROM public.live_tournaments existing
      WHERE existing.tournament_code = tournament_code
        AND existing.broadcast_secret_hash <> ''
        AND existing.broadcast_secret_hash <> coalesce(current_setting('request.headers', true)::json->>'x-broadcast-secret-hash', '')
    )
  );

CREATE POLICY "live_tournaments_update"
  ON public.live_tournaments FOR UPDATE TO anon, authenticated
  USING (
    broadcast_secret_hash = ''
    OR broadcast_secret_hash = coalesce(current_setting('request.headers', true)::json->>'x-broadcast-secret-hash', '')
  )
  WITH CHECK (true);

CREATE POLICY "live_tournaments_delete"
  ON public.live_tournaments FOR DELETE TO anon, authenticated
  USING (
    broadcast_secret_hash = ''
    OR broadcast_secret_hash = coalesce(current_setting('request.headers', true)::json->>'x-broadcast-secret-hash', '')
  );

DROP POLICY IF EXISTS "live_matches_write" ON public.live_matches;
CREATE POLICY "live_matches_write"
  ON public.live_matches FOR ALL TO anon, authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.live_tournaments t
      WHERE t.broadcast_key = live_matches.broadcast_key
        AND (
          t.broadcast_secret_hash = ''
          OR t.broadcast_secret_hash = coalesce(current_setting('request.headers', true)::json->>'x-broadcast-secret-hash', '')
        )
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.live_tournaments t
      WHERE t.broadcast_key = live_matches.broadcast_key
        AND (
          t.broadcast_secret_hash = ''
          OR t.broadcast_secret_hash = coalesce(current_setting('request.headers', true)::json->>'x-broadcast-secret-hash', '')
        )
    )
  );

DROP POLICY IF EXISTS "live_standings_write" ON public.live_group_standings;
CREATE POLICY "live_standings_write"
  ON public.live_group_standings FOR ALL TO anon, authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.live_tournaments t
      WHERE t.broadcast_key = live_group_standings.broadcast_key
        AND (
          t.broadcast_secret_hash = ''
          OR t.broadcast_secret_hash = coalesce(current_setting('request.headers', true)::json->>'x-broadcast-secret-hash', '')
        )
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.live_tournaments t
      WHERE t.broadcast_key = live_group_standings.broadcast_key
        AND (
          t.broadcast_secret_hash = ''
          OR t.broadcast_secret_hash = coalesce(current_setting('request.headers', true)::json->>'x-broadcast-secret-hash', '')
        )
    )
  );

-- ============================================================================
-- 7) CİHAZLAR ARASI EŞZAMANLAMA (Telefon <-> Bilgisayar)
--    Turnuvanın tam yedeği (kategoriler, sporcular, kuralar, skorlar, hakemler)
--    burada tutulur. Hakem TC / IBAN / telefon bilgisi içerdiği için tablo
--    HERKESE KAPALIDIR: yalnızca aynı "Yayın Gizli Anahtarı" ile türetilen
--    `x-device-sync-token` başlığını gönderen cihazlar okuyup yazabilir.
-- ============================================================================
CREATE TABLE IF NOT EXISTS public.device_sync_state (
  sync_key        TEXT PRIMARY KEY,
  tournament_code TEXT NOT NULL,
  mode            TEXT NOT NULL,
  revision        BIGINT NOT NULL DEFAULT 1,
  device_id       TEXT NOT NULL DEFAULT '',
  device_label    TEXT NOT NULL DEFAULT '',
  payload         JSONB NOT NULL DEFAULT '{}'::jsonb,
  payload_hash    TEXT NOT NULL DEFAULT '',
  sync_token      TEXT NOT NULL,
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.device_sync_state TO anon, authenticated;
ALTER TABLE public.device_sync_state ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "device_sync_select" ON public.device_sync_state;
CREATE POLICY "device_sync_select"
  ON public.device_sync_state FOR SELECT TO anon, authenticated
  USING (
    sync_token <> ''
    AND sync_token = coalesce(current_setting('request.headers', true)::json->>'x-device-sync-token', '')
  );

DROP POLICY IF EXISTS "device_sync_insert" ON public.device_sync_state;
CREATE POLICY "device_sync_insert"
  ON public.device_sync_state FOR INSERT TO anon, authenticated
  WITH CHECK (
    sync_token <> ''
    AND sync_token = coalesce(current_setting('request.headers', true)::json->>'x-device-sync-token', '')
  );

DROP POLICY IF EXISTS "device_sync_update" ON public.device_sync_state;
CREATE POLICY "device_sync_update"
  ON public.device_sync_state FOR UPDATE TO anon, authenticated
  USING (
    sync_token <> ''
    AND sync_token = coalesce(current_setting('request.headers', true)::json->>'x-device-sync-token', '')
  )
  WITH CHECK (
    sync_token <> ''
    AND sync_token = coalesce(current_setting('request.headers', true)::json->>'x-device-sync-token', '')
  );

DROP POLICY IF EXISTS "device_sync_delete" ON public.device_sync_state;
CREATE POLICY "device_sync_delete"
  ON public.device_sync_state FOR DELETE TO anon, authenticated
  USING (
    sync_token <> ''
    AND sync_token = coalesce(current_setting('request.headers', true)::json->>'x-device-sync-token', '')
  );

CREATE TABLE IF NOT EXISTS public.cloud_backups (
  id              TEXT PRIMARY KEY,
  tournament_code TEXT NOT NULL,
  mode            TEXT NOT NULL,
  label           TEXT NOT NULL DEFAULT '',
  is_auto         BOOLEAN NOT NULL DEFAULT FALSE,
  device_label    TEXT NOT NULL DEFAULT '',
  payload         JSONB NOT NULL DEFAULT '{}'::jsonb,
  sync_token      TEXT NOT NULL,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_cloud_backups_lookup
  ON public.cloud_backups (tournament_code, created_at DESC);

GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.cloud_backups TO anon, authenticated;
ALTER TABLE public.cloud_backups ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "cloud_backups_select" ON public.cloud_backups;
CREATE POLICY "cloud_backups_select"
  ON public.cloud_backups FOR SELECT TO anon, authenticated
  USING (
    sync_token <> ''
    AND sync_token = coalesce(current_setting('request.headers', true)::json->>'x-device-sync-token', '')
  );

DROP POLICY IF EXISTS "cloud_backups_insert" ON public.cloud_backups;
CREATE POLICY "cloud_backups_insert"
  ON public.cloud_backups FOR INSERT TO anon, authenticated
  WITH CHECK (
    sync_token <> ''
    AND sync_token = coalesce(current_setting('request.headers', true)::json->>'x-device-sync-token', '')
  );

DROP POLICY IF EXISTS "cloud_backups_delete" ON public.cloud_backups;
CREATE POLICY "cloud_backups_delete"
  ON public.cloud_backups FOR DELETE TO anon, authenticated
  USING (
    sync_token <> ''
    AND sync_token = coalesce(current_setting('request.headers', true)::json->>'x-device-sync-token', '')
  );

NOTIFY pgrst, 'reload schema';''';

  void dispose() {
    _disposed = true;
    _debounceTimer?.cancel();
    _retryTimer?.cancel();
    if (_ownsClient) {
      _httpClient.close();
    }
    statusNotifier.dispose();
    configNotifier.dispose();
  }
}

class _BroadcastSecretMismatchException implements Exception {
  final String message;

  const _BroadcastSecretMismatchException(this.message);

  @override
  String toString() => message;
}

class _SupabaseHttpException implements Exception {
  final int statusCode;
  final String table;
  final String body;

  const _SupabaseHttpException({
    required this.statusCode,
    required this.table,
    required this.body,
  });

  @override
  String toString() => 'Supabase HTTP $statusCode ($table): $body';
}

class _CloudGroupAcc {
  final String code;
  final String name;
  String date;
  int categoryCount = 0;
  DateTime? updatedAt;

  _CloudGroupAcc({
    required this.code,
    required this.name,
    required this.date,
    this.updatedAt,
  });
}
