import 'dart:convert';
import 'dart:typed_data';
import 'badminton_core.dart';
import 'school_sports_mode.dart';
import 'team_match_model.dart';

/// Yayın gizli anahtarı için bağımlılıksız, platform bağımsız SHA-256 (UTF-8)
/// özetleyici. `web_spectator/index.html` içindeki ES5 SHA-256 ile birebir aynı
/// 64 karakterlik küçük harfli hex çıktıyı üretir.
class BroadcastSecretHasher {
  static const List<int> _k = <int>[
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
  ];

  static String sha256Hex(String rawSecret) {
    final trimmed = rawSecret.trim();
    if (trimmed.isEmpty) return '';
    final bytes = utf8.encode(trimmed);
    final bitLen = bytes.length * 8;
    final padLen = ((56 - ((bytes.length + 1) % 64)) + 64) % 64;
    final totalLen = bytes.length + 1 + padLen + 8;
    final msg = Uint8List(totalLen);
    msg.setRange(0, bytes.length, bytes);
    msg[bytes.length] = 0x80;

    final bd = ByteData.sublistView(msg);
    // 64-bit big-endian bit length (high 32 bits + low 32 bits for JS/VM parity)
    final highBits = (bitLen ~/ 0x100000000) & 0xffffffff;
    final lowBits = bitLen & 0xffffffff;
    bd.setUint32(totalLen - 8, highBits, Endian.big);
    bd.setUint32(totalLen - 4, lowBits, Endian.big);

    int h0 = 0x6a09e667;
    int h1 = 0xbb67ae85;
    int h2 = 0x3c6ef372;
    int h3 = 0xa54ff53a;
    int h4 = 0x510e527f;
    int h5 = 0x9b05688c;
    int h6 = 0x1f83d9ab;
    int h7 = 0x5be0cd19;

    final w = Uint32List(64);
    int rotr(int x, int n) => ((x >>> n) | ((x << (32 - n)) & 0xffffffff)) & 0xffffffff;

    for (int offset = 0; offset < totalLen; offset += 64) {
      for (int i = 0; i < 16; i++) {
        w[i] = bd.getUint32(offset + i * 4, Endian.big);
      }
      for (int i = 16; i < 64; i++) {
        final s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >>> 3);
        final s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >>> 10);
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
      }

      int a = h0;
      int b = h1;
      int c = h2;
      int d = h3;
      int e = h4;
      int f = h5;
      int g = h6;
      int h = h7;

      for (int i = 0; i < 64; i++) {
        final s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
        final ch = (e & f) ^ ((~e & 0xffffffff) & g);
        final temp1 = (h + s1 + ch + _k[i] + w[i]) & 0xffffffff;
        final s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
        final maj = (a & b) ^ (a & c) ^ (b & c);
        final temp2 = (s0 + maj) & 0xffffffff;

        h = g;
        g = f;
        f = e;
        e = (d + temp1) & 0xffffffff;
        d = c;
        c = b;
        b = a;
        a = (temp1 + temp2) & 0xffffffff;
      }

      h0 = (h0 + a) & 0xffffffff;
      h1 = (h1 + b) & 0xffffffff;
      h2 = (h2 + c) & 0xffffffff;
      h3 = (h3 + d) & 0xffffffff;
      h4 = (h4 + e) & 0xffffffff;
      h5 = (h5 + f) & 0xffffffff;
      h6 = (h6 + g) & 0xffffffff;
      h7 = (h7 + h) & 0xffffffff;
    }

    final words = [h0, h1, h2, h3, h4, h5, h6, h7];
    final sb = StringBuffer();
    for (final word in words) {
      sb.write(word.toRadixString(16).padLeft(8, '0'));
    }
    return sb.toString();
  }
}

/// Canlı yayın (Supabase) bağlantı ayarları.
class LiveBroadcastConfig {
  final bool enabled;
  final String supabaseUrl;
  final String supabaseAnonKey;
  final String tournamentCode;
  final String broadcastSecret;
  final bool autoSync;
  final int retryIntervalSeconds;
  final bool deviceSyncEnabled;

  const LiveBroadcastConfig({
    this.enabled = false,
    this.supabaseUrl = '',
    this.supabaseAnonKey = '',
    this.tournamentCode = '',
    this.broadcastSecret = '',
    this.autoSync = true,
    this.retryIntervalSeconds = 12,
    this.deviceSyncEnabled = false,
  });

  String get normalizedBaseUrl {
    var url = supabaseUrl.trim();
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    return url;
  }

  String get normalizedTournamentCode => slugifyCode(tournamentCode);

  bool get hasBroadcastSecret => broadcastSecret.trim().isNotEmpty;

  String get broadcastSecretHash =>
      BroadcastSecretHasher.sha256Hex(broadcastSecret);

  /// Cihazlar arası eşzamanlama (`device_sync_state`) RLS token'ı.
  /// Yayın gizli anahtarı boşsa `''` döner ve eşzamanlama kilitli kalır.
  String get deviceSyncToken {
    final secret = broadcastSecret.trim();
    if (secret.isEmpty) return '';
    return BroadcastSecretHasher.sha256Hex('device-sync:$secret');
  }

  bool get hasValidUrl {
    final base = normalizedBaseUrl;
    if (base.isEmpty) return false;
    final uri = Uri.tryParse(base);
    return uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.trim().isNotEmpty;
  }

  bool get isConfigured =>
      hasValidUrl &&
      supabaseAnonKey.trim().isNotEmpty &&
      normalizedTournamentCode.isNotEmpty;

  bool get isDeviceSyncReady =>
      deviceSyncEnabled && isConfigured && hasBroadcastSecret;

  LiveBroadcastConfig copyWith({
    bool? enabled,
    String? supabaseUrl,
    String? supabaseAnonKey,
    String? tournamentCode,
    String? broadcastSecret,
    bool? autoSync,
    int? retryIntervalSeconds,
    bool? deviceSyncEnabled,
  }) {
    return LiveBroadcastConfig(
      enabled: enabled ?? this.enabled,
      supabaseUrl: supabaseUrl ?? this.supabaseUrl,
      supabaseAnonKey: supabaseAnonKey ?? this.supabaseAnonKey,
      tournamentCode: tournamentCode ?? this.tournamentCode,
      broadcastSecret: broadcastSecret ?? this.broadcastSecret,
      autoSync: autoSync ?? this.autoSync,
      retryIntervalSeconds: retryIntervalSeconds ?? this.retryIntervalSeconds,
      deviceSyncEnabled: deviceSyncEnabled ?? this.deviceSyncEnabled,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'enabled': enabled,
        'supabaseUrl': supabaseUrl.trim(),
        'supabaseAnonKey': supabaseAnonKey.trim(),
        'tournamentCode': tournamentCode.trim(),
        'broadcastSecret': broadcastSecret.trim(),
        'autoSync': autoSync,
        'retryIntervalSeconds': retryIntervalSeconds,
        'deviceSyncEnabled': deviceSyncEnabled,
      };

  factory LiveBroadcastConfig.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const LiveBroadcastConfig();
    final retryRaw = json['retryIntervalSeconds'];
    final retry = retryRaw is num ? retryRaw.toInt().clamp(5, 120) : 12;
    return LiveBroadcastConfig(
      enabled: json['enabled'] == true,
      supabaseUrl: (json['supabaseUrl'] ?? '').toString(),
      supabaseAnonKey: (json['supabaseAnonKey'] ?? '').toString(),
      tournamentCode: (json['tournamentCode'] ?? '').toString(),
      broadcastSecret: (json['broadcastSecret'] ?? '').toString(),
      autoSync: json['autoSync'] != false,
      retryIntervalSeconds: retry,
      deviceSyncEnabled: json['deviceSyncEnabled'] == true,
    );
  }

  static String slugifyCode(String raw) {
    final cleaned = raw
        .trim()
        .toLowerCase()
        .replaceAll('ç', 'c')
        .replaceAll('ğ', 'g')
        .replaceAll('ı', 'i')
        .replaceAll('İ', 'i')
        .replaceAll('ö', 'o')
        .replaceAll('ş', 's')
        .replaceAll('ü', 'u')
        .replaceAll(RegExp(r'[^a-z0-9\-_]+'), '-')
        .replaceAll(RegExp(r'-{2,}'), '-')
        .replaceAll(RegExp(r'^[-_]+|[-_]+$'), '');
    return cleaned;
  }

  static String suggestTournamentCode(String? tournamentName) {
    final now = DateTime.now();
    final slug = slugifyCode(tournamentName ?? '');
    if (slug.isNotEmpty) {
      return '$slug-${now.year}';
    }
    final stamp =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    return 'badminton-$stamp';
  }
}

enum LiveSyncConnectionState {
  disabled,
  unconfigured,
  syncing,
  online,
  offlinePending,
  errorPending,
}

/// UI durum rozeti ve canlı yayın paneli için anlık durum özeti.
class LiveSyncStatus {
  final LiveSyncConnectionState state;
  final int pendingCount;
  final DateTime? lastSyncedAt;
  final DateTime? lastLocalSavedAt;
  final String? lastError;
  final bool sqliteReady;
  final String? lastBroadcastKey;

  const LiveSyncStatus({
    this.state = LiveSyncConnectionState.disabled,
    this.pendingCount = 0,
    this.lastSyncedAt,
    this.lastLocalSavedAt,
    this.lastError,
    this.sqliteReady = false,
    this.lastBroadcastKey,
  });

  LiveSyncStatus copyWith({
    LiveSyncConnectionState? state,
    int? pendingCount,
    DateTime? lastSyncedAt,
    bool clearLastSyncedAt = false,
    DateTime? lastLocalSavedAt,
    String? lastError,
    bool clearLastError = false,
    bool? sqliteReady,
    String? lastBroadcastKey,
  }) {
    return LiveSyncStatus(
      state: state ?? this.state,
      pendingCount: pendingCount ?? this.pendingCount,
      lastSyncedAt: clearLastSyncedAt ? null : (lastSyncedAt ?? this.lastSyncedAt),
      lastLocalSavedAt: lastLocalSavedAt ?? this.lastLocalSavedAt,
      lastError: clearLastError ? null : (lastError ?? this.lastError),
      sqliteReady: sqliteReady ?? this.sqliteReady,
      lastBroadcastKey: lastBroadcastKey ?? this.lastBroadcastKey,
    );
  }

  String get shortLabel {
    switch (state) {
      case LiveSyncConnectionState.disabled:
        return 'Canlı Yayın';
      case LiveSyncConnectionState.unconfigured:
        return 'Kurulum Bekliyor';
      case LiveSyncConnectionState.syncing:
        return 'Gönderiliyor...';
      case LiveSyncConnectionState.online:
        return 'Canlı Yayında';
      case LiveSyncConnectionState.offlinePending:
        return pendingCount > 0 ? 'Çevrimdışı ($pendingCount)' : 'Çevrimdışı';
      case LiveSyncConnectionState.errorPending:
        return pendingCount > 0 ? 'Bekliyor ($pendingCount)' : 'Bağlantı Bekliyor';
    }
  }

  String get detailLabel {
    switch (state) {
      case LiveSyncConnectionState.disabled:
        return 'Yerel SQLite kaydı aktif • Bulut canlı yayını kapalı';
      case LiveSyncConnectionState.unconfigured:
        return 'Yerel SQLite kaydı aktif • Supabase URL ve API anahtarını girin';
      case LiveSyncConnectionState.syncing:
        return 'Güncel maç skorları ve grup tabloları Supabase\'e aktarılıyor...';
      case LiveSyncConnectionState.online:
        return 'Tüm maç skorları ve grup tabloları bulutta güncel';
      case LiveSyncConnectionState.offlinePending:
        return 'İnternet yok — veriler yerel SQLite veritabanına güvenle kaydedildi ($pendingCount kategori bağlantı gelince otomatik gönderilecek)';
      case LiveSyncConnectionState.errorPending:
        return 'Bulut aktarımı beklemede ($pendingCount kategori) — yerel SQLite güvende, otomatik tekrar denenecek';
    }
  }
}

/// SQLite `cloud_sync_queue` tablosundaki tek bir senkronizasyon kaydı.
class PendingSyncItem {
  final String syncKey;
  final String tournamentCode;
  final String mode;
  final String category;
  final String payloadJson;
  final String payloadHash;
  final String status;
  final int attempts;
  final String? lastError;
  final String createdAt;
  final String updatedAt;
  final String? syncedAt;

  const PendingSyncItem({
    required this.syncKey,
    required this.tournamentCode,
    required this.mode,
    required this.category,
    required this.payloadJson,
    required this.payloadHash,
    required this.status,
    required this.attempts,
    this.lastError,
    required this.createdAt,
    required this.updatedAt,
    this.syncedAt,
  });

  factory PendingSyncItem.fromDbRow(Map<String, Object?> row) {
    return PendingSyncItem(
      syncKey: (row['sync_key'] ?? '').toString(),
      tournamentCode: (row['tournament_code'] ?? '').toString(),
      mode: (row['mode'] ?? '').toString(),
      category: (row['category'] ?? '').toString(),
      payloadJson: (row['payload_json'] ?? '{}').toString(),
      payloadHash: (row['payload_hash'] ?? '').toString(),
      status: (row['status'] ?? 'pending').toString(),
      attempts: (row['attempts'] as num?)?.toInt() ?? 0,
      lastError: row['last_error']?.toString(),
      createdAt: (row['created_at'] ?? '').toString(),
      updatedAt: (row['updated_at'] ?? '').toString(),
      syncedAt: row['synced_at']?.toString(),
    );
  }
}

/// Bir kategorinin yerel SQLite ve Supabase için normalize edilmiş canlı yayın paketi.
class LiveCategorySnapshot {
  final String storageKey;
  final String broadcastKey;
  final String tournamentCode;
  final String mode;
  final String category;
  final String categorySlug;
  final Map<String, dynamic> tournamentRow;
  final List<Map<String, dynamic>> matchRows;
  final List<Map<String, dynamic>> standingRows;
  final List<Map<String, dynamic>> finalRanking;
  final String payloadHash;
  final String updatedAtIso;

  const LiveCategorySnapshot({
    required this.storageKey,
    required this.broadcastKey,
    required this.tournamentCode,
    required this.mode,
    required this.category,
    required this.categorySlug,
    required this.tournamentRow,
    required this.matchRows,
    required this.standingRows,
    required this.finalRanking,
    required this.payloadHash,
    required this.updatedAtIso,
  });

  Map<String, dynamic> toQueuePayload() => <String, dynamic>{
        'storageKey': storageKey,
        'broadcastKey': broadcastKey,
        'tournamentCode': tournamentCode,
        'mode': mode,
        'category': category,
        'categorySlug': categorySlug,
        'payloadHash': payloadHash,
        'updatedAt': updatedAtIso,
        'tournamentRow': tournamentRow,
        'matchRows': matchRows,
        'standingRows': standingRows,
        'finalRanking': finalRanking,
      };

  factory LiveCategorySnapshot.fromQueuePayload(Map<String, dynamic> j) {
    return LiveCategorySnapshot(
      storageKey: (j['storageKey'] ?? '').toString(),
      broadcastKey: (j['broadcastKey'] ?? '').toString(),
      tournamentCode: (j['tournamentCode'] ?? '').toString(),
      mode: (j['mode'] ?? '').toString(),
      category: (j['category'] ?? '').toString(),
      categorySlug: (j['categorySlug'] ?? '').toString(),
      tournamentRow: Map<String, dynamic>.from((j['tournamentRow'] as Map?) ?? const {}),
      matchRows: ((j['matchRows'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(),
      standingRows: ((j['standingRows'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(),
      finalRanking: ((j['finalRanking'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(),
      payloadHash: (j['payloadHash'] ?? '').toString(),
      updatedAtIso: (j['updatedAt'] ?? '').toString(),
    );
  }
}

/// Turnuva, maç skorları ve grup tablolarını hem yerel SQLite hem Supabase
/// canlı yayın tabloları için tutarlı şekilde üreten dönüştürücü.
class LiveBroadcastPayloadBuilder {
  static String storageKeyFor(TournamentMode mode, String category) {
    return '${mode.name}::${catSlug(category)}';
  }

  static TournamentMode inferMode(String category, {String filePrefix = ''}) {
    if (filePrefix == 'analig_') return TournamentMode.anadoluYildizlarLigi;
    if (kSchoolSportsCategories.contains(category)) {
      return TournamentMode.okulSporlari;
    }
    return TournamentMode.ilBirinciligi;
  }

  static LiveCategorySnapshot build({
    required Tournament tournament,
    required TournamentMode mode,
    required String tournamentCode,
    DateTime? timestamp,
  }) {
    final nowIso = (timestamp ?? DateTime.now().toUtc()).toUtc().toIso8601String();
    final slugCode = LiveBroadcastConfig.slugifyCode(tournamentCode).isNotEmpty
        ? LiveBroadcastConfig.slugifyCode(tournamentCode)
        : LiveBroadcastConfig.suggestTournamentCode(tournament.info['ad']);
    final cSlug = catSlug(tournament.category);
    final storageKey = storageKeyFor(mode, tournament.category);
    final broadcastKey = '$slugCode::${mode.name}::$cSlug';

    final playerByCode = <String, PlayerEntry>{
      for (final p in tournament.players) p.kura: p,
    };

    ({String code, String name, String club}) resolveSide(MatchSlotRef ref) {
      final resolved = tournament.resolve(ref);
      if (resolved == null) {
        return (code: ref.label(), name: ref.label(), club: '');
      }
      final matched = playerByCode[resolved];
      if (matched != null && matched.ad.trim().isNotEmpty) {
        return (
          code: resolved,
          name: matched.ad.trim(),
          club: matched.kulup.trim(),
        );
      }
      if (ref.kind == 'SEED' && tournament.isSlotEmptyOrBay(resolved)) {
        return (code: resolved, name: 'BAY', club: '');
      }
      return (code: resolved, name: resolved, club: '');
    }

    // 1) Normalize edilmiş maç satırları
    final matchRows = <Map<String, dynamic>>[];
    int completedMatches = 0;
    final storeCatKey = mode.storeKey(tournament.category);

    for (final m in tournament.fixture) {
      final sideA = resolveSide(m.a);
      final sideB = resolveSide(m.b);
      final res = tournament.resultOf(m.no);
      final rec = tournament.matchRecords[m.no];

      final sets = res != null && res.sets.isNotEmpty
          ? res.sets
          : (rec?.sets ?? const <List<int>>[]);
      final winnerSide = res?.winner;
      final isBye = res?.bye ?? false;

      List<Map<String, dynamic>>? teamSubMatches;
      int teamWinsA = 0;
      int teamWinsB = 0;
      bool hasTeamSheetActivity = false;
      if (mode.isTeamMode) {
        final sheet = TeamMatchStore.findSheet(storeCatKey, m.no);
        if (sheet != null) {
          final targetPts = tournament.effectiveSetPoints;
          teamWinsA = sheet.winsSideWithTarget('A', targetPoints: targetPts);
          teamWinsB = sheet.winsSideWithTarget('B', targetPoints: targetPts);
          teamSubMatches = sheet.subMatches.map((sm) {
            final smWinner = sm.winnerWithTarget(targetPoints: targetPts);
            if (sm.sets.isNotEmpty || sm.walkoverWinner != null) {
              hasTeamSheetActivity = true;
            }
            return <String, dynamic>{
              ...sm.toJson(),
              'winner': smWinner,
            };
          }).toList();
        }
      }

      final isWalkover = mode.isTeamMode && hasTeamSheetActivity
          ? (rec?.wo ?? false)
          : ((res?.walkoverWinner != null) || (rec?.wo ?? false));
      final String status;
      if (isBye) {
        status = 'bye';
      } else if (isWalkover) {
        status = 'walkover';
      } else if (winnerSide != null) {
        status = 'completed';
      } else {
        status = 'pending';
      }
      if (status != 'pending') {
        completedMatches++;
      }

      final winnerName = winnerSide == 'A'
          ? sideA.name
          : (winnerSide == 'B' ? sideB.name : null);
      String scoreText = res?.scoreText(setPoints: tournament.effectiveSetPoints) ?? '';
      if (mode.isTeamMode && !isBye && (hasTeamSheetActivity || teamWinsA > 0 || teamWinsB > 0)) {
        scoreText = winnerSide != null
            ? 'Seri: $teamWinsA - $teamWinsB'
            : 'Seri: $teamWinsA - $teamWinsB (Devam Ediyor)';
      }

      matchRows.add(<String, dynamic>{
        'match_id': '$broadcastKey::M${m.no}',
        'broadcast_key': broadcastKey,
        'tournament_code': slugCode,
        'mode': mode.name,
        'category': tournament.category,
        'match_no': m.no,
        'stage': m.stage,
        'stage_label': kStageNames[m.stage] ?? m.stage,
        'group_code': m.grup,
        'side_a_code': sideA.code,
        'side_a_name': sideA.name,
        'side_a_club': sideA.club,
        'side_b_code': sideB.code,
        'side_b_name': sideB.name,
        'side_b_club': sideB.club,
        'sets': sets,
        'score_text': scoreText,
        'winner_side': winnerSide,
        'winner_name': winnerName,
        'is_bye': isBye,
        'is_walkover': isWalkover,
        'status': status,
        'court': rec?.kort ?? '',
        'referee': rec?.hakem ?? '',
        'start_time': rec?.baslangic ?? '',
        'end_time': rec?.bitis ?? '',
        'team_sub_matches': teamSubMatches,
        'updated_at': nowIso,
      });
    }

    // 2) Normalize edilmiş grup puan tabloları
    final standingRows = <Map<String, dynamic>>[];
    final groupsSnapshot = <String, dynamic>{};

    if (!tournament.isDirectKnockout) {
      for (final g in tournament.groups) {
        final tbl = tournament.groupTable(
          g,
          teamStoreCategory: mode.isTeamMode ? storeCatKey : null,
        );
        final groupEntries = <Map<String, dynamic>>[];
        for (int i = 0; i < tbl.rows.length; i++) {
          final row = tbl.rows[i];
          final entry = <String, dynamic>{
            'standing_id': '$broadcastKey::$g::${row.kura}',
            'broadcast_key': broadcastKey,
            'tournament_code': slugCode,
            'mode': mode.name,
            'category': tournament.category,
            'group_code': g,
            'rank_order': i + 1,
            'kura': row.kura,
            'player_name': row.ad,
            'club_name': row.kulup,
            'played': row.o,
            'won': row.g,
            'lost': row.m,
            'set_diff': row.av,
            'point_diff': row.pa,
            'points': row.puan,
            'group_done': tbl.done,
            'updated_at': nowIso,
          };
          standingRows.add(entry);
          groupEntries.add(<String, dynamic>{
            'rank': i + 1,
            'kura': row.kura,
            'name': row.ad,
            'club': row.kulup,
            'o': row.o,
            'g': row.g,
            'm': row.m,
            'av': row.av,
            'pa': row.pa,
            'puan': row.puan,
          });
        }
        groupsSnapshot[g] = <String, dynamic>{
          'done': tbl.done,
          'rows': groupEntries,
        };
      }
    }

    // 3) Final / Derece sıralaması (1., 2., 3., 4.)
    final rankingCodes = tournament.finalRanking();
    final finalRanking = <Map<String, dynamic>>[];
    for (int i = 0; i < rankingCodes.length; i++) {
      final code = rankingCodes[i];
      if (code == null || tournament.isSlotEmptyOrBay(code)) continue;
      final displayRank =
          (i == 3 && tournament.sharedThirds && !tournament.isLeague) ? 3 : (i + 1);
      finalRanking.add(<String, dynamic>{
        'rank': displayRank,
        'slot_index': i + 1,
        'kura': code,
        'name': tournament.nameOf(code),
        'club': tournament.clubOf(code),
      });
    }

    // 4) Zaman damgası olmadan deterministik içerik özeti (gereksiz ağ gönderimini önler)
    final canonicalCore = <String, dynamic>{
      'broadcast_key': broadcastKey,
      'tournament_name': (tournament.info['ad'] ?? '').trim(),
      'venue': (tournament.info['yer'] ?? '').trim(),
      'event_date': (tournament.info['tarih'] ?? '').trim(),
      'head_referee': (tournament.info['bashakem'] ?? '').trim(),
      'organization': (tournament.info['kapsam'] ?? '').trim(),
      'n_groups': tournament.nGroups,
      'group_size': tournament.groupSize,
      'shared_thirds': tournament.sharedThirds,
      'is_direct_knockout': tournament.isDirectKnockout,
      'direct_knockout_stage': tournament.directKnockoutStage,
      'matches': [
        for (final row in matchRows)
          <String, dynamic>{
            for (final entry in row.entries)
              if (entry.key != 'updated_at') entry.key: entry.value,
          },
      ],
      'standings': [
        for (final row in standingRows)
          <String, dynamic>{
            for (final entry in row.entries)
              if (entry.key != 'updated_at') entry.key: entry.value,
          },
      ],
      'final_ranking': finalRanking,
    };
    final payloadHash = computeStableHash(jsonEncode(canonicalCore));

    final tournamentRow = <String, dynamic>{
      'broadcast_key': broadcastKey,
      'tournament_code': slugCode,
      'tournament_name': (tournament.info['ad'] ?? '').trim().isNotEmpty
          ? (tournament.info['ad'] ?? '').trim()
          : mode.chipLabel,
      'mode': mode.name,
      'mode_label': mode.chipLabel,
      'category': tournament.category,
      'category_slug': cSlug,
      'venue': (tournament.info['yer'] ?? '').trim(),
      'event_date': (tournament.info['tarih'] ?? '').trim(),
      'head_referee': (tournament.info['bashakem'] ?? '').trim(),
      'organization': (tournament.info['kapsam'] ?? '').trim(),
      'n_groups': tournament.nGroups,
      'group_size': tournament.groupSize,
      'is_direct_knockout': tournament.isDirectKnockout,
      'direct_knockout_stage': tournament.directKnockoutStage,
      'total_matches': matchRows.length,
      'completed_matches': completedMatches,
      'final_ranking': finalRanking,
      'groups_snapshot': groupsSnapshot,
      'matches_snapshot': [
        for (final row in matchRows)
          <String, dynamic>{
            'match_no': row['match_no'],
            'stage': row['stage'],
            'stage_label': row['stage_label'],
            'group_code': row['group_code'],
            'side_a_code': row['side_a_code'],
            'side_a_name': row['side_a_name'],
            'side_a_club': row['side_a_club'],
            'side_b_code': row['side_b_code'],
            'side_b_name': row['side_b_name'],
            'side_b_club': row['side_b_club'],
            'sets': row['sets'],
            'score_text': row['score_text'],
            'winner_side': row['winner_side'],
            'winner_name': row['winner_name'],
            'status': row['status'],
            'court': row['court'],
            'referee': row['referee'],
            if (row['team_sub_matches'] != null)
              'team_sub_matches': row['team_sub_matches'],
          },
      ],
      'payload_hash': payloadHash,
      'updated_at': nowIso,
    };

    return LiveCategorySnapshot(
      storageKey: storageKey,
      broadcastKey: broadcastKey,
      tournamentCode: slugCode,
      mode: mode.name,
      category: tournament.category,
      categorySlug: cSlug,
      tournamentRow: tournamentRow,
      matchRows: matchRows,
      standingRows: standingRows,
      finalRanking: finalRanking,
      payloadHash: payloadHash,
      updatedAtIso: nowIso,
    );
  }

  /// Harici kriptografi bağımlılığı olmadan deterministik 128-bit özet üretir.
  static String computeStableHash(String input) {
    final bytes = utf8.encode(input);
    int h1 = 0x811c9dc5;
    int h2 = 0x9e3779b9;
    int h3 = 0x243f6a88;
    int h4 = 0xb7e15162;

    for (final b in bytes) {
      h1 ^= b;
      h1 = (h1 * 0x01000193) & 0xFFFFFFFF;

      h2 ^= (b + 0x5a) & 0xFF;
      h2 = (h2 * 0x01000193) & 0xFFFFFFFF;

      h3 = ((h3 << 5) | (h3 >>> 27)) & 0xFFFFFFFF;
      h3 ^= b;
      h3 = (h3 * 0x85ebca6b) & 0xFFFFFFFF;

      h4 = ((h4 << 7) | (h4 >>> 25)) & 0xFFFFFFFF;
      h4 ^= (b ^ 0xa5);
      h4 = (h4 * 0xc2b2ae35) & 0xFFFFFFFF;
    }

    String hex8(int v) => v.toRadixString(16).padLeft(8, '0');
    return '${hex8(h1)}${hex8(h2)}${hex8(h3)}${hex8(h4)}_${bytes.length}';
  }
}
