import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:badminton_masa_hakemi/core/device_sync_service.dart';
import 'package:badminton_masa_hakemi/core/live_broadcast_models.dart';
import 'package:badminton_masa_hakemi/core/live_broadcast_service.dart';
import 'package:badminton_masa_hakemi/core/school_sports_mode.dart';

void main() {
  test('PC <-> iPhone two-way sync propagates players and scores reliably', () async {
    // Shared in-memory Supabase device_sync_state table with RLS check
    final table = <String, Map<String, dynamic>>{};

    MockClient buildMockSupabase() {
      return MockClient((request) async {
        final token = request.headers['x-device-sync-token'] ?? '';
        if (token.isEmpty) {
          return http.Response('{"message":"unauthorized"}', 401);
        }

        if (request.method == 'POST') {
          final body = Map<String, dynamic>.from(jsonDecode(request.body) as Map);
          final key = body['sync_key'].toString();
          final existing = table[key];
          if (existing != null && existing['sync_token'] != token) {
            return http.Response('{"message":"rls_denied"}', 403);
          }
          table[key] = body;
          return http.Response('', 201);
        }

        if (request.method == 'GET') {
          final rawFilter = request.url.queryParameters['sync_key'] ?? '';
          final key = rawFilter.startsWith('eq.') ? rawFilter.substring(3) : rawFilter;
          final row = table[key];
          if (row == null || row['sync_token'] != token) {
            return http.Response('[]', 200);
          }
          return http.Response.bytes(
            utf8.encode(jsonEncode([row])),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }

        return http.Response('not found', 404);
      });
    }

    const sharedCfg = LiveBroadcastConfig(
      enabled: true,
      supabaseUrl: 'https://demo.supabase.co',
      supabaseAnonKey: 'demo-key',
      tournamentCode: 'bursa-test-2026',
      broadcastSecret: 'gizli123',
      deviceSyncEnabled: true,
    );

    final pcBroadcast = LiveBroadcastService(httpClient: buildMockSupabase());
    pcBroadcast.configNotifier.value = sharedCfg;
    final phoneBroadcast = LiveBroadcastService(httpClient: buildMockSupabase());
    phoneBroadcast.configNotifier.value = sharedCfg;

    Map<String, dynamic> pcState = {
      'mode': 'ilBirinciligi',
      'players': ['ALİ YILMAZ'],
      'exportedAt': '2026-12-19T10:00:00Z',
    };
    Map<String, dynamic> phoneState = {
      'mode': 'ilBirinciligi',
      'players': <String>[],
      'exportedAt': '2026-12-19T10:00:01Z',
    };

    final pcSync = DeviceSyncService(
      broadcastService: pcBroadcast,
      httpClient: buildMockSupabase(),
      deviceIdOverride: 'dev-pc-1',
      deviceLabelOverride: 'Windows PC',
    );
    final phoneSync = DeviceSyncService(
      broadcastService: phoneBroadcast,
      httpClient: buildMockSupabase(),
      deviceIdOverride: 'dev-iphone-1',
      deviceLabelOverride: 'iPhone',
    );

    await pcSync.init(
      payloadBuilder: () async => Map<String, dynamic>.from(pcState),
      modeProvider: () => TournamentMode.ilBirinciligi,
      onRemotePayload: (payload, label, rev) async {
        pcState = Map<String, dynamic>.from(payload);
      },
    );
    await phoneSync.init(
      payloadBuilder: () async => Map<String, dynamic>.from(phoneState),
      modeProvider: () => TournamentMode.ilBirinciligi,
      onRemotePayload: (payload, label, rev) async {
        phoneState = Map<String, dynamic>.from(payload);
      },
    );

    // 1) PC pushes ALİ YILMAZ -> iPhone pulls it
    final pcPush1 = await pcSync.pushNow(force: true);
    expect(pcPush1.ok, isTrue, reason: pcPush1.message);
    expect(pcSync.status.localRevision, 1);

    final phonePull1 = await phoneSync.pullNow();
    expect(phonePull1.ok, isTrue, reason: phonePull1.message);
    expect(phoneState['players'], ['ALİ YILMAZ']);
    expect(phoneSync.status.localRevision, 1);

    // 2) iPhone adds AYŞE DEMİR -> pushes -> PC pulls it automatically
    phoneState = {
      'mode': 'ilBirinciligi',
      'players': ['ALİ YILMAZ', 'AYŞE DEMİR'],
      'exportedAt': '2026-12-19T10:05:00Z',
    };
    final phonePush2 = await phoneSync.pushNow(force: true);
    expect(phonePush2.ok, isTrue, reason: phonePush2.message);
    expect(phoneSync.status.localRevision, 2);

    final pcPull2 = await pcSync.pullNow();
    expect(pcPull2.ok, isTrue, reason: pcPull2.message);
    expect(pcState['players'], ['ALİ YILMAZ', 'AYŞE DEMİR']);
    expect(pcSync.status.localRevision, 2);

    // 3) Re-pulling with no changes does not re-apply or error
    final pcPullNoop = await pcSync.pullNow();
    expect(pcPullNoop.ok, isTrue);
    expect(pcPullNoop.message, contains('güncel'));

    pcSync.dispose();
    phoneSync.dispose();
  });
}
