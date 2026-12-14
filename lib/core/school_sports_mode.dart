import 'package:flutter/material.dart';
import 'badminton_core.dart';
import '../ui/animated_category_icons.dart';
import '../ui/ui_template_shell.dart';
import '../ui/ui_template_shell.dart';

enum TournamentMode {
  ilBirinciligi,
  okulSporlari,
  anadoluYildizlarLigi,
}

extension TournamentModeX on TournamentMode {
  bool get isTeamMode =>
      this == TournamentMode.okulSporlari ||
      this == TournamentMode.anadoluYildizlarLigi;

  String get filePrefix =>
      this == TournamentMode.anadoluYildizlarLigi ? 'analig_' : '';

  String storeKey(String category) =>
      this == TournamentMode.anadoluYildizlarLigi ? 'ANALIG::$category' : category;

  String get chipLabel {
    switch (this) {
      case TournamentMode.ilBirinciligi:
        return 'İL BİRİNCİLİĞİ';
      case TournamentMode.okulSporlari:
        return 'OKUL SPORLARI';
      case TournamentMode.anadoluYildizlarLigi:
        return 'ANADOLU YILDIZLAR LİGİ';
    }
  }

  String get defaultTournamentName {
    switch (this) {
      case TournamentMode.ilBirinciligi:
        return '';
      case TournamentMode.okulSporlari:
        return 'OKUL SPORLARI';
      case TournamentMode.anadoluYildizlarLigi:
        return 'ANADOLU YILDIZLAR LİGİ';
    }
  }

  String get defaultSetPoints =>
      this == TournamentMode.anadoluYildizlarLigi ? '21' : '15';
}

const List<String> kSchoolSportsCategories = <String>[
  'ERKEK TAKIMI',
  'KIZ TAKIMI',
];

class SchoolTeamRoster {
  final int srNo;
  final String teamCode; // Ornegin: A1, A2, A3, A4...
  String schoolName; // TAKIM/OKUL ADI VE İLİ (orn. TOPHANE MTAL)
  List<String> players; // OYUNCU_1 .. OYUNCU_8 (maksimum 8 sporcu)
  List<String> coaches; // ANTRENÖR / İDARECİ (2 slot)

  SchoolTeamRoster({
    this.srNo = 0,
    required this.teamCode,
    this.schoolName = '',
    List<String>? players,
    List<String>? coaches,
    String? legacyCoachName,
  })  : players = _normalizeSlots(players, 8),
        coaches = _normalizeCoaches(coaches, legacyCoachName);

  static List<String> _normalizeSlots(List<String>? raw, int length) {
    final list = <String>[
      for (final s in (raw ?? const <String>[])) s.trim(),
    ];
    while (list.length < length) {
      list.add('');
    }
    if (list.length > length) {
      return list.sublist(0, length);
    }
    return list;
  }

  static List<String> _normalizeCoaches(List<String>? raw, String? legacyCoach) {
    final list = _normalizeSlots(raw, 2);
    if (list[0].isEmpty && legacyCoach != null && legacyCoach.trim().isNotEmpty) {
      list[0] = legacyCoach.trim();
    }
    return list;
  }

  String get coachName => coaches.where((c) => c.trim().isNotEmpty).join(' / ');

  List<String> get activePlayers =>
      players.where((p) => p.trim().isNotEmpty).toList();

  Map<String, dynamic> toJson() => {
        'srNo': srNo,
        'teamCode': teamCode,
        'schoolName': schoolName,
        'players': _normalizeSlots(players, 8),
        'coaches': _normalizeSlots(coaches, 2),
      };

  factory SchoolTeamRoster.fromJson(Map<String, dynamic> j, {String fallbackCode = ''}) {
    final rawPlayers = (j['players'] as List?)
            ?.map((e) => (e ?? '').toString())
            .toList() ??
        (j['students'] as List?)?.map((e) => (e ?? '').toString()).toList() ??
        const <String>[];
    final rawCoaches = (j['coaches'] as List?)
            ?.map((e) => (e ?? '').toString())
            .toList() ??
        const <String>[];
    return SchoolTeamRoster(
      srNo: ((j['srNo'] ?? 0) as num).toInt(),
      teamCode: (j['teamCode'] ?? fallbackCode).toString(),
      schoolName: (j['schoolName'] ?? '').toString(),
      players: rawPlayers,
      coaches: rawCoaches,
      legacyCoachName: (j['coachName'] ?? '').toString(),
    );
  }
}

class SchoolSportsStore {
  static final Map<String, Map<String, SchoolTeamRoster>> _rostersByCategory = {};

  static List<String> categoriesFor(TournamentMode mode) {
    return mode.isTeamMode ? kSchoolSportsCategories : kCategories;
  }

  static void clearCategories(Iterable<String> keys) {
    for (final k in keys) {
      _rostersByCategory.remove(k);
    }
  }

  static SchoolTeamRoster rosterFor({
    required String category,
    required String teamCode,
    int srNo = 0,
  }) {
    final catMap = _rostersByCategory.putIfAbsent(
      category,
      () => <String, SchoolTeamRoster>{},
    );
    return catMap.putIfAbsent(
      teamCode,
      () => SchoolTeamRoster(srNo: srNo, teamCode: teamCode),
    );
  }

  static void saveRoster({
    required String category,
    required SchoolTeamRoster roster,
  }) {
    final catMap = _rostersByCategory.putIfAbsent(
      category,
      () => <String, SchoolTeamRoster>{},
    );
    catMap[roster.teamCode] = SchoolTeamRoster(
      srNo: roster.srNo,
      teamCode: roster.teamCode,
      schoolName: roster.schoolName.trim(),
      players: roster.players,
      coaches: roster.coaches,
    );
  }

  static Map<String, dynamic> exportAll() {
    final out = <String, dynamic>{};
    _rostersByCategory.forEach((cat, map) {
      out[cat] = {
        for (final entry in map.entries) entry.key: entry.value.toJson(),
      };
    });
    return out;
  }

  static void importAll(Map<String, dynamic>? data) {
    _rostersByCategory.clear();
    if (data == null) return;
    data.forEach((cat, rawMap) {
      if (rawMap is Map) {
        final target = <String, SchoolTeamRoster>{};
        rawMap.forEach((code, rawItem) {
          final cStr = code.toString();
          if (rawItem is Map) {
            target[cStr] = SchoolTeamRoster.fromJson(
              Map<String, dynamic>.from(rawItem),
              fallbackCode: cStr,
            );
          }
        });
        _rostersByCategory[cat.toString()] = target;
      }
    });
  }
}

class TournamentModeSwitchChip extends StatelessWidget {
  final TournamentMode mode;
  final ValueChanged<TournamentMode> onModeChanged;

  const TournamentModeSwitchChip({
    super.key,
    required this.mode,
    required this.onModeChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isSchool = mode == TournamentMode.okulSporlari;
    final isAnalig = mode == TournamentMode.anadoluYildizlarLigi;
    const badgeColor = Color(0xFFFF8F00);
    final bgColor = const Color(0xFFFF8F00).withOpacity(0.14);

    final chipTheme = Theme.of(context).copyWith(
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      hoverColor: badgeColor.withOpacity(0.08),
      focusColor: Colors.transparent,
    );

    return Theme(
      data: chipTheme,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: PopupMenuButton<TournamentMode>(
          tooltip: 'Turnuva Modunu Değiştir (İl Birinciliği / Okul Sporları / Anadolu Yıldızlar Ligi)',
          initialValue: mode,
          position: PopupMenuPosition.under,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          onSelected: onModeChanged,
          itemBuilder: (ctx) => [
            PopupMenuItem<TournamentMode>(
              value: TournamentMode.ilBirinciligi,
              height: 56,
              child: Row(
                children: [
                  const AnimatedModeLogoBadge(
                    modeKey: 'il',
                    size: 42,
                    ringColor: Color(0xFFFF8F00),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'İl Birinciliği Modu',
                      style: TextStyle(
                        fontWeight: (!isSchool && !isAnalig) ? FontWeight.w900 : FontWeight.w600,
                        fontSize: 13.5,
                        color: (!isSchool && !isAnalig)
                            ? Theme.of(ctx).colorScheme.primary
                            : Theme.of(ctx).colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            PopupMenuItem<TournamentMode>(
              value: TournamentMode.okulSporlari,
              height: 56,
              child: Row(
                children: [
                  const AnimatedModeLogoBadge(
                    modeKey: 'school',
                    size: 42,
                    ringColor: Color(0xFFFF8F00),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Okul Sporları Modu',
                      style: TextStyle(
                        fontWeight: isSchool ? FontWeight.w900 : FontWeight.w600,
                        fontSize: 13.5,
                        color: isSchool
                            ? Theme.of(ctx).colorScheme.primary
                            : Theme.of(ctx).colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            PopupMenuItem<TournamentMode>(
              value: TournamentMode.anadoluYildizlarLigi,
              height: 56,
              child: Row(
                children: [
                  const AnimatedModeLogoBadge(
                    modeKey: 'analig',
                    size: 42,
                    ringColor: Color(0xFFFF8F00),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Anadolu Yıldızlar Ligi Modu',
                      style: TextStyle(
                        fontWeight: isAnalig ? FontWeight.w900 : FontWeight.w600,
                        fontSize: 13.5,
                        color: isAnalig
                            ? Theme.of(ctx).colorScheme.primary
                            : Theme.of(ctx).colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          child: Builder(
            builder: (chipCtx) {
              final activeSpec = AppUiTemplates.active;
              final isDarg = activeSpec.lightHeaderText || activeSpec.id != 'classic';
              return Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: isDarg ? Colors.white.withOpacity(0.14) : bgColor,
                  borderRadius: BorderRadius.circular(isDarg ? 12 : 24),
                  border: Border.all(
                    color: isDarg
                        ? Colors.white.withOpacity(0.45)
                        : badgeColor.withOpacity(0.55),
                    width: 1.2,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedModeLogoBadge(
                      modeKey: isAnalig ? 'analig' : (isSchool ? 'school' : 'il'),
                      size: 32,
                      ringColor: isDarg ? Colors.white : badgeColor,
                    ),
                    const SizedBox(width: 7),
                    Text(
                      mode.chipLabel,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.3,
                        color: isDarg
                            ? Colors.white
                            : Theme.of(chipCtx).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: isDarg ? Colors.white : badgeColor,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
