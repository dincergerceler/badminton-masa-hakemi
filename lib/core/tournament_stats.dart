import 'dart:convert';
import 'badminton_core.dart';
import 'school_sports_mode.dart';
import 'smart_draw_engine.dart';

class AthleteGenderRecord {
  final String name;
  final String club;
  final List<String> categories;
  final String gender; // 'E' (Erkek), 'K' (Kiz), '' (Belirsiz)
  final bool isExplicit;
  final bool isMixedOnly;

  const AthleteGenderRecord({
    required this.name,
    required this.club,
    required this.categories,
    required this.gender,
    required this.isExplicit,
    required this.isMixedOnly,
  });

  bool get needsGenderCheck => gender.isEmpty || (isMixedOnly && !isExplicit);
}

class TournamentLiveStats {
  final int totalAthletes;
  final int maleAthletes;
  final int femaleAthletes;
  final int unspecifiedAthletes;
  final int clubCount;
  final int teamCount;
  final int maleTeamCount;
  final int femaleTeamCount;
  final int mixedTeamCount;
  final int coachCount;
  final List<AthleteGenderRecord> athletes;
  final List<String> clubs;
  final List<String> coaches;

  const TournamentLiveStats({
    required this.totalAthletes,
    required this.maleAthletes,
    required this.femaleAthletes,
    required this.unspecifiedAthletes,
    required this.clubCount,
    required this.teamCount,
    required this.maleTeamCount,
    required this.femaleTeamCount,
    required this.mixedTeamCount,
    required this.coachCount,
    required this.athletes,
    required this.clubs,
    required this.coaches,
  });

  int get mixedCheckCount => athletes.where((a) => a.needsGenderCheck).length;
}

/// Tum kategoriler ve kura havuzlari uzerinden tekrarsiz (benzersiz) anlik
/// sporcu (kiz/erkek/toplam), kulup, takim ve antrenor istatistiklerini hesaplar.
class TournamentStatsCalculator {
  static const String genderInfoKey = 'cinsiyet_haritasi';

  static Map<String, String> readGenderMap(Tournament t) {
    final raw = (t.info[genderInfoKey] ?? '').trim();
    if (raw.isEmpty) return <String, String>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final out = <String, String>{};
        decoded.forEach((k, v) {
          final key = trUpper(k.toString().trim());
          final val = v.toString().trim().toUpperCase();
          if (key.isNotEmpty && (val == 'E' || val == 'K')) {
            out[key] = val;
          }
        });
        return out;
      }
    } catch (_) {}
    return <String, String>{};
  }

  static Map<String, String> readMergedGenderMap(Iterable<Tournament> tournaments) {
    final merged = <String, String>{};
    for (final t in tournaments) {
      merged.addAll(readGenderMap(t));
    }
    return merged;
  }

  static String encodeGenderMap(Map<String, String> map) {
    final cleaned = <String, String>{};
    map.forEach((k, v) {
      final key = trUpper(k.trim());
      final val = v.trim().toUpperCase();
      if (key.isNotEmpty && (val == 'E' || val == 'K')) {
        cleaned[key] = val;
      }
    });
    return jsonEncode(cleaned);
  }

  static void setAthleteGender({
    required Iterable<Tournament> tournaments,
    required String athleteName,
    required String gender, // 'E', 'K', veya '' (temizle)
  }) {
    final key = trUpper(athleteName.trim());
    if (key.isEmpty) return;
    final merged = readMergedGenderMap(tournaments);
    final g = gender.trim().toUpperCase();
    if (g == 'E' || g == 'K') {
      merged[key] = g;
    } else {
      merged.remove(key);
    }
    final encoded = encodeGenderMap(merged);
    for (final t in tournaments) {
      t.info[genderInfoKey] = encoded;
    }
  }

  static void _recordCoaches(String raw, Set<String> coachSet) {
    if (raw.trim().isEmpty) return;
    for (final part in raw.split(RegExp(r'[/,;]+'))) {
      final clean = trUpper(part.trim()).replaceAll(RegExp(r'\s+'), ' ');
      if (clean.isNotEmpty && clean != '-' && clean != '—') {
        coachSet.add(clean);
      }
    }
  }

  static void _recordClub(String raw, Set<String> clubSet) {
    final norm = SmartDrawEngine.normalizeClub(raw);
    if (norm.isNotEmpty) {
      clubSet.add(norm);
    }
  }

  static TournamentLiveStats compute({
    required TournamentMode mode,
    required Map<String, Tournament> allTournaments,
    List<Map<String, String>> Function(String category)? poolProvider,
  }) {
    final tournaments = allTournaments.values.toList();
    final explicitGenders = readMergedGenderMap(tournaments);

    final clubs = <String>{};
    final coaches = <String>{};

    // Sporcu adi (trUpper) -> veriler
    final Map<String, String> athleteClub = {};
    final Map<String, Set<String>> athleteCats = {};
    final Map<String, String> inferredGender = {}; // 'E' | 'K'
    final List<(String, String)> mixedPairs = [];

    void registerAthlete(String rawName, String rawClub, String category, {String? catGender}) {
      final cleanName = trUpper(rawName.trim()).replaceAll(RegExp(r'\s+'), ' ');
      if (cleanName.isEmpty || cleanName == 'BAY' || cleanName == 'BYE') return;
      final normClub = SmartDrawEngine.normalizeClub(rawClub);
      if (normClub.isNotEmpty) {
        athleteClub.putIfAbsent(cleanName, () => normClub);
      } else {
        athleteClub.putIfAbsent(cleanName, () => '');
      }
      athleteCats.putIfAbsent(cleanName, () => <String>{}).add(category);
      if (catGender == 'E' || catGender == 'K') {
        inferredGender[cleanName] = catGender!;
      }
    }

    int teamCount = 0;
    int maleTeamCount = 0;
    int femaleTeamCount = 0;
    int mixedTeamCount = 0;

    if (mode.isTeamMode) {
      for (final entry in allTournaments.entries) {
        final cat = entry.key;
        final t = entry.value;
        final catUp = trUpper(cat);
        final String? catGender = catUp.contains('KIZ')
            ? 'K'
            : (catUp.contains('ERKEK') ? 'E' : null);
        final storeCat = mode.storeKey(cat);
        final seenTeamsInCat = <String>{};

        // 1) Gruplara yerlesmis takimlar
        for (final p in t.players) {
          if (t.isBay(p.kura)) continue;
          final roster = SchoolSportsStore.rosterFor(
            category: storeCat,
            teamCode: p.kura,
          );
          final schoolName = roster.schoolName.trim().isNotEmpty
              ? roster.schoolName.trim()
              : p.ad.trim();
          if (schoolName.isEmpty) continue;

          final teamKey = trUpper(schoolName);
          if (seenTeamsInCat.add(teamKey)) {
            teamCount++;
            if (catGender == 'K') {
              femaleTeamCount++;
            } else if (catGender == 'E') {
              maleTeamCount++;
            } else {
              mixedTeamCount++;
            }
          }

          _recordClub(p.kulup.trim().isNotEmpty ? p.kulup : schoolName, clubs);
          _recordCoaches(p.antrenor, coaches);
          for (final c in roster.coaches) {
            _recordCoaches(c, coaches);
          }
          for (final sp in roster.activePlayers) {
            registerAthlete(sp, schoolName, cat, catGender: catGender);
          }
        }

        // 2) Havuzda bekleyen takimlar
        final pool = poolProvider?.call(cat) ?? const <Map<String, String>>[];
        for (final item in pool) {
          final schoolName = (item['ad'] ?? '').trim();
          if (schoolName.isEmpty) continue;
          final teamKey = trUpper(schoolName);
          if (seenTeamsInCat.add(teamKey)) {
            teamCount++;
            if (catGender == 'K') {
              femaleTeamCount++;
            } else if (catGender == 'E') {
              maleTeamCount++;
            } else {
              mixedTeamCount++;
            }
          }
          final kulup = (item['kulup'] ?? '').trim();
          _recordClub(kulup.isNotEmpty ? kulup : schoolName, clubs);
          _recordCoaches(item['antrenor'] ?? '', coaches);
          final rawPlayers = (item['sporcular'] ?? '').split(RegExp(r'[,/\n]+'));
          for (final sp in rawPlayers) {
            registerAthlete(sp, schoolName, cat, catGender: catGender);
          }
        }
      }
    } else {
      // IL BIRINCILIGI (Ferdi + Ciftler + Karisik Ciftler)
      for (final entry in allTournaments.entries) {
        final cat = entry.key;
        final t = entry.value;
        final catUp = trUpper(cat);
        final bool isMixed = catUp.contains('KARIŞIK');
        final String? catGender = isMixed
            ? null
            : (catUp.contains('KIZ') || catUp.contains('KADIN')
                ? 'K'
                : (catUp.contains('ERKEK') ? 'E' : null));

        void processEntry(String rawAd, String rawClub, String rawCoach) {
          final adClean = rawAd.trim();
          if (adClean.isEmpty || trUpper(adClean) == 'BAY' || trUpper(adClean) == 'BYE') {
            return;
          }
          _recordClub(rawClub, clubs);
          _recordCoaches(rawCoach, coaches);

          final parts = t.isDoubles ? splitPair(adClean) : <String>[adClean];
          final validParts = parts
              .map((e) => trUpper(e.trim()).replaceAll(RegExp(r'\s+'), ' '))
              .where((e) => e.isNotEmpty && e != 'BAY' && e != 'BYE')
              .toList();

          for (final sp in validParts) {
            registerAthlete(sp, rawClub, cat, catGender: catGender);
          }
          if (isMixed && validParts.length >= 2) {
            mixedPairs.add((validParts[0], validParts[1]));
          }
        }

        for (final p in t.players) {
          if (t.isBay(p.kura)) continue;
          processEntry(p.ad, p.kulup, p.antrenor);
        }

        final pool = poolProvider?.call(cat) ?? const <Map<String, String>>[];
        for (final item in pool) {
          processEntry(
            item['ad'] ?? '',
            item['kulup'] ?? '',
            item['antrenor'] ?? '',
          );
        }
      }

      // Karisik ciftlerden capraz cinsiyet cikarimi (biri biliniyorsa partneri zit cinsiyettir!)
      for (int pass = 0; pass < 3; pass++) {
        for (final pair in mixedPairs) {
          final a = pair.$1;
          final b = pair.$2;
          final gA = explicitGenders[a] ?? inferredGender[a];
          final gB = explicitGenders[b] ?? inferredGender[b];
          if (gA == 'E' && gB == null) {
            inferredGender[b] = 'K';
          } else if (gA == 'K' && gB == null) {
            inferredGender[b] = 'E';
          } else if (gB == 'E' && gA == null) {
            inferredGender[a] = 'K';
          } else if (gB == 'K' && gA == null) {
            inferredGender[a] = 'E';
          }
        }
      }

      // Hala ikisi de sadece Karisik Ciftlerde oynayan ve manuel secilmemis ciftler:
      // 1 Erkek + 1 Kiz olarak dengeli sayilir, ama isExplicit=false kalir ki kullanici isterse duzeltebilsin.
      for (final pair in mixedPairs) {
        final a = pair.$1;
        final b = pair.$2;
        final gA = explicitGenders[a] ?? inferredGender[a];
        final gB = explicitGenders[b] ?? inferredGender[b];
        if (gA == null && gB == null) {
          inferredGender[a] = 'E';
          inferredGender[b] = 'K';
        }
      }
    }

    int male = 0;
    int female = 0;
    int unspecified = 0;
    final records = <AthleteGenderRecord>[];

    for (final name in athleteCats.keys) {
      final cats = athleteCats[name]!.toList()..sort();
      final isMixedOnly = cats.every((c) {
        final up = trUpper(c);
        return up.contains('KARIŞIK') || up.contains('KARMA');
      });
      final explicit = explicitGenders[name];
      final resolved = explicit ?? inferredGender[name] ?? '';
      if (resolved == 'E') {
        male++;
      } else if (resolved == 'K') {
        female++;
      } else {
        unspecified++;
      }
      records.add(AthleteGenderRecord(
        name: name,
        club: athleteClub[name] ?? '',
        categories: cats,
        gender: resolved,
        isExplicit: explicit != null,
        isMixedOnly: isMixedOnly,
      ));
    }

    records.sort((a, b) {
      final ca = a.club.isEmpty ? 'ZZZZ' : a.club;
      final cb = b.club.isEmpty ? 'ZZZZ' : b.club;
      final cCmp = ca.compareTo(cb);
      if (cCmp != 0) return cCmp;
      return a.name.compareTo(b.name);
    });

    final sortedClubs = clubs.toList()..sort();
    final sortedCoaches = coaches.toList()..sort();

    return TournamentLiveStats(
      totalAthletes: records.length,
      maleAthletes: male,
      femaleAthletes: female,
      unspecifiedAthletes: unspecified,
      clubCount: sortedClubs.length,
      teamCount: teamCount,
      maleTeamCount: maleTeamCount,
      femaleTeamCount: femaleTeamCount,
      mixedTeamCount: mixedTeamCount,
      coachCount: sortedCoaches.length,
      athletes: records,
      clubs: sortedClubs,
      coaches: sortedCoaches,
    );
  }
}
