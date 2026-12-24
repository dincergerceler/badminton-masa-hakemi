import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'badminton_core.dart';
import 'live_broadcast_models.dart';
import 'local_database.dart';
import 'school_sports_mode.dart';
import 'team_match_model.dart';

/// Yerel öncelikli depolama servisi.
///
/// 1) Tüm turnuva kayıtları, maç skorları, grup tabloları, okul kadroları ve
///    kura oturumları öncelikle yerel SQLite (`badminton_masa_hakemi.db`)
///    veritabanına atomik işlemle yazılır.
/// 2) İlk açılışta eski JSON dosyaları varsa otomatik olarak SQLite'a aktarılır.
/// 3) Eski JSON dosya yansısı ve elektrik kesintisi otomatik yedeği geriye dönük
///    uyumluluk için ikincil olarak korunur.
class StorageService {
  static const String _kvSchoolRosters = 'school_rosters';
  static const String _kvSchoolTeamMatches = 'school_team_matches';
  static const String _kvDrawSessions = 'draw_sessions';

  final LocalDatabase _localDb;
  final Directory? _dataDirOverride;

  StorageService({
    LocalDatabase? localDb,
    Directory? dataDirOverride,
  })  : _localDb = localDb ?? LocalDatabase.instance,
        _dataDirOverride = dataDirOverride;

  LocalDatabase get localDb => _localDb;

  Future<Directory> _dataDir() async {
    final overrideDir = _dataDirOverride;
    if (overrideDir != null) {
      if (!await overrideDir.exists()) {
        await overrideDir.create(recursive: true);
      }
      return overrideDir;
    }
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'BadmintonMasaHakemi'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> _fileForCategory(String category, {String filePrefix = ''}) async {
    final dir = await _dataDir();
    return File(p.join(dir.path, '${filePrefix}turnuva_${catSlug(category)}.json'));
  }

  Future<Map<String, Tournament>> loadAllCategories({
    List<String> categories = kCategories,
    int defaultGroups = 2,
    int defaultGroupSize = 4,
    String filePrefix = '',
    TournamentMode? mode,
  }) async {
    final map = <String, Tournament>{};
    for (final cat in categories) {
      final resolvedMode = mode ??
          LiveBroadcastPayloadBuilder.inferMode(cat, filePrefix: filePrefix);

      // 1) Öncelik: Yerel SQLite veritabanı
      try {
        final fromSqlite = await _localDb.loadTournament(
          mode: resolvedMode,
          category: cat,
        );
        if (fromSqlite != null) {
          map[cat] = fromSqlite;
          continue;
        }
      } catch (_) {}

      // 2) SQLite'ta yoksa mevcut JSON dosyasından oku ve SQLite'a otomatik aktar
      try {
        final file = await _fileForCategory(cat, filePrefix: filePrefix);
        final tmpFile = File('${file.path}.tmp');
        if (await tmpFile.exists()) {
          try {
            await tmpFile.delete();
          } catch (_) {}
        }
        if (await file.exists()) {
          final raw = await file.readAsString();
          final jsonMap = jsonDecode(raw) as Map<String, dynamic>;
          final migrated = Tournament.fromJson(jsonMap, fallbackCategory: cat);
          map[cat] = migrated;
          await _localDb.saveTournament(
            tournament: migrated,
            mode: resolvedMode,
            filePrefix: filePrefix,
          );
          continue;
        }
      } catch (_) {}

      // 3) İlk kez açılan boş kategori
      map[cat] = Tournament(
        category: cat,
        nGroups: defaultGroups,
        groupSize: defaultGroupSize,
        sharedThirds: true,
      );
    }
    return map;
  }

  Future<void> loadSchoolRosters() async {
    try {
      final fromSqlite = await _localDb.getKvJson(_kvSchoolRosters);
      if (fromSqlite != null) {
        SchoolSportsStore.importAll(fromSqlite);
        return;
      }
    } catch (_) {}

    try {
      final dir = await _dataDir();
      final file = File(p.join(dir.path, 'okul_sporlari_kadrolar.json'));
      if (await file.exists()) {
        final raw = await file.readAsString();
        final decoded = jsonDecode(raw);
        Map<String, dynamic>? parsed;
        if (decoded is Map<String, dynamic>) {
          parsed = decoded;
        } else if (decoded is Map) {
          parsed = Map<String, dynamic>.from(decoded);
        }
        if (parsed != null) {
          SchoolSportsStore.importAll(parsed);
          await _localDb.setKvJson(_kvSchoolRosters, parsed);
        }
      }
    } catch (_) {}
  }

  Future<void> saveSchoolRosters() async {
    final exported = SchoolSportsStore.exportAll();
    // 1) Öncelik: Yerel SQLite
    try {
      await _localDb.setKvJson(_kvSchoolRosters, exported);
    } catch (_) {}

    // 2) İkincil uyumluluk JSON yansısı
    try {
      final dir = await _dataDir();
      final file = File(p.join(dir.path, 'okul_sporlari_kadrolar.json'));
      await file.writeAsString(const JsonEncoder.withIndent('  ').convert(exported));
      await saveSchoolTeamMatches();
    } catch (_) {}
  }

  Future<void> loadSchoolTeamMatches() async {
    try {
      final fromSqlite = await _localDb.getKvJson(_kvSchoolTeamMatches);
      if (fromSqlite != null) {
        TeamMatchStore.importAll(fromSqlite);
        return;
      }
    } catch (_) {}

    try {
      final dir = await _dataDir();
      final file = File(p.join(dir.path, 'okul_sporlari_eslestirmeler.json'));
      if (await file.exists()) {
        final raw = await file.readAsString();
        final decoded = jsonDecode(raw);
        Map<String, dynamic>? parsed;
        if (decoded is Map<String, dynamic>) {
          parsed = decoded;
        } else if (decoded is Map) {
          parsed = Map<String, dynamic>.from(decoded);
        }
        if (parsed != null) {
          TeamMatchStore.importAll(parsed);
          await _localDb.setKvJson(_kvSchoolTeamMatches, parsed);
        }
      }
    } catch (_) {}
  }

  Future<void> saveSchoolTeamMatches() async {
    final exported = TeamMatchStore.exportAll();
    // 1) Öncelik: Yerel SQLite
    try {
      await _localDb.setKvJson(_kvSchoolTeamMatches, exported);
    } catch (_) {}

    // 2) İkincil uyumluluk JSON yansısı
    try {
      final dir = await _dataDir();
      final file = File(p.join(dir.path, 'okul_sporlari_eslestirmeler.json'));
      await file.writeAsString(const JsonEncoder.withIndent('  ').convert(exported));
    } catch (_) {}
  }

  Future<Map<String, dynamic>?> loadDrawSessions() async {
    try {
      final fromSqlite = await _localDb.getKvJson(_kvDrawSessions);
      if (fromSqlite != null) return fromSqlite;
    } catch (_) {}

    try {
      final dir = await _dataDir();
      final file = File(p.join(dir.path, 'draw_sessions.json'));
      if (await file.exists()) {
        final raw = await file.readAsString();
        final decoded = jsonDecode(raw);
        Map<String, dynamic>? parsed;
        if (decoded is Map<String, dynamic>) {
          parsed = decoded;
        } else if (decoded is Map) {
          parsed = Map<String, dynamic>.from(decoded);
        }
        if (parsed != null) {
          await _localDb.setKvJson(_kvDrawSessions, parsed);
          return parsed;
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> saveDrawSessions(Map<String, dynamic> data) async {
    // 1) Öncelik: Yerel SQLite
    try {
      await _localDb.setKvJson(_kvDrawSessions, data);
    } catch (_) {}

    // 2) İkincil uyumluluk JSON yansısı
    try {
      final dir = await _dataDir();
      final file = File(p.join(dir.path, 'draw_sessions.json'));
      await file.writeAsString(const JsonEncoder.withIndent('  ').convert(data));
    } catch (_) {}
  }

  /// Turnuvayı, maç skorlarını ve grup tablolarını ÖNCELİKLE yerel SQLite
  /// veritabanına kaydeder; ardından geriye dönük uyumluluk JSON dosyasını günceller.
  Future<void> saveCategory(
    Tournament t, {
    String filePrefix = '',
    TournamentMode? mode,
  }) async {
    final resolvedMode = mode ??
        LiveBroadcastPayloadBuilder.inferMode(t.category, filePrefix: filePrefix);

    // 1) ÖNCELİKLİ KAYIT: Yerel SQLite (tournaments + matches_live + group_standings_live)
    try {
      await _localDb.saveTournament(
        tournament: t,
        mode: resolvedMode,
        filePrefix: filePrefix,
      );
    } catch (_) {}

    // 2) İkincil JSON uyumluluk yansısı (atomic .tmp -> rename)
    try {
      final file = await _fileForCategory(t.category, filePrefix: filePrefix);
      final parentDir = file.parent;
      if (!await parentDir.exists()) {
        await parentDir.create(recursive: true);
      }
      final payload = t.toPrettyJson();
      final tmpFile = File('${file.path}.tmp');

      await tmpFile.writeAsString(payload, flush: true);
      if (!await tmpFile.exists()) {
        await file.writeAsString(payload, flush: true);
        return;
      }

      bool renamed = false;
      for (int attempt = 0; attempt < 4; attempt++) {
        try {
          if (await file.exists()) {
            await file.delete();
          }
          if (await tmpFile.exists()) {
            await tmpFile.rename(file.path);
            renamed = true;
            break;
          }
        } catch (_) {
          await Future<void>.delayed(Duration(milliseconds: 35 * (attempt + 1)));
        }
      }

      if (!renamed) {
        await file.writeAsString(payload, flush: true);
        if (await tmpFile.exists()) {
          try {
            await tmpFile.delete();
          } catch (_) {}
        }
      }
    } catch (_) {
      try {
        final file = await _fileForCategory(t.category, filePrefix: filePrefix);
        await file.writeAsString(t.toPrettyJson(), flush: true);
      } catch (_) {}
    }
  }

  Future<void> saveAll(
    Map<String, Tournament> all, {
    String filePrefix = '',
    TournamentMode? mode,
  }) async {
    for (final t in all.values) {
      await saveCategory(t, filePrefix: filePrefix, mode: mode);
    }
  }

  /// Ani elektrik kesintisi veya bilgisayar kapanmasına karşı,
  /// önce geçici (.tmp) dosyaya yazıp sonra hedef dosyanın üzerine taşıyarak
  /// Belgeler\BadmintonMasaHakemi klasörüne bozulmayan anlık tam yedek (Save) alır.
  Future<void> saveAutoBackupSnapshot({
    required String modeName,
    required Map<String, dynamic> payload,
  }) async {
    try {
      await _localDb.setKvJson('auto_backup_$modeName', payload);
    } catch (_) {}

    try {
      final dir = await _dataDir();
      final targetPath = p.join(dir.path, 'otomatik_yedek_$modeName.json');
      final prevPath = p.join(dir.path, 'otomatik_yedek_${modeName}_onceki.json');
      final tmpFile = File('$targetPath.tmp');
      final jsonText = const JsonEncoder.withIndent('  ').convert(payload);
      await tmpFile.writeAsString(jsonText, flush: true);

      final targetFile = File(targetPath);
      if (await targetFile.exists()) {
        final prevFile = File(prevPath);
        if (await prevFile.exists()) {
          await prevFile.delete();
        }
        await targetFile.rename(prevPath);
      }
      await tmpFile.rename(targetPath);
    } catch (_) {}
  }

  Future<String> dataFolderPath() async {
    final dir = await _dataDir();
    return dir.path;
  }
}
