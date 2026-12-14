import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:badminton_masa_hakemi/core/badminton_core.dart';
import 'package:badminton_masa_hakemi/core/live_broadcast_models.dart';
import 'package:badminton_masa_hakemi/core/live_broadcast_service.dart';
import 'package:badminton_masa_hakemi/core/local_database.dart';
import 'package:badminton_masa_hakemi/core/school_sports_mode.dart';
import 'package:badminton_masa_hakemi/core/spectator_export_service.dart';
import 'package:badminton_masa_hakemi/core/storage_service.dart';
import 'package:badminton_masa_hakemi/core/team_match_model.dart';
import 'package:badminton_masa_hakemi/ui/live_broadcast_studio_dialog.dart';
import 'package:badminton_masa_hakemi/ui/theme.dart';
import 'package:badminton_masa_hakemi/ui/ui_template_shell.dart';

Tournament _sampleTournament() {
  final t = Tournament(category: 'TEK ERKEKLER', nGroups: 1, groupSize: 4);
  t.info['ad'] = 'BURSA İL BİRİNCİLİĞİ';
  t.info['yer'] = 'NİLÜFER SPOR SALONU';
  t.info['tarih'] = '13.12.2026';
  t.info['bashakem'] = 'DİNÇER GERÇELER';
  t.players[0]
    ..ad = 'ALİ YILMAZ'
    ..kulup = 'OSMANGAZİ SK';
  t.players[1]
    ..ad = 'BERK DEMİR'
    ..kulup = 'NİLÜFER SK';
  t.players[2]
    ..ad = 'CAN KAYA'
    ..kulup = 'YILDIRIM SK';
  t.players[3]
    ..ad = 'EMRE ÇELİK'
    ..kulup = 'BURSA BŞB';
  return t;
}

void main() {
  group('Local-first SQLite Storage & JSON Migration', () {
    late Directory tempDir;
    late LocalDatabase db;
    late StorageService storage;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('badminton_sqlite_test_');
      db = LocalDatabase(
        dbPathOverride: p.join(tempDir.path, 'test_badminton.db'),
        forceFfi: true,
      );
      storage = StorageService(localDb: db, dataDirOverride: tempDir);
    });

    tearDown(() async {
      await db.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('saves tournament, normalized match scores, and group standings to SQLite first', () async {
      final t = _sampleTournament();
      t.matchRecord(1)
        ..kort = 'Kort 3'
        ..hakem = 'AHMET HAKEM';
      t.setResult(1, const [
        [21, 14],
        [21, 16],
      ]);

      await storage.saveCategory(t, mode: TournamentMode.ilBirinciligi);

      final loaded = await db.loadTournament(
        mode: TournamentMode.ilBirinciligi,
        category: 'TEK ERKEKLER',
      );
      expect(loaded, isNotNull);
      expect(loaded!.resultOf(1)?.winner, 'A');
      expect(loaded.matchRecord(1).kort, 'Kort 3');

      final matches = await db.loadMatchesLive(
        mode: TournamentMode.ilBirinciligi,
        category: 'TEK ERKEKLER',
      );
      expect(matches.length, t.fixture.length);
      final m1 = matches.firstWhere((r) => r['match_no'] == 1);
      expect(m1['side_a_name'], 'ALİ YILMAZ');
      expect(m1['side_b_name'], 'BERK DEMİR');
      expect(m1['winner_side'], 'A');
      expect(m1['score_text'], '21-14, 21-16');
      expect(m1['court'], 'Kort 3');
      expect(m1['status'], 'completed');

      final standings = await db.loadGroupStandingsLive(
        mode: TournamentMode.ilBirinciligi,
        category: 'TEK ERKEKLER',
      );
      expect(standings.length, 4);
      expect(standings.first['kura'], 'A1');
      expect(standings.first['points'], 2);
      expect(standings.first['won'], 1);
      expect(standings.first['set_diff'], 2);
    });

    test('automatically migrates existing legacy JSON files into SQLite on first load', () async {
      final legacy = _sampleTournament();
      legacy.setResult(1, const [
        [21, 11],
        [21, 9],
      ]);
      final legacyFile = File(p.join(tempDir.path, 'turnuva_tek_erkekler.json'));
      await legacyFile.writeAsString(legacy.toPrettyJson());

      final loadedMap = await storage.loadAllCategories(
        categories: const ['TEK ERKEKLER'],
        mode: TournamentMode.ilBirinciligi,
      );
      expect(loadedMap['TEK ERKEKLER']?.resultOf(1)?.winner, 'A');

      // Eski JSON dosyasını silsek bile artık SQLite'tan eksiksiz yüklenmeli
      await legacyFile.delete();
      final fromSqliteOnly = await storage.loadAllCategories(
        categories: const ['TEK ERKEKLER'],
        mode: TournamentMode.ilBirinciligi,
      );
      expect(fromSqliteOnly['TEK ERKEKLER']?.resultOf(1)?.scoreText(), '21-11, 21-9');
    });

    test('includes team sub-match sheets in normalized live SQLite records', () async {
      TeamMatchStore.importAll(null);
      final teamT = Tournament(category: 'ERKEK TAKIMI', nGroups: 1, groupSize: 2);
      teamT.players[0].ad = 'TOPHANE MTAL';
      teamT.players[1].ad = 'OSMANGAZİ AL';
      final sheet = TeamMatchStore.sheetFor(
        category: TournamentMode.okulSporlari.storeKey('ERKEK TAKIMI'),
        matchNo: 1,
        groupLabel: 'A GRUBU',
        codeA: 'A1',
        teamA: 'TOPHANE MTAL',
        codeB: 'A2',
        teamB: 'OSMANGAZİ AL',
        rosterA: const ['OYUNCU 1'],
        rosterB: const ['OYUNCU 2'],
      );
      sheet.subMatches[0]
        ..playersA = ['OYUNCU 1']
        ..playersB = ['OYUNCU 2']
        ..sets = [
          [15, 10],
          [15, 12],
        ]
        ..played = true;

      await storage.saveCategory(teamT, mode: TournamentMode.okulSporlari);
      final rows = await db.loadMatchesLive(
        mode: TournamentMode.okulSporlari,
        category: 'ERKEK TAKIMI',
      );
      expect(rows.length, 1);
      expect(rows.first['team_detail_json'], isNotNull);
      expect(rows.first['team_detail_json'].toString(), contains('OYUNCU 1'));
      TeamMatchStore.importAll(null);
    });
  });

  group('Supabase LiveBroadcastService (Offline-First & Auto-Recovery)', () {
    late LocalDatabase db;
    late bool isOnline;
    late List<http.Request> capturedRequests;
    late LiveBroadcastService service;

    LiveBroadcastConfig sampleConfig() => const LiveBroadcastConfig(
          enabled: true,
          supabaseUrl: 'https://demo-project.supabase.co',
          supabaseAnonKey: 'sb_publishable_test_key_123',
          tournamentCode: 'bursa-il-2026',
          broadcastSecret: 'secret-tbf-16',
          autoSync: true,
          retryIntervalSeconds: 10,
        );

    setUp(() async {
      db = LocalDatabase(inMemory: true, forceFfi: true);
      isOnline = true;
      capturedRequests = <http.Request>[];
      final mockClient = MockClient((request) async {
        capturedRequests.add(request);
        if (!isOnline) {
          throw const SocketException('Failed host lookup: demo-project.supabase.co');
        }
        return http.Response('', 201);
      });
      service = LiveBroadcastService(
        localDb: db,
        httpClient: mockClient,
        debounceDuration: const Duration(milliseconds: 20),
        requestTimeout: const Duration(seconds: 2),
      );
      await service.init(enableBackgroundTimer: false);
    });

    tearDown(() async {
      service.dispose();
      await db.close();
    });

    test('queues updates silently when offline, coalesces changes, and syncs latest state once online', () async {
      await service.updateConfig(sampleConfig(), triggerSyncIfEnabled: false);

      // 1) İnternet kesik: skor 1 girilir -> hata vermeden SQLite kuyruğuna alınır
      isOnline = false;
      final t = _sampleTournament();
      t.setResult(1, const [
        [21, 15],
        [21, 13],
      ]);

      await service.notifyCategoryChanged(
        tournament: t,
        mode: TournamentMode.ilBirinciligi,
        immediateFlush: true,
      );

      expect(service.status.state, LiveSyncConnectionState.offlinePending);
      expect(service.status.pendingCount, 1);
      expect(service.status.lastSyncedAt, isNull);

      // 2) Hâlâ çevrimdışı iken 2. maç skoru girilir -> aynı kategori satırı en güncel haliyle birleştirilir
      t.setResult(3, const [
        [21, 10],
        [21, 12],
      ]);
      await service.notifyCategoryChanged(
        tournament: t,
        mode: TournamentMode.ilBirinciligi,
        immediateFlush: true,
      );

      expect(service.status.state, LiveSyncConnectionState.offlinePending);
      expect(service.status.pendingCount, 1);
      final pendingRows = await db.getPendingSyncItems();
      expect(pendingRows.length, 1);

      // 3) İnternet geri gelir -> bekleyen güncel durum Supabase'e aktarılır
      capturedRequests.clear();
      isOnline = true;
      final synced = await service.flushPending();

      expect(synced, isTrue);
      expect(service.status.state, LiveSyncConnectionState.online);
      expect(service.status.pendingCount, 0);
      expect(service.status.lastSyncedAt, isNotNull);
      expect(service.status.lastError, isNull);

      // Gönderilen Supabase PostgREST isteklerini ve içeriklerini doğrula
      final postRequests = capturedRequests.where((r) => r.method == 'POST').toList();
      expect(postRequests.length, 3);
      expect(postRequests[0].url.path, '/rest/v1/live_tournaments');
      expect(postRequests[0].headers['apikey'], 'sb_publishable_test_key_123');
      // Yeni sb_publishable_ anahtarı JWT olmadığı için Authorization header gönderilmemeli
      expect(postRequests[0].headers.containsKey(HttpHeaders.authorizationHeader), isFalse);
      expect(postRequests[0].headers['x-broadcast-secret'], 'secret-tbf-16');
      expect(postRequests[0].headers['Prefer'], contains('merge-duplicates'));

      expect(postRequests[1].url.path, '/rest/v1/live_matches');
      final sentMatches = jsonDecode(postRequests[1].body) as List<dynamic>;
      expect(sentMatches.length, t.fixture.length);
      final sentM1 = sentMatches.firstWhere((e) => e['match_no'] == 1);
      final sentM3 = sentMatches.firstWhere((e) => e['match_no'] == 3);
      expect(sentM1['score_text'], '21-15, 21-13');
      expect(sentM3['score_text'], '21-10, 21-12');

      expect(postRequests[2].url.path, '/rest/v1/live_group_standings');
      final sentStandings = jsonDecode(postRequests[2].body) as List<dynamic>;
      expect(sentStandings.length, 4);
      // A1 iki maçı da kazandı -> 4 puanla 1. sırada
      expect(sentStandings.first['kura'], 'A1');
      expect(sentStandings.first['points'], 4);
      expect(sentStandings.first['rank_order'], 1);

      // 4) Değişiklik olmadan tekrar bildirim yapılırsa gereksiz ağ isteği atılmaz
      final countBefore = capturedRequests.length;
      await service.notifyCategoryChanged(
        tournament: t,
        mode: TournamentMode.ilBirinciligi,
        immediateFlush: true,
      );
      expect(capturedRequests.length, countBefore);
    });

    test('protects newer mid-flight score edits from being marked synced by an older upload', () async {
      final firstUploadGate = Completer<void>();
      int tournamentPostCount = 0;
      String? lastUploadedScore;

      final gatedClient = MockClient((request) async {
        if (request.method == 'POST' && request.url.path == '/rest/v1/live_tournaments') {
          tournamentPostCount++;
          if (tournamentPostCount == 1) {
            await firstUploadGate.future;
          }
        }
        if (request.method == 'POST' && request.url.path == '/rest/v1/live_matches') {
          final rows = jsonDecode(request.body) as List<dynamic>;
          final m1 = rows.firstWhere((e) => e['match_no'] == 1);
          lastUploadedScore = m1['score_text']?.toString();
        }
        return http.Response('', 201);
      });

      final gatedService = LiveBroadcastService(
        localDb: db,
        httpClient: gatedClient,
        debounceDuration: const Duration(milliseconds: 10),
      );
      await gatedService.init(enableBackgroundTimer: false);
      await gatedService.updateConfig(sampleConfig(), triggerSyncIfEnabled: false);

      final t = _sampleTournament();
      t.setResult(1, const [
        [21, 18],
        [21, 19],
      ]);

      // İlk yükleme yoldayken duraklatılır
      final firstFlushFuture = gatedService.notifyCategoryChanged(
        tournament: t,
        mode: TournamentMode.ilBirinciligi,
        immediateFlush: true,
      );
      await Future<void>.delayed(const Duration(milliseconds: 30));

      // Yükleme sürerken hakem skoru düzeltir (21-10, 21-8)
      t.setResult(1, const [
        [21, 10],
        [21, 8],
      ]);
      await gatedService.notifyCategoryChanged(
        tournament: t,
        mode: TournamentMode.ilBirinciligi,
        immediateFlush: true,
      );

      // İlk HTTP yanıtı serbest bırakıldığında ikinci güncel skor da otomatik yüklenmeli
      firstUploadGate.complete();
      await firstFlushFuture;
      await Future<void>.delayed(const Duration(milliseconds: 40));

      expect(tournamentPostCount, greaterThanOrEqualTo(2));
      expect(lastUploadedScore, '21-10, 21-8');
      expect(gatedService.status.state, LiveSyncConnectionState.online);
      expect(gatedService.status.pendingCount, 0);

      gatedService.dispose();
    });

    test('testConnection reports clear diagnostics for 200, 401, 404 schema missing, and offline', () async {
      int mockCode = 200;
      String mockBody = '[]';
      bool offlineNow = false;

      final diagService = LiveBroadcastService(
        localDb: db,
        httpClient: MockClient((_) async {
          if (offlineNow) {
            throw const SocketException('No route to host');
          }
          return http.Response(mockBody, mockCode);
        }),
      );

      final cfg = sampleConfig();
      final okRes = await diagService.testConnection(cfg);
      expect(okRes.ok, isTrue);

      mockCode = 401;
      final authRes = await diagService.testConnection(cfg);
      expect(authRes.ok, isFalse);
      expect(authRes.message, contains('401'));

      mockCode = 404;
      mockBody = '{"code":"PGRST205"}';
      final tableRes = await diagService.testConnection(cfg);
      expect(tableRes.ok, isFalse);
      expect(tableRes.message, contains('SQL'));

      offlineNow = true;
      final offRes = await diagService.testConnection(cfg);
      expect(offRes.ok, isFalse);
      expect(offRes.message, contains('İnternet'));

      diagService.dispose();
    });

    test('fetchCloudTournaments groups by code and deleteCloudTournament sends DELETE query', () async {
      final calls = <http.Request>[];
      final cloudService = LiveBroadcastService(
        localDb: db,
        httpClient: MockClient((req) async {
          calls.add(req);
          if (req.method == 'GET') {
            return http.Response(
              jsonEncode([
                {
                  'tournament_code': 'deneme-1',
                  'tournament_name': 'DENEME TURNUVA',
                  'event_date': '13.12.2026',
                  'category': 'TEK ERKEKLER',
                  'updated_at': '2026-12-13T10:00:00Z',
                },
                {
                  'tournament_code': 'deneme-1',
                  'tournament_name': 'DENEME TURNUVA',
                  'event_date': '13.12.2026',
                  'category': 'TEK KIZLAR',
                  'updated_at': '2026-12-13T10:05:00Z',
                },
              ]),
              200,
            );
          }
          if (req.method == 'DELETE') {
            return http.Response('', 204);
          }
          return http.Response('', 400);
        }),
      );

      final cfg = sampleConfig();
      final list = await cloudService.fetchCloudTournaments(cfg);
      expect(list.length, 1);
      expect(list.first.tournamentCode, 'deneme-1');
      expect(list.first.eventDate, '13.12.2026');
      expect(list.first.categoryCount, 2);

      final delRes = await cloudService.deleteCloudTournament(
        cfg: cfg,
        tournamentCode: 'deneme-1',
      );
      expect(delRes.ok, isTrue);
      final deleteReq = calls.firstWhere((r) => r.method == 'DELETE');
      expect(deleteReq.url.path, '/rest/v1/live_tournaments');
      expect(deleteReq.url.queryParameters['tournament_code'], 'eq.deneme-1');

      cloudService.dispose();
    });

    test('publishAllCategories automatically prunes stale cloud categories from previous mode', () async {
      final deletedBroadcastKeys = <String>[];
      final pruneService = LiveBroadcastService(
        localDb: db,
        httpClient: MockClient((req) async {
          if (req.method == 'GET' && req.url.path == '/rest/v1/live_tournaments') {
            return http.Response(
              jsonEncode([
                {'broadcast_key': 'bursa-il-2026::ilBirinciligi::tek_erkekler'},
                {'broadcast_key': 'bursa-il-2026::ilBirinciligi::tek_kizlar'},
                {'broadcast_key': 'bursa-il-2026::okulSporlari::erkek_takimi'},
                {'broadcast_key': 'bursa-il-2026::okulSporlari::kiz_takimi'},
              ]),
              200,
            );
          }
          if (req.method == 'DELETE' && req.url.path == '/rest/v1/live_tournaments') {
            final bk = req.url.queryParameters['broadcast_key'] ?? '';
            if (bk.startsWith('eq.')) {
              deletedBroadcastKeys.add(bk.substring(3));
            }
            return http.Response('', 204);
          }
          return http.Response('', 201);
        }),
        debounceDuration: const Duration(milliseconds: 10),
      );

      await pruneService.init(enableBackgroundTimer: false);
      await pruneService.updateConfig(sampleConfig(), triggerSyncIfEnabled: false);

      final t1 = _sampleTournament();
      final t2 = Tournament(category: 'TEK KIZLAR', nGroups: 1, groupSize: 4);

      await pruneService.publishAllCategories(
        categoriesMap: {
          'TEK ERKEKLER': t1,
          'TEK KIZLAR': t2,
        },
        mode: TournamentMode.ilBirinciligi,
      );

      expect(
        deletedBroadcastKeys,
        unorderedEquals([
          'bursa-il-2026::okulSporlari::erkek_takimi',
          'bursa-il-2026::okulSporlari::kiz_takimi',
        ]),
      );
      expect(
        deletedBroadcastKeys.any((k) => k.contains('ilBirinciligi')),
        isFalse,
      );

      pruneService.dispose();
    });

    test('SpectatorExportService customizes Supabase URL/Key and copies static files', () async {
      final tempOut = await Directory.systemTemp.createTemp('badminton_web_export_');
      try {
        final cfg = const LiveBroadcastConfig(
          enabled: true,
          supabaseUrl: 'https://ankara-badminton.supabase.co/',
          supabaseAnonKey: 'sb_publishable_ankara_key_999',
          tournamentCode: 'ankara-2026',
        );
        final res = await SpectatorExportService.exportSpectatorFolder(
          config: cfg,
          targetParentDir: tempOut.path,
          templateDirOverride: p.join(Directory.current.path, 'web_spectator'),
        );

        expect(p.basename(res.folderPath), 'web_spectator');
        expect(await File(res.indexFilePath).exists(), isTrue);
        expect(await File(p.join(res.folderPath, 'tbf_logo.png')).exists(), isTrue);

        final html = await File(res.indexFilePath).readAsString();
        expect(html, contains('supabaseUrl: "https://ankara-badminton.supabase.co"'));
        expect(html, contains('supabaseKey: "sb_publishable_ankara_key_999"'));
        expect(html, contains('accessSecretHash: ""'));
        expect(html, contains('tbf_logo.png'));

        // Dinamik Supabase doğrulaması nedeniyle HTML içine statik parola özeti gömülmemeli
        final protectedCfg = cfg.copyWith(broadcastSecret: 'Bursa-2026-Gizli!');
        final protectedRes = await SpectatorExportService.exportSpectatorFolder(
          config: protectedCfg,
          targetParentDir: tempOut.path,
          templateDirOverride: p.join(Directory.current.path, 'web_spectator'),
        );
        final protectedHtml = await File(protectedRes.indexFilePath).readAsString();
        expect(protectedHtml, contains('accessSecretHash: ""'));
        expect(protectedHtml, contains('broadcast_secret_hash'));
        expect(protectedHtml, isNot(contains('Bursa-2026-Gizli!')));
      } finally {
        if (await tempOut.exists()) {
          await tempOut.delete(recursive: true);
        }
      }
    });

    test('BroadcastSecretHasher matches SHA-256 vector and write validation blocks mismatched secret', () async {
      // FIPS 180-4 SHA-256 standart test vektörü ("abc")
      expect(
        BroadcastSecretHasher.sha256Hex('abc'),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
      expect(BroadcastSecretHasher.sha256Hex('   '), '');

      var cloudSecretHash = BroadcastSecretHasher.sha256Hex('dogru-anahtar-16');
      final postCalls = <http.Request>[];
      final patchCalls = <http.Request>[];

      final secretDb = LocalDatabase(inMemory: true, forceFfi: true);
      final secretClient = MockClient((request) async {
        if (request.method == 'GET' && request.url.path == '/rest/v1/live_tournaments') {
          return http.Response(
            jsonEncode([
              {
                'broadcast_key': 'korumali-turnuva::ilBirinciligi::tek-erkekler',
                'broadcast_secret_hash': cloudSecretHash,
              },
            ]),
            200,
          );
        }
        if (request.method == 'PATCH' && request.url.path == '/rest/v1/live_tournaments') {
          patchCalls.add(request);
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          cloudSecretHash = (body['broadcast_secret_hash'] ?? '').toString();
          return http.Response('', 204);
        }
        if (request.method == 'POST') {
          postCalls.add(request);
        }
        return http.Response('', 201);
      });

      final secretSvc = LiveBroadcastService(
        localDb: secretDb,
        httpClient: secretClient,
        debounceDuration: const Duration(milliseconds: 20),
        requestTimeout: const Duration(seconds: 2),
      );
      await secretSvc.init(enableBackgroundTimer: false);

      try {
        final t = _sampleTournament();

        // 1) Yanlış gizli anahtarla gönderim engellenmeli (POST atılmamalı)
        await secretSvc.updateConfig(
          const LiveBroadcastConfig(
            enabled: true,
            supabaseUrl: 'https://demo-project.supabase.co',
            supabaseAnonKey: 'sb_publishable_test_key_123',
            tournamentCode: 'korumali-turnuva',
            broadcastSecret: 'yanlis-anahtar',
          ),
          triggerSyncIfEnabled: false,
        );
        await secretSvc.publishAllCategories(
          categoriesMap: {'TEK ERKEKLER': t},
          mode: TournamentMode.ilBirinciligi,
        );
        expect(postCalls, isEmpty);
        expect(secretSvc.status.state, LiveSyncConnectionState.errorPending);
        expect(secretSvc.status.lastError, contains('uyuşmuyor'));

        // 2) Doğru gizli anahtarla gönderim başarılı olmalı ve hash başlığı/sütunu gönderilmeli
        await secretSvc.updateConfig(
          const LiveBroadcastConfig(
            enabled: true,
            supabaseUrl: 'https://demo-project.supabase.co',
            supabaseAnonKey: 'sb_publishable_test_key_123',
            tournamentCode: 'korumali-turnuva',
            broadcastSecret: 'dogru-anahtar-16',
          ),
          triggerSyncIfEnabled: false,
        );
        await secretSvc.publishAllCategories(
          categoriesMap: {'TEK ERKEKLER': t},
          mode: TournamentMode.ilBirinciligi,
        );
        expect(secretSvc.status.state, LiveSyncConnectionState.online);
        expect(postCalls.isNotEmpty, isTrue);
        final tournamentPost = postCalls.firstWhere(
          (r) => r.url.path == '/rest/v1/live_tournaments',
        );
        expect(tournamentPost.headers['x-broadcast-secret-hash'], cloudSecretHash);
        final sentBody = jsonDecode(tournamentPost.body) as List<dynamic>;
        expect(sentBody.first['broadcast_secret_hash'], cloudSecretHash);

        // 3) Tek tıkla şifre değiştirme (eski anahtar başlıkta, yeni anahtar gövdede)
        final newHash = BroadcastSecretHasher.sha256Hex('yeni-anahtar-99');
        final rotateRes = await secretSvc.syncTournamentSecret(
          nextConfig: const LiveBroadcastConfig(
            enabled: true,
            supabaseUrl: 'https://demo-project.supabase.co',
            supabaseAnonKey: 'sb_publishable_test_key_123',
            tournamentCode: 'korumali-turnuva',
            broadcastSecret: 'yeni-anahtar-99',
          ),
          previousSecret: 'dogru-anahtar-16',
        );
        expect(rotateRes.ok, isTrue);
        expect(patchCalls.length, 1);
        expect(
          patchCalls.last.headers['x-broadcast-secret-hash'],
          BroadcastSecretHasher.sha256Hex('dogru-anahtar-16'),
        );
        expect(cloudSecretHash, newHash);

        // 4) Şifreyi tamamen silip herkese açık yapma
        final clearRes = await secretSvc.syncTournamentSecret(
          nextConfig: const LiveBroadcastConfig(
            enabled: true,
            supabaseUrl: 'https://demo-project.supabase.co',
            supabaseAnonKey: 'sb_publishable_test_key_123',
            tournamentCode: 'korumali-turnuva',
            broadcastSecret: '',
          ),
          previousSecret: 'yeni-anahtar-99',
        );
        expect(clearRes.ok, isTrue);
        expect(cloudSecretHash, '');
      } finally {
        secretSvc.dispose();
        await secretDb.close();
      }
    });
  });

  group('Live Broadcast UI Widgets', () {
    testWidgets('LiveBroadcastStatusChip reflects offline queue and Studio dialog runs test cleanly', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = LocalDatabase(inMemory: true, forceFfi: true);
      final service = LiveBroadcastService(
        localDb: db,
        httpClient: MockClient((_) async => http.Response('[]', 200)),
      );
      await tester.runAsync(() => service.init(enableBackgroundTimer: false));
      service.statusNotifier.value = const LiveSyncStatus(
        state: LiveSyncConnectionState.offlinePending,
        pendingCount: 2,
        sqliteReady: true,
      );

      final t = _sampleTournament();
      final spec = AppUiTemplates.byId('solar_rally');
      final theme = AppUiTemplates.applyToTheme(AppTheme.light(), spec);

      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: LiveBroadcastStatusChip(
                  service: service,
                  lightHeader: false,
                  onTap: () => showLiveBroadcastStudioDialog(
                    context: ctx,
                    activeCategoriesMap: {'TEK ERKEKLER': t},
                    currentTournament: t,
                    mode: TournamentMode.ilBirinciligi,
                    service: service,
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Çevrimdışı (2)'), findsOneWidget);

      await tester.tap(find.text('Çevrimdışı (2)'));
      await tester.pumpAndSettle();

      expect(find.text('Canlı Yayın & Çevrimdışı Senkronizasyon'), findsOneWidget);
      expect(find.text('SQLite Aktif'), findsOneWidget);
      expect(find.text('SQL Tablo Şemasını Kopyala'), findsOneWidget);

      // URL ve Anon Key girip bağlantı testine bas
      await tester.enterText(
        find.widgetWithText(TextField, 'Supabase Proje URL'),
        'https://demo-project.supabase.co',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Supabase Anon / Publishable Key'),
        'sb_anon_demo_123',
      );
      await tester.ensureVisible(find.text('Bağlantıyı Test Et'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bağlantıyı Test Et'));
      await tester.pumpAndSettle();

      expect(
        find.text('Bağlantı başarılı! Supabase canlı yayın tabloları hazır.'),
        findsOneWidget,
      );

      AppUiTemplates.setActiveId('classic');
      service.dispose();
      await tester.runAsync(() => db.close());
    });
  });
}
