import 'dart:math';
import 'badminton_core.dart';

enum DrawConflictSeverity {
  seedEarlyMeeting,
  sameGroupSeedClub,
  sameGroupClub,
  seedClubFirstKo,
  clubFirstKo,
  clubSameHalf,
}

/// Kura sonucunda tespit edilen (ozellikle matematiksel olarak mecburi)
/// kulup veya seri basi eslesme detayi — antrenoru bilgilendirmek icin kullanilir.
class DrawConflictDetail {
  final DrawConflictSeverity severity;
  final String club;
  final List<String> slotCodes;
  final String title;
  final String reason;
  final bool isMandatory;

  const DrawConflictDetail({
    required this.severity,
    required this.club,
    required this.slotCodes,
    required this.title,
    required this.reason,
    this.isMandatory = true,
  });

  bool get isHard =>
      severity == DrawConflictSeverity.seedEarlyMeeting ||
      severity == DrawConflictSeverity.sameGroupSeedClub ||
      severity == DrawConflictSeverity.sameGroupClub ||
      severity == DrawConflictSeverity.seedClubFirstKo;
}

class DrawAuditReport {
  final List<DrawConflictDetail> conflicts;
  final int totalPenalty;

  const DrawAuditReport({
    required this.conflicts,
    required this.totalPenalty,
  });

  int get hardConflictCount => conflicts.where((c) => c.isHard).length;

  int get firstKoConflictCount => conflicts
      .where((c) =>
          c.severity == DrawConflictSeverity.seedClubFirstKo ||
          c.severity == DrawConflictSeverity.clubFirstKo)
      .length;

  int get sameGroupConflictCount => conflicts
      .where((c) =>
          c.severity == DrawConflictSeverity.sameGroupSeedClub ||
          c.severity == DrawConflictSeverity.sameGroupClub)
      .length;

  int get seedConflictCount => conflicts
      .where((c) => c.severity == DrawConflictSeverity.seedEarlyMeeting)
      .length;

  /// Antrenore uyari verilmesi gereken tum kritik/mecburi cakismalar
  /// (ayni grup, seri basi erken eslesme, ilk eleme kulup cakismasi).
  List<DrawConflictDetail> get coachAlerts => conflicts
      .where((c) =>
          c.severity != DrawConflictSeverity.clubSameHalf)
      .toList();

  bool get hasCoachAlerts => coachAlerts.isNotEmpty;

  Set<String> get affectedSlotCodes {
    final out = <String>{};
    for (final c in coachAlerts) {
      out.addAll(c.slotCodes);
    }
    return out;
  }
}

class SmartDrawOutcome {
  final List<PlayerEntry> players;
  final DrawAuditReport audit;
  final String signature;

  const SmartDrawOutcome({
    required this.players,
    required this.audit,
    required this.signature,
  });
}

class _DrawPerson {
  final String ad;
  final String kulup;
  final String antrenor;
  final String normClub;
  final int seedLevel; // 0 = normal, 1 = Seri 1, 2 = Seri 2
  final bool locked;

  const _DrawPerson({
    required this.ad,
    required this.kulup,
    required this.antrenor,
    required this.normClub,
    required this.seedLevel,
    required this.locked,
  });

  bool get isSeed => seedLevel > 0;
}

class _BracketTopology {
  final bool isDirectKnockout;
  final bool isLeague;
  final int nGroups;
  final List<String> groups;
  final Map<String, int> groupHalf; // g -> 0 (ust yari) veya 1 (alt yari)
  final Map<String, int> groupQuarter; // g -> 0..3
  final Map<String, Set<String>> firstKoOpponents;

  const _BracketTopology({
    required this.isDirectKnockout,
    required this.isLeague,
    required this.nGroups,
    required this.groups,
    required this.groupHalf,
    required this.groupQuarter,
    required this.firstKoOpponents,
  });

  factory _BracketTopology.fromTournament(Tournament t) {
    final gList = t.groups;
    final half = <String, int>{};
    final quarter = <String, int>{};
    final firstKo = <String, Set<String>>{
      for (final g in gList) g: <String>{},
    };

    if (t.isDirectKnockout || t.isLeague) {
      return _BracketTopology(
        isDirectKnockout: t.isDirectKnockout,
        isLeague: t.isLeague,
        nGroups: gList.length,
        groups: gList,
        groupHalf: half,
        groupQuarter: quarter,
        firstKoOpponents: firstKo,
      );
    }

    final koPairs = t.knockoutPairsForCurrentGroups;
    final int mCount = koPairs.length;
    final Map<String, int> firstPlaceIdx = {};
    final Map<String, int> anyIdx = {};

    for (int i = 0; i < mCount; i++) {
      final pair = koPairs[i];
      final h = pair.home;
      final a = pair.away;
      final gh = h.isNotEmpty && !h.startsWith('R3_') ? h.substring(0, 1) : '';
      final ga = a.isNotEmpty && !a.startsWith('R3_') ? a.substring(0, 1) : '';

      if (gh.isNotEmpty && ga.isNotEmpty && gh != ga) {
        firstKo[gh]?.add(ga);
        firstKo[ga]?.add(gh);
      }
      if (gh.isNotEmpty) {
        anyIdx.putIfAbsent(gh, () => i);
        if (h.endsWith('1')) firstPlaceIdx[gh] = i;
      }
      if (ga.isNotEmpty) {
        anyIdx.putIfAbsent(ga, () => i);
        if (a.endsWith('1')) firstPlaceIdx[ga] = i;
      }
    }

    for (int gIdx = 0; gIdx < gList.length; gIdx++) {
      final g = gList[gIdx];
      final idx = firstPlaceIdx[g] ?? anyIdx[g] ?? gIdx;
      if (mCount >= 2) {
        half[g] = idx < (mCount ~/ 2) ? 0 : 1;
        quarter[g] = mCount >= 4 ? ((idx * 4) ~/ mCount).clamp(0, 3) : half[g]!;
      } else {
        half[g] = gIdx.isEven ? 0 : 1;
        quarter[g] = half[g]!;
      }
    }

    return _BracketTopology(
      isDirectKnockout: false,
      isLeague: false,
      nGroups: gList.length,
      groups: gList,
      groupHalf: half,
      groupQuarter: quarter,
      firstKoOpponents: firstKo,
    );
  }
}

/// BWF / TBF standartlarina uygun kisit-cozumlu kura motoru:
/// 1) Seri baslari (ozellikle S1) final macina kadar kesinlikle eslesmez (zit eleme yarilari).
/// 2) Seri basinin kendi kulubundeki sporcular ayni grupta ve ilk elemede kesinlikle eslesmez.
/// 3) Ayni kulup sporculari gruplarda, ilk elemede ve mumkunse sonraki elemelerde eslesmez.
/// 4) Her cekimde farkli optimal kura uretir.
/// 5) Matematiksel olarak mecburi kalan her cakismayi antrenore bildirilebilecek sekilde raporlar.
class SmartDrawEngine {
  static String normalizeClub(String raw) {
    final c = trUpper(raw.trim()).replaceAll(RegExp(r'\s+'), ' ');
    if (c.isEmpty) return '';
    const neutralClubs = <String>{
      'FERDİ',
      'FERDI',
      'FERDİ SPORCU',
      'FERDI SPORCU',
      'FERDİ SPORCULAR',
      'FERDI SPORCULAR',
      'BİREYSEL',
      'BIREYSEL',
      'KULÜPSÜZ',
      'KULUPSUZ',
      '-',
      '—',
      'YOK',
    };
    if (neutralClubs.contains(c)) return '';
    return c;
  }

  static String normPersonKey(String ad, String kulup) =>
      '${trUpper(ad.trim())}||${trUpper(kulup.trim())}';

  static String signatureOf(List<PlayerEntry> players) {
    return players
        .map((p) => '${p.kura}=${trUpper(p.ad.trim())}||${trUpper(p.kulup.trim())}')
        .join('|');
  }

  static bool _isSlotBayOrEmpty(PlayerEntry p) {
    final up = trUpper(p.ad.trim());
    return up.isEmpty || up == 'BAY' || up == 'BYE';
  }

  /// Mevcut bir turnuva kura tahtasini (seri baslari ve kulup kurallari acisindan)
  /// tam olarak denetler ve tum zorunlu / erken cakismalari raporlar.
  static DrawAuditReport auditTournament(
    Tournament t, {
    bool avoidSameClub = true,
    Map<String, int> seedAssignments = const <String, int>{},
  }) {
    final topo = _BracketTopology.fromTournament(t);
    final slotCodes = [for (final p in t.players) p.kura];
    final board = List<_DrawPerson?>.filled(slotCodes.length, null);

    // Seed anahtarlarini hem trUpper hem standart toUpperCase ile eslestir
    final normSeeds = <String, int>{};
    seedAssignments.forEach((k, v) {
      normSeeds[k] = v;
      final parts = k.split('||');
      if (parts.length == 2) {
        normSeeds[normPersonKey(parts[0], parts[1])] = v;
      }
    });

    for (int i = 0; i < t.players.length; i++) {
      final p = t.players[i];
      if (_isSlotBayOrEmpty(p)) continue;
      final k1 = normPersonKey(p.ad, p.kulup);
      final k2 = '${p.ad.trim().toUpperCase()}||${p.kulup.trim().toUpperCase()}';
      final seedLvl = normSeeds[k1] ?? normSeeds[k2] ?? 0;
      board[i] = _DrawPerson(
        ad: p.ad.trim(),
        kulup: p.kulup.trim(),
        antrenor: p.antrenor.trim(),
        normClub: normalizeClub(p.kulup),
        seedLevel: seedLvl,
        locked: false,
      );
    }

    return _evaluateAndAudit(
      board: board,
      slotCodes: slotCodes,
      topo: topo,
      avoidSameClub: avoidSameClub,
      buildDetails: true,
    );
  }

  /// Kisit-cozumlu, coklu baslangicli + yerel arama (swap) destekli optimal kura motoru.
  static SmartDrawOutcome runSmartDraw({
    required Tournament tournament,
    required List<Map<String, String>> poolEntries,
    bool keepSeeds = false,
    bool avoidSameClub = true,
    List<Map<String, String>> seed1List = const [],
    List<Map<String, String>> seed2List = const [],
    Set<String> reservedByeSlots = const <String>{},
    String? previousSignature,
    int? seed,
  }) {
    final topo = _BracketTopology.fromTournament(tournament);
    final slotCodes = [for (final p in tournament.players) p.kura];
    final slotCount = slotCodes.length;
    final codeToIdx = <String, int>{
      for (int i = 0; i < slotCount; i++) slotCodes[i]: i,
    };

    final seed1Keys = <String>{
      for (final s in seed1List)
        if ((s['ad'] ?? '').trim().isNotEmpty)
          normPersonKey(s['ad'] ?? '', s['kulup'] ?? ''),
    };
    final seed2Keys = <String>{
      for (final s in seed2List)
        if ((s['ad'] ?? '').trim().isNotEmpty)
          normPersonKey(s['ad'] ?? '', s['kulup'] ?? ''),
    }..removeAll(seed1Keys);

    final Map<int, _DrawPerson> lockedBySlot = {};
    final seenKeys = <String>{};
    final toPlace = <_DrawPerson>[];

    // 1) Kilitli mevcut sporculari ayir (keepSeeds aciksa)
    if (keepSeeds) {
      for (int i = 0; i < tournament.players.length; i++) {
        final p = tournament.players[i];
        if (_isSlotBayOrEmpty(p)) continue;
        final k = normPersonKey(p.ad, p.kulup);
        seenKeys.add(k);
        final lvl = seed1Keys.contains(k) ? 1 : (seed2Keys.contains(k) ? 2 : 0);
        lockedBySlot[i] = _DrawPerson(
          ad: p.ad.trim(),
          kulup: p.kulup.trim(),
          antrenor: p.antrenor.trim(),
          normClub: normalizeClub(p.kulup),
          seedLevel: lvl,
          locked: true,
        );
      }
    }

    void addCandidate(String ad, String kulup, String antrenor) {
      final a = ad.trim();
      if (a.isEmpty) return;
      final kl = kulup.trim();
      final k = normPersonKey(a, kl);
      if (!seenKeys.add(k)) return;
      final lvl = seed1Keys.contains(k) ? 1 : (seed2Keys.contains(k) ? 2 : 0);
      toPlace.add(_DrawPerson(
        ad: a,
        kulup: kl,
        antrenor: antrenor.trim(),
        normClub: normalizeClub(kl),
        seedLevel: lvl,
        locked: false,
      ));
    }

    // 2) Mevcut serbest sporcular + havuzdaki sporcular + seri basi listeleri
    for (final s in seed1List) {
      addCandidate(s['ad'] ?? '', s['kulup'] ?? '', s['antrenor'] ?? '');
    }
    for (final s in seed2List) {
      addCandidate(s['ad'] ?? '', s['kulup'] ?? '', s['antrenor'] ?? '');
    }
    for (final p in tournament.players) {
      if (!_isSlotBayOrEmpty(p)) {
        addCandidate(p.ad, p.kulup, p.antrenor);
      }
    }
    for (final item in poolEntries) {
      addCandidate(item['ad'] ?? '', item['kulup'] ?? '', item['antrenor'] ?? '');
    }

    final reservedIndices = <int>{
      for (final code in reservedByeSlots)
        if (codeToIdx.containsKey(code) && !lockedBySlot.containsKey(codeToIdx[code]!))
          codeToIdx[code]!,
    };

    final freeCapacity = slotCount - lockedBySlot.length - reservedIndices.length;
    if (toPlace.length > freeCapacity && freeCapacity >= 0) {
      // Kapasiteden fazla sporcu varsa seri baslarini koruyarak kirp
      toPlace.sort((a, b) {
        final sa = a.seedLevel == 0 ? 9 : a.seedLevel;
        final sb = b.seedLevel == 0 ? 9 : b.seedLevel;
        return sa.compareTo(sb);
      });
      toPlace.removeRange(freeCapacity, toPlace.length);
    }

    final baseSeed = seed ?? DateTime.now().microsecondsSinceEpoch;
    final masterRng = Random(baseSeed);

    // Kisi sayisina gore deneme sayisi (hizli ama global optimal!)
    final int trials = slotCount <= 16 ? 44 : (slotCount <= 32 ? 28 : 16);

    int bestPenalty = 1 << 60;
    final List<({List<_DrawPerson?> board, String sig})> bestCandidates = [];
    final Set<String> seenBestSigs = {};

    // Kulup frekansi (kalabalik kulupler once yerlestirilir)
    final Map<String, int> clubFreq = {};
    for (final p in [...lockedBySlot.values, ...toPlace]) {
      if (p.normClub.isNotEmpty) {
        clubFreq[p.normClub] = (clubFreq[p.normClub] ?? 0) + 1;
      }
    }

    for (int trial = 0; trial < trials; trial++) {
      final rng = Random(baseSeed + trial * 104729 + 17);
      final board = List<_DrawPerson?>.filled(slotCount, null);
      lockedBySlot.forEach((idx, person) => board[idx] = person);

      // Yerlestirme sirasi: Seri 1 -> Seri 2 -> Kalabalik kulup -> Digerleri
      final s1 = toPlace.where((p) => p.seedLevel == 1).toList()..shuffle(rng);
      final s2 = toPlace.where((p) => p.seedLevel == 2).toList()..shuffle(rng);
      final rest = toPlace.where((p) => p.seedLevel == 0).toList()..shuffle(rng);
      rest.sort((a, b) {
        final fa = a.normClub.isEmpty ? 0 : (clubFreq[a.normClub] ?? 0);
        final fb = b.normClub.isEmpty ? 0 : (clubFreq[b.normClub] ?? 0);
        if (fb != fa) return fb.compareTo(fa);
        return 0;
      });

      final ordered = <_DrawPerson>[...s1, ...s2, ...rest];

      // Faz 1: En dusuk ceza veren bos slota (esitler arasindan rastgele) yerlestir
      for (final person in ordered) {
        int minScore = 1 << 60;
        final bestSlots = <int>[];

        for (int sIdx = 0; sIdx < slotCount; sIdx++) {
          if (board[sIdx] != null || reservedIndices.contains(sIdx)) continue;
          board[sIdx] = person;
          final score = _quickCost(
            board: board,
            slotCodes: slotCodes,
            topo: topo,
            avoidSameClub: avoidSameClub,
            checkGroupBalance: true,
          );
          board[sIdx] = null;

          if (score < minScore) {
            minScore = score;
            bestSlots
              ..clear()
              ..add(sIdx);
          } else if (score == minScore) {
            bestSlots.add(sIdx);
          }
        }

        if (bestSlots.isNotEmpty) {
          final chosen = bestSlots[rng.nextInt(bestSlots.length)];
          board[chosen] = person;
        }
      }

      // Faz 2: Yerel arama (2'li takas optimizasyonu — olasi tum gereksiz cakismalari siler!)
      int currentCost = _quickCost(
        board: board,
        slotCodes: slotCodes,
        topo: topo,
        avoidSameClub: avoidSameClub,
        checkGroupBalance: false,
      );

      if (currentCost > 0) {
        final movable = <int>[
          for (int i = 0; i < slotCount; i++)
            if (!lockedBySlot.containsKey(i) && !reservedIndices.contains(i)) i,
        ];

        for (int pass = 0; pass < 40 && currentCost > 0; pass++) {
          bool improved = false;
          int bestI = -1;
          int bestJ = -1;
          int bestSwapCost = currentCost;

          for (int a = 0; a < movable.length; a++) {
            final i = movable[a];
            final pi = board[i];
            for (int b = a + 1; b < movable.length; b++) {
              final j = movable[b];
              final pj = board[j];
              if (pi == null && pj == null) continue;
              // Ayni grupta ve ikisi de seri basi degilse takasa gerek yok
              if (!topo.isDirectKnockout &&
                  slotCodes[i][0] == slotCodes[j][0] &&
                  !(pi?.isSeed == true || pj?.isSeed == true)) {
                continue;
              }
              board[i] = pj;
              board[j] = pi;
              final c = _quickCost(
                board: board,
                slotCodes: slotCodes,
                topo: topo,
                avoidSameClub: avoidSameClub,
                checkGroupBalance: false,
              );
              board[i] = pi;
              board[j] = pj;

              if (c < bestSwapCost) {
                bestSwapCost = c;
                bestI = i;
                bestJ = j;
                improved = true;
              }
            }
          }

          if (!improved) break;
          final tmp = board[bestI];
          board[bestI] = board[bestJ];
          board[bestJ] = tmp;
          currentCost = bestSwapCost;
        }
      }

      // Grup icinde seri basini 1. siraya, kalanlari (BAY disi) hafif karisik sirala
      if (!topo.isDirectKnockout) {
        _tidyGroupPositions(
          board: board,
          slotCodes: slotCodes,
          lockedBySlot: lockedBySlot,
          reservedIndices: reservedIndices,
          rng: rng,
        );
      }

      final finalScore = _quickCost(
        board: board,
        slotCodes: slotCodes,
        topo: topo,
        avoidSameClub: avoidSameClub,
        checkGroupBalance: false,
      );

      final sig = _boardSignature(board, slotCodes);
      if (finalScore < bestPenalty) {
        bestPenalty = finalScore;
        bestCandidates
          ..clear()
          ..add((board: List<_DrawPerson?>.from(board), sig: sig));
        seenBestSigs
          ..clear()
          ..add(sig);
      } else if (finalScore == bestPenalty &&
          bestCandidates.length < 18 &&
          seenBestSigs.add(sig)) {
        bestCandidates.add((board: List<_DrawPerson?>.from(board), sig: sig));
      }
    }

    // Onceki kuradan farkli optimal cozumu sec
    List<({List<_DrawPerson?> board, String sig})> pool = bestCandidates;
    if (previousSignature != null) {
      final different =
          bestCandidates.where((c) => c.sig != previousSignature).toList();
      if (different.isNotEmpty) {
        pool = different;
      }
    }

    final picked = pool[masterRng.nextInt(pool.length)];
    final resultPlayers = <PlayerEntry>[
      for (int i = 0; i < slotCount; i++)
        PlayerEntry(
          kura: slotCodes[i],
          ad: picked.board[i]?.ad ?? '',
          kulup: picked.board[i]?.kulup ?? '',
          antrenor: picked.board[i]?.antrenor ?? '',
        ),
    ];

    final audit = _evaluateAndAudit(
      board: picked.board,
      slotCodes: slotCodes,
      topo: topo,
      avoidSameClub: avoidSameClub,
      buildDetails: true,
    );

    return SmartDrawOutcome(
      players: resultPlayers,
      audit: audit,
      signature: picked.sig,
    );
  }

  static void _tidyGroupPositions({
    required List<_DrawPerson?> board,
    required List<String> slotCodes,
    required Map<int, _DrawPerson> lockedBySlot,
    required Set<int> reservedIndices,
    required Random rng,
  }) {
    final byGroup = <String, List<int>>{};
    for (int i = 0; i < slotCodes.length; i++) {
      final g = slotCodes[i][0];
      byGroup.putIfAbsent(g, () => []).add(i);
    }
    for (final indices in byGroup.values) {
      final movableIndices = indices
          .where((i) => !lockedBySlot.containsKey(i) && !reservedIndices.contains(i))
          .toList();
      if (movableIndices.length < 2) continue;

      final people = [
        for (final i in movableIndices)
          if (board[i] != null) board[i]!,
      ];
      final seeds = people.where((p) => p.isSeed).toList()
        ..sort((a, b) => a.seedLevel.compareTo(b.seedLevel));
      final normals = people.where((p) => !p.isSeed).toList()..shuffle(rng);
      final merged = [...seeds, ...normals];

      for (int k = 0; k < movableIndices.length; k++) {
        board[movableIndices[k]] = k < merged.length ? merged[k] : null;
      }
    }
  }

  static String _boardSignature(List<_DrawPerson?> board, List<String> slotCodes) {
    final buf = StringBuffer();
    for (int i = 0; i < slotCodes.length; i++) {
      if (i > 0) buf.write('|');
      final p = board[i];
      buf.write(slotCodes[i]);
      buf.write('=');
      if (p != null) {
        buf.write(trUpper(p.ad));
        buf.write('||');
        buf.write(trUpper(p.kulup));
      }
    }
    return buf.toString();
  }

  static int _quickCost({
    required List<_DrawPerson?> board,
    required List<String> slotCodes,
    required _BracketTopology topo,
    required bool avoidSameClub,
    required bool checkGroupBalance,
  }) {
    int cost = _evaluateAndAudit(
      board: board,
      slotCodes: slotCodes,
      topo: topo,
      avoidSameClub: avoidSameClub,
      buildDetails: false,
    ).totalPenalty;

    if (checkGroupBalance && !topo.isDirectKnockout && topo.nGroups > 1) {
      // Gruplar arasi dengesiz dolumu onle (hafif denge puani)
      final counts = <String, int>{for (final g in topo.groups) g: 0};
      for (int i = 0; i < board.length; i++) {
        if (board[i] != null) {
          final g = slotCodes[i][0];
          counts[g] = (counts[g] ?? 0) + 1;
        }
      }
      int minC = 999;
      int maxC = 0;
      for (final c in counts.values) {
        if (c < minC) minC = c;
        if (c > maxC) maxC = c;
      }
      if (maxC - minC > 1) {
        cost += (maxC - minC - 1) * 18000;
      }
    }

    return cost;
  }

  static DrawAuditReport _evaluateAndAudit({
    required List<_DrawPerson?> board,
    required List<String> slotCodes,
    required _BracketTopology topo,
    required bool avoidSameClub,
    required bool buildDetails,
  }) {
    int penalty = 0;
    final details = <DrawConflictDetail>[];

    // Her kulubun toplam sporcu sayisini hesapla (mecburi cakisma aciklamasi icin)
    final Map<String, int> clubTotals = {};
    final List<int> occupiedIndices = [];
    for (int i = 0; i < board.length; i++) {
      final p = board[i];
      if (p == null) continue;
      occupiedIndices.add(i);
      if (p.normClub.isNotEmpty) {
        clubTotals[p.normClub] = (clubTotals[p.normClub] ?? 0) + 1;
      }
    }

    if (topo.isDirectKnockout) {
      final n = slotCodes.length;
      final halfSize = max(1, n ~/ 2);
      final quarterSize = max(1, n ~/ 4);

      for (int a = 0; a < occupiedIndices.length; a++) {
        final i = occupiedIndices[a];
        final pi = board[i]!;
        for (int b = a + 1; b < occupiedIndices.length; b++) {
          final j = occupiedIndices[b];
          final pj = board[j]!;

          final sameR1Pair = (i ~/ 2) == (j ~/ 2);
          final sameR2Quarter = n >= 4 && (i ~/ 4) == (j ~/ 4);
          final sameHalf = n >= 4 && (i ~/ halfSize) == (j ~/ halfSize);

          // 1) Seri baslari kontrolu
          if (pi.seedLevel == 1 && pj.seedLevel == 1) {
            if (sameR1Pair || sameHalf) {
              penalty += 5000000;
              if (buildDetails) {
                details.add(DrawConflictDetail(
                  severity: DrawConflictSeverity.seedEarlyMeeting,
                  club: '',
                  slotCodes: [slotCodes[i], slotCodes[j]],
                  title: 'Seri 1 Erken Eşleşme Riski',
                  reason:
                      '${slotCodes[i]} ${pi.ad} (Seri 1) ile ${slotCodes[j]} ${pj.ad} (Seri 1) aynı eleme yarısında; finalden önce karşılaşabilirler.',
                ));
              }
            }
          } else if (pi.isSeed && pj.isSeed) {
            if (sameR1Pair) {
              penalty += 2000000;
              if (buildDetails) {
                details.add(DrawConflictDetail(
                  severity: DrawConflictSeverity.seedEarlyMeeting,
                  club: '',
                  slotCodes: [slotCodes[i], slotCodes[j]],
                  title: 'Seri Başları İlk Turda Eşleşti',
                  reason:
                      '${slotCodes[i]} ${pi.ad} ile ${slotCodes[j]} ${pj.ad} ilk eleme turunda eşleşti.',
                ));
              }
            } else if (n >= 8 && (i ~/ quarterSize) == (j ~/ quarterSize)) {
              penalty += 400000;
            }
          }

          // 2) Ayni kulup kontrolu
          if (avoidSameClub && pi.normClub.isNotEmpty && pi.normClub == pj.normClub) {
            final eitherSeed = pi.isSeed || pj.isSeed;
            final totalInClub = clubTotals[pi.normClub] ?? 2;
            if (sameR1Pair) {
              penalty += eitherSeed ? 350000 : 120000;
              if (buildDetails) {
                details.add(DrawConflictDetail(
                  severity: eitherSeed
                      ? DrawConflictSeverity.sameGroupSeedClub
                      : DrawConflictSeverity.sameGroupClub,
                  club: pi.kulup,
                  slotCodes: [slotCodes[i], slotCodes[j]],
                  title: '${pi.kulup} — İlk Turda Mecburi Kulüp Eşleşmesi',
                  reason:
                      '${slotCodes[i]} ${pi.ad} ve ${slotCodes[j]} ${pj.ad} ilk turda karşı karşıya ($totalInClub sporcu / ${n ~/ 2} eşleşme). Antrenör bilgilendirilmeli.',
                ));
              }
            } else if (sameR2Quarter) {
              penalty += eitherSeed ? 30000 : 4500;
              if (buildDetails) {
                details.add(DrawConflictDetail(
                  severity: eitherSeed
                      ? DrawConflictSeverity.seedClubFirstKo
                      : DrawConflictSeverity.clubFirstKo,
                  club: pi.kulup,
                  slotCodes: [slotCodes[i], slotCodes[j]],
                  title: '${pi.kulup} — Sonraki Turda Kulüp Çakışma Riski',
                  reason:
                      '${slotCodes[i]} ${pi.ad} ve ${slotCodes[j]} ${pj.ad} bir sonraki eleme turunda karşılaşabilir ($totalInClub sporcu).',
                ));
              }
            } else if (sameHalf) {
              penalty += eitherSeed ? 1200 : 180;
            }
          }
        }
      }

      return DrawAuditReport(conflicts: details, totalPenalty: penalty);
    }

    // GRUP + ELEME TURNUVASI DENETIMI
    // Seri basi grup pozisyonu tercihi (1. siralar tercih edilir)
    for (final i in occupiedIndices) {
      final p = board[i]!;
      if (p.isSeed && !slotCodes[i].endsWith('1')) {
        penalty += 40;
      }
    }

    for (int a = 0; a < occupiedIndices.length; a++) {
      final i = occupiedIndices[a];
      final pi = board[i]!;
      final gi = slotCodes[i][0];

      for (int b = a + 1; b < occupiedIndices.length; b++) {
        final j = occupiedIndices[b];
        final pj = board[j]!;
        final gj = slotCodes[j][0];

        final sameGroup = gi == gj;
        final firstKoOpp = !topo.isLeague && (topo.firstKoOpponents[gi]?.contains(gj) ?? false);
        final sameHalf = !topo.isLeague &&
            topo.nGroups >= 2 &&
            topo.groupHalf[gi] != null &&
            topo.groupHalf[gi] == topo.groupHalf[gj];
        final sameQuarter = !topo.isLeague &&
            topo.nGroups >= 4 &&
            topo.groupQuarter[gi] != null &&
            topo.groupQuarter[gi] == topo.groupQuarter[gj];

        // 1) SERI BASI KURALLARI (Final oncesi kesinlikle eslesmemeli!)
        if (pi.seedLevel == 1 && pj.seedLevel == 1) {
          if (sameGroup) {
            penalty += 6000000;
            if (buildDetails) {
              details.add(DrawConflictDetail(
                severity: DrawConflictSeverity.seedEarlyMeeting,
                club: '',
                slotCodes: [slotCodes[i], slotCodes[j]],
                title: 'Seri 1 Sporcular Aynı Grupta!',
                reason:
                    '${slotCodes[i]} ${pi.ad} (Seri 1) ve ${slotCodes[j]} ${pj.ad} (Seri 1) aynı grupta ($gi Grubu).',
              ));
            }
          } else if (sameHalf && !topo.isLeague) {
            penalty += 5000000;
            if (buildDetails) {
              details.add(DrawConflictDetail(
                severity: DrawConflictSeverity.seedEarlyMeeting,
                club: '',
                slotCodes: [slotCodes[i], slotCodes[j]],
                title: 'Seri 1 Finalden Önce Eşleşme Riski',
                reason:
                    '${slotCodes[i]} ${pi.ad} (Seri 1) ile ${slotCodes[j]} ${pj.ad} (Seri 1) aynı eleme yarısında ($gi ve $gj Grupları); finalden önce karşılaşabilirler.',
              ));
            }
          } else if (firstKoOpp && topo.nGroups >= 4) {
            // Zit yarida bile olsa ilk eleme (CF/R16) capraz rakibi olmasin!
            penalty += 350000;
          }
        } else if (pi.isSeed && pj.isSeed) {
          if (sameGroup) {
            penalty += 2500000;
            if (buildDetails) {
              details.add(DrawConflictDetail(
                severity: DrawConflictSeverity.seedEarlyMeeting,
                club: '',
                slotCodes: [slotCodes[i], slotCodes[j]],
                title: 'Seri Başları Aynı Grupta!',
                reason:
                    '${slotCodes[i]} ${pi.ad} (Seri ${pi.seedLevel}) ve ${slotCodes[j]} ${pj.ad} (Seri ${pj.seedLevel}) aynı grupta ($gi Grubu).',
              ));
            }
          } else if (firstKoOpp) {
            penalty += 450000;
          } else if (sameQuarter && topo.nGroups >= 4) {
            penalty += 250000;
          } else if (pi.seedLevel == 2 && pj.seedLevel == 2 && sameHalf && topo.nGroups >= 4) {
            penalty += 80000;
          }
        }

        // 2) AYNI KULUP KURALLARI
        if (avoidSameClub && pi.normClub.isNotEmpty && pi.normClub == pj.normClub) {
          final eitherSeed = pi.isSeed || pj.isSeed;
          final totalInClub = clubTotals[pi.normClub] ?? 2;

          if (sameGroup) {
            penalty += eitherSeed ? 350000 : 100000;
            if (buildDetails) {
              final forcedNote = totalInClub > topo.nGroups
                  ? '${topo.nGroups} grupta $totalInClub ${pi.kulup} sporcusu olduğu için matematiksel olarak mecburi'
                  : 'Mevcut kilitli/kapasite kısıtı nedeniyle oluştu';
              details.add(DrawConflictDetail(
                severity: eitherSeed
                    ? DrawConflictSeverity.sameGroupSeedClub
                    : DrawConflictSeverity.sameGroupClub,
                club: pi.kulup,
                slotCodes: [slotCodes[i], slotCodes[j]],
                title: eitherSeed
                    ? '${pi.kulup} — Seri Başı ile Aynı Grupta Mecburi Eşleşme'
                    : '${pi.kulup} — $gi Grubunda Mecburi Eşleşme',
                reason:
                    '${slotCodes[i]} ${pi.ad}${pi.isSeed ? " (Seri ${pi.seedLevel})" : ""} ve ${slotCodes[j]} ${pj.ad}${pj.isSeed ? " (Seri ${pj.seedLevel})" : ""} aynı grupta ($gi Grubu). ($forcedNote — Antrenöre bilgi verilmeli).',
                isMandatory: totalInClub > topo.nGroups,
              ));
            }
          } else if (firstKoOpp) {
            penalty += eitherSeed ? 30000 : 4000;
            if (buildDetails) {
              final forcedByCount = totalInClub > (topo.nGroups ~/ 2);
              if (eitherSeed || totalInClub <= topo.nGroups) {
                details.add(DrawConflictDetail(
                  severity: eitherSeed
                      ? DrawConflictSeverity.seedClubFirstKo
                      : DrawConflictSeverity.clubFirstKo,
                  club: pi.kulup,
                  slotCodes: [slotCodes[i], slotCodes[j]],
                  title: eitherSeed
                      ? '${pi.kulup} — Seri Başı ile İlk Elemede Eşleşme Riski'
                      : '${pi.kulup} — İlk Elemede Kulüp Eşleşme Riski ($gi ↔ $gj)',
                  reason:
                      '${slotCodes[i]} ${pi.ad}${pi.isSeed ? " (Seri ${pi.seedLevel})" : ""} ($gi Grubu) ile ${slotCodes[j]} ${pj.ad}${pj.isSeed ? " (Seri ${pj.seedLevel})" : ""} ($gj Grubu) ilk eleme turunda karşılaşabilir${forcedByCount ? " (${topo.nGroups} grupta $totalInClub sporcu nedeniyle mecburi)" : ""}.',
                  isMandatory: forcedByCount,
                ));
              }
            }
          } else if (sameHalf) {
            penalty += eitherSeed ? 1200 : 160;
          }
        }
      }
    }

    // En kritik uyarilar en ustte ciksin
    if (buildDetails && details.length > 1) {
      details.sort((a, b) => a.severity.index.compareTo(b.severity.index));
    }

    return DrawAuditReport(conflicts: details, totalPenalty: penalty);
  }
}
