import 'dart:math';
import 'knockout_club_separator.dart';

/// 16 gruba kadar (A, B, C, D, E, F, G, H, I, J, K, L, M, N, O, P) grup etiketleri
/// ve 16 cikisli eleme kurasinda ayni kulup ayrimi icin yardimci sinif.
class Group16Support {
  static const int maxGroups = 16;

  static const List<String> groupLabels = <String>[
    'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H',
    'I', 'J', 'K', 'L', 'M', 'N', 'O', 'P',
  ];

  static List<String> labelsForCount(int nGroups) {
    final clamped = nGroups.clamp(1, maxGroups);
    return groupLabels.sublist(0, clamped);
  }

  static String rangeLabel(int nGroups) {
    final labels = labelsForCount(nGroups);
    if (labels.length == 1) return '1 Grup (Lig Usulü)';
    return '${labels.length} Grup (${labels.first}-${labels.last})';
  }

  /// Grup sayisi 16'ya cikartildiginda eleme kura slotlarina (0..n-1)
  /// ayni kulup sporcularini ilk elemede karsilasmayacak sekilde yerlestirir.
  static List<int> assignKnockoutSlotsFor16Groups({
    required List<String> qualifierClubs,
    int? seed,
  }) {
    final n = qualifierClubs.length;
    if (n <= 1) return List<int>.generate(n, (i) => i);

    final rng = Random(seed ?? DateTime.now().microsecondsSinceEpoch);
    final indices = List<int>.generate(n, (i) => i)..shuffle(rng);

    final Map<String, List<int>> byClub = {};
    for (final idx in indices) {
      final c = qualifierClubs[idx].trim().toUpperCase();
      if (c.isEmpty) continue;
      byClub.putIfAbsent(c, () => []).add(idx);
    }

    final clubBuckets = byClub.values.toList()
      ..sort((a, b) => b.length.compareTo(a.length));

    final ordered = <int>[];
    for (final bucket in clubBuckets) {
      ordered.addAll(bucket);
    }
    final assignedSet = ordered.toSet();
    for (final idx in indices) {
      if (!assignedSet.contains(idx)) {
        ordered.add(idx);
      }
    }

    final result = List<int?>.filled(n, null);

    bool canPlaceAt(int slot, String club) {
      if (result[slot] != null) return false;
      if (club.isEmpty) return true;
      final siblingSlot = (slot % 2 == 0) ? slot + 1 : slot - 1;
      if (siblingSlot >= 0 && siblingSlot < n && result[siblingSlot] != null) {
        final sibClub = qualifierClubs[result[siblingSlot]!].trim().toUpperCase();
        if (sibClub == club) return false;
      }
      return true;
    }

    bool backtrack(int pos) {
      if (pos == ordered.length) return true;
      final itemIdx = ordered[pos];
      final club = qualifierClubs[itemIdx].trim().toUpperCase();

      final freeSlots = <int>[];
      for (int s = 0; s < n; s++) {
        if (result[s] == null) freeSlots.add(s);
      }
      final preferred = freeSlots.where((s) => canPlaceAt(s, club)).toList()..shuffle(rng);
      final fallback = freeSlots.where((s) => !preferred.contains(s)).toList()..shuffle(rng);

      for (final s in [...preferred, ...fallback]) {
        result[s] = itemIdx;
        if (backtrack(pos + 1)) return true;
        result[s] = null;
      }
      return false;
    }

    backtrack(0);
    return result.map((e) => e ?? 0).toList();
  }
}
