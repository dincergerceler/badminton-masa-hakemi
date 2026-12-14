import 'badminton_core.dart';

/// Ferdi musabakalarda (Il Birinciligi Modu) 3 ile 64 sporcu arasinda
/// uygulanacak resmi BWF / TBF Regulasyon BAY Yerlestirme Tablosu.
class RegulationByeTable {
  static const int minEntries = 3;
  static const int maxEntries = 64;

  static const List<int> fullBracketSizes = <int>[4, 8, 16, 32, 64];

  /// Her tablo boyutu (4, 8, 16, 32, 64) icin BAY'larin yerlestirilecegi
  /// resmi oncelik siralamasi (1-tabanli: A1=1, A2=2, ..., H4=32, ..., P4=64).
  static const Map<int, List<int>> _byePriorityByDrawSize = <int, List<int>>{
    4: <int>[2],
    8: <int>[2, 7, 4],
    16: <int>[2, 15, 6, 11, 4, 13, 8],
    32: <int>[2, 31, 10, 23, 6, 27, 14, 19, 4, 29, 12, 21, 8, 25, 16],
    64: <int>[
      2, 63,
      18, 47,
      10, 55, 26, 39,
      6, 59, 22, 43, 14, 51, 30, 35,
      4, 61, 20, 45, 12, 53, 28, 37, 8, 57, 24, 41, 16, 49, 32,
    ],
  };

  /// Verilen sporcu sayisi icin hedef tablo boyutunu dondurur (4, 8, 16, 32 veya 64).
  static int drawSizeFor(int entries) {
    for (final d in fullBracketSizes) {
      if (entries <= d) return d;
    }
    return 64;
  }

  /// Verilen sporcu sayisi icin eksik (BAY) sayisini dondurur.
  static int byeCountFor(int entries) {
    if (entries < minEntries || entries > maxEntries) return 0;
    return drawSizeFor(entries) - entries;
  }

  /// Verilen sporcu sayisi icin kucukten buyuge sirali BAY numaralarini dondurur.
  /// Ornegin 27 sporcu -> [2, 6, 10, 23, 31].
  static List<int> byeNumbersFor(int entries) {
    if (entries < minEntries || entries > maxEntries) return const <int>[];
    final d = drawSizeFor(entries);
    final cnt = d - entries;
    if (cnt <= 0) return const <int>[];
    final prio = _byePriorityByDrawSize[d] ?? const <int>[];
    final list = prio.take(cnt).toList()..sort();
    return list;
  }

  /// 1-tabanli sira numarasini 4'erli grup kura koduna cevirir:
  /// 1->A1, 2->A2, 5->B1, 32->H4, 64->P4.
  static String slotCodeForNumber(int number, {int groupSize = 4}) {
    if (number < 1 || groupSize < 1) return '';
    final gIdx = (number - 1) ~/ groupSize;
    final pos = ((number - 1) % groupSize) + 1;
    final letter = String.fromCharCode('A'.codeUnitAt(0) + gIdx);
    return '$letter$pos';
  }

  /// Verilen sporcu sayisi icin BAY olacak grup kura kodlarini dondurur.
  /// Ornegin 27 sporcu (4'erli gruplar) -> ['A2', 'B2', 'C2', 'F3', 'H3'].
  static List<String> byeSlotCodesFor(int entries, {int groupSize = 4}) {
    return byeNumbersFor(entries)
        .map((n) => slotCodeForNumber(n, groupSize: groupSize))
        .toList();
  }

  /// Il Birinciligi kura cekiminden sonra, 4'erli grup yapisinda (4, 8, 16, 32 veya 64 kapasite)
  /// bos (BAY) kalan slotlari resmi regulasyon tablosundaki tam konumlara yerlestirir.
  /// Ayni kulup ayrimini ve seri basi yerlerini korumaya ozen gosterir.
  static bool applyToTournament(
    Tournament t, {
    bool avoidSameClub = true,
    Set<String> protectedSeedKeys = const <String>{},
  }) {
    if (t.isDirectKnockout || t.groupSize != 4) return false;
    final capacity = t.players.length;
    if (!fullBracketSizes.contains(capacity)) return false;

    final activeCount = t.players
        .where((p) => p.ad.trim().isNotEmpty && !t.isBay(p.kura))
        .length;
    if (activeCount < minEntries || activeCount >= capacity) return false;
    if (drawSizeFor(activeCount) != capacity) return false;

    final targetByeCodes = byeSlotCodesFor(activeCount, groupSize: 4).toSet();
    if (targetByeCodes.isEmpty) return false;

    String groupOf(String kura) => kura.isNotEmpty ? kura[0] : '';
    bool isEmptySlot(PlayerEntry p) => p.ad.trim().isEmpty || t.isBay(p.kura);
    String playerKey(PlayerEntry p) =>
        '${p.ad.trim().toUpperCase()}||${p.kulup.trim().toUpperCase()}';

    void swapSlots(PlayerEntry a, PlayerEntry b) {
      final tmpAd = a.ad;
      final tmpKulup = a.kulup;
      final tmpAnt = a.antrenor;
      a.ad = b.ad;
      a.kulup = b.kulup;
      a.antrenor = b.antrenor;
      b.ad = tmpAd;
      b.kulup = tmpKulup;
      b.antrenor = tmpAnt;
    }

    // 1. Adim: Her gruptaki bos (BAY) sayisini regulasyon hedefiyle esitle
    final targetByesByGroup = <String, int>{
      for (final g in t.groups) g: 0,
    };
    for (final code in targetByeCodes) {
      final g = groupOf(code);
      if (targetByesByGroup.containsKey(g)) {
        targetByesByGroup[g] = targetByesByGroup[g]! + 1;
      }
    }

    int currentEmptyInGroup(String g) => t.players
        .where((p) => groupOf(p.kura) == g && isEmptySlot(p))
        .length;

    Set<String> clubsInGroup(String g) => t.players
        .where((p) =>
            groupOf(p.kura) == g &&
            !isEmptySlot(p) &&
            p.kulup.trim().isNotEmpty)
        .map((p) => p.kulup.trim().toUpperCase())
        .toSet();

    for (int guard = 0; guard < 128; guard++) {
      // Fazla bos yeri olan grup (donorEmptyGroup) -> fazla oyuncusu olan gruptan (donorPlayerGroup) oyuncu alir
      String? needPlayerGroup;
      String? excessPlayerGroup;

      for (final g in t.groups) {
        final curEmpty = currentEmptyInGroup(g);
        final wantEmpty = targetByesByGroup[g] ?? 0;
        if (curEmpty > wantEmpty && needPlayerGroup == null) {
          needPlayerGroup = g;
        }
        if (curEmpty < wantEmpty && excessPlayerGroup == null) {
          excessPlayerGroup = g;
        }
      }

      if (needPlayerGroup == null || excessPlayerGroup == null) break;

      final emptySlotInNeed = t.players.firstWhere(
        (p) => groupOf(p.kura) == needPlayerGroup && isEmptySlot(p),
      );

      final candidatesInExcess = t.players
          .where((p) => groupOf(p.kura) == excessPlayerGroup && !isEmptySlot(p))
          .toList();
      if (candidatesInExcess.isEmpty) break;

      final targetClubs = clubsInGroup(needPlayerGroup);
      // Seri basi olmayan ve hedef grupta kulup cakismasi yaratmayan oyuncuyu tercih et
      PlayerEntry? chosen;
      for (final c in candidatesInExcess) {
        final isSeed = protectedSeedKeys.contains(playerKey(c));
        final club = c.kulup.trim().toUpperCase();
        final clash = avoidSameClub && club.isNotEmpty && targetClubs.contains(club);
        if (!isSeed && !clash) {
          chosen = c;
          break;
        }
      }
      chosen ??= candidatesInExcess.firstWhere(
        (c) => !protectedSeedKeys.contains(playerKey(c)),
        orElse: () => candidatesInExcess.last,
      );

      swapSlots(emptySlotInNeed, chosen);
    }

    // 2. Adim: Her grup icinde bos (BAY) slotlari tam regulasyon koduna tasi
    for (final g in t.groups) {
      final groupSlots = t.players.where((p) => groupOf(p.kura) == g).toList();
      final wantEmptySlots = groupSlots
          .where((p) => targetByeCodes.contains(p.kura))
          .toList();
      final otherSlots = groupSlots
          .where((p) => !targetByeCodes.contains(p.kura))
          .toList();

      for (final wantEmpty in wantEmptySlots) {
        if (isEmptySlot(wantEmpty)) continue;
        final donorEmpty = otherSlots.cast<PlayerEntry?>().firstWhere(
              (p) => p != null && isEmptySlot(p),
              orElse: () => null,
            );
        if (donorEmpty != null) {
          swapSlots(wantEmpty, donorEmpty);
        }
      }
    }

    t.applyAutoByes();
    return true;
  }
}
