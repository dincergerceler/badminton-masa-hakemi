import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'live_broadcast_models.dart';
import 'live_broadcast_service.dart';
import 'school_sports_mode.dart';

/// Tek bir yerel veya bulut yedek kaydının meta bilgisi.
class BackupVaultEntry {
  final String id;
  final String label;
  final String mode;
  final String deviceLabel;
  final bool isAuto;
  final bool isCloud;
  final DateTime createdAt;

  const BackupVaultEntry({
    required this.id,
    required this.label,
    required this.mode,
    required this.deviceLabel,
    required this.isAuto,
    required this.isCloud,
    required this.createdAt,
  });

  String get modeDisplayLabel {
    if (mode == TournamentMode.okulSporlari.name) return 'Okul Sporları';
    if (mode == TournamentMode.anadoluYildizlarLigi.name) return 'ANALİG';
    return 'İl Birinciliği';
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'label': label,
        'mode': mode,
        'deviceLabel': deviceLabel,
        'isAuto': isAuto,
        'isCloud': isCloud,
        'createdAt': createdAt.toIso8601String(),
      };

  factory BackupVaultEntry.fromJson(
    Map<String, dynamic> j, {
    bool? forceCloud,
  }) {
    final createdRaw = (j['created_at'] ?? j['createdAt'] ?? '').toString();
    final created = DateTime.tryParse(createdRaw)?.toLocal() ?? DateTime.now();
    return BackupVaultEntry(
      id: (j['id'] ?? '').toString(),
      label: (j['label'] ?? 'Yedek').toString(),
      mode: (j['mode'] ?? TournamentMode.ilBirinciligi.name).toString(),
      deviceLabel: (j['device_label'] ?? j['deviceLabel'] ?? 'Cihaz').toString(),
      isAuto: j['is_auto'] == true || j['isAuto'] == true,
      isCloud: forceCloud ?? (j['isCloud'] == true),
      createdAt: created,
    );
  }
}

class BackupVaultResult<T> {
  final bool ok;
  final String message;
  final T? data;

  const BackupVaultResult({
    required this.ok,
    required this.message,
    this.data,
  });
}

/// Bulut (Supabase `public.cloud_backups`) + Yerel (çevrimdışı kurtarma noktaları)
/// Yedek Kasası servisi.
class BackupVaultService {
  static const int maxLocalSnapshots = 20;

  static final BackupVaultService instance = BackupVaultService();

  final LiveBroadcastService _broadcast;
  final http.Client _httpClient;
  final Duration _requestTimeout;
  final Directory? _localDirOverride;

  BackupVaultService({
    LiveBroadcastService? broadcastService,
    http.Client? httpClient,
    Duration requestTimeout = const Duration(seconds: 12),
    Directory? localDirOverride,
  })  : _broadcast = broadcastService ?? LiveBroadcastService.instance,
        _httpClient = httpClient ?? http.Client(),
        _requestTimeout = requestTimeout,
        _localDirOverride = localDirOverride;

  static String detectDeviceLabel() {
    try {
      if (Platform.isIOS) return 'iPhone';
      if (Platform.isAndroid) return 'Android';
      if (Platform.isWindows) return 'Windows PC';
      if (Platform.isMacOS) return 'Mac';
      if (Platform.isLinux) return 'Linux PC';
    } catch (_) {}
    return 'Cihaz';
  }

  static String _generateId(String prefix) {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final rng = Random.secure().nextInt(900000) + 100000;
    return '${prefix}_${now}_$rng';
  }

  Future<Directory> _vaultDir() async {
    final base = _localDirOverride ??
        Directory(
          '${(await getApplicationDocumentsDirectory()).path}/BadmintonMasaHakemi/yedek_kasasi',
        );
    if (!await base.exists()) {
      await base.create(recursive: true);
    }
    return base;
  }

  Future<File> _indexFile() async {
    final dir = await _vaultDir();
    return File('${dir.path}/index.json');
  }

  Future<File> _snapshotFile(String id) async {
    final dir = await _vaultDir();
    final safeId = id.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
    return File('${dir.path}/snap_$safeId.json');
  }

  // ---------------------------------------------------------------------------
  // YEREL KURTARMA NOKTALARI (100% Çevrimdışı)
  // ---------------------------------------------------------------------------

  Future<List<BackupVaultEntry>> listLocalBackups() async {
    try {
      final f = await _indexFile();
      if (!await f.exists()) return const <BackupVaultEntry>[];
      final decoded = jsonDecode(await f.readAsString());
      if (decoded is! List) return const <BackupVaultEntry>[];
      final items = decoded
          .whereType<Map>()
          .map(
            (m) => BackupVaultEntry.fromJson(
              Map<String, dynamic>.from(m),
              forceCloud: false,
            ),
          )
          .toList();
      items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return items;
    } catch (_) {
      return const <BackupVaultEntry>[];
    }
  }

  Future<BackupVaultResult<BackupVaultEntry>> saveLocalBackup({
    required Map<String, dynamic> payload,
    required TournamentMode mode,
    required String label,
    bool isAuto = false,
  }) async {
    try {
      final id = _generateId(isAuto ? 'auto' : 'loc');
      final entry = BackupVaultEntry(
        id: id,
        label: label.trim().isEmpty ? 'Yerel Yedek' : label.trim(),
        mode: mode.name,
        deviceLabel: detectDeviceLabel(),
        isAuto: isAuto,
        isCloud: false,
        createdAt: DateTime.now(),
      );

      final snapFile = await _snapshotFile(id);
      await snapFile.writeAsString(jsonEncode(payload));

      final list = List<BackupVaultEntry>.from(await listLocalBackups());
      list.insert(0, entry);

      // En fazla maxLocalSnapshots adet tut; eskileri temizle
      while (list.length > maxLocalSnapshots) {
        final removed = list.removeLast();
        try {
          final oldFile = await _snapshotFile(removed.id);
          if (await oldFile.exists()) await oldFile.delete();
        } catch (_) {}
      }

      final idxFile = await _indexFile();
      await idxFile.writeAsString(
        const JsonEncoder.withIndent('  ').convert(
          list.map((e) => e.toJson()).toList(),
        ),
      );

      return BackupVaultResult<BackupVaultEntry>(
        ok: true,
        message: 'Yerel kurtarma noktası kaydedildi.',
        data: entry,
      );
    } catch (e) {
      return BackupVaultResult<BackupVaultEntry>(
        ok: false,
        message: 'Yerel yedek kaydedilemedi: $e',
      );
    }
  }

  Future<BackupVaultResult<Map<String, dynamic>>> loadLocalBackupPayload(
    String id,
  ) async {
    try {
      final snapFile = await _snapshotFile(id);
      if (!await snapFile.exists()) {
        return const BackupVaultResult<Map<String, dynamic>>(
          ok: false,
          message: 'Yedek dosyası bulunamadı.',
        );
      }
      final decoded = jsonDecode(await snapFile.readAsString());
      if (decoded is! Map) {
        return const BackupVaultResult<Map<String, dynamic>>(
          ok: false,
          message: 'Yedek verisi bozuk.',
        );
      }
      return BackupVaultResult<Map<String, dynamic>>(
        ok: true,
        message: 'Yerel yedek okundu.',
        data: Map<String, dynamic>.from(decoded),
      );
    } catch (e) {
      return BackupVaultResult<Map<String, dynamic>>(
        ok: false,
        message: 'Yerel yedek okunamadı: $e',
      );
    }
  }

  Future<bool> deleteLocalBackup(String id) async {
    try {
      final list = List<BackupVaultEntry>.from(await listLocalBackups());
      list.removeWhere((e) => e.id == id);
      final idxFile = await _indexFile();
      await idxFile.writeAsString(
        const JsonEncoder.withIndent('  ').convert(
          list.map((e) => e.toJson()).toList(),
        ),
      );
      final snapFile = await _snapshotFile(id);
      if (await snapFile.exists()) await snapFile.delete();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<BackupVaultResult<int>> clearAllLocalBackups() async {
    try {
      final list = await listLocalBackups();
      final count = list.length;
      for (final e in list) {
        try {
          final snapFile = await _snapshotFile(e.id);
          if (await snapFile.exists()) await snapFile.delete();
        } catch (_) {}
      }
      final idxFile = await _indexFile();
      await idxFile.writeAsString('[]');
      return BackupVaultResult<int>(
        ok: true,
        message: '$count yerel kurtarma noktası silindi.',
        data: count,
      );
    } catch (e) {
      return BackupVaultResult<int>(
        ok: false,
        message: 'Yerel yedekler temizlenemedi: $e',
      );
    }
  }

  // ---------------------------------------------------------------------------
  // BULUT YEDEK KASASI (Supabase `public.cloud_backups` - Telefon <-> PC Ortak)
  // ---------------------------------------------------------------------------

  Map<String, String> _cloudHeaders(LiveBroadcastConfig cfg) => <String, String>{
        'apikey': cfg.supabaseAnonKey.trim(),
        'Authorization': 'Bearer ${cfg.supabaseAnonKey.trim()}',
        'Content-Type': 'application/json',
        'x-device-sync-token': cfg.deviceSyncToken,
      };

  String? _validateCloudConfig(LiveBroadcastConfig cfg) {
    if (!cfg.isConfigured) {
      return 'Önce Canlı Yayın ayarlarından Supabase URL, Key ve Turnuva Yayın Kodunu kaydedin.';
    }
    if (!cfg.hasBroadcastSecret) {
      return 'Bulut yedek güvenliği için Canlı Yayın ayarlarında "Yayın Gizli Anahtarı" girili olmalıdır.';
    }
    return null;
  }

  Future<BackupVaultResult<List<BackupVaultEntry>>> listCloudBackups() async {
    final cfg = _broadcast.config;
    final err = _validateCloudConfig(cfg);
    if (err != null) {
      return BackupVaultResult<List<BackupVaultEntry>>(ok: false, message: err);
    }

    try {
      final encodedCode = Uri.encodeQueryComponent(cfg.normalizedTournamentCode);
      final uri = Uri.parse(
        '${cfg.normalizedBaseUrl}/rest/v1/cloud_backups?tournament_code=eq.$encodedCode&select=id,label,mode,is_auto,device_label,created_at&order=created_at.desc&limit=30',
      );
      final resp = await _httpClient
          .get(uri, headers: _cloudHeaders(cfg))
          .timeout(_requestTimeout);

      if (resp.statusCode == 404) {
        return const BackupVaultResult<List<BackupVaultEntry>>(
          ok: false,
          message:
              'Bulut yedek tablosu (cloud_backups) henüz oluşturulmamış. Canlı Yayın > SQL Tablo Şemasını Kopyala ile Supabase SQL Editor\'de çalıştırın.',
        );
      }
      if (resp.statusCode == 401 || resp.statusCode == 403) {
        return BackupVaultResult<List<BackupVaultEntry>>(
          ok: false,
          message:
              'Yetki reddedildi (HTTP ${resp.statusCode}). Yayın Gizli Anahtarını ve SQL şemasını kontrol edin.',
        );
      }
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        return BackupVaultResult<List<BackupVaultEntry>>(
          ok: false,
          message: 'Bulut yedekleri alınamadı (HTTP ${resp.statusCode}).',
        );
      }

      final rows = jsonDecode(utf8.decode(resp.bodyBytes));
      if (rows is! List) {
        return const BackupVaultResult<List<BackupVaultEntry>>(
          ok: true,
          message: 'Kayıt yok.',
          data: <BackupVaultEntry>[],
        );
      }
      final entries = rows
          .whereType<Map>()
          .map(
            (m) => BackupVaultEntry.fromJson(
              Map<String, dynamic>.from(m),
              forceCloud: true,
            ),
          )
          .toList();
      return BackupVaultResult<List<BackupVaultEntry>>(
        ok: true,
        message: '${entries.length} bulut yedeği bulundu.',
        data: entries,
      );
    } on SocketException {
      return const BackupVaultResult<List<BackupVaultEntry>>(
        ok: false,
        message: 'İnternet bağlantısı yok. Yerel Kurtarma Noktaları sekmesini kullanabilirsiniz.',
      );
    } on TimeoutException {
      return const BackupVaultResult<List<BackupVaultEntry>>(
        ok: false,
        message: 'Bağlantı zaman aşımına uğradı.',
      );
    } catch (e) {
      return BackupVaultResult<List<BackupVaultEntry>>(
        ok: false,
        message: 'Bulut listeleme hatası: $e',
      );
    }
  }

  Future<BackupVaultResult<BackupVaultEntry>> saveCloudBackup({
    required Map<String, dynamic> payload,
    required TournamentMode mode,
    required String label,
    bool isAuto = false,
  }) async {
    final cfg = _broadcast.config;
    final err = _validateCloudConfig(cfg);
    if (err != null) {
      return BackupVaultResult<BackupVaultEntry>(ok: false, message: err);
    }

    try {
      final id = _generateId(isAuto ? 'cauto' : 'cbkp');
      final nowUtc = DateTime.now().toUtc();
      final cleanLabel = label.trim().isEmpty ? 'Bulut Yedeği' : label.trim();
      final devLabel = detectDeviceLabel();

      final body = <String, dynamic>{
        'id': id,
        'tournament_code': cfg.normalizedTournamentCode,
        'mode': mode.name,
        'label': cleanLabel,
        'is_auto': isAuto,
        'device_label': devLabel,
        'payload': payload,
        'sync_token': cfg.deviceSyncToken,
        'created_at': nowUtc.toIso8601String(),
      };

      final uri = Uri.parse('${cfg.normalizedBaseUrl}/rest/v1/cloud_backups');
      final resp = await _httpClient
          .post(
            uri,
            headers: <String, String>{
              ..._cloudHeaders(cfg),
              'Prefer': 'return=minimal',
            },
            body: jsonEncode(body),
          )
          .timeout(_requestTimeout);

      if (resp.statusCode == 404) {
        return const BackupVaultResult<BackupVaultEntry>(
          ok: false,
          message:
              'Bulut yedek tablosu (cloud_backups) henüz oluşturulmamış. Önce SQL şemasını Supabase\'de çalıştırın.',
        );
      }
      if (resp.statusCode == 401 || resp.statusCode == 403) {
        return BackupVaultResult<BackupVaultEntry>(
          ok: false,
          message:
              'Yetki reddedildi (HTTP ${resp.statusCode}). Yayın Gizli Anahtarını kontrol edin.',
        );
      }
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        return BackupVaultResult<BackupVaultEntry>(
          ok: false,
          message: 'Buluta yedeklenemedi (HTTP ${resp.statusCode}).',
        );
      }

      return BackupVaultResult<BackupVaultEntry>(
        ok: true,
        message: '"$cleanLabel" buluta yedeklendi. Diğer cihazdan tek tıkla yükleyebilirsiniz.',
        data: BackupVaultEntry(
          id: id,
          label: cleanLabel,
          mode: mode.name,
          deviceLabel: devLabel,
          isAuto: isAuto,
          isCloud: true,
          createdAt: nowUtc.toLocal(),
        ),
      );
    } on SocketException {
      return const BackupVaultResult<BackupVaultEntry>(
        ok: false,
        message: 'İnternet bağlantısı yok.',
      );
    } on TimeoutException {
      return const BackupVaultResult<BackupVaultEntry>(
        ok: false,
        message: 'Bağlantı zaman aşımına uğradı.',
      );
    } catch (e) {
      return BackupVaultResult<BackupVaultEntry>(
        ok: false,
        message: 'Bulut yedekleme hatası: $e',
      );
    }
  }

  Future<BackupVaultResult<Map<String, dynamic>>> loadCloudBackupPayload(
    String id,
  ) async {
    final cfg = _broadcast.config;
    final err = _validateCloudConfig(cfg);
    if (err != null) {
      return BackupVaultResult<Map<String, dynamic>>(ok: false, message: err);
    }

    try {
      final encodedId = Uri.encodeQueryComponent(id);
      final uri = Uri.parse(
        '${cfg.normalizedBaseUrl}/rest/v1/cloud_backups?id=eq.$encodedId&select=payload',
      );
      final resp = await _httpClient
          .get(uri, headers: _cloudHeaders(cfg))
          .timeout(_requestTimeout);

      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        return BackupVaultResult<Map<String, dynamic>>(
          ok: false,
          message: 'Bulut yedeği indirilemedi (HTTP ${resp.statusCode}).',
        );
      }

      final rows = jsonDecode(utf8.decode(resp.bodyBytes));
      if (rows is! List || rows.isEmpty) {
        return const BackupVaultResult<Map<String, dynamic>>(
          ok: false,
          message: 'Bulut yedeği bulunamadı.',
        );
      }
      final raw = (rows.first as Map)['payload'];
      final payload = raw is Map
          ? Map<String, dynamic>.from(raw)
          : (raw is String
              ? Map<String, dynamic>.from(jsonDecode(raw) as Map)
              : null);
      if (payload == null) {
        return const BackupVaultResult<Map<String, dynamic>>(
          ok: false,
          message: 'Bulut yedeği okunamadı.',
        );
      }
      return BackupVaultResult<Map<String, dynamic>>(
        ok: true,
        message: 'Bulut yedeği indirildi.',
        data: payload,
      );
    } catch (e) {
      return BackupVaultResult<Map<String, dynamic>>(
        ok: false,
        message: 'İndirme hatası: $e',
      );
    }
  }

  Future<BackupVaultResult<void>> deleteCloudBackup(String id) async {
    final cfg = _broadcast.config;
    final err = _validateCloudConfig(cfg);
    if (err != null) {
      return BackupVaultResult<void>(ok: false, message: err);
    }

    try {
      final encodedId = Uri.encodeQueryComponent(id);
      final uri = Uri.parse(
        '${cfg.normalizedBaseUrl}/rest/v1/cloud_backups?id=eq.$encodedId',
      );
      final resp = await _httpClient
          .delete(uri, headers: _cloudHeaders(cfg))
          .timeout(_requestTimeout);
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        return const BackupVaultResult<void>(
          ok: true,
          message: 'Bulut yedeği silindi.',
        );
      }
      return BackupVaultResult<void>(
        ok: false,
        message: 'Silinemedi (HTTP ${resp.statusCode}).',
      );
    } catch (e) {
      return BackupVaultResult<void>(
        ok: false,
        message: 'Silme hatası: $e',
      );
    }
  }

  Future<BackupVaultResult<void>> clearAllCloudBackups() async {
    final cfg = _broadcast.config;
    final err = _validateCloudConfig(cfg);
    if (err != null) {
      return BackupVaultResult<void>(ok: false, message: err);
    }

    try {
      final encodedCode = Uri.encodeQueryComponent(cfg.normalizedTournamentCode);
      final uri = Uri.parse(
        '${cfg.normalizedBaseUrl}/rest/v1/cloud_backups?tournament_code=eq.$encodedCode',
      );
      final resp = await _httpClient
          .delete(uri, headers: _cloudHeaders(cfg))
          .timeout(_requestTimeout);
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        return const BackupVaultResult<void>(
          ok: true,
          message: 'Bu turnuvaya ait tüm bulut yedekleri silindi.',
        );
      }
      return BackupVaultResult<void>(
        ok: false,
        message: 'Bulut yedekleri temizlenemedi (HTTP ${resp.statusCode}).',
      );
    } catch (e) {
      return BackupVaultResult<void>(
        ok: false,
        message: 'Toplu silme hatası: $e',
      );
    }
  }
}
