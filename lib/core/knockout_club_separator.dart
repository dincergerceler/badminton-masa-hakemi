import 'dart:math';

class MatchPairSlot {
  final String home;
  final String away;

  const MatchPairSlot(this.home, this.away);

  @override
  String toString() => '$home vs $away';
}

/// Son 8 (8 kalanlar), Son 16 ve Son 32 kura eslesme tablolarini ve
/// ayni kulup sporcularinin hem gruplarda hem de grup sonrasi ilk elemede
/// birbirine rakip olmasini engelleyen yerlestiriciyi saglar.
class TournamentDrawRules {
  /// 8 kalanlar (Ceyrek Final / Son 8) eslesmeleri: A1B2 C1D2 C2D1 A2B1
  static const List<MatchPairSlot> roundOf8Pairs = <MatchPairSlot>[
    MatchPairSlot('A1', 'B2'),
    MatchPairSlot('C1', 'D2'),
    MatchPairSlot('C2', 'D1'),
    MatchPairSlot('A2', 'B1'),
  ];

  /// Son 16 eleme eslesmeleri: A1H2 G1C2 D1F2 E1B2 A2F1 E2C1 D2H1 G2B1
  static const List<MatchPairSlot> roundOf16Pairs = <MatchPairSlot>[
    MatchPairSlot('A1', 'H2'),
    MatchPairSlot('G1', 'C2'),
    MatchPairSlot('D1', 'F2'),
    MatchPairSlot('E1', 'B2'),
    MatchPairSlot('A2', 'F1'),
    MatchPairSlot('E2', 'C1'),
    MatchPairSlot('D2', 'H1'),
    MatchPairSlot('G2', 'B1'),
  ];

  /// Son 32 eleme eslesmeleri: A1P2 I1H2 G1L2 M1C2 D1N2 K1F2 E1J2 O1B2 A2P1 I2F1 E2L1 M2C1 D2N1 K2H1 G2J1 O2B1
  static const List<MatchPairSlot> roundOf32Pairs = <MatchPairSlot>[
    MatchPairSlot('A1', 'P2'),
    MatchPairSlot('I1', 'H2'),
    MatchPairSlot('G1', 'L2'),
    MatchPairSlot('M1', 'C2'),
    MatchPairSlot('D1', 'N2'),
    MatchPairSlot('K1', 'F2'),
    MatchPairSlot('E1', 'J2'),
    MatchPairSlot('O1', 'B2'),
    MatchPairSlot('A2', 'P1'),
    MatchPairSlot('I2', 'F1'),
    MatchPairSlot('E2', 'L1'),
    MatchPairSlot('M2', 'C1'),
    MatchPairSlot('D2', 'N1'),
    MatchPairSlot('K2', 'H1'),
    MatchPairSlot('G2', 'J1'),
    MatchPairSlot('O2', 'B1'),
  ];

  /// Verilen [clubBySlotCode] haritasina ve [pairs] tablosuna gore
  /// ilk eleme turundaki ayni kulup karsilasma sayisini dondurur.
  static int countSameClubFirstRoundClashes({
    required List<MatchPairSlot> pairs,
    required Map<String, String> clubBySlotCode,
  }) {
    int clashes = 0;
    for (final p in pairs) {
      final cHome = (clubBySlotCode[p.home] ?? '').trim().toUpperCase();
      final cAway = (clubBySlotCode[p.away] ?? '').trim().toUpperCase();
      if (cHome.isNotEmpty && cHome == cAway) {
        clashes++;
      }
    }
    return clashes;
  }

  /// Grup icinde ayni kulup sporcularini ayirarak gruplara dagitir.
  static Map<String, List<String>> distributeGroupsAvoidSameClub({
    required List<({String id, String club})> entries,
    required List<String> groupLabels,
    required int groupSize,
    int? seed,
  }) {
    final rng = Random(seed ?? DateTime.now().microsecondsSinceEpoch);
    final result = <String, List<String>>{
      for (final g in groupLabels) g: <String>[],
    };
    final groupClubs = <String, Set<String>>{
      for (final g in groupLabels) g: <String>{},
    };

    final shuffled = List.of(entries)..shuffle(rng);
    final Map<String, int> clubFreq = {};
    for (final e in shuffled) {
      final c = e.club.trim().toUpperCase();
      if (c.isNotEmpty) clubFreq[c] = (clubFreq[c] ?? 0) + 1;
    }

    shuffled.sort((a, b) {
      final ca = a.club.trim().toUpperCase();
      final cb = b.club.trim().toUpperCase();
      final fa = ca.isEmpty ? 0 : (clubFreq[ca] ?? 0);
      final fb = cb.isEmpty ? 0 : (clubFreq[cb] ?? 0);
      if (fb != fa) return fb.compareTo(fa);
      return rng.nextInt(3) - 1;
    });

    for (final item in shuffled) {
      final club = item.club.trim().toUpperCase();
      final availableGroups = groupLabels
          .where((g) => result[g]!.length < groupSize)
          .toList();
      if (availableGroups.isEmpty) break;

      final cleanGroups = club.isEmpty
          ? availableGroups
          : availableGroups.where((g) => !groupClubs[g]!.contains(club)).toList();

      final pool = cleanGroups.isNotEmpty ? cleanGroups : availableGroups;
      pool.sort((g1, g2) {
        final c1 = result[g1]!.length.compareTo(result[g2]!.length);
        if (c1 != 0) return c1;
        return rng.nextInt(3) - 1;
      });

      final chosen = pool.first;
      result[chosen]!.add(item.id);
      if (club.isNotEmpty) {
        groupClubs[chosen]!.add(club);
      }
    }

    return result;
  }

  /// Grup sonrasinda eleme tablosuna [pairs] (Son 8, Son 16 veya Son 32) gore yerlesim yaparken
  /// ayni kulup sporcularinin ilk elemede karsilasmamasini saglar.
  static Map<String, String> assignKnockoutPairsAvoidSameClub({
    required List<MatchPairSlot> pairs,
    required Map<String, List<({String id, String club})>> qualifiersByGroup,
    int? seed,
  }) {
    final rng = Random(seed ?? DateTime.now().microsecondsSinceEpoch);

    final slotCodes = <String>[];
    for (final p in pairs) {
      if (!slotCodes.contains(p.home)) slotCodes.add(p.home);
      if (!slotCodes.contains(p.away)) slotCodes.add(p.away);
    }

    final allQualifiers = <({String code, String id, String club})>[];
    qualifiersByGroup.forEach((groupKey, list) {
      final gUpper = groupKey.trim().toUpperCase();
      for (int idx = 0; idx < list.length; idx++) {
        final code = '$gUpper${idx + 1}';
        if (slotCodes.contains(code)) {
          allQualifiers.add((code: code, id: list[idx].id, club: list[idx].club));
        }
      }
    });

    final Map<String, int> clubCount = {};
    for (final q in allQualifiers) {
      final c = q.club.trim().toUpperCase();
      if (c.isNotEmpty) clubCount[c] = (clubCount[c] ?? 0) + 1;
    }

    final ordered = List.of(allQualifiers)..shuffle(rng);
    ordered.sort((a, b) {
      final ca = a.club.trim().toUpperCase();
      final cb = b.club.trim().toUpperCase();
      final fa = ca.isEmpty ? 0 : (clubCount[ca] ?? 0);
      final fb = cb.isEmpty ? 0 : (clubCount[cb] ?? 0);
      if (fb != fa) return fb.compareTo(fa);
      return rng.nextInt(3) - 1;
    });

    final Map<String, ({String id, String club})> assignedBySlot = {};

    String? opponentSlotOf(String s) {
      for (final p in pairs) {
        if (p.home == s) return p.away;
        if (p.away == s) return p.home;
      }
      return null;
    }

    bool canPlace(String slot, String club) {
      if (assignedBySlot.containsKey(slot)) return false;
      if (club.isEmpty) return true;
      final opp = opponentSlotOf(slot);
      if (opp != null && assignedBySlot.containsKey(opp)) {
        final oppClub = assignedBySlot[opp]!.club.trim().toUpperCase();
        if (oppClub == club) return false;
      }
      return true;
    }

    bool solve(int pos) {
      if (pos == ordered.length) return true;
      final item = ordered[pos];
      final club = item.club.trim().toUpperCase();

      final freeSlots = slotCodes.where((s) => !assignedBySlot.containsKey(s)).toList();
      final preferred = freeSlots.where((s) => canPlace(s, club)).toList()..shuffle(rng);
      final fallback = freeSlots.where((s) => !preferred.contains(s)).toList()..shuffle(rng);

      for (final s in [...preferred, ...fallback]) {
        assignedBySlot[s] = (id: item.id, club: item.club);
        if (solve(pos + 1)) return true;
        assignedBySlot.remove(s);
      }
      return false;
    }

    solve(0);

    return <String, String>{
      for (final entry in assignedBySlot.entries) entry.key: entry.value.id,
    };
  }
}
