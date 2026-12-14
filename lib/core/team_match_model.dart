import 'dart:convert';
import 'badminton_core.dart';

const List<String> kTeamSubMatchSlots = <String>[
  '1. TEK',
  '2. TEK',
  '3. TEK',
  '1. ÇİFT',
  '2. ÇİFT',
];

class TeamSubMatchEntry {
  final String slot; // '1. TEK', '2. TEK', '3. TEK', '1. ÇİFT', '2. ÇİFT'
  List<String> playersA; // Okul A sporcu adlari (1 kisi tek icin, 2 kisi cift icin)
  List<String> playersB; // Okul B sporcu adlari (1 kisi tek icin, 2 kisi cift icin)
  List<List<int>> sets; // [[21, 14], [21, 10]]
  String? walkoverWinner; // 'A', 'B' veya null
  bool played;

  TeamSubMatchEntry({
    required this.slot,
    List<String>? playersA,
    List<String>? playersB,
    List<List<int>>? sets,
    this.walkoverWinner,
    this.played = false,
  })  : playersA = [for (final p in (playersA ?? const [])) trUpper(p.trim())],
        playersB = [for (final p in (playersB ?? const [])) trUpper(p.trim())],
        sets = [
          for (final s in (sets ?? const []))
            if (s.length >= 2) [(s[0] as num).toInt(), (s[1] as num).toInt()],
        ];

  bool get isDoubles => slot.contains('ÇİFT');

  static bool schoolSetFinished(int a, int b, {int targetPoints = 15}) {
    final cap = targetPoints == 21 ? 30 : 21;
    final maxP = a > b ? a : b;
    final minP = a < b ? a : b;
    if (maxP < targetPoints) return false;
    if (maxP == targetPoints && minP <= targetPoints - 2) return true;
    if (maxP > targetPoints && maxP < cap && (maxP - minP) == 2) return true;
    if (maxP == cap && minP == cap - 1) return true;
    return false;
  }

  static String? schoolSubMatchWinner(List<List<int>> sets, {int targetPoints = 15}) {
    int aW = 0;
    int bW = 0;
    for (final s in sets) {
      if (s.length >= 2 && schoolSetFinished(s[0], s[1], targetPoints: targetPoints)) {
        if (s[0] > s[1]) aW++;
        if (s[1] > s[0]) bW++;
      }
    }
    if (aW >= 2) return 'A';
    if (bW >= 2) return 'B';
    return null;
  }

  String? winnerWithTarget({int targetPoints = 15}) {
    if (walkoverWinner == 'A' || walkoverWinner == 'B') return walkoverWinner;
    return schoolSubMatchWinner(sets, targetPoints: targetPoints);
  }

  String? get winner {
    if (walkoverWinner == 'A' || walkoverWinner == 'B') return walkoverWinner;
    return schoolSubMatchWinner(sets);
  }

  String scoreSummary() {
    if (walkoverWinner != null) return 'Hükmen ($walkoverWinner)';
    if (sets.isEmpty) return '';
    return sets.map((s) => '${s[0]}-${s[1]}').join(', ');
  }

  int pointsWonBy(String side) {
    int total = 0;
    for (final s in sets) {
      if (s.length >= 2) {
        total += side == 'A' ? s[0] : s[1];
      }
    }
    return total;
  }

  Map<String, dynamic> toJson() => {
        'slot': slot,
        'playersA': playersA,
        'playersB': playersB,
        'sets': sets,
        'walkoverWinner': walkoverWinner,
        'played': played,
      };

  factory TeamSubMatchEntry.fromJson(Map<String, dynamic> j) {
    return TeamSubMatchEntry(
      slot: (j['slot'] ?? '1. TEK').toString(),
      playersA: ((j['playersA'] as List?) ?? const []).map((e) => (e ?? '').toString()).toList(),
      playersB: ((j['playersB'] as List?) ?? const []).map((e) => (e ?? '').toString()).toList(),
      sets: ((j['sets'] as List?) ?? const [])
          .whereType<List>()
          .map((row) => row.map((v) => (v as num).toInt()).toList())
          .toList(),
      walkoverWinner: j['walkoverWinner']?.toString(),
      played: (j['played'] ?? false) == true,
    );
  }
}

class TeamMatchSheet {
  final int matchNo;
  final String category;
  final String groupLabel;
  final String codeA;
  final String teamA;
  final String codeB;
  final String teamB;
  final List<String> rosterA;
  final List<String> rosterB;
  final List<TeamSubMatchEntry> subMatches;

  TeamMatchSheet({
    required this.matchNo,
    required this.category,
    required this.groupLabel,
    required this.codeA,
    required this.teamA,
    required this.codeB,
    required this.teamB,
    required this.rosterA,
    required this.rosterB,
    List<TeamSubMatchEntry>? subMatches,
  }) : subMatches = subMatches ??
            [
              for (final s in kTeamSubMatchSlots) TeamSubMatchEntry(slot: s),
            ];

  int winsSideWithTarget(String side, {int targetPoints = 15}) => subMatches
      .where((m) => m.winnerWithTarget(targetPoints: targetPoints) == side)
      .length;

  int get winsA => subMatches.where((m) => m.winner == 'A').length;
  int get winsB => subMatches.where((m) => m.winner == 'B').length;

  int get totalPointsA =>
      subMatches.fold<int>(0, (acc, m) => acc + m.pointsWonBy('A'));
  int get totalPointsB =>
      subMatches.fold<int>(0, (acc, m) => acc + m.pointsWonBy('B'));

  int get pointDiffA => totalPointsA - totalPointsB;
  int get pointDiffB => totalPointsB - totalPointsA;

  int get matchDiffA => winsA - winsB;
  int get matchDiffB => winsB - winsA;

  /// 3 tek maci alan okul matematiksel olarak maci kazanir.
  String? get decidedWinner {
    if (winsA >= 3) return 'A';
    if (winsB >= 3) return 'B';
    return null;
  }

  /// Tum alt maclar oynanmissa veya 3-0 / 3-1 / 3-2 netlesmisse tur galibi
  String? get overallWinner {
    if (decidedWinner != null) return decidedWinner;
    final decidedCount = winsA + winsB;
    if (decidedCount == kTeamSubMatchSlots.length && winsA != winsB) {
      return winsA > winsB ? 'A' : 'B';
    }
    return null;
  }

  String statusBadgeText() {
    final w = overallWinner;
    if (w == 'A') return 'Kazanan: $teamA ($winsA-$winsB)';
    if (w == 'B') return 'Kazanan: $teamB ($winsB-$winsA)';
    if (winsA > 0 || winsB > 0) return 'Devam Ediyor ($winsA-$winsB)';
    return 'Oynanmadı';
  }

  /// Bir takim kadrosunda ayni sporcunun birden fazla tek macina veya
  /// birden fazla cift macina yazilip yazilmadigini kontrol eder.
  List<String> validateSideRoster(String side) {
    final isA = side == 'A';
    final teamTitle = isA ? teamA : teamB;
    final singlesMap = <String, List<String>>{};
    final doublesMap = <String, List<String>>{};

    for (final sm in subMatches) {
      final list = isA ? sm.playersA : sm.playersB;
      for (final rawName in list) {
        final name = trUpper(rawName.trim());
        if (name.isEmpty) continue;
        if (sm.isDoubles) {
          doublesMap.putIfAbsent(name, () => []).add(sm.slot);
        } else {
          singlesMap.putIfAbsent(name, () => []).add(sm.slot);
        }
      }
    }

    final warnings = <String>[];
    singlesMap.forEach((player, slots) {
      if (slots.length > 1) {
        warnings.add(
          '$teamTitle: "$player" aynı takım maçında birden fazla TEK maçına yazılmış (${slots.join(", ")}). Bir sporcu en fazla 1 TEK ve 1 ÇİFT maçına yazılabilir!',
        );
      }
    });
    doublesMap.forEach((player, slots) {
      if (slots.length > 1) {
        warnings.add(
          '$teamTitle: "$player" aynı takım maçında birden fazla ÇİFT maçına yazılmış (${slots.join(", ")}). Bir sporcu en fazla 1 TEK ve 1 ÇİFT maçına yazılabilir!',
        );
      }
    });
    return warnings;
  }

  List<String> allRosterWarnings() => [
        ...validateSideRoster('A'),
        ...validateSideRoster('B'),
      ];

  Map<String, dynamic> toJson() => {
        'matchNo': matchNo,
        'category': category,
        'groupLabel': groupLabel,
        'codeA': codeA,
        'teamA': teamA,
        'codeB': codeB,
        'teamB': teamB,
        'rosterA': rosterA,
        'rosterB': rosterB,
        'subMatches': subMatches.map((e) => e.toJson()).toList(),
      };

  factory TeamMatchSheet.fromJson(Map<String, dynamic> j) => TeamMatchSheet(
        matchNo: ((j['matchNo'] ?? 0) as num).toInt(),
        category: (j['category'] ?? '').toString(),
        groupLabel: (j['groupLabel'] ?? '').toString(),
        codeA: (j['codeA'] ?? '').toString(),
        teamA: (j['teamA'] ?? '').toString(),
        codeB: (j['codeB'] ?? '').toString(),
        teamB: (j['teamB'] ?? '').toString(),
        rosterA: ((j['rosterA'] as List?) ?? const []).map((e) => (e ?? '').toString()).toList(),
        rosterB: ((j['rosterB'] as List?) ?? const []).map((e) => (e ?? '').toString()).toList(),
        subMatches: ((j['subMatches'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => TeamSubMatchEntry.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );

  String toPrettyJson() => const JsonEncoder.withIndent('  ').convert(toJson());
}


/// Okul Sporlari takim maclarindaki 1.TEK..2.CIFT eslestmelerini ve set skorlarini
/// sekmeler arasi gecislerde ve uygulama yeniden baslatildiginda korur.
class TeamMatchStore {
  static final Map<String, Map<int, TeamMatchSheet>> _sheetsByCategory = {};

  static TeamMatchSheet sheetFor({
    required String category,
    required int matchNo,
    int? storageMatchNo,
    required String groupLabel,
    required String codeA,
    required String teamA,
    required String codeB,
    required String teamB,
    required List<String> rosterA,
    required List<String> rosterB,
  }) {
    final keyNo = storageMatchNo ?? matchNo;
    final catMap = _sheetsByCategory.putIfAbsent(category, () => <int, TeamMatchSheet>{});
    final existing = catMap[keyNo];
    if (existing != null) {
      final sameMatch =
          trUpper(existing.codeA.trim()) == trUpper(codeA.trim()) &&
          trUpper(existing.codeB.trim()) == trUpper(codeB.trim()) &&
          trUpper(existing.teamA.trim()) == trUpper(teamA.trim()) &&
          trUpper(existing.teamB.trim()) == trUpper(teamB.trim());
      if (sameMatch) {
        existing.rosterA
          ..clear()
          ..addAll(rosterA);
        existing.rosterB
          ..clear()
          ..addAll(rosterB);
        return existing;
      }
    }

    final created = TeamMatchSheet(
      matchNo: matchNo,
      category: category,
      groupLabel: groupLabel,
      codeA: codeA,
      teamA: teamA,
      codeB: codeB,
      teamB: teamB,
      rosterA: rosterA,
      rosterB: rosterB,
    );
    catMap[keyNo] = created;
    return created;
  }

  static void saveSheet(String category, int matchNo, TeamMatchSheet sheet) {
    final catMap = _sheetsByCategory.putIfAbsent(category, () => <int, TeamMatchSheet>{});
    catMap[matchNo] = TeamMatchSheet.fromJson(sheet.toJson());
  }

  static TeamMatchSheet? findSheet(String category, int matchNo) {
    return _sheetsByCategory[category]?[matchNo];
  }

  static void clearCategories(Iterable<String> keys) {
    for (final k in keys) {
      _sheetsByCategory.remove(k);
    }
  }

  static Map<String, dynamic> exportAll() {
    final out = <String, dynamic>{};
    _sheetsByCategory.forEach((cat, map) {
      out[cat] = {
        for (final entry in map.entries) entry.key.toString(): entry.value.toJson(),
      };
    });
    return out;
  }

  static void importAll(Map<String, dynamic>? data) {
    _sheetsByCategory.clear();
    if (data == null) return;
    data.forEach((cat, rawMap) {
      if (rawMap is Map) {
        final target = <int, TeamMatchSheet>{};
        rawMap.forEach((k, v) {
          final mNo = int.tryParse(k.toString());
          if (mNo != null && v is Map) {
            target[mNo] = TeamMatchSheet.fromJson(Map<String, dynamic>.from(v));
          }
        });
        _sheetsByCategory[cat.toString()] = target;
      }
    });
  }
}
