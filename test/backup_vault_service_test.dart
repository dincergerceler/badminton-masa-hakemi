import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:badminton_masa_hakemi/core/backup_vault_service.dart';
import 'package:badminton_masa_hakemi/core/live_broadcast_models.dart';
import 'package:badminton_masa_hakemi/core/live_broadcast_service.dart';
import 'package:badminton_masa_hakemi/core/school_sports_mode.dart';

void main() {
  test('Local and cloud backup vault saves, lists, restores and deletes with Turkish chars', () async {
    final tmpDir = await Directory.systemTemp.createTemp('vault_test_');
    addTearDown(() async {
      if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
    });

    final cloudRows = <Map<String, dynamic>>[];

    final mockClient = MockClient((request) async {
      final token = request.headers['x-device-sync-token'] ?? '';
      if (token.isEmpty) {
        return http.Response('{"message":"unauthorized"}', 401);
      }

      if (request.method == 'POST') {
        final body = Map<String, dynamic>.from(jsonDecode(request.body) as Map);
        cloudRows.insert(0, body);
        return http.Response('', 201);
      }

      if (request.method == 'GET') {
        final idParam = request.url.queryParameters['id'];
        if (idParam != null && idParam.startsWith('eq.')) {
          final id = idParam.substring(3);
          final found = cloudRows.where((r) => r['id'] == id && r['sync_token'] == token).toList();
          return http.Response.bytes(
            utf8.encode(jsonEncode(found)),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        final matching = cloudRows.where((r) => r['sync_token'] == token).toList();
        return http.Response.bytes(
          utf8.encode(jsonEncode(matching)),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }

      if (request.method == 'DELETE') {
        final idParam = request.url.queryParameters['id'] ?? '';
        final id = idParam.startsWith('eq.') ? idParam.substring(3) : idParam;
        cloudRows.removeWhere((r) => r['id'] == id && r['sync_token'] == token);
        return http.Response('', 204);
      }

      return http.Response('not found', 404);
    });

    final broadcast = LiveBroadcastService(httpClient: mockClient);
    broadcast.configNotifier.value = const LiveBroadcastConfig(
      enabled: true,
      supabaseUrl: 'https://demo.supabase.co',
      supabaseAnonKey: 'demo-key',
      tournamentCode: 'bursa-2026',
      broadcastSecret: '123456',
      deviceSyncEnabled: true,
    );

    final vault = BackupVaultService(
      broadcastService: broadcast,
      httpClient: mockClient,
      localDirOverride: tmpDir,
    );

    final samplePayload = <String, dynamic>{
      'format': 'badminton_masa_hakemi_full_backup_v2',
      'mode': TournamentMode.ilBirinciligi.name,
      'players': ['İSMAİL KANTAR', 'ŞEYMA GÜNEŞ'],
    };

    // 1) Local save / list / restore / delete
    final locSave = await vault.saveLocalBackup(
      payload: samplePayload,
      mode: TournamentMode.ilBirinciligi,
      label: 'SIFIRLAMA ÖNCESİ OTOMATİK',
      isAuto: true,
    );
    expect(locSave.ok, isTrue);
    final locList = await vault.listLocalBackups();
    expect(locList.length, 1);
    expect(locList.first.isAuto, isTrue);

    final locLoaded = await vault.loadLocalBackupPayload(locList.first.id);
    expect(locLoaded.ok, isTrue);
    expect(locLoaded.data!['players'], ['İSMAİL KANTAR', 'ŞEYMA GÜNEŞ']);

    expect(await vault.deleteLocalBackup(locList.first.id), isTrue);
    expect(await vault.listLocalBackups(), isEmpty);

    // 2) Cloud save / list / restore / delete
    final cloudSave = await vault.saveCloudBackup(
      payload: samplePayload,
      mode: TournamentMode.ilBirinciligi,
      label: 'ÖĞLE ARASI ÖNCESİ',
    );
    expect(cloudSave.ok, isTrue, reason: cloudSave.message);

    final cloudList = await vault.listCloudBackups();
    expect(cloudList.ok, isTrue);
    expect(cloudList.data!.length, 1);
    expect(cloudList.data!.first.label, 'ÖĞLE ARASI ÖNCESİ');

    final cloudLoaded = await vault.loadCloudBackupPayload(cloudList.data!.first.id);
    expect(cloudLoaded.ok, isTrue);
    expect(cloudLoaded.data!['players'], ['İSMAİL KANTAR', 'ŞEYMA GÜNEŞ']);

    final cloudDel = await vault.deleteCloudBackup(cloudList.data!.first.id);
    expect(cloudDel.ok, isTrue);
    expect((await vault.listCloudBackups()).data, isEmpty);
  });
}
