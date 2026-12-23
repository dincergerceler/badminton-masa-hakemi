import 'dart:convert';
import 'dart:math';
import 'smart_draw_engine.dart';
import 'team_match_model.dart';

const int kMinGroups = 1;
const int kMaxGroups = 16;
const int kMinSize = 2;
const int kMaxSize = 8;

const List<String> kGroups = <String>[
  'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H',
  'I', 'J', 'K', 'L', 'M', 'N', 'O', 'P',
];

const List<String> kCategories = <String>[
  'TEK ERKEKLER',
  'TEK KIZLAR',
  'ÇİFT ERKEKLER',
  'ÇİFT KIZLAR',
  'KARIŞIK ÇİFTLER',
];

const List<String> kHakemTurleri = <String>[
  'ULUSAL HAKEM',
  'İL HAKEMİ',
  'ADAY HAKEM',
];

const Map<String, String> kStageNames = <String, String>{
  'G': 'Grup',
  'R32': 'Son 32',
  'R16': 'Son 16',
  'QF': 'Çeyrek Final',
  'SF': 'Yarı Final',
  'F': 'Final',
  'B34': '3./4.lük',
};

String trUpper(String s) {
  // iOS dikte / klavye bazen Türkçe karakterleri NFD (birleşik aksanlı) gönderir:
  // örn. I+\u0307 (İ), s+\u0327 (ş), c+\u0327 (ç), g+\u0306 (ğ), u+\u0308 (ü), o+\u0308 (ö).
  final nfc = s
      .replaceAll('i\u0307', 'İ')
      .replaceAll('I\u0307', 'İ')
      .replaceAll('s\u0327', 'Ş')
      .replaceAll('S\u0327', 'Ş')
      .replaceAll('c\u0327', 'Ç')
      .replaceAll('C\u0327', 'Ç')
      .replaceAll('g\u0306', 'Ğ')
      .replaceAll('G\u0306', 'Ğ')
      .replaceAll('u\u0308', 'Ü')
      .replaceAll('U\u0308', 'Ü')
      .replaceAll('o\u0308', 'Ö')
      .replaceAll('O\u0308', 'Ö');
  return nfc
      .replaceAll('i', 'İ')
      .replaceAll('ı', 'I')
      .replaceAll('ğ', 'Ğ')
      .replaceAll('ü', 'Ü')
      .replaceAll('ş', 'Ş')
      .replaceAll('ö', 'Ö')
      .replaceAll('ç', 'Ç')
      .toUpperCase();
}

String catSlug(String cat) {
  return cat
      .toLowerCase()
      .replaceAll('ç', 'c')
      .replaceAll('ğ', 'g')
      .replaceAll('ı', 'i')
      .replaceAll('ö', 'o')
      .replaceAll('ş', 's')
      .replaceAll('ü', 'u')
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
}

List<String> splitPair(String name) {
  final parts = name.split(RegExp(r'\s*/\s*|\s+-\s+|\s*&\s*'));
  if (parts.length >= 2) {
    return [parts[0].trim(), parts.sublist(1).join(' / ').trim()];
  }
  return [name.trim()];
}

String joinPair(String raw) {
  final parts = splitPair(raw);
  if (parts.length >= 2 && parts[1].isNotEmpty) {
    return '${trUpper(parts[0].trim())} / ${trUpper(parts[1].trim())}';
  }
  return trUpper(raw.trim());
}

bool tcOk(String tc) {
  final digits = tc.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.length != 11) return false;
  if (digits.startsWith('0')) return false;
  final n = digits.split('').map(int.parse).toList();
  final oddSum = n[0] + n[2] + n[4] + n[6] + n[8];
  final evenSum = n[1] + n[3] + n[5] + n[7];
  final d10 = ((oddSum * 7) - evenSum) % 10;
  if (d10 < 0 ? d10 + 10 != n[9] : d10 != n[9]) return false;
  final sum9 = n.sublist(0, 10).reduce((a, b) => a + b);
  return sum9 % 10 == n[10];
}

bool ibanOk(String iban) {
  final clean = iban.replaceAll(RegExp(r'\s+'), '').toUpperCase();
  if (clean.isEmpty) return true;
  if (!clean.startsWith('TR') || clean.length != 26) return false;
  return RegExp(r'^TR[0-9]{24}$').hasMatch(clean);
}

String fmtIban(String iban) {
  final clean = iban.replaceAll(RegExp(r'\s+'), '').toUpperCase();
  final buf = StringBuffer();
  for (int i = 0; i < clean.length; i++) {
    if (i > 0 && i % 4 == 0) buf.write(' ');
    buf.write(clean[i]);
  }
  return buf.toString();
}

bool setFinished(int a, int b, {int targetPoints = 21}) {
  final cap = targetPoints == 15 ? 21 : 30;
  final maxP = max(a, b);
  final minP = min(a, b);
  if (maxP < targetPoints) return false;
  if (maxP == targetPoints && minP <= targetPoints - 2) return true;
  if (maxP > targetPoints && maxP < cap && (maxP - minP) == 2) return true;
  if (maxP == cap && minP == cap - 1) return true;
  return false;
}

String? matchWinner(List<List<int>> sets, {int targetPoints = 21}) {
  int aW = 0;
  int bW = 0;
  for (final s in sets) {
    if (s.length >= 2 && setFinished(s[0], s[1], targetPoints: targetPoints)) {
      if (s[0] > s[1]) aW++;
      if (s[1] > s[0]) bW++;
    }
  }
  if (aW >= 2) return 'A';
  if (bW >= 2) return 'B';
  return null;
}

String? validateSets(List<List<int>> sets, {int targetPoints = 21}) {
  if (sets.isEmpty) return 'En az bir set skoru girilmelidir.';
  final cap = targetPoints == 15 ? 21 : 30;
  int aW = 0;
  int bW = 0;
  for (int i = 0; i < sets.length; i++) {
    final s = sets[i];
    if (s.length < 2) return '${i + 1}. set skoru eksik.';
    final a = s[0];
    final b = s[1];
    if (a < 0 || b < 0) return '${i + 1}. sette negatif sayı olamaz.';
    if (!setFinished(a, b, targetPoints: targetPoints)) {
      return '${i + 1}. set henüz geçerli bitiş skoruna ulaşmadı ($targetPoints sayı / 2 fark, max $cap).';
    }
    if (a > b) aW++;
    if (b > a) bW++;
  }
  if (aW < 2 && bW < 2) {
    return 'Maçın galibinin belirlenmesi için en az 2 set kazanılmalıdır.';
  }
  return null;
}

class MatchSlotRef {
  final String kind;
  final String code;

  const MatchSlotRef(this.kind, this.code);

  String label() => code;

  Map<String, dynamic> toJson() => {'kind': kind, 'code': code};

  factory MatchSlotRef.fromJson(Map<String, dynamic> j) => MatchSlotRef(
        (j['kind'] ?? 'SEED').toString(),
        (j['code'] ?? '').toString(),
      );
}

class MatchDef {
  final int no;
  final String stage;
  final String grup;
  final MatchSlotRef a;
  final MatchSlotRef b;

  const MatchDef({
    required this.no,
    required this.stage,
    this.grup = '',
    required this.a,
    required this.b,
  });

  Map<String, dynamic> toJson() => {
        'no': no,
        'stage': stage,
        'grup': grup,
        'a': a.toJson(),
        'b': b.toJson(),
      };

  factory MatchDef.fromJson(Map<String, dynamic> j) => MatchDef(
        no: (j['no'] ?? 0) as int,
        stage: (j['stage'] ?? 'G').toString(),
        grup: (j['grup'] ?? '').toString(),
        a: MatchSlotRef.fromJson(Map<String, dynamic>.from((j['a'] ?? {}) as Map)),
        b: MatchSlotRef.fromJson(Map<String, dynamic>.from((j['b'] ?? {}) as Map)),
      );
}

class MatchResult {
  final List<List<int>> sets;
  final bool bye;
  final String? walkoverWinner;
  final int targetPoints;

  MatchResult({
    this.sets = const [],
    this.bye = false,
    this.walkoverWinner,
    this.targetPoints = 21,
  });

  String? get winner {
    if (walkoverWinner == 'A' || walkoverWinner == 'B') return walkoverWinner;
    return matchWinner(sets, targetPoints: targetPoints);
  }

  String? get winnerSide => winner;

  String scoreText({int? setPoints}) {
    final inferredPts = (sets.isNotEmpty && sets.first.length >= 2)
        ? max(sets.first[0], sets.first[1])
        : null;
    final rawPts = setPoints ?? inferredPts ?? targetPoints;
    final dispPts = (rawPts == 15 || rawPts == 21) ? rawPts : 21;
    if (bye) return 'BAY • Hükmen Galip ($dispPts-0, $dispPts-0)';
    if (walkoverWinner != null) return 'Hükmen ($walkoverWinner) • $dispPts-0, $dispPts-0';
    if (sets.isEmpty) return '';
    return sets.map((s) => '${s[0]}-${s[1]}').join(', ');
  }

  Map<String, dynamic> toJson() => {
        'sets': sets,
        'bye': bye,
        'walkoverWinner': walkoverWinner,
        'targetPoints': targetPoints,
      };

  factory MatchResult.fromJson(Map<String, dynamic> j) {
    final rawSets = (j['sets'] as List?) ?? const [];
    final parsedSets = rawSets
        .whereType<List>()
        .map((row) => row.map((v) => (v as num).toInt()).toList())
        .toList();
    final rawTarget = j['targetPoints'];
    final parsedTarget =
        (rawTarget is num && (rawTarget.toInt() == 15 || rawTarget.toInt() == 21))
            ? rawTarget.toInt()
            : 21;
    return MatchResult(
      sets: parsedSets,
      bye: (j['bye'] ?? false) == true,
      walkoverWinner: j['walkoverWinner']?.toString(),
      targetPoints: parsedTarget,
    );
  }
}

class MatchRecord {
  String kort;
  String hakem;
  String baslangic;
  String bitis;
  List<List<int>> sets;
  bool wo;

  MatchRecord({
    this.kort = '',
    this.hakem = '',
    this.baslangic = '',
    this.bitis = '',
    List<List<int>>? sets,
    this.wo = false,
  }) : sets = sets ?? [];

  Map<String, dynamic> toJson() => {
        'kort': kort,
        'hakem': hakem,
        'baslangic': baslangic,
        'bitis': bitis,
        'sets': sets,
        'wo': wo,
      };

  factory MatchRecord.fromJson(Map<String, dynamic> j) {
    final rawSets = (j['sets'] as List?) ?? const [];
    final parsedSets = rawSets
        .whereType<List>()
        .map((row) => row.map((v) => (v as num).toInt()).toList())
        .toList();
    final rawWo = j['wo'];
    final parsedWo = rawWo is bool
        ? rawWo
        : (rawWo != null && rawWo.toString().isNotEmpty && rawWo.toString().toLowerCase() != 'false');
    return MatchRecord(
      kort: (j['kort'] ?? '').toString(),
      hakem: (j['hakem'] ?? '').toString(),
      baslangic: (j['baslangic'] ?? '').toString(),
      bitis: (j['bitis'] ?? '').toString(),
      sets: parsedSets,
      wo: parsedWo,
    );
  }
}

class RefereeEntry {
  String ad;
  String tur;
  String tc;
  String iban;
  String tel;
  String yol;
  String seans;
  bool gsb;
  bool sec;

  RefereeEntry({
    this.ad = '',
    this.tur = '',
    this.tc = '',
    this.iban = '',
    this.tel = '',
    this.yol = '',
    this.seans = '',
    this.gsb = true,
    this.sec = false,
  });

  Map<String, dynamic> toJson() => {
        'ad': ad,
        'tur': tur,
        'tc': tc,
        'iban': iban,
        'tel': tel,
        'yol': yol,
        'seans': seans,
        'gsb': gsb,
        'sec': sec,
      };

  factory RefereeEntry.fromJson(Map<String, dynamic> j) => RefereeEntry(
        ad: (j['ad'] ?? '').toString(),
        tur: (j['tur'] ?? '').toString(),
        tc: (j['tc'] ?? '').toString(),
        iban: (j['iban'] ?? '').toString(),
        tel: (j['tel'] ?? '').toString(),
        yol: (j['yol'] ?? '').toString(),
        seans: (j['seans'] ?? '').toString(),
        gsb: (j['gsb'] ?? true) == true,
        sec: (j['sec'] ?? false) == true,
      );
}

class PlayerEntry {
  String kura;
  String ad;
  String kulup;
  String antrenor;

  PlayerEntry({
    required this.kura,
    this.ad = '',
    this.kulup = '',
    this.antrenor = '',
  });
}

class GroupRow {
  final String kura;
  final String ad;
  final String kulup;
  final int o;
  final int g;
  final int m;
  final int subWon;
  final int subLost;
  final int setsWon;
  final int setsLost;
  final int av;
  final int ptsWon;
  final int ptsLost;
  final int pa;
  final int puan;

  int get subAv => subWon - subLost;

  const GroupRow({
    required this.kura,
    required this.ad,
    required this.kulup,
    required this.o,
    required this.g,
    required this.m,
    this.subWon = 0,
    this.subLost = 0,
    this.setsWon = 0,
    this.setsLost = 0,
    required this.av,
    this.ptsWon = 0,
    this.ptsLost = 0,
    required this.pa,
    required this.puan,
  });
}

class GroupTableResult {
  final bool done;
  final List<GroupRow> rows;

  const GroupTableResult({required this.done, required this.rows});
}

class Tournament {
  String category;
  int nGroups;
  int groupSize;
  bool sharedThirds;
  bool useSeeds;
  Map<String, String> info;
  List<PlayerEntry> players;
  List<MatchDef> fixture;
  Map<int, MatchResult> results;
  Map<int, MatchRecord> matchRecords;
  List<RefereeEntry> hakemler;

  Tournament({
    required this.category,
    this.nGroups = 8,
    this.groupSize = 4,
    this.sharedThirds = true,
    this.useSeeds = false,
    Map<String, String>? info,
    List<PlayerEntry>? players,
    List<MatchDef>? fixture,
    Map<int, MatchResult>? results,
    Map<int, MatchRecord>? matchRecords,
    List<RefereeEntry>? hakemler,
  })  : info = info ??
            {
              'kapsam': 'TÜRKİYE BADMİNTON FEDERASYONU',
              'ad': '',
              'tarih': '',
              'yer': '',
              'bashakem': '',
            },
        players = players ?? [],
        fixture = fixture ?? [],
        results = results ?? {},
        matchRecords = matchRecords ?? {},
        hakemler = hakemler ?? [] {
    _ensureSlots();
    if (this.fixture.isEmpty) {
      rebuildFixture(clearResults: false);
    }
  }

  static const List<String> directKnockoutStages = <String>['R16', 'QF', 'SF', 'F'];

  static int slotCountForDirectStage(String stage) {
    switch (stage) {
      case 'R16':
        return 16;
      case 'QF':
        return 8;
      case 'SF':
        return 4;
      case 'F':
        return 2;
      default:
        return 0;
    }
  }

  /// Direkt eleme turu ('R16', 'QF', 'SF', 'F') veya normal gruplu mod icin bos string ('').
  String get directKnockoutStage {
    final raw = (info['direkt_eleme_turu'] ?? '').trim().toUpperCase();
    return directKnockoutStages.contains(raw) ? raw : '';
  }

  bool get isDirectKnockout => directKnockoutStage.isNotEmpty;

  int get directKnockoutSlotCount => slotCountForDirectStage(directKnockoutStage);

  String get directKnockoutStageName => kStageNames[directKnockoutStage] ?? '';

  int get effectiveGroupSize => isDirectKnockout ? directKnockoutSlotCount : groupSize;

  bool get isDoubles =>
      category.startsWith('ÇİFT') || category.startsWith('KARIŞIK');

  bool get isLeague => !isDirectKnockout && nGroups == 1;

  int get seedSlots =>
      isDirectKnockout ? (directKnockoutSlotCount ~/ 2) : (isLeague ? 0 : nGroups);

  List<String> get groups {
    if (isDirectKnockout) return const <String>['E'];
    final clamped = nGroups.clamp(kMinGroups, kMaxGroups);
    return kGroups.sublist(0, clamped);
  }

  bool isBay(String kuraCode) {
    final p = players.cast<PlayerEntry?>().firstWhere(
          (e) => e?.kura == kuraCode,
          orElse: () => null,
        );
    final name = (p?.ad ?? '').trim().toUpperCase();
    return name == 'BAY' || name == 'BYE';
  }

  bool isSlotEmptyOrBay(String kuraCode) {
    final p = players.cast<PlayerEntry?>().firstWhere(
          (e) => e?.kura == kuraCode,
          orElse: () => null,
        );
    final name = (p?.ad ?? '').trim().toUpperCase();
    return name.isEmpty || name == 'BAY' || name == 'BYE';
  }

  /// Takim modunda (Okul Sporlari / ANALIG) secili set puani (15 veya 21).
  /// Ferdi turnuvalarda her zaman 21 dondurur.
  int get effectiveSetPoints {
    final raw = (info['okul_set_sayisi'] ?? '').trim();
    if (raw == '15') return 15;
    if (raw == '21') return 21;
    if (category.toUpperCase().contains('TAKIM')) return 15;
    return 21;
  }

  /// Takim modunda grup maclarinda 5 alt macin tamami mi oynanacak?
  /// true (varsayilan): 5 macin tamami oynanir; false: 5 mactan 3'unu alan kazanir.
  bool get teamGroupRequiresAllFive =>
      (info['okul_grup_mac_kurali'] ?? 'all5').trim() != 'first3';

  /// Takim modunda eleme (CF, YF, 3./4.luk, Final) maclarinda 5 alt macin tamami mi oynanacak?
  /// false (varsayilan): 5 mactan 3'unu alan kazanir; true: 5 macin tamami oynanir.
  bool get teamKnockoutRequiresAllFive =>
      (info['okul_eleme_mac_kurali'] ?? 'first3').trim() == 'all5';

  bool teamStageRequiresAllFive(String stage) =>
      stage == 'G' ? teamGroupRequiresAllFive : teamKnockoutRequiresAllFive;

  /// Aktif grup/eleme kuralina gore takim macinin galibini ('A', 'B' veya null) dondurur.
  String? decideTeamMatchWinner({
    required String stage,
    required int winsA,
    required int winsB,
  }) {
    final requireAllFive = teamStageRequiresAllFive(stage);
    final totalDecided = winsA + winsB;
    if (requireAllFive) {
      if (totalDecided >= 5 && winsA != winsB) {
        return winsA > winsB ? 'A' : 'B';
      }
      return null;
    }
    if (winsA >= 3) return 'A';
    if (winsB >= 3) return 'B';
    if (totalDecided >= 5 && winsA != winsB) {
      return winsA > winsB ? 'A' : 'B';
    }
    return null;
  }

  /// Grup maclarinda veya direkt eleme ilk turunda bir taraf gercek sporcu,
  /// diger taraf bos veya BAY/BYE ise gercek sporcuyu otomatik olarak BAY / Hukmen Galip
  /// (secili 15-0 veya 21-0) sayar ve puanini isler.
  void applyAutoByes() {
    final byePts = effectiveSetPoints;
    final directStage = directKnockoutStage;
    for (final m in fixture) {
      final isGroupMatch = m.stage == 'G';
      final isDirectFirstRound = isDirectKnockout &&
          m.stage == directStage &&
          m.a.kind == 'SEED' &&
          m.b.kind == 'SEED';
      if (!isGroupMatch && !isDirectFirstRound) continue;
      final aEmpty = isSlotEmptyOrBay(m.a.code);
      final bEmpty = isSlotEmptyOrBay(m.b.code);
      final existing = results[m.no];

      if (aEmpty != bEmpty) {
        final winnerSide = aEmpty ? 'B' : 'A';
        final woSets = winnerSide == 'A'
            ? [
                [byePts, 0],
                [byePts, 0],
              ]
            : [
                [0, byePts],
                [0, byePts],
              ];
        if (existing == null || existing.bye) {
          results[m.no] = MatchResult(
            sets: woSets,
            bye: true,
            walkoverWinner: winnerSide,
            targetPoints: byePts,
          );
        }
      } else if (existing != null && existing.bye) {
        // Iki taraf da dolduysa veya ikisi de bossa eski otomatik BAY kaydini temizle
        results.remove(m.no);
      }
    }
  }

  void _ensureSlots() {
    final existing = <String, PlayerEntry>{
      for (final p in players) p.kura: p,
    };
    final ordered = <PlayerEntry>[];
    final slotCount = effectiveGroupSize;
    for (final g in groups) {
      for (int s = 1; s <= slotCount; s++) {
        final code = '$g$s';
        ordered.add(existing[code] ?? PlayerEntry(kura: code));
      }
    }
    players = ordered;
  }

  String structureText() {
    final unitLabel = category.toUpperCase().contains('TAKIM') ? 'takım' : 'kura';
    final koMatches = fixture.where((m) => m.stage != 'G').length;
    if (isDirectKnockout) {
      return 'Direkt Eleme • $directKnockoutStageName ($directKnockoutSlotCount $unitLabel) • $koMatches eleme maçı';
    }
    final totalDraw = nGroups * groupSize;
    final groupMatches = fixture.where((m) => m.stage == 'G').length;
    if (isLeague) {
      return 'Lig Usulü (Tek Grup) x $groupSize = $totalDraw $unitLabel • $groupMatches maç';
    }
    final koSummary = koMatches > 0 ? ' • Eleme: $koMatches maç' : '';
    return '$nGroups grup x $groupSize = $totalDraw $unitLabel • $groupMatches grup maçı$koSummary';
  }

  void setConfig(
    int newGroups,
    int newSize, {
    bool? newSharedThirds,
    bool clearMatches = true,
    bool preserveDirectKnockout = false,
  }) {
    if (!preserveDirectKnockout) {
      info.remove('direkt_eleme_turu');
    }
    final clampedGroups = newGroups.clamp(kMinGroups, kMaxGroups);
    final clampedSize = newSize.clamp(kMinSize, kMaxSize);

    final oldPlayers = Map<String, PlayerEntry>.fromEntries(
      players.map((p) => MapEntry(p.kura, p)),
    );

    nGroups = clampedGroups;
    groupSize = clampedSize;
    if (newSharedThirds != null) {
      sharedThirds = newSharedThirds;
    }

    final slotCount = effectiveGroupSize;
    final updated = <PlayerEntry>[];
    for (final g in groups) {
      for (int s = 1; s <= slotCount; s++) {
        final code = '$g$s';
        final prev = oldPlayers[code];
        updated.add(PlayerEntry(
          kura: code,
          ad: prev?.ad ?? '',
          kulup: prev?.kulup ?? '',
          antrenor: prev?.antrenor ?? '',
        ));
      }
    }
    players = updated;
    rebuildFixture(clearResults: clearMatches);
  }

  /// Turnuvayi grupsuz, dogrudan eleme turundan (Son 16, Ceyrek Final, Yari Final, Final) baslatir.
  void setDirectKnockout(
    String stage, {
    bool? newSharedThirds,
    bool clearMatches = true,
  }) {
    final normalized = stage.trim().toUpperCase();
    if (!directKnockoutStages.contains(normalized)) return;

    final oldByCode = Map<String, PlayerEntry>.fromEntries(
      players.map((p) => MapEntry(p.kura, p)),
    );
    final oldFilledSequential = players
        .where((p) => p.ad.trim().isNotEmpty && !isBay(p.kura))
        .toList();

    info['direkt_eleme_turu'] = normalized;
    if (newSharedThirds != null) {
      sharedThirds = newSharedThirds;
    }

    final slotCount = slotCountForDirectStage(normalized);
    final updated = <PlayerEntry>[];
    for (int s = 1; s <= slotCount; s++) {
      final code = 'E$s';
      final prev = oldByCode[code] ??
          (s - 1 < oldFilledSequential.length ? oldFilledSequential[s - 1] : null);
      updated.add(PlayerEntry(
        kura: code,
        ad: prev?.ad ?? '',
        kulup: prev?.kulup ?? '',
        antrenor: prev?.antrenor ?? '',
      ));
    }
    players = updated;
    rebuildFixture(clearResults: clearMatches);
  }

  /// Havuzdan secilen sporculari BWF/TBF kisit-cozumlu motoru ile dagitir:
  /// - Seri baslari (ozellikle S1) final macina kadar kesinlikle eslesmez.
  /// - Seri basinin kendi kulubundeki sporcular ayni grupta ve ilk elemede eslesmez.
  /// - Ayni kulup sporculari gruplarda, ilk elemede ve mumkunse sonraki elemelerde ayrilir.
  /// - Her kurada farkli optimal dizilim uretir ve mecburi cakismalari raporlar.
  int drawRemainingPlayers(
    List<Map<String, String>> poolEntries, {
    bool keepSeeds = false,
    bool avoidSameClub = true,
    Map<String, String>? seed1,
    Map<String, String>? seed2,
    List<Map<String, String>> seed1List = const [],
    List<Map<String, String>> seed2List = const [],
    Set<String> reservedByeSlots = const <String>{},
    String? previousSignature,
    int? seed,
  }) {
    final allSeed1 = <Map<String, String>>[
      if (seed1 != null && (seed1['ad'] ?? '').trim().isNotEmpty) seed1,
      ...seed1List.where((s) => (s['ad'] ?? '').trim().isNotEmpty),
    ];
    final allSeed2 = <Map<String, String>>[
      if (seed2 != null && (seed2['ad'] ?? '').trim().isNotEmpty) seed2,
      ...seed2List.where((s) => (s['ad'] ?? '').trim().isNotEmpty),
    ];

    final outcome = SmartDrawEngine.runSmartDraw(
      tournament: this,
      poolEntries: poolEntries,
      keepSeeds: keepSeeds,
      avoidSameClub: avoidSameClub,
      seed1List: allSeed1,
      seed2List: allSeed2,
      reservedByeSlots: reservedByeSlots,
      previousSignature: previousSignature,
      seed: seed,
    );

    players = outcome.players;
    rebuildFixture(clearResults: true);
    return outcome.audit.coachAlerts.length;
  }

  static PlayerEntry? iOrNull(List<PlayerEntry> list, int index) {
    if (index < 0 || index >= list.length) return null;
    return list[index];
  }

  void clearResult(int matchNo) {
    results.remove(matchNo);
    final rec = matchRecords[matchNo];
    if (rec != null) {
      rec.sets.clear();
      rec.wo = false;
    }
  }

  void setResult(int matchNo, List<List<int>> sets, {bool wo = false}) {
    final targetPts = effectiveSetPoints;
    final rec = matchRecord(matchNo);
    final copied = sets.map((s) => [s[0], s[1]]).toList();
    rec.sets = copied;
    rec.wo = wo;
    String? woWinner;
    if (wo) {
      woWinner = matchWinner(copied, targetPoints: targetPts);
      if (woWinner == null && copied.isNotEmpty) {
        if (copied.first[0] > copied.first[1]) woWinner = 'A';
        if (copied.first[1] > copied.first[0]) woWinner = 'B';
      }
    }
    results[matchNo] = MatchResult(
      sets: copied,
      bye: false,
      walkoverWinner: woWinner,
      targetPoints: targetPts,
    );
  }

  void rebuildFixture({bool clearResults = true}) {
    final savedPlayers = [
      for (final p in players)
        PlayerEntry(
          kura: p.kura,
          ad: p.ad,
          kulup: p.kulup,
          antrenor: p.antrenor,
        ),
    ];
    if (clearResults) {
      results.clear();
      matchRecords.clear();
    }

    final list = <MatchDef>[];
    int nextNo = 1;

    if (isDirectKnockout) {
      final firstStage = directKnockoutStage;
      final slotCount = directKnockoutSlotCount;
      final currentRoundMatchNos = <int>[];
      for (int i = 0; i + 1 < slotCount; i += 2) {
        final mNo = nextNo++;
        list.add(MatchDef(
          no: mNo,
          stage: firstStage,
          a: MatchSlotRef('SEED', 'E${i + 1}'),
          b: MatchSlotRef('SEED', 'E${i + 2}'),
        ));
        currentRoundMatchNos.add(mNo);
      }

      var roundNos = currentRoundMatchNos;
      while (roundNos.length > 1) {
        final nextStage = _nextKnockoutStage(roundNos.length);
        final nextRoundNos = <int>[];
        for (int i = 0; i + 1 < roundNos.length; i += 2) {
          final mNo = nextNo++;
          list.add(MatchDef(
            no: mNo,
            stage: nextStage,
            a: MatchSlotRef('W', 'M${roundNos[i]}'),
            b: MatchSlotRef('W', 'M${roundNos[i + 1]}'),
          ));
          nextRoundNos.add(mNo);
        }

        if (roundNos.length == 2 && nextRoundNos.length == 1) {
          final sf1 = roundNos[0];
          final sf2 = roundNos[1];
          if (!sharedThirds) {
            list.add(MatchDef(
              no: nextNo++,
              stage: 'B34',
              a: MatchSlotRef('L', 'M$sf1'),
              b: MatchSlotRef('L', 'M$sf2'),
            ));
          }
        }
        roundNos = nextRoundNos;
      }

      players = savedPlayers;
      _ensureSlots();
      fixture = list;
      applyAutoByes();
      return;
    }

    // Tur bazli (Round-Robin) fikstur: ayni anda kortlara verilen maclarda
    // sporcular cakismaz (orn. 4'lu grupta 1. tur A1-A2, A3-A4; B1-B2, B3-B4...)
    final rounds = _roundRobinRounds(groupSize);
    for (final round in rounds) {
      for (final g in groups) {
        for (final pair in round) {
          list.add(MatchDef(
            no: nextNo++,
            stage: 'G',
            grup: g,
            a: MatchSlotRef('SEED', '$g${pair.$1}'),
            b: MatchSlotRef('SEED', '$g${pair.$2}'),
          ));
        }
      }
    }

    if (!isLeague) {
      final koPairs = _knockoutPairsForCurrentGroups();
      if (koPairs.isNotEmpty) {
        final String firstStage;
        if (koPairs.length == 16) {
          firstStage = 'R32';
        } else if (koPairs.length == 8) {
          firstStage = 'R16';
        } else if (koPairs.length == 4) {
          firstStage = 'QF';
        } else if (koPairs.length == 2) {
          firstStage = 'SF';
        } else {
          firstStage = 'F';
        }

        final currentRoundMatchNos = <int>[];
        for (final pair in koPairs) {
          final mNo = nextNo++;
          list.add(MatchDef(
            no: mNo,
            stage: firstStage,
            a: MatchSlotRef('RANK', pair.home),
            b: MatchSlotRef('RANK', pair.away),
          ));
          currentRoundMatchNos.add(mNo);
        }

        var roundNos = currentRoundMatchNos;
        while (roundNos.length > 1) {
          final nextStage = _nextKnockoutStage(roundNos.length);
          final nextRoundNos = <int>[];
          for (int i = 0; i + 1 < roundNos.length; i += 2) {
            final mNo = nextNo++;
            list.add(MatchDef(
              no: mNo,
              stage: nextStage,
              a: MatchSlotRef('W', 'M${roundNos[i]}'),
              b: MatchSlotRef('W', 'M${roundNos[i + 1]}'),
            ));
            nextRoundNos.add(mNo);
          }

          if (roundNos.length == 2 && nextRoundNos.length == 1) {
            final sf1 = roundNos[0];
            final sf2 = roundNos[1];
            if (!sharedThirds) {
              list.add(MatchDef(
                no: nextNo++,
                stage: 'B34',
                a: MatchSlotRef('L', 'M$sf1'),
                b: MatchSlotRef('L', 'M$sf2'),
              ));
            }
          }
          roundNos = nextRoundNos;
        }
      }
    }

    players = savedPlayers;
    _ensureSlots();
    fixture = list;
    applyAutoByes();
  }

  static String _nextKnockoutStage(int currentMatchCount) {
    if (currentMatchCount == 16) return 'R16';
    if (currentMatchCount == 8) return 'QF';
    if (currentMatchCount == 4) return 'SF';
    return 'F';
  }

  /// Verilen grup boyutu [n] icin sporcularin ayni turda cakismayacagi
  /// Round-Robin (Berger) tur eslesmelerini dondurur.
  /// Ornek n=4 -> Tur 1: (1,2), (3,4) | Tur 2: (1,3), (2,4) | Tur 3: (1,4), (2,3)
  static List<List<(int, int)>> _roundRobinRounds(int n) {
    if (n == 4) {
      return const [
        [(1, 2), (3, 4)],
        [(1, 3), (2, 4)],
        [(1, 4), (2, 3)],
      ];
    }
    final isOdd = n.isOdd;
    final total = isOdd ? n + 1 : n;
    final slots = List<int>.generate(total, (i) => i + 1);
    final rounds = <List<(int, int)>>[];

    for (int r = 0; r < total - 1; r++) {
      final roundPairs = <(int, int)>[];
      for (int i = 0; i < total ~/ 2; i++) {
        final p1 = slots[i];
        final p2 = slots[total - 1 - i];
        if (!isOdd || (p1 <= n && p2 <= n)) {
          final a = p1 < p2 ? p1 : p2;
          final b = p1 < p2 ? p2 : p1;
          roundPairs.add((a, b));
        }
      }
      rounds.add(roundPairs);
      // Ilk eleman sabit, kalanlar saat yonunde doner
      final last = slots.removeLast();
      slots.insert(1, last);
    }
    return rounds;
  }

  /// Tum grup sayilari (2..16) icin ilk eleme turu eslesmelerini uretir.
  List<({String home, String away})> get knockoutPairsForCurrentGroups =>
      _knockoutPairsForCurrentGroups();

  List<({String home, String away})> _knockoutPairsForCurrentGroups() {
    if (nGroups >= 16) {
      return const [
        (home: 'A1', away: 'P2'),
        (home: 'I1', away: 'H2'),
        (home: 'G1', away: 'L2'),
        (home: 'M1', away: 'C2'),
        (home: 'D1', away: 'N2'),
        (home: 'K1', away: 'F2'),
        (home: 'E1', away: 'J2'),
        (home: 'O1', away: 'B2'),
        (home: 'A2', away: 'P1'),
        (home: 'I2', away: 'F1'),
        (home: 'E2', away: 'L1'),
        (home: 'M2', away: 'C1'),
        (home: 'D2', away: 'N1'),
        (home: 'K2', away: 'H1'),
        (home: 'G2', away: 'J1'),
        (home: 'O2', away: 'B1'),
      ];
    }

    if (nGroups >= 8) {
      return const [
        (home: 'A1', away: 'H2'),
        (home: 'G1', away: 'C2'),
        (home: 'D1', away: 'F2'),
        (home: 'E1', away: 'B2'),
        (home: 'A2', away: 'F1'),
        (home: 'E2', away: 'C1'),
        (home: 'D2', away: 'H1'),
        (home: 'G2', away: 'B1'),
      ];
    }

    if (nGroups >= 4) {
      return const [
        (home: 'A1', away: 'B2'),
        (home: 'C1', away: 'D2'),
        (home: 'C2', away: 'D1'),
        (home: 'A2', away: 'B1'),
      ];
    }

    if (nGroups == 3) {
      // A, B, C gruplarindan ilk 2'ser + en iyi iki 3. (8 kisi Ceyrek Final)
      return const [
        (home: 'A1', away: 'C2'),
        (home: 'B1', away: 'A2'),
        (home: 'C1', away: 'B2'),
        (home: 'R3_1', away: 'R3_2'),
      ];
    }

    if (nGroups == 2) {
      // A ve B gruplarindan 1. ve 2.'ler capraz Yari Final oynar: A1 vs B2, B1 vs A2
      return const [
        (home: 'A1', away: 'B2'),
        (home: 'B1', away: 'A2'),
      ];
    }

    return const [];
  }

  Map<String, String> _assignKnockoutSeedsAvoidSameClub(
    List<({String home, String away})> pairs,
  ) {
    final slotCodes = <String>[];
    for (final p in pairs) {
      if (!slotCodes.contains(p.home)) slotCodes.add(p.home);
      if (!slotCodes.contains(p.away)) slotCodes.add(p.away);
    }

    final Map<String, String> clubMap = {
      for (final p in players) p.kura: p.kulup.trim().toUpperCase(),
    };
    String clubOfSeed(String seedCode) => clubMap[seedCode] ?? '';

    final Map<String, int> clubFreq = {};
    for (final s in slotCodes) {
      final c = clubOfSeed(s);
      if (c.isNotEmpty) clubFreq[c] = (clubFreq[c] ?? 0) + 1;
    }

    final rng = Random();
    final orderedSeeds = List<String>.from(slotCodes)..shuffle(rng);
    orderedSeeds.sort((a, b) {
      final ca = clubOfSeed(a);
      final cb = clubOfSeed(b);
      final fa = ca.isEmpty ? 0 : (clubFreq[ca] ?? 0);
      final fb = cb.isEmpty ? 0 : (clubFreq[cb] ?? 0);
      if (fb != fa) return fb.compareTo(fa);
      return rng.nextInt(3) - 1;
    });

    final Map<String, String> placed = {};

    String? opponentOf(String posCode) {
      for (final p in pairs) {
        if (p.home == posCode) return p.away;
        if (p.away == posCode) return p.home;
      }
      return null;
    }

    bool noFirstRoundClubClash(String posCode, String candidateSeed) {
      final candClub = clubOfSeed(candidateSeed);
      if (candClub.isEmpty) return true;
      final oppPos = opponentOf(posCode);
      if (oppPos != null && placed.containsKey(oppPos)) {
        final oppClub = clubOfSeed(placed[oppPos]!);
        if (oppClub == candClub) return false;
      }
      return true;
    }

    bool backtrack(int idx) {
      if (idx == orderedSeeds.length) return true;
      final seedCode = orderedSeeds[idx];
      final availablePos = slotCodes.where((pos) => !placed.containsKey(pos)).toList();
      final safePos = availablePos
          .where((pos) => noFirstRoundClubClash(pos, seedCode))
          .toList()
        ..shuffle(rng);
      final fallbackPos = availablePos
          .where((pos) => !safePos.contains(pos))
          .toList()
        ..shuffle(rng);

      for (final pos in [...safePos, ...fallbackPos]) {
        placed[pos] = seedCode;
        if (backtrack(idx + 1)) return true;
        placed.remove(pos);
      }
      return false;
    }

    backtrack(0);
    return placed;
  }

  PlayerEntry? _playerByCode(String? code) {
    if (code == null) return null;
    return players.cast<PlayerEntry?>().firstWhere(
          (p) => p?.kura == code,
          orElse: () => null,
        );
  }

  String nameOf(String? kuraCode) {
    if (kuraCode == null) return '';
    return _playerByCode(kuraCode)?.ad ?? kuraCode;
  }

  String clubOf(String? kuraCode) {
    if (kuraCode == null) return '';
    return _playerByCode(kuraCode)?.kulup ?? '';
  }

  String? resolve(MatchSlotRef ref) {
    if (ref.kind == 'SEED') {
      return ref.code;
    }
    if (ref.kind == 'RANK') {
      if (ref.code == 'R3_1' || ref.code == 'R3_2') {
        final slotIdx = ref.code == 'R3_1' ? 0 : 1;
        final allDone = groups.every((g) => groupTable(g).done);
        if (!allDone) return null;
        final thirds = <GroupRow>[];
        for (final g in groups) {
          final rows = groupTable(g).rows;
          if (rows.length >= 3 && !isSlotEmptyOrBay(rows[2].kura)) {
            thirds.add(rows[2]);
          }
        }
        thirds.sort((a, b) {
          final pCmp = b.puan.compareTo(a.puan);
          if (pCmp != 0) return pCmp;
          final sCmp = b.av.compareTo(a.av);
          if (sCmp != 0) return sCmp;
          return b.pa.compareTo(a.pa);
        });
        if (slotIdx < thirds.length) {
          return thirds[slotIdx].kura;
        }
        return null;
      }
      if (ref.code.length >= 2) {
        final g = ref.code.substring(0, 1);
        final rankIdx = (int.tryParse(ref.code.substring(1)) ?? 1) - 1;
        final tbl = groupTable(g);
        if (tbl.done && rankIdx >= 0 && rankIdx < tbl.rows.length) {
          return tbl.rows[rankIdx].kura;
        }
      }
      return null;
    }
    if (ref.kind == 'W' || ref.kind == 'L') {
      final mNum = int.tryParse(ref.code.replaceAll(RegExp(r'[^0-9]'), ''));
      if (mNum == null) return ref.code;
      final res = results[mNum];
      final mDef = fixture.where((m) => m.no == mNum).cast<MatchDef?>().firstWhere((_) => true, orElse: () => null);
      if (res == null || mDef == null) return '${ref.kind}#$mNum';
      final winSide = res.winner;
      if (winSide == null) return '${ref.kind}#$mNum';
      final chosenRef = ref.kind == 'W'
          ? (winSide == 'A' ? mDef.a : mDef.b)
          : (winSide == 'A' ? mDef.b : mDef.a);
      return resolve(chosenRef);
    }
    return ref.code;
  }

  String displaySide(MatchSlotRef ref) {
    final code = resolve(ref);
    if (code == null) return ref.label();
    final pName = _playerByCode(code)?.ad;
    if (pName != null && pName.trim().isNotEmpty) {
      return '$code — $pName';
    }
    if (ref.kind == 'SEED' && isSlotEmptyOrBay(code)) {
      return '$code — BAY';
    }
    return code;
  }

  MatchResult? resultOf(int matchNo) => results[matchNo];

  MatchRecord matchRecord(int matchNo) {
    return matchRecords.putIfAbsent(matchNo, () => MatchRecord());
  }

  GroupTableResult groupTable(String groupLetter, {String? teamStoreCategory}) {
    final codes = [
      for (int s = 1; s <= groupSize; s++) '$groupLetter$s',
    ];

    final Map<String, int> played = {for (final c in codes) c: 0};
    final Map<String, int> won = {for (final c in codes) c: 0};
    final Map<String, int> lost = {for (final c in codes) c: 0};
    final Map<String, int> subWon = {for (final c in codes) c: 0};
    final Map<String, int> subLost = {for (final c in codes) c: 0};
    final Map<String, int> setsWon = {for (final c in codes) c: 0};
    final Map<String, int> setsLost = {for (final c in codes) c: 0};
    final Map<String, int> ptsWon = {for (final c in codes) c: 0};
    final Map<String, int> ptsLost = {for (final c in codes) c: 0};
    final Map<String, int> points = {for (final c in codes) c: 0};

    final bool isTeamCat = category.toUpperCase().contains('TAKIM');
    final String resolvedStoreCat = teamStoreCategory ??
        ((info['ad'] ?? '').toUpperCase().contains('ANADOLU')
            ? 'ANALIG::$category'
            : category);
    final int targetPts = effectiveSetPoints;

    final groupMatches = fixture.where((m) {
      if (m.stage != 'G') return false;
      return codes.contains(m.a.code) && codes.contains(m.b.code);
    }).toList();

    bool hasRealMatch = false;
    bool allDone = true;

    for (final m in groupMatches) {
      final aCode = m.a.code;
      final bCode = m.b.code;
      final aReal = !isSlotEmptyOrBay(aCode);
      final bReal = !isSlotEmptyOrBay(bCode);
      if (!aReal && !bReal) {
        // Iki taraf da bossa bu mac oynanmayacak
        continue;
      }
      hasRealMatch = true;
      final res = results[m.no];
      final wSide = res?.winner;
      if (res == null || wSide == null) {
        allDone = false;
        continue;
      }

      played[aCode] = (played[aCode] ?? 0) + 1;
      played[bCode] = (played[bCode] ?? 0) + 1;

      if (wSide == 'A') {
        won[aCode] = (won[aCode] ?? 0) + 1;
        lost[bCode] = (lost[bCode] ?? 0) + 1;
        points[aCode] = (points[aCode] ?? 0) + 2;
      } else {
        won[bCode] = (won[bCode] ?? 0) + 1;
        lost[aCode] = (lost[aCode] ?? 0) + 1;
        points[bCode] = (points[bCode] ?? 0) + 2;
      }

      // Takim modunda 5 maclik serinin gercek alt mac, set ve atilan/yenilen sayilarini topla
      final TeamMatchSheet? teamSheet = isTeamCat && !res.bye
          ? (TeamMatchStore.findSheet(resolvedStoreCat, m.no) ??
              TeamMatchStore.findSheet(category, m.no))
          : null;
      final bool hasSubMatchData = teamSheet != null &&
          teamSheet.subMatches.any(
            (sm) => sm.sets.isNotEmpty || sm.walkoverWinner != null,
          );

      if (hasSubMatchData) {
        for (final sm in teamSheet.subMatches) {
          final smWin = sm.winnerWithTarget(targetPoints: targetPts);
          if (smWin == 'A') {
            subWon[aCode] = (subWon[aCode] ?? 0) + 1;
            subLost[bCode] = (subLost[bCode] ?? 0) + 1;
          } else if (smWin == 'B') {
            subWon[bCode] = (subWon[bCode] ?? 0) + 1;
            subLost[aCode] = (subLost[aCode] ?? 0) + 1;
          }

          if (sm.sets.isNotEmpty) {
            for (final s in sm.sets) {
              if (s.length >= 2) {
                ptsWon[aCode] = (ptsWon[aCode] ?? 0) + s[0];
                ptsLost[aCode] = (ptsLost[aCode] ?? 0) + s[1];
                ptsWon[bCode] = (ptsWon[bCode] ?? 0) + s[1];
                ptsLost[bCode] = (ptsLost[bCode] ?? 0) + s[0];
                if (s[0] > s[1]) {
                  setsWon[aCode] = (setsWon[aCode] ?? 0) + 1;
                  setsLost[bCode] = (setsLost[bCode] ?? 0) + 1;
                } else if (s[1] > s[0]) {
                  setsWon[bCode] = (setsWon[bCode] ?? 0) + 1;
                  setsLost[aCode] = (setsLost[aCode] ?? 0) + 1;
                }
              }
            }
          } else if (sm.walkoverWinner == 'A' || sm.walkoverWinner == 'B') {
            final winCode = sm.walkoverWinner == 'A' ? aCode : bCode;
            final loseCode = sm.walkoverWinner == 'A' ? bCode : aCode;
            setsWon[winCode] = (setsWon[winCode] ?? 0) + 2;
            setsLost[loseCode] = (setsLost[loseCode] ?? 0) + 2;
            ptsWon[winCode] = (ptsWon[winCode] ?? 0) + (targetPts * 2);
            ptsLost[loseCode] = (ptsLost[loseCode] ?? 0) + (targetPts * 2);
          }
        }
      } else {
        for (final s in res.sets) {
          if (s.length >= 2) {
            ptsWon[aCode] = (ptsWon[aCode] ?? 0) + s[0];
            ptsLost[aCode] = (ptsLost[aCode] ?? 0) + s[1];
            ptsWon[bCode] = (ptsWon[bCode] ?? 0) + s[1];
            ptsLost[bCode] = (ptsLost[bCode] ?? 0) + s[0];
            if (s[0] > s[1]) {
              setsWon[aCode] = (setsWon[aCode] ?? 0) + 1;
              setsLost[bCode] = (setsLost[bCode] ?? 0) + 1;
            } else if (s[1] > s[0]) {
              setsWon[bCode] = (setsWon[bCode] ?? 0) + 1;
              setsLost[aCode] = (setsLost[aCode] ?? 0) + 1;
            }
          }
        }
      }
    }

    final sortedCodes = List<String>.from(codes)
      ..sort((a, b) {
        final aBay = isSlotEmptyOrBay(a);
        final bBay = isSlotEmptyOrBay(b);
        if (aBay != bBay) return aBay ? 1 : -1;
        final pCmp = (points[b] ?? 0).compareTo(points[a] ?? 0);
        if (pCmp != 0) return pCmp;
        final subAvA = (subWon[a] ?? 0) - (subLost[a] ?? 0);
        final subAvB = (subWon[b] ?? 0) - (subLost[b] ?? 0);
        final subCmp = subAvB.compareTo(subAvA);
        if (subCmp != 0) return subCmp;
        final setAvA = (setsWon[a] ?? 0) - (setsLost[a] ?? 0);
        final setAvB = (setsWon[b] ?? 0) - (setsLost[b] ?? 0);
        final sCmp = setAvB.compareTo(setAvA);
        if (sCmp != 0) return sCmp;
        final ptAvA = (ptsWon[a] ?? 0) - (ptsLost[a] ?? 0);
        final ptAvB = (ptsWon[b] ?? 0) - (ptsLost[b] ?? 0);
        return ptAvB.compareTo(ptAvA);
      });

    final rows = sortedCodes.map((c) {
      final pe = _playerByCode(c);
      final isBayRow = isSlotEmptyOrBay(c);
      final sw = setsWon[c] ?? 0;
      final sl = setsLost[c] ?? 0;
      final pw = ptsWon[c] ?? 0;
      final pl = ptsLost[c] ?? 0;
      return GroupRow(
        kura: c,
        ad: isBayRow ? 'BAY' : (pe?.ad ?? ''),
        kulup: isBayRow ? '' : (pe?.kulup ?? ''),
        o: played[c] ?? 0,
        g: won[c] ?? 0,
        m: lost[c] ?? 0,
        subWon: subWon[c] ?? 0,
        subLost: subLost[c] ?? 0,
        setsWon: sw,
        setsLost: sl,
        av: sw - sl,
        ptsWon: pw,
        ptsLost: pl,
        pa: pw - pl,
        puan: isBayRow ? 0 : (points[c] ?? 0),
      );
    }).toList();

    return GroupTableResult(done: hasRealMatch && allDone, rows: rows);
  }

  List<String?> finalRanking() {
    if (isLeague) {
      final rows = groupTable(groups.first).rows;
      return [
        for (int i = 0; i < 4; i++) i < rows.length ? rows[i].kura : null,
      ];
    }

    final out = <String?>[null, null, null, null];
    final finalMatch = fixture.where((m) => m.stage == 'F').cast<MatchDef?>().firstWhere((_) => true, orElse: () => null);
    if (finalMatch != null) {
      final fRes = results[finalMatch.no];
      final wSide = fRes?.winner;
      if (wSide != null) {
        out[0] = resolve(wSide == 'A' ? finalMatch.a : finalMatch.b);
        out[1] = resolve(wSide == 'A' ? finalMatch.b : finalMatch.a);
      }
    }

    final sfMatches = fixture.where((m) => m.stage == 'SF').toList();
    if (sharedThirds) {
      int idx = 2;
      for (final sf in sfMatches) {
        final r = results[sf.no];
        final w = r?.winner;
        if (w != null && idx < 4) {
          out[idx++] = resolve(w == 'A' ? sf.b : sf.a);
        }
      }
    } else {
      final b34 = fixture.where((m) => m.stage == 'B34').cast<MatchDef?>().firstWhere((_) => true, orElse: () => null);
      if (b34 != null) {
        final r = results[b34.no];
        final w = r?.winner;
        if (w != null) {
          out[2] = resolve(w == 'A' ? b34.a : b34.b);
          out[3] = resolve(w == 'A' ? b34.b : b34.a);
        }
      }
    }

    return out;
  }

  Map<String, dynamic> toJson() => {
        'category': category,
        'nGroups': nGroups,
        'groupSize': groupSize,
        'sharedThirds': sharedThirds,
        'useSeeds': useSeeds,
        'info': info,
        'players': {
          for (final p in players)
            p.kura: {
              'ad': p.ad,
              'kulup': p.kulup,
              'antrenor': p.antrenor,
            },
        },
        'fixture': fixture.map((m) => m.toJson()).toList(),
        'results': {
          for (final e in results.entries) e.key.toString(): e.value.toJson(),
        },
        'matchRecords': {
          for (final e in matchRecords.entries) e.key.toString(): e.value.toJson(),
        },
        'hakemler': hakemler.map((h) => h.toJson()).toList(),
      };

  factory Tournament.fromJson(Map<String, dynamic> j, {String? fallbackCategory}) {
    final cat = (j['category'] ?? fallbackCategory ?? kCategories.first).toString();
    final nG = ((j['nGroups'] ?? 8) as num).toInt().clamp(kMinGroups, kMaxGroups);
    final gS = ((j['groupSize'] ?? 4) as num).toInt().clamp(kMinSize, kMaxSize);
    final sThirds = (j['sharedThirds'] ?? true) == true;
    final uSeeds = (j['useSeeds'] ?? false) == true;

    final rawInfo = (j['info'] as Map?) ?? const {};
    final infoMap = <String, String>{
      'kapsam': 'TÜRKİYE BADMİNTON FEDERASYONU',
      for (final entry in rawInfo.entries)
        entry.key.toString(): (entry.value ?? '').toString(),
    };
    if ((infoMap['kapsam'] ?? '').trim().isEmpty) {
      infoMap['kapsam'] = 'TÜRKİYE BADMİNTON FEDERASYONU';
    }

    final playerList = <PlayerEntry>[];
    final rawPlayers = j['players'];
    if (rawPlayers is Map) {
      rawPlayers.forEach((k, v) {
        final code = k.toString();
        if (v is Map) {
          playerList.add(PlayerEntry(
            kura: code,
            ad: (v['ad'] ?? '').toString(),
            kulup: (v['kulup'] ?? '').toString(),
            antrenor: (v['antrenor'] ?? '').toString(),
          ));
        } else {
          playerList.add(PlayerEntry(kura: code, ad: (v ?? '').toString()));
        }
      });
    } else if (rawPlayers is List) {
      for (final item in rawPlayers) {
        if (item is Map) {
          playerList.add(PlayerEntry(
            kura: (item['kura'] ?? '').toString(),
            ad: (item['ad'] ?? '').toString(),
            kulup: (item['kulup'] ?? '').toString(),
            antrenor: (item['antrenor'] ?? '').toString(),
          ));
        }
      }
    }

    final rawFixture = (j['fixture'] as List?) ?? const [];
    final loadedFixList = rawFixture
        .whereType<Map>()
        .map((m) => MatchDef.fromJson(Map<String, dynamic>.from(m)))
        .toList();

    final rawResults = (j['results'] as Map?) ?? const {};
    final resMap = <int, MatchResult>{};
    for (final entry in rawResults.entries) {
      final k = int.tryParse(entry.key.toString());
      if (k != null && entry.value is Map) {
        resMap[k] = MatchResult.fromJson(Map<String, dynamic>.from(entry.value as Map));
      }
    }

    final rawRecords = (j['matchRecords'] as Map?) ?? const {};
    final recMap = <int, MatchRecord>{};
    for (final entry in rawRecords.entries) {
      final k = int.tryParse(entry.key.toString());
      if (k != null && entry.value is Map) {
        recMap[k] = MatchRecord.fromJson(Map<String, dynamic>.from(entry.value as Map));
      }
    }

    final rawReferees = (j['hakemler'] as List?) ?? const [];
    final refList = rawReferees
        .whereType<Map>()
        .map((r) => RefereeEntry.fromJson(Map<String, dynamic>.from(r)))
        .toList();

    final tournament = Tournament(
      category: cat,
      nGroups: nG,
      groupSize: gS,
      sharedThirds: sThirds,
      useSeeds: uSeeds,
      info: infoMap,
      players: playerList,
      fixture: loadedFixList,
      results: resMap,
      matchRecords: recMap,
      hakemler: refList,
    );

    // Kayitli fikstur mevcut grup/eleme kurallariyla uyusmuyorsa (ornegin onceki kayitlardan kalan
    // hatali Son 16 siralamasi varsa), kullanicinin manuel grup boyutu degistirmesine gerek kalmadan
    // kanonik fiksturu yeniden kurar.
    final canonicalProbe = Tournament(
      category: cat,
      nGroups: nG,
      groupSize: gS,
      sharedThirds: sThirds,
      useSeeds: uSeeds,
      info: Map<String, String>.from(infoMap),
    );
    final expectedFix = canonicalProbe.fixture;
    bool fixtureMatchesExpected = loadedFixList.length == expectedFix.length;
    if (fixtureMatchesExpected) {
      for (int i = 0; i < expectedFix.length; i++) {
        final a = loadedFixList[i];
        final b = expectedFix[i];
        if (a.no != b.no ||
            a.stage != b.stage ||
            a.grup != b.grup ||
            a.a.kind != b.a.kind ||
            a.a.code != b.a.code ||
            a.b.kind != b.b.kind ||
            a.b.code != b.b.code) {
          fixtureMatchesExpected = false;
          break;
        }
      }
    }

    if (!fixtureMatchesExpected) {
      final oldResultsByMatch = <int, MatchResult>{};
      final oldRecordsByMatch = <int, MatchRecord>{};
      for (final oldM in loadedFixList) {
        final matchedNew = expectedFix.cast<MatchDef?>().firstWhere(
          (nm) =>
              nm != null &&
              nm.stage == oldM.stage &&
              nm.grup == oldM.grup &&
              nm.a.kind == oldM.a.kind &&
              nm.a.code == oldM.a.code &&
              nm.b.kind == oldM.b.kind &&
              nm.b.code == oldM.b.code,
          orElse: () => null,
        );
        if (matchedNew != null) {
          if (resMap.containsKey(oldM.no)) {
            oldResultsByMatch[matchedNew.no] = resMap[oldM.no]!;
          }
          if (recMap.containsKey(oldM.no)) {
            oldRecordsByMatch[matchedNew.no] = recMap[oldM.no]!;
          }
        }
      }
      tournament.fixture = expectedFix;
      tournament.results
        ..clear()
        ..addAll(oldResultsByMatch);
      tournament.matchRecords
        ..clear()
        ..addAll(oldRecordsByMatch);
    }

    tournament.applyAutoByes();
    return tournament;
  }

  String toPrettyJson() => const JsonEncoder.withIndent('  ').convert(toJson());
}
