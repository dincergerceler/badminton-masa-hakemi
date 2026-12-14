import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' as sqf;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'badminton_core.dart';
import 'live_broadcast_models.dart';
import 'school_sports_mode.dart';

/// Yerel öncelikli (offline-first) SQLite veritabanı yöneticisi.
///
/// - Windows, Linux, macOS ve birim testlerde `sqflite_common_ffi` kullanır.
/// - Android ve iOS'ta yerel `sqflite` motorunu kullanır.
/// - Turnuvaları, normalize edilmiş maç skorlarını, grup tablolarını ve
///   çevrimdışı bulut senkronizasyon kuyruğunu (`cloud_sync_queue`) tek bir
///   crash-safe WAL veritabanında saklar.
class LocalDatabase {
  static const int _schemaVersion = 1;
  static const String defaultFileName = 'badminton_masa_hakemi.db';

  static final LocalDatabase instance = LocalDatabase();
  static bool _ffiInitialized = false;

  final String? _dbPathOverride;
  final bool _inMemory;
  final bool? _forceFfi;

  sqf.Database? _db;
  Future<sqf.Database?>? _openingFuture;
  bool _isReady = false;
  String? _lastInitError;

  LocalDatabase({
    String? dbPathOverride,
    bool inMemory = false,
    bool? forceFfi,
  })  : _dbPathOverride = dbPathOverride,
        _inMemory = inMemory,
        _forceFfi = forceFfi;

  bool get isReady => _isReady;
  String? get lastInitError => _lastInitError;

  static bool get _shouldUseFfi {
    if (kIsWeb) return false;
    return Platform.isWindows || Platform.isLinux || Platform.isMacOS;
  }

  Future<sqf.Database?> database() async {
    if (_db != null && _db!.isOpen) return _db;
    if (_openingFuture != null) return _openingFuture!;
    _openingFuture = _openInternal();
    final opened = await _openingFuture!;
    _openingFuture = null;
    return opened;
  }

  Future<sqf.Database?> _openInternal() async {
    if (kIsWeb) return null;
    try {
      final useFfi = _forceFfi ?? (_inMemory || _shouldUseFfi);
      final sqf.DatabaseFactory factory;
      if (useFfi) {
        if (!_ffiInitialized) {
          sqfliteFfiInit();
          _ffiInitialized = true;
        }
        factory = databaseFactoryFfi;
      } else {
        factory = sqf.databaseFactory;
      }

      final String dbPath;
      final pathOverride = _dbPathOverride;
      if (_inMemory) {
        dbPath = sqf.inMemoryDatabasePath;
      } else if (pathOverride != null && pathOverride.trim().isNotEmpty) {
        final parent = Directory(p.dirname(pathOverride));
        if (!await parent.exists()) {
          await parent.create(recursive: true);
        }
        dbPath = pathOverride;
      } else {
        final docs = await getApplicationDocumentsDirectory();
        final dataDir = Directory(p.join(docs.path, 'BadmintonMasaHakemi'));
        if (!await dataDir.exists()) {
          await dataDir.create(recursive: true);
        }
        dbPath = p.join(dataDir.path, defaultFileName);
      }

      final db = await factory.openDatabase(
        dbPath,
        options: sqf.OpenDatabaseOptions(
          version: _schemaVersion,
          onConfigure: (db) async {
            await db.execute('PRAGMA foreign_keys = ON');
            if (!_inMemory) {
              try {
                await db.rawQuery('PRAGMA journal_mode = WAL');
                await db.rawQuery('PRAGMA synchronous = NORMAL');
              } catch (_) {}
            }
          },
          onCreate: (db, version) async {
            await _createSchema(db);
          },
          onUpgrade: (db, oldVersion, newVersion) async {
            await _createSchema(db);
          },
        ),
      );
      _db = db;
      _isReady = true;
      _lastInitError = null;
      return db;
    } catch (e) {
      _isReady = false;
      _lastInitError = e.toString();
      return null;
    }
  }

  Future<void> _createSchema(sqf.Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS tournaments (
        storage_key TEXT PRIMARY KEY,
        mode TEXT NOT NULL,
        category TEXT NOT NULL,
        file_prefix TEXT NOT NULL DEFAULT '',
        payload_json TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS matches_live (
        id TEXT PRIMARY KEY,
        storage_key TEXT NOT NULL,
        mode TEXT NOT NULL,
        category TEXT NOT NULL,
        match_no INTEGER NOT NULL,
        stage TEXT NOT NULL,
        group_code TEXT NOT NULL DEFAULT '',
        side_a_code TEXT NOT NULL DEFAULT '',
        side_a_name TEXT NOT NULL DEFAULT '',
        side_a_club TEXT NOT NULL DEFAULT '',
        side_b_code TEXT NOT NULL DEFAULT '',
        side_b_name TEXT NOT NULL DEFAULT '',
        side_b_club TEXT NOT NULL DEFAULT '',
        sets_json TEXT NOT NULL DEFAULT '[]',
        score_text TEXT NOT NULL DEFAULT '',
        winner_side TEXT,
        is_bye INTEGER NOT NULL DEFAULT 0,
        is_walkover INTEGER NOT NULL DEFAULT 0,
        court TEXT NOT NULL DEFAULT '',
        referee TEXT NOT NULL DEFAULT '',
        start_time TEXT NOT NULL DEFAULT '',
        end_time TEXT NOT NULL DEFAULT '',
        status TEXT NOT NULL DEFAULT 'pending',
        team_detail_json TEXT,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_matches_live_storage ON matches_live(storage_key, match_no)',
    );

    await db.execute('''
      CREATE TABLE IF NOT EXISTS group_standings_live (
        id TEXT PRIMARY KEY,
        storage_key TEXT NOT NULL,
        mode TEXT NOT NULL,
        category TEXT NOT NULL,
        group_code TEXT NOT NULL,
        rank_order INTEGER NOT NULL,
        kura TEXT NOT NULL,
        player_name TEXT NOT NULL,
        club_name TEXT NOT NULL DEFAULT '',
        played INTEGER NOT NULL DEFAULT 0,
        won INTEGER NOT NULL DEFAULT 0,
        lost INTEGER NOT NULL DEFAULT 0,
        set_diff INTEGER NOT NULL DEFAULT 0,
        point_diff INTEGER NOT NULL DEFAULT 0,
        points INTEGER NOT NULL DEFAULT 0,
        group_done INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_standings_live_storage ON group_standings_live(storage_key, group_code, rank_order)',
    );

    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_kv_store (
        key TEXT PRIMARY KEY,
        value_json TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS cloud_sync_queue (
        sync_key TEXT PRIMARY KEY,
        tournament_code TEXT NOT NULL,
        mode TEXT NOT NULL,
        category TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        payload_hash TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'pending',
        attempts INTEGER NOT NULL DEFAULT 0,
        last_error TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        synced_at TEXT
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_cloud_sync_status ON cloud_sync_queue(status, updated_at)',
    );
  }

  /// Turnuvayı, güncel maç skorlarını ve grup tablolarını tek bir atomik
  /// SQLite işleminde (transaction) yerel diske yazar.
  Future<bool> saveTournament({
    required Tournament tournament,
    required TournamentMode mode,
    String filePrefix = '',
  }) async {
    final db = await database();
    if (db == null) return false;

    final nowIso = DateTime.now().toUtc().toIso8601String();
    final storageKey = LiveBroadcastPayloadBuilder.storageKeyFor(
      mode,
      tournament.category,
    );
    final snapshot = LiveBroadcastPayloadBuilder.build(
      tournament: tournament,
      mode: mode,
      tournamentCode: 'local',
    );
    final rawTournamentJson = jsonEncode(tournament.toJson());

    await db.transaction((txn) async {
      await txn.insert(
        'tournaments',
        <String, Object?>{
          'storage_key': storageKey,
          'mode': mode.name,
          'category': tournament.category,
          'file_prefix': filePrefix,
          'payload_json': rawTournamentJson,
          'updated_at': nowIso,
        },
        conflictAlgorithm: sqf.ConflictAlgorithm.replace,
      );

      await txn.delete(
        'matches_live',
        where: 'storage_key = ?',
        whereArgs: [storageKey],
      );
      for (final row in snapshot.matchRows) {
        final matchNo = (row['match_no'] as num).toInt();
        final teamDetail = row['team_sub_matches'];
        await txn.insert(
          'matches_live',
          <String, Object?>{
            'id': '$storageKey::M$matchNo',
            'storage_key': storageKey,
            'mode': mode.name,
            'category': tournament.category,
            'match_no': matchNo,
            'stage': (row['stage'] ?? 'G').toString(),
            'group_code': (row['group_code'] ?? '').toString(),
            'side_a_code': (row['side_a_code'] ?? '').toString(),
            'side_a_name': (row['side_a_name'] ?? '').toString(),
            'side_a_club': (row['side_a_club'] ?? '').toString(),
            'side_b_code': (row['side_b_code'] ?? '').toString(),
            'side_b_name': (row['side_b_name'] ?? '').toString(),
            'side_b_club': (row['side_b_club'] ?? '').toString(),
            'sets_json': jsonEncode(row['sets'] ?? const []),
            'score_text': (row['score_text'] ?? '').toString(),
            'winner_side': row['winner_side']?.toString(),
            'is_bye': (row['is_bye'] == true) ? 1 : 0,
            'is_walkover': (row['is_walkover'] == true) ? 1 : 0,
            'court': (row['court'] ?? '').toString(),
            'referee': (row['referee'] ?? '').toString(),
            'start_time': (row['start_time'] ?? '').toString(),
            'end_time': (row['end_time'] ?? '').toString(),
            'status': (row['status'] ?? 'pending').toString(),
            'team_detail_json': teamDetail == null ? null : jsonEncode(teamDetail),
            'updated_at': nowIso,
          },
          conflictAlgorithm: sqf.ConflictAlgorithm.replace,
        );
      }

      await txn.delete(
        'group_standings_live',
        where: 'storage_key = ?',
        whereArgs: [storageKey],
      );
      for (final row in snapshot.standingRows) {
        final g = (row['group_code'] ?? '').toString();
        final kura = (row['kura'] ?? '').toString();
        await txn.insert(
          'group_standings_live',
          <String, Object?>{
            'id': '$storageKey::$g::$kura',
            'storage_key': storageKey,
            'mode': mode.name,
            'category': tournament.category,
            'group_code': g,
            'rank_order': (row['rank_order'] as num?)?.toInt() ?? 0,
            'kura': kura,
            'player_name': (row['player_name'] ?? '').toString(),
            'club_name': (row['club_name'] ?? '').toString(),
            'played': (row['played'] as num?)?.toInt() ?? 0,
            'won': (row['won'] as num?)?.toInt() ?? 0,
            'lost': (row['lost'] as num?)?.toInt() ?? 0,
            'set_diff': (row['set_diff'] as num?)?.toInt() ?? 0,
            'point_diff': (row['point_diff'] as num?)?.toInt() ?? 0,
            'points': (row['points'] as num?)?.toInt() ?? 0,
            'group_done': (row['group_done'] == true) ? 1 : 0,
            'updated_at': nowIso,
          },
          conflictAlgorithm: sqf.ConflictAlgorithm.replace,
        );
      }
    });

    return true;
  }

  Future<Tournament?> loadTournament({
    required TournamentMode mode,
    required String category,
  }) async {
    final db = await database();
    if (db == null) return null;
    final storageKey = LiveBroadcastPayloadBuilder.storageKeyFor(mode, category);
    final rows = await db.query(
      'tournaments',
      columns: const ['payload_json'],
      where: 'storage_key = ?',
      whereArgs: [storageKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final raw = rows.first['payload_json']?.toString();
    if (raw == null || raw.isEmpty) return null;
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) {
      return Tournament.fromJson(decoded, fallbackCategory: category);
    }
    if (decoded is Map) {
      return Tournament.fromJson(
        Map<String, dynamic>.from(decoded),
        fallbackCategory: category,
      );
    }
    return null;
  }

  Future<List<Map<String, Object?>>> loadMatchesLive({
    required TournamentMode mode,
    required String category,
  }) async {
    final db = await database();
    if (db == null) return const [];
    final storageKey = LiveBroadcastPayloadBuilder.storageKeyFor(mode, category);
    return db.query(
      'matches_live',
      where: 'storage_key = ?',
      whereArgs: [storageKey],
      orderBy: 'match_no ASC',
    );
  }

  Future<List<Map<String, Object?>>> loadGroupStandingsLive({
    required TournamentMode mode,
    required String category,
  }) async {
    final db = await database();
    if (db == null) return const [];
    final storageKey = LiveBroadcastPayloadBuilder.storageKeyFor(mode, category);
    return db.query(
      'group_standings_live',
      where: 'storage_key = ?',
      whereArgs: [storageKey],
      orderBy: 'group_code ASC, rank_order ASC',
    );
  }

  Future<Map<String, dynamic>?> getKvJson(String key) async {
    final db = await database();
    if (db == null) return null;
    final rows = await db.query(
      'app_kv_store',
      columns: const ['value_json'],
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final raw = rows.first['value_json']?.toString();
    if (raw == null || raw.isEmpty) return null;
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) return decoded;
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
    return null;
  }

  Future<bool> setKvJson(String key, Map<String, dynamic> value) async {
    final db = await database();
    if (db == null) return false;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await db.insert(
      'app_kv_store',
      <String, Object?>{
        'key': key,
        'value_json': jsonEncode(value),
        'updated_at': nowIso,
      },
      conflictAlgorithm: sqf.ConflictAlgorithm.replace,
    );
    return true;
  }

  /// Canlı yayın paketi değiştiğinde çevrimdışı senkronizasyon kuyruğuna ekler/günceller.
  ///
  /// Aynı [syncKey] için daha önce aynı [payloadHash] başarıyla gönderilmişse
  /// ve [force] false ise gereksiz ağ gönderimi oluşturmaz (`false` döner).
  Future<bool> enqueueSyncSnapshot(
    LiveCategorySnapshot snapshot, {
    bool force = false,
  }) async {
    final db = await database();
    if (db == null) return false;

    final syncKey = snapshot.storageKey;
    if (!force) {
      final existing = await db.query(
        'cloud_sync_queue',
        columns: const ['payload_hash', 'status', 'tournament_code'],
        where: 'sync_key = ?',
        whereArgs: [syncKey],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        final prevHash = existing.first['payload_hash']?.toString();
        final prevStatus = existing.first['status']?.toString();
        final prevCode = existing.first['tournament_code']?.toString();
        if (prevHash == snapshot.payloadHash &&
            prevCode == snapshot.tournamentCode &&
            prevStatus == 'synced') {
          return false;
        }
      }
    }

    final nowIso = DateTime.now().toUtc().toIso8601String();
    final payloadJson = jsonEncode(snapshot.toQueuePayload());
    await db.insert(
      'cloud_sync_queue',
      <String, Object?>{
        'sync_key': syncKey,
        'tournament_code': snapshot.tournamentCode,
        'mode': snapshot.mode,
        'category': snapshot.category,
        'payload_json': payloadJson,
        'payload_hash': snapshot.payloadHash,
        'status': 'pending',
        'attempts': 0,
        'last_error': null,
        'created_at': nowIso,
        'updated_at': nowIso,
        'synced_at': null,
      },
      conflictAlgorithm: sqf.ConflictAlgorithm.replace,
    );
    return true;
  }

  Future<List<PendingSyncItem>> getPendingSyncItems({int limit = 25}) async {
    final db = await database();
    if (db == null) return const [];
    final rows = await db.query(
      'cloud_sync_queue',
      where: "status != 'synced'",
      orderBy: 'updated_at ASC',
      limit: limit,
    );
    return rows.map(PendingSyncItem.fromDbRow).toList();
  }

  Future<int> countPendingSyncItems() async {
    final db = await database();
    if (db == null) return 0;
    final res = await db.rawQuery(
      "SELECT COUNT(*) AS cnt FROM cloud_sync_queue WHERE status != 'synced'",
    );
    if (res.isEmpty) return 0;
    return (res.first['cnt'] as num?)?.toInt() ?? 0;
  }

  /// Yalnızca [payloadHash] hâlâ eşleşiyorsa kaydı `synced` olarak işaretler;
  /// yükleme sırasında yeni bir skor girildiyse yeni bekleyen kaydı ezmez.
  Future<void> markSyncSuccess({
    required String syncKey,
    required String payloadHash,
  }) async {
    final db = await database();
    if (db == null) return;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await db.update(
      'cloud_sync_queue',
      <String, Object?>{
        'status': 'synced',
        'last_error': null,
        'synced_at': nowIso,
        'updated_at': nowIso,
      },
      where: 'sync_key = ? AND payload_hash = ?',
      whereArgs: [syncKey, payloadHash],
    );
  }

  Future<void> markSyncFailure({
    required String syncKey,
    required String errorMessage,
    bool isOffline = false,
  }) async {
    final db = await database();
    if (db == null) return;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await db.rawUpdate(
      '''
      UPDATE cloud_sync_queue
      SET status = ?,
          attempts = attempts + 1,
          last_error = ?,
          updated_at = ?
      WHERE sync_key = ? AND status != 'synced'
      ''',
      [
        isOffline ? 'pending' : 'failed',
        errorMessage,
        nowIso,
        syncKey,
      ],
    );
  }

  Future<DateTime?> getLastSyncedAt() async {
    final db = await database();
    if (db == null) return null;
    final rows = await db.rawQuery(
      "SELECT MAX(synced_at) AS last_ts FROM cloud_sync_queue WHERE synced_at IS NOT NULL",
    );
    if (rows.isEmpty) return null;
    final raw = rows.first['last_ts']?.toString();
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw)?.toLocal();
  }

  Future<void> clearSyncQueue() async {
    final db = await database();
    if (db == null) return;
    await db.delete('cloud_sync_queue');
  }

  Future<void> close() async {
    final current = _db;
    _db = null;
    _isReady = false;
    if (current != null && current.isOpen) {
      await current.close();
    }
  }
}
