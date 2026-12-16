import 'dart:io';
import 'package:flutter/material.dart';
import '../../core/tr_upper_formatter.dart';
import '../../core/badminton_core.dart';
import '../../core/school_sports_mode.dart';
import '../../core/team_match_model.dart';
import '../../core/coach_print_service.dart';
import '../../core/regulation_bye_table.dart';
import '../../core/smart_draw_engine.dart';
import '../../core/tournament_stats.dart';
import '../animated_category_icons.dart';
import '../il_draw_animation_dialog.dart';
import '../school_draw_dialog.dart';
import '../studio_dialog_frame.dart';
import '../theme_cinematic_kit.dart';
import '../ui_template_shell.dart';

class PlayersTab extends StatefulWidget {
  final Tournament tournament;
  final VoidCallback onChanged;
  final TournamentMode mode;

  const PlayersTab({
    super.key,
    required this.tournament,
    required this.onChanged,
    this.mode = TournamentMode.ilBirinciligi,
  });

  /// Secili mod ve kategori icin kura bekleyen havuz kayitlarinin kopyasini dondurur.
  static List<Map<String, String>> drawPoolEntriesFor(
    TournamentMode mode,
    String category,
  ) {
    final session = _PlayersTabState._sessionsByCategory['${mode.name}::$category'];
    if (session == null) return const [];
    return [for (final item in session.drawPool) Map<String, String>.from(item)];
  }

  /// Secili moda ait tum kategori havuzlarini (kura bekleyen sporcu/takimlar ve seri basi atamalari) disa aktarir.
  static Map<String, dynamic> exportSessionsForMode(TournamentMode mode) {
    final prefix = '${mode.name}::';
    final out = <String, dynamic>{};
    _PlayersTabState._sessionsByCategory.forEach((key, session) {
      if (key.startsWith(prefix)) {
        final cat = key.substring(prefix.length);
        out[cat] = session.toJson();
      }
    });
    return out;
  }

  /// Secili moda ait kategori havuzlarini yedekten geri yukler.
  static void importSessionsForMode(
    TournamentMode mode,
    Map<String, dynamic>? raw,
  ) {
    clearSessionsForMode(mode);
    if (raw == null) return;
    raw.forEach((cat, val) {
      if (val is Map) {
        final sessionKey = '${mode.name}::$cat';
        _PlayersTabState._sessionsByCategory[sessionKey] =
            _CategoryDrawSession.fromJson(Map<String, dynamic>.from(val));
      }
    });
  }

  /// Secili modun bellek ici havuz oturumlarini temizler.
  static void clearSessionsForMode(TournamentMode mode) {
    final prefix = '${mode.name}::';
    _PlayersTabState._sessionsByCategory
        .removeWhere((key, _) => key.startsWith(prefix));
  }

  /// Tum modlarin havuz oturumlarini otomatik disk kaydi icin disa aktarir.
  static Map<String, dynamic> exportAllSessions() {
    final out = <String, dynamic>{};
    _PlayersTabState._sessionsByCategory.forEach((key, session) {
      if (session.drawPool.isNotEmpty || session.savedSeedAssignments.isNotEmpty) {
        out[key] = session.toJson();
      }
    });
    return out;
  }

  /// Tum modlarin havuz oturumlarini disk kaydindan geri yukler.
  static void importAllSessions(Map<String, dynamic>? raw) {
    _PlayersTabState._sessionsByCategory.clear();
    if (raw == null) return;
    raw.forEach((key, val) {
      if (val is Map) {
        _PlayersTabState._sessionsByCategory[key] =
            _CategoryDrawSession.fromJson(Map<String, dynamic>.from(val));
      }
    });
  }

  @override
  State<PlayersTab> createState() => _PlayersTabState();
}

class _CategoryDrawSession {
  final List<Map<String, String>> drawPool = [];
  final Map<String, int> savedSeedAssignments = {};
  bool keepSeeds = false;
  bool avoidSameClub = true;
  bool useRegulationByes = true;
  bool showPoolPanel = false;
  bool manualBayMode = false;
  final Set<String> manualBaySlots = {};

  Map<String, dynamic> toJson() => {
        'drawPool': drawPool.map((m) => Map<String, String>.from(m)).toList(),
        'savedSeedAssignments': Map<String, int>.from(savedSeedAssignments),
        'keepSeeds': keepSeeds,
        'avoidSameClub': avoidSameClub,
        'useRegulationByes': useRegulationByes,
        'manualBayMode': manualBayMode,
        'manualBaySlots': manualBaySlots.toList(),
      };

  static _CategoryDrawSession fromJson(Map<String, dynamic> j) {
    final s = _CategoryDrawSession();
    final rawPool = j['drawPool'];
    if (rawPool is List) {
      for (final item in rawPool) {
        if (item is Map) {
          final map = <String, String>{};
          item.forEach((k, v) => map[k.toString()] = (v ?? '').toString());
          if ((map['ad'] ?? '').trim().isNotEmpty) {
            s.drawPool.add(map);
          }
        }
      }
    }
    final rawSeeds = j['savedSeedAssignments'];
    if (rawSeeds is Map) {
      rawSeeds.forEach((k, v) {
        if (v is num) {
          s.savedSeedAssignments[k.toString()] = v.toInt();
        }
      });
    }
    if (j['keepSeeds'] is bool) s.keepSeeds = j['keepSeeds'] as bool;
    if (j['avoidSameClub'] is bool) s.avoidSameClub = j['avoidSameClub'] as bool;
    if (j['useRegulationByes'] is bool) {
      s.useRegulationByes = j['useRegulationByes'] as bool;
    }
    if (j['manualBayMode'] is bool) {
      s.manualBayMode = j['manualBayMode'] as bool;
    }
    final rawManualBays = j['manualBaySlots'];
    if (rawManualBays is List) {
      for (final code in rawManualBays) {
        final clean = code.toString().trim().toUpperCase();
        if (clean.isNotEmpty) s.manualBaySlots.add(clean);
      }
    }
    return s;
  }
}

class _PlayersTabState extends State<PlayersTab> {
  static final Map<String, _CategoryDrawSession> _sessionsByCategory = {};

  final TextEditingController _poolSearchCtrl = TextEditingController();
  String _poolSearchQuery = '';

  @override
  void dispose() {
    _poolSearchCtrl.dispose();
    super.dispose();
  }

  String get _sessionKey => '${widget.mode.name}::${widget.tournament.category}';

  bool get _isMixedCategory =>
      trUpper(widget.tournament.category).contains('KARIŞIK');

  static String _clubGroupLabel(String rawClub) {
    final norm = SmartDrawEngine.normalizeClub(rawClub);
    return norm.isEmpty ? 'FERDİ / KULÜPSÜZ' : norm;
  }

  static String _clubSortKey(String rawClub) {
    final norm = SmartDrawEngine.normalizeClub(rawClub);
    return norm.isEmpty ? 'ZZZZ_FERDI' : norm;
  }

  static int _trCompare(String a, String b) => trUpper(a).compareTo(trUpper(b));

  Future<({String ad, String kulup, String antrenor})?>
      _showPlayerEntryDialog({
    required IconData icon,
    required String title,
    required String submitLabel,
    required IconData submitIcon,
    String initialName = '',
    String initialClub = '',
    String initialCoach = '',
    bool allowEmptyClear = false,
  }) async {
    return showDialog<({String ad, String kulup, String antrenor})>(
      context: context,
      builder: (_) => _PlayerEntryDialog(
        tournament: widget.tournament,
        isSchoolMode: _isSchoolMode,
        orgLabel: _orgLabel,
        icon: icon,
        title: title,
        submitLabel: submitLabel,
        submitIcon: submitIcon,
        initialName: initialName,
        initialClub: initialClub,
        initialCoach: initialCoach,
        allowEmptyClear: allowEmptyClear,
      ),
    );
  }

  _CategoryDrawSession get _session =>
      _sessionsByCategory.putIfAbsent(_sessionKey, () => _CategoryDrawSession());

  List<Map<String, String>> get _drawPool => _session.drawPool;
  Map<String, int> get _savedSeedAssignments => _session.savedSeedAssignments;
  bool get _keepSeeds => _session.keepSeeds;
  set _keepSeeds(bool v) => _session.keepSeeds = v;
  bool get _avoidSameClub => _session.avoidSameClub;
  set _avoidSameClub(bool v) => _session.avoidSameClub = v;
  bool get _useRegulationByes => _session.useRegulationByes;
  set _useRegulationByes(bool v) => _session.useRegulationByes = v;
  bool get _showPoolPanel => _session.showPoolPanel;
  set _showPoolPanel(bool v) => _session.showPoolPanel = v;

  /// Il modunda havuzdaki + gruplara yerlesmis tum sporculari tek listede dondurur.
  List<({String ad, String kulup, String antrenor, String? kura, bool inPool, int? poolIdx})>
      _allIlPlayers() {
    final t = widget.tournament;
    final items = <({
      String ad,
      String kulup,
      String antrenor,
      String? kura,
      bool inPool,
      int? poolIdx,
    })>[];

    for (final p in t.players) {
      final ad = p.ad.trim();
      if (ad.isEmpty || t.isBay(p.kura)) continue;
      items.add((
        ad: ad,
        kulup: p.kulup.trim(),
        antrenor: p.antrenor.trim(),
        kura: p.kura,
        inPool: false,
        poolIdx: null,
      ));
    }

    for (int i = 0; i < _drawPool.length; i++) {
      final item = _drawPool[i];
      final ad = (item['ad'] ?? '').trim();
      if (ad.isEmpty) continue;
      items.add((
        ad: ad,
        kulup: (item['kulup'] ?? '').trim(),
        antrenor: (item['antrenor'] ?? '').trim(),
        kura: null,
        inPool: true,
        poolIdx: i,
      ));
    }

    items.sort((a, b) {
      final clubCmp = _clubSortKey(a.kulup).compareTo(_clubSortKey(b.kulup));
      if (clubCmp != 0) return clubCmp;
      return _trCompare(a.ad, b.ad);
    });

    return items;
  }

  int _countPlacedEntries() {
    final t = widget.tournament;
    int count = 0;
    for (final p in t.players) {
      if (t.isBay(p.kura)) continue;
      if (_isSchoolMode) {
        final roster = SchoolSportsStore.rosterFor(
          category: _storeCat,
          teamCode: p.kura,
        );
        final schoolTitle = roster.schoolName.trim().isNotEmpty
            ? roster.schoolName.trim()
            : p.ad.trim();
        if (schoolTitle.isNotEmpty) count++;
      } else {
        if (p.ad.trim().isNotEmpty) count++;
      }
    }
    return count;
  }

  Future<void> _confirmRemovePoolItemAt(int poolIdx) async {
    if (poolIdx < 0 || poolIdx >= _drawPool.length) return;
    final item = _drawPool[poolIdx];
    final name = (item['ad'] ?? '').trim();
    final entityLabel = _isSchoolMode ? 'takımı' : 'sporcuyu';

    final confirmed = await showStudioConfirmDialog(
      context: context,
      icon: Icons.delete_outline_rounded,
      title: _isSchoolMode ? 'Takımı Havuzdan Sil' : 'Sporcuyu Havuzdan Sil',
      subtitle: 'Kura Havuzu',
      message: '"$name" adlı $entityLabel havuzdan silmek istediğinize emin misiniz?',
      cancelLabel: 'Vazgeç',
      confirmLabel: 'Evet, Sil',
      confirmColor: const Color(0xFFDC2626),
      accentColor: const Color(0xFFEF4444),
    );

    if (confirmed == true) {
      _removePoolItemAt(poolIdx);
    }
  }

  void _removePoolItemAt(int poolIdx) {
    if (poolIdx < 0 || poolIdx >= _drawPool.length) return;
    final removed = _drawPool.removeAt(poolIdx);
    final key =
        '${(removed['ad'] ?? '').trim().toUpperCase()}||${(removed['kulup'] ?? '').trim().toUpperCase()}';
    // Baska ayni kayit yoksa seri basi isaretini temizle
    final stillExists = _drawPool.any(
      (e) =>
          '${(e['ad'] ?? '').trim().toUpperCase()}||${(e['kulup'] ?? '').trim().toUpperCase()}' ==
          key,
    ) ||
        widget.tournament.players.any(
          (p) =>
              '${p.ad.trim().toUpperCase()}||${p.kulup.trim().toUpperCase()}' == key,
        );
    if (!stillExists) {
      _savedSeedAssignments.remove(key);
    }
    widget.onChanged();
    setState(() {});
  }

  /// Tum modlarda (Il Birinciligi, Okul Sporlari, Anadolu Yildizlar Ligi)
  /// Sporcu / Takim Havuzunu temizlemek icin onay penceresi acar.
  Future<void> _confirmClearPool() async {
    final poolCount = _drawPool.length;
    final placedCount = _countPlacedEntries();
    if (poolCount == 0 && placedCount == 0) return;

    final entityLabel = _isSchoolMode ? 'takım' : 'sporcu';
    final poolTitle = _isSchoolMode ? 'Takım Havuzunu Temizle' : 'Sporcu Havuzunu Temizle';

    // Donus degeri: 'all' -> havuz + gruplar (tam temizlik), 'pool' -> sadece kura bekleyen havuz
    final action = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StudioDialogFrame(
        icon: Icons.cleaning_services_rounded,
        title: poolTitle,
        subtitle: widget.tournament.category,
        accentColor: const Color(0xFFEF4444),
        maxWidth: 540,
        body: Text(
          poolCount > 0 && placedCount > 0
              ? 'Havuzda kura bekleyen $poolCount $entityLabel ve gruplara yerleşmiş $placedCount $entityLabel bulunuyor.\n\n'
                '• Evet, Tümünü Temizle: Hem havuzdaki hem gruplardaki tüm kayıtlar (kadro ve maçlar dahil) eksiksiz silinir.\n'
                '• Sadece Kura Bekleyenleri Sil: Yalnızca kura bekleyen $poolCount $entityLabel silinir, gruplar korunur.'
              : (poolCount > 0
                  ? 'Havuzdaki $poolCount $entityLabel tamamen temizlenecek.\n\nDevam etmek istediğinize emin misiniz?'
                  : 'Havuz listesinde gruplara yerleşmiş $placedCount $entityLabel görünüyor.\n\n'
                    'Tümünü (havuz + gruplar + kadrolar) tamamen temizlemek istediğinize emin misiniz?'),
          style: const TextStyle(fontSize: 13.5, height: 1.45),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Vazgeç'),
          ),
          if (poolCount > 0 && placedCount > 0)
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.deepOrange,
                side: BorderSide(color: Colors.deepOrange.withOpacity(0.6)),
              ),
              onPressed: () => Navigator.pop(ctx, 'pool'),
              icon: const Icon(Icons.hourglass_disabled_rounded, size: 18),
              label: const Text('Sadece Kura Bekleyenleri Sil'),
            ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, placedCount > 0 ? 'all' : 'pool'),
            icon: const Icon(Icons.delete_sweep_outlined, size: 18),
            label: Text(
              placedCount > 0 ? 'Evet, Tümünü Temizle' : 'Evet, Havuzu Temizle',
            ),
          ),
        ],
      ),
    );

    if (action == 'pool') {
      final removedItems = List<Map<String, String>>.from(_drawPool);
      _drawPool.clear();
      for (final item in removedItems) {
        final key =
            '${(item['ad'] ?? '').trim().toUpperCase()}||${(item['kulup'] ?? '').trim().toUpperCase()}';
        final stillInGroups = widget.tournament.players.any(
          (p) => '${p.ad.trim().toUpperCase()}||${p.kulup.trim().toUpperCase()}' == key,
        );
        if (!stillInGroups) {
          _savedSeedAssignments.remove(key);
        }
      }
      widget.onChanged();
      setState(() {});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isSchoolMode
                  ? 'Takım havuzundaki $poolCount kura bekleyen kayıt temizlendi.'
                  : 'Sporcu havuzundaki $poolCount kura bekleyen kayıt temizlendi.',
            ),
          ),
        );
      }
    } else if (action == 'all') {
      _clearAllDrawSlots();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isSchoolMode
                  ? 'Takım havuzu ve tüm gruplar eksiksiz temizlendi.'
                  : 'Sporcu havuzu ve tüm gruplar eksiksiz temizlendi.',
            ),
          ),
        );
      }
    }
  }

  bool get _isSchoolMode => widget.mode.isTeamMode;
  String get _storeCat => widget.mode.storeKey(widget.tournament.category);

  String get _entitySingular => _isSchoolMode ? 'Okul Takımı' : 'Sporcu';
  String get _entityPlural => _isSchoolMode ? 'Takımlar' : 'Sporcular';
  String get _orgLabel => _isSchoolMode ? 'Okul / İl' : 'Kulüp / İl';

  void _syncRosterToTournamentSlot(String code, SchoolTeamRoster roster) {
    final idx = widget.tournament.players.indexWhere((p) => p.kura == code);
    final label = roster.schoolName.trim();
    final coach = roster.coachName.trim();
    if (idx != -1) {
      widget.tournament.players[idx] = PlayerEntry(
        kura: code,
        ad: label,
        kulup: label,
        antrenor: coach,
      );
    } else {
      widget.tournament.players.add(PlayerEntry(
        kura: code,
        ad: label,
        kulup: label,
        antrenor: coach,
      ));
    }
  }

  String? _findFirstEmptyCode() {
    for (final p in widget.tournament.players) {
      if (p.ad.trim().isEmpty) {
        return p.kura;
      }
    }
    return null;
  }

  Future<void> _openAddToPoolDialog() async {
    final res = await _showPlayerEntryDialog(
      icon: _isSchoolMode ? Icons.school_rounded : Icons.person_add_alt_1_rounded,
      title: _isSchoolMode
          ? 'Kura Havuzuna Okul Takımı Ekle'
          : (widget.tournament.isDoubles
              ? 'Kura Havuzuna Çift Sporcu Ekle'
              : 'Kura Havuzuna Sporcu Ekle'),
      submitLabel: 'Havuz Listesine Ekle',
      submitIcon: Icons.add_rounded,
    );

    if (res != null && res.ad.isNotEmpty) {
      _drawPool.add({
        'ad': res.ad,
        'kulup': res.kulup,
        'antrenor': res.antrenor,
      });
      widget.onChanged();
      setState(() {});
    }
  }

  void _addTeamToPool({
    required String teamName,
    required String kulup,
    required String antrenor,
    required List<String> playersList,
  }) {
    final cleanTeam = trUpper(teamName.trim());
    if (cleanTeam.isEmpty) return;
    final cleanKulup = trUpper(kulup.trim());
    final cleanAntrenor = trUpper(antrenor.trim());
    final cleanPlayers = [
      for (final p in playersList)
        if (p.trim().isNotEmpty) trUpper(p.trim()),
    ];
    final rosterText = cleanPlayers.join(', ');

    // Takim yalnizca havuza (kura bekleyen listeye) eklenir;
    // kullanici "Kura Cek" diyene kadar hicbir gruba yerlestirilmez.
    _drawPool.add({
      'ad': cleanTeam,
      'kulup': cleanKulup,
      'antrenor': cleanAntrenor,
      'sporcular': rosterText,
    });
    widget.onChanged();
  }

  Future<void> _openBulkPasteDialog() async {
    if (_isSchoolMode) {
      final teamCtrl = TextEditingController();
      final teamFocus = FocusNode();
      final kulupCtrl = TextEditingController();
      final kulupFocus = FocusNode();
      final antrenorCtrl = TextEditingController();
      final antrenorFocus = FocusNode();
      final antrenor2Ctrl = TextEditingController();
      final antrenor2Focus = FocusNode();
      final playerCtrls = List.generate(8, (_) => TextEditingController());
      final playerFocuses = List.generate(8, (_) => FocusNode());
      final bulkLinesCtrl = TextEditingController();

      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (innerCtx, setDialogState) => StudioDialogFrame(
            icon: Icons.playlist_add_rounded,
            title: 'Toplu Okul Takımı ve Sporcu Aktar',
            subtitle: '${widget.tournament.category} • Kura Havuzu',
            maxWidth: 620,
            body: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    TextField(
                      autocorrect: false,
                      enableSuggestions: false,
                      enableIMEPersonalizedLearning: false,
                      spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                      textCapitalization: TextCapitalization.none,
                      inputFormatters: [TrUpperCaseFormatter()],
                      controller: teamCtrl,
                      focusNode: teamFocus,
                      autofocus: true,
                      textInputAction: TextInputAction.next,
                      onSubmitted: (_) => kulupFocus.requestFocus(),
                      decoration: const InputDecoration(
                        labelText: 'Okul / Takım Adı',
                        hintText: 'Örn: TOPHANE MTAL',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      autocorrect: false,
                      enableSuggestions: false,
                      enableIMEPersonalizedLearning: false,
                      spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                      textCapitalization: TextCapitalization.none,
                      inputFormatters: [TrUpperCaseFormatter()],
                      controller: kulupCtrl,
                      focusNode: kulupFocus,
                      textInputAction: TextInputAction.next,
                      onSubmitted: (_) => antrenorFocus.requestFocus(),
                      decoration: const InputDecoration(
                        labelText: 'Kulüp / İl',
                        hintText: 'Örn: BURSA',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            autocorrect: false,
                            enableSuggestions: false,
                            enableIMEPersonalizedLearning: false,
                            spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                            textCapitalization: TextCapitalization.none,
                            inputFormatters: [TrUpperCaseFormatter()],
                            controller: antrenorCtrl,
                            focusNode: antrenorFocus,
                            textInputAction: TextInputAction.next,
                            onSubmitted: (_) => antrenor2Focus.requestFocus(),
                            decoration: const InputDecoration(
                              labelText: 'Antrenör / İdareci',
                              hintText: 'Örn: AHMET YILMAZ',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            autocorrect: false,
                            enableSuggestions: false,
                            enableIMEPersonalizedLearning: false,
                            spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                            textCapitalization: TextCapitalization.none,
                            inputFormatters: [TrUpperCaseFormatter()],
                            controller: antrenor2Ctrl,
                            focusNode: antrenor2Focus,
                            textInputAction: TextInputAction.next,
                            onSubmitted: (_) => playerFocuses[0].requestFocus(),
                            decoration: const InputDecoration(
                              labelText: 'Antrenör / İdareci 2',
                              hintText: 'İsteğe bağlı 2. idareci',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Takım Sporcuları (En fazla 8 sporcu):',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                    ),
                    const SizedBox(height: 6),
                    for (int row = 0; row < 4; row++) ...[
                      Row(
                        children: [
                          for (int col = 0; col < 2; col++) ...[
                            if (col > 0) const SizedBox(width: 8),
                            Expanded(
                              child: Builder(
                                builder: (fieldCtx) {
                                  final pIdx = row * 2 + col;
                                  return TextField(
                                    autocorrect: false,
                                    enableSuggestions: false,
                                    enableIMEPersonalizedLearning: false,
                                    spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                                    textCapitalization: TextCapitalization.none,
                                    inputFormatters: [TrUpperCaseFormatter()],
                                    controller: playerCtrls[pIdx],
                                    focusNode: playerFocuses[pIdx],
                                    textInputAction: pIdx < 7
                                        ? TextInputAction.next
                                        : TextInputAction.done,
                                    onSubmitted: (_) {
                                      if (pIdx < 7) {
                                        playerFocuses[pIdx + 1].requestFocus();
                                      }
                                    },
                                    decoration: InputDecoration(
                                      labelText: '${pIdx + 1}. Sporcu',
                                      border: const OutlineInputBorder(),
                                      isDense: true,
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (row < 3) const SizedBox(height: 6),
                    ],
                    const SizedBox(height: 12),
                    const Divider(),
                    const SizedBox(height: 6),
                    const Text(
                      'İsteğe Bağlı Çoklu Satır Yapıştır (Okul; Kulüp; Antrenör; Sporcu 1..8):',
                      style: TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      autocorrect: false,
                      enableSuggestions: false,
                      enableIMEPersonalizedLearning: false,
                      spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                      textCapitalization: TextCapitalization.none,
                      inputFormatters: [TrUpperCaseFormatter()],
                      controller: bulkLinesCtrl,
                      maxLines: 3,
                      onChanged: (val) {
                        final composing = bulkLinesCtrl.value.composing;
                        final isComposing =
                            composing.isValid && !composing.isCollapsed;
                        if (isComposing || !val.contains('\n')) return;
                        final selEnd = bulkLinesCtrl.selection.baseOffset;
                        final beforeCursor = selEnd >= 0 && selEnd <= val.length
                            ? val.substring(0, selEnd)
                            : val;
                        final cursorLineIdx = '\n'.allMatches(beforeCursor).length;
                        final rawLines = val.split('\n');
                        bool changed = false;
                        for (int i = 0; i < rawLines.length; i++) {
                          if (i != cursorLineIdx) {
                            final up = trUpper(rawLines[i]);
                            if (up != rawLines[i]) {
                              rawLines[i] = up;
                              changed = true;
                            }
                          }
                        }
                        if (changed) {
                          final updated = rawLines.join('\n');
                          bulkLinesCtrl.value = TextEditingValue(
                            text: updated,
                            selection: TextSelection.collapsed(
                              offset: selEnd.clamp(0, updated.length),
                            ),
                          );
                        }
                      },
                      decoration: const InputDecoration(
                        hintText: 'TOPHANE MTAL; BURSA; AHMET YILMAZ; ALİ VELİ, AYŞE KAYA',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ],
                ),
              ),
            actions: [
              OutlinedButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('İptal'),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: StudioPalette.emeraldAction,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  int count = 0;
                  final enteredPlayers = [
                    for (final c in playerCtrls)
                      if (c.text.trim().isNotEmpty) c.text.trim(),
                  ];
                  if (teamCtrl.text.trim().isNotEmpty) {
                    final combinedCoach = [
                      if (antrenorCtrl.text.trim().isNotEmpty) trUpper(antrenorCtrl.text.trim()),
                      if (antrenor2Ctrl.text.trim().isNotEmpty) trUpper(antrenor2Ctrl.text.trim()),
                    ].join(' / ');
                    _addTeamToPool(
                      teamName: teamCtrl.text,
                      kulup: kulupCtrl.text,
                      antrenor: combinedCoach,
                      playersList: enteredPlayers,
                    );
                    count++;
                  }

                  final lines = bulkLinesCtrl.text.split(RegExp(r'\r?\n'));
                  for (final line in lines) {
                    final trimmed = line.trim();
                    if (trimmed.isEmpty) continue;
                    final parts = trimmed.split(RegExp(r'[;|\t]'));
                    final schoolAd = trUpper(parts[0].trim());
                    if (schoolAd.isEmpty) continue;
                    final k = parts.length > 1 ? trUpper(parts[1].trim()) : '';
                    final a = parts.length > 2 ? trUpper(parts[2].trim()) : '';
                    final linePlayers = <String>[];
                    for (int i = 3; i < parts.length && linePlayers.length < 8; i++) {
                      final subList = parts[i].split(RegExp(r'[,/]'));
                      for (final sp in subList) {
                        if (sp.trim().isNotEmpty && linePlayers.length < 8) {
                          linePlayers.add(trUpper(sp.trim()));
                        }
                      }
                    }
                    _addTeamToPool(
                      teamName: schoolAd,
                      kulup: k,
                      antrenor: a,
                      playersList: linePlayers,
                    );
                    count++;
                  }

                  Navigator.pop(ctx, count > 0);
                },
                icon: const Icon(Icons.playlist_add),
                label: const Text('Havuza Aktar'),
              ),
            ],
          ),
        ),
      );

      teamCtrl.dispose();
      teamFocus.dispose();
      kulupCtrl.dispose();
      kulupFocus.dispose();
      antrenorCtrl.dispose();
      antrenorFocus.dispose();
      antrenor2Ctrl.dispose();
      antrenor2Focus.dispose();
      for (final c in playerCtrls) {
        c.dispose();
      }
      for (final f in playerFocuses) {
        f.dispose();
      }
      bulkLinesCtrl.dispose();
      if (ok == true) {
        setState(() {});
      }
      return;
    }

    if (widget.tournament.isDoubles) {
      final entries = await showDialog<List<Map<String, String>>>(
        context: context,
        builder: (_) => _BulkDoublesPasteDialog(
          tournament: widget.tournament,
        ),
      );
      if (entries != null && entries.isNotEmpty) {
        _drawPool.addAll(entries);
        widget.onChanged();
        setState(() {});
      }
      return;
    }

    final entries = await showDialog<List<Map<String, String>>>(
      context: context,
      builder: (_) => _BulkSinglesPasteDialog(
        category: widget.tournament.category,
      ),
    );
    if (entries != null && entries.isNotEmpty) {
      _drawPool.addAll(entries);
      widget.onChanged();
      setState(() {});
    }
  }

  void _runDraw() {
    if (!_isSchoolMode) {
      _openIlDrawDialog();
      return;
    }
    _openSchoolDrawFlow();
  }

  Future<void> _openSchoolDrawFlow() async {
    final t = widget.tournament;
    final allTeams = <SchoolDrawTeam>[];
    final seenNames = <String>{};
    int placedCount = 0;
    int poolCount = 0;

    // 1. Gruplarda yerlesmis mevcut okul takimlarini tam kadrolariyla topla
    for (final p in t.players) {
      if (t.isBay(p.kura)) continue;
      final roster = SchoolSportsStore.rosterFor(
        category: _storeCat,
        teamCode: p.kura,
      );
      final schoolTitle = roster.schoolName.trim().isNotEmpty
          ? roster.schoolName.trim()
          : p.ad.trim();
      if (schoolTitle.isEmpty) continue;
      final key = trUpper(schoolTitle);
      if (!seenNames.add(key)) continue;

      final coaches = List<String>.from(roster.coaches);
      if (coaches.every((c) => c.trim().isEmpty) && p.antrenor.trim().isNotEmpty) {
        final splitCoaches = p.antrenor
            .split('/')
            .map((e) => trUpper(e.trim()))
            .where((e) => e.isNotEmpty)
            .toList();
        for (int i = 0; i < splitCoaches.length && i < coaches.length; i++) {
          coaches[i] = splitCoaches[i];
        }
      }

      allTeams.add(
        SchoolDrawTeam(
          schoolName: trUpper(schoolTitle),
          kulup: trUpper(p.kulup.trim()),
          players: List<String>.from(roster.players),
          coaches: coaches,
        ),
      );
      placedCount++;
    }

    // 2. Havuzda bekleyen takimlari ekle
    for (final item in _drawPool) {
      final ad = trUpper((item['ad'] ?? '').trim());
      if (ad.isEmpty) continue;
      if (!seenNames.add(ad)) continue;
      final rawPlayers = (item['sporcular'] ?? '')
          .split(',')
          .map((e) => trUpper(e.trim()))
          .where((e) => e.isNotEmpty)
          .toList();
      final rawCoaches = (item['antrenor'] ?? '')
          .split('/')
          .map((e) => trUpper(e.trim()))
          .where((e) => e.isNotEmpty)
          .toList();
      allTeams.add(
        SchoolDrawTeam(
          schoolName: ad,
          kulup: trUpper((item['kulup'] ?? '').trim()),
          players: rawPlayers,
          coaches: rawCoaches,
        ),
      );
      poolCount++;
    }

    if (allTeams.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Kura çekmek için önce "Takım Ekle" ile en az bir okul takımı ekleyin.'),
        ),
      );
      return;
    }

    // Mevcut kura diziliminin imzasini al (her yeni cekimde farkli cikmasi icin)
    final allSlotCodes = [for (final p in t.players) p.kura];
    final currentMap = <String, SchoolDrawTeam?>{
      for (final p in t.players)
        p.kura: (p.ad.trim().isEmpty || t.isBay(p.kura))
            ? null
            : SchoolDrawTeam(schoolName: p.ad.trim()),
    };
    final currentSignature = placedCount > 0
        ? SchoolDrawEngine.signatureOf(allSlotCodes, currentMap)
        : null;

    final outcome = await showSchoolDrawStudioDialog(
      context: context,
      tournament: t,
      teams: allTeams,
      currentlyPlacedCount: placedCount,
      poolOnlyCount: poolCount,
      initialManualBay: _session.manualBayMode,
      initialManualBaySlots: _session.manualBaySlots,
      currentBoardSignature: currentSignature,
    );

    if (outcome == null || !mounted) return;

    _session.manualBayMode = outcome.manualBayMode;
    _session.manualBaySlots
      ..clear()
      ..addAll(outcome.baySlots);

    // Eski kura eslestirmelerini temizle (takimlar yeni siralara gecti)
    TeamMatchStore.clearCategories([_storeCat]);

    for (final slot in t.players) {
      final assigned = outcome.assignments[slot.kura];
      if (assigned == null) {
        slot.ad = 'BAY';
        slot.kulup = '';
        slot.antrenor = '';
        SchoolSportsStore.saveRoster(
          category: _storeCat,
          roster: SchoolTeamRoster(teamCode: slot.kura),
        );
      } else {
        slot.ad = assigned.schoolName;
        slot.kulup = assigned.kulup;
        slot.antrenor = assigned.coachSummary;
        SchoolSportsStore.saveRoster(
          category: _storeCat,
          roster: SchoolTeamRoster(
            teamCode: slot.kura,
            schoolName: assigned.schoolName,
            players: assigned.players,
            coaches: assigned.coaches,
          ),
        );
      }
    }

    _drawPool
      ..clear()
      ..addAll([
        for (final extra in outcome.overflowTeams)
          {
            'ad': extra.schoolName,
            'kulup': extra.kulup,
            'antrenor': extra.coachSummary,
            'sporcular': extra.players.where((e) => e.trim().isNotEmpty).join(', '),
          },
      ]);

    t.rebuildFixture(clearResults: true);
    t.applyAutoByes();
    widget.onChanged();
    setState(() {});

    if (mounted) {
      final bayList = outcome.baySlots.toList()..sort();
      final bayNote = bayList.isNotEmpty
          ? ' (${outcome.manualBayMode ? "Manuel" : "Otomatik"} BAY: ${bayList.join(", ")})'
          : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Kura çekildi ve gruplar güncellendi!$bayNote'),
        ),
      );
    }
  }

  Future<void> _openRegulationDialog() async {
    final totalEntries = _allIlPlayers().length;
    final filterCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (innerCtx, setDlg) {
          final cs = Theme.of(innerCtx).colorScheme;
          final isDark = Theme.of(innerCtx).brightness == Brightness.dark;
          final q = filterCtrl.text.trim();
          final allCounts = List<int>.generate(62, (i) => i + 3); // 3..64
          final visibleCounts = q.isEmpty
              ? allCounts
              : allCounts.where((n) => '$n'.contains(q)).toList();

          final hasActiveRow =
              totalEntries >= RegulationByeTable.minEntries &&
              totalEntries <= RegulationByeTable.maxEntries;
          final activeByeNums = hasActiveRow
              ? RegulationByeTable.byeNumbersFor(totalEntries)
              : const <int>[];
          final activeByeCodes = hasActiveRow
              ? RegulationByeTable.byeSlotCodesFor(totalEntries)
              : const <String>[];

          return StudioDialogFrame(
            icon: Icons.table_chart_rounded,
            title: 'FERDİ MÜSABAKALARDA UYGULANACAK EŞLEŞME / AKIŞ ŞEMASI',
            subtitle: 'Regülasyon Sistemi — 3 ile 64 Sporcu Arası BAY Yerleşim Tablosu (A1=1 ... P4=64)',
            fullViewport: true,
            bodyPadding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                  if (hasActiveRow)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.teal.withOpacity(isDark ? 0.18 : 0.10),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.teal.withOpacity(0.55)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.check_circle_outline_rounded, size: 18, color: Colors.teal.shade700),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              activeByeNums.isEmpty
                                  ? 'Mevcut sporcu sayınız ($totalEntries): Tam sayı tablosu — BAY yok.'
                                  : 'Mevcut sporcu sayınız ($totalEntries): ${activeByeNums.length} BAY  •  Sıra No: ${activeByeNums.join(', ')}  •  Grup Kodu: ${activeByeCodes.join(', ')}',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: isDark ? Colors.tealAccent.shade100 : Colors.teal.shade900,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  Row(
                    children: [
                      SizedBox(
                        width: 240,
                        child: TextField(
                          controller: filterCtrl,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setDlg(() {}),
                          decoration: InputDecoration(
                            hintText: 'Sporcu sayısı ara (örn. 27)...',
                            prefixIcon: const Icon(Icons.search, size: 18),
                            suffixIcon: q.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear, size: 16),
                                    onPressed: () {
                                      filterCtrl.clear();
                                      setDlg(() {});
                                    },
                                  )
                                : null,
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Sarı satırlar tam sayı tablolarıdır (4, 8, 16, 32, 64). Numaralandırma: A1=1, A2=2, A3=3, A4=4, B1=5 ... H4=32 ... P4=64.',
                          style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Tablo Baslik Satiri
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: cs.primaryContainer.withOpacity(isDark ? 0.55 : 0.75),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                      border: Border.all(color: cs.outlineVariant),
                    ),
                    child: const Row(
                      children: [
                        SizedBox(
                          width: 96,
                          child: Text(
                            'Sporcu Sayısı',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
                          ),
                        ),
                        SizedBox(
                          width: 82,
                          child: Text(
                            'BAY Sayısı',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
                          ),
                        ),
                        Expanded(
                          flex: 5,
                          child: Text(
                            'BAY Sıraları (Kura Numaraları)',
                            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
                          ),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          flex: 5,
                          child: Text(
                            'Grup Kodu Karşılığı (A1–P4)',
                            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Tablo Govdesi
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border(
                          left: BorderSide(color: cs.outlineVariant),
                          right: BorderSide(color: cs.outlineVariant),
                          bottom: BorderSide(color: cs.outlineVariant),
                        ),
                        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(12)),
                      ),
                      child: ListView.separated(
                        itemCount: visibleCounts.length,
                        separatorBuilder: (_, __) => Divider(
                          height: 1,
                          color: cs.outlineVariant.withOpacity(0.55),
                        ),
                        itemBuilder: (_, idx) {
                          final n = visibleCounts[idx];
                          final isFull = RegulationByeTable.fullBracketSizes.contains(n);
                          final isCurrent = n == totalEntries;
                          final byeCnt = RegulationByeTable.byeCountFor(n);
                          final byeNums = RegulationByeTable.byeNumbersFor(n);
                          final byeCodes = RegulationByeTable.byeSlotCodesFor(n);

                          Color? rowBg;
                          if (isFull) {
                            rowBg = isDark
                                ? const Color(0xFFFFD600).withOpacity(0.24)
                                : const Color(0xFFFFF176).withOpacity(0.75);
                          } else if (isCurrent) {
                            rowBg = Colors.teal.withOpacity(isDark ? 0.22 : 0.14);
                          } else if (idx.isOdd) {
                            rowBg = cs.surfaceContainerHighest.withOpacity(0.22);
                          }

                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                            decoration: BoxDecoration(
                              color: rowBg,
                              border: isCurrent
                                  ? Border.all(color: Colors.teal, width: 1.5)
                                  : null,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                SizedBox(
                                  width: 96,
                                  child: Text(
                                    '$n',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontWeight: (isFull || isCurrent)
                                          ? FontWeight.w900
                                          : FontWeight.w700,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 82,
                                  child: Text(
                                    '$byeCnt',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12.5,
                                      color: byeCnt == 0
                                          ? Colors.teal.shade700
                                          : cs.onSurface,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 5,
                                  child: Text(
                                    byeNums.isEmpty
                                        ? 'Tam Sayı (BAY Yok)'
                                        : byeNums.join('  •  '),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: isFull ? FontWeight.w800 : FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  flex: 5,
                                  child: Text(
                                    byeCodes.isEmpty
                                        ? '—'
                                        : byeCodes.join(', '),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: isDark
                                          ? cs.primary
                                          : cs.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            actions: [
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: StudioPalette.emeraldAction,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Kapat'),
              ),
            ],
          );
        },
      ),
    );

    filterCtrl.dispose();
  }

  Future<void> _openIlDrawDialog() async {
    final t = widget.tournament;
    bool keepExisting = _keepSeeds;
    bool avoidClub = _avoidSameClub;
    bool applyRegByes = _useRegulationByes;
    final searchCtrl = TextEditingController();

    // Aday sporcular: havuzdakiler + listede mevcut olanlar (tekrarsiz)
    final candidates = <Map<String, String>>[];
    final seen = <String>{};
    void addCandidate(String ad, String kulup, String antrenor) {
      final a = ad.trim();
      if (a.isEmpty) return;
      final k = kulup.trim();
      final key = '${a.toUpperCase()}||${k.toUpperCase()}';
      if (seen.add(key)) {
        candidates.add({'ad': a, 'kulup': k, 'antrenor': antrenor.trim()});
      }
    }

    for (final item in _drawPool) {
      addCandidate(
        item['ad'] ?? '',
        item['kulup'] ?? '',
        item['antrenor'] ?? '',
      );
    }
    for (final p in t.players) {
      if (p.ad.trim().isNotEmpty && !t.isBay(p.kura)) {
        addCandidate(p.ad, p.kulup, p.antrenor);
      }
    }

    String keyOf(Map<String, String> c) =>
        '${(c['ad'] ?? '').toUpperCase()}||${(c['kulup'] ?? '').toUpperCase()}';

    // key -> 1 (Seri Basi 1) veya 2 (Seri Basi 2)
    // Onceki kuralarda isaretlenmis seri baslarini koru
    final candidateKeys = {for (final c in candidates) keyOf(c)};
    final Map<String, int> seedAssignments = {
      for (final e in _savedSeedAssignments.entries)
        if (candidateKeys.contains(e.key)) e.key: e.value,
    };

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (innerCtx, setDialogState) {
          final q = searchCtrl.text.trim().toUpperCase();
          final filtered = q.isEmpty
              ? candidates
              : candidates.where((c) {
                  final ad = (c['ad'] ?? '').toUpperCase();
                  final k = (c['kulup'] ?? '').toUpperCase();
                  return ad.contains(q) || k.contains(q);
                }).toList();

          final s1Count = seedAssignments.values.where((v) => v == 1).length;
          final s2Count = seedAssignments.values.where((v) => v == 2).length;

          return StudioDialogFrame(
            icon: Icons.casino_outlined,
            title: 'Kura Çekimi ve Seri Başı Seçimi',
            subtitle: '${widget.tournament.category} • Toplam Aday: ${candidates.length} / Kapasite: ${t.players.length}',
            maxWidth: 680,
            body: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    Text(
                      'Toplam aday sporcu: ${candidates.length} • Kura kapasitesi: ${t.players.length}',
                      style: Theme.of(innerCtx).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 6),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: avoidClub,
                      onChanged: (v) => setDialogState(() => avoidClub = v ?? true),
                      title: const Text(
                        'Aynı kulüp sporcuları grupta ve ilk elemede eşleşmesin',
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                      ),
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: keepExisting,
                      onChanged: (v) => setDialogState(() => keepExisting = v ?? false),
                      title: const Text(
                        'Yerleşmiş sporcuların kura yerini koru',
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                      ),
                      subtitle: const Text(
                        'İşaretliyse: Daha önce gruplara yerleşen sporcular sabit kalır, sadece yeni eklenenler boş yerlere dağıtılır. İşaretsizse: Herkes baştan karıştırılır.',
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: applyRegByes,
                      onChanged: (v) => setDialogState(() => applyRegByes = v ?? true),
                      title: const Text(
                        'Resmi Regülasyon BAY yerleşimini uygula (3–64 sporcu)',
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                      ),
                      subtitle: Text(
                        () {
                          final cnt = candidates.length;
                          if (t.groupSize == 4 &&
                              RegulationByeTable.fullBracketSizes.contains(t.players.length) &&
                              cnt >= RegulationByeTable.minEntries &&
                              cnt < t.players.length &&
                              RegulationByeTable.drawSizeFor(cnt) == t.players.length) {
                            final codes = RegulationByeTable.byeSlotCodesFor(cnt);
                            return 'Eksik ${codes.length} BAY şu sıralara yerleşir: ${codes.join(', ')}';
                          }
                          return "4, 8, 16, 32 veya 64 kişilik 4'erli gruplarda eksik sporcuları regülasyon tablosuna göre BAY bırakır.";
                        }(),
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                    const Divider(height: 18),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Sporcu Listesi (Varsa Seri Başlarını Yanından İşaretleyin):',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                        ),
                        if (seedAssignments.isNotEmpty)
                          TextButton(
                            onPressed: () => setDialogState(() => seedAssignments.clear()),
                            child: const Text('Seçimleri Temizle', style: TextStyle(fontSize: 12)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (candidates.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'Henüz havuzda veya listede sporcu yok. Önce sporcuları ekleyin.',
                          style: TextStyle(fontSize: 12.5, color: Colors.orange),
                        ),
                      )
                    else ...[
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                autocorrect: false,
                enableSuggestions: false,
                enableIMEPersonalizedLearning: false,
                spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                textCapitalization: TextCapitalization.none,
                inputFormatters: [TrUpperCaseFormatter()],
                              controller: searchCtrl,
                              onChanged: (_) => setDialogState(() {}),
                              decoration: const InputDecoration(
                                hintText: 'Sporcu veya kulüp ara...',
                                prefixIcon: Icon(Icons.search, size: 18),
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Chip(
                            visualDensity: VisualDensity.compact,
                            backgroundColor: Colors.amber.withOpacity(0.22),
                            label: Text(
                              'Seri 1: $s1Count',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: Colors.amber.shade900,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Chip(
                            visualDensity: VisualDensity.compact,
                            backgroundColor: Colors.blueGrey.withOpacity(0.18),
                            label: Text(
                              'Seri 2: $s2Count',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: Colors.blueGrey.shade800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        height: 280,
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Theme.of(innerCtx).colorScheme.outlineVariant,
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: ListView.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (listCtx, idx) {
                            final c = filtered[idx];
                            final k = keyOf(c);
                            final assigned = seedAssignments[k];
                            final clubTxt = (c['kulup'] ?? '').trim();

                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 26,
                                    child: Text(
                                      '${idx + 1}.',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: Theme.of(listCtx).colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          c['ad'] ?? '',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 13,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        if (clubTxt.isNotEmpty)
                                          Text(
                                            clubTxt,
                                            style: Theme.of(listCtx).textTheme.bodySmall,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  ChoiceChip(
                                    label: const Text(
                                      'Seri 1',
                                      style: TextStyle(fontSize: 11.5),
                                    ),
                                    visualDensity: VisualDensity.compact,
                                    selected: assigned == 1,
                                    selectedColor: Colors.amber.withOpacity(0.35),
                                    onSelected: (sel) => setDialogState(() {
                                      if (sel) {
                                        seedAssignments[k] = 1;
                                      } else if (seedAssignments[k] == 1) {
                                        seedAssignments.remove(k);
                                      }
                                    }),
                                  ),
                                  const SizedBox(width: 6),
                                  ChoiceChip(
                                    label: const Text(
                                      'Seri 2',
                                      style: TextStyle(fontSize: 11.5),
                                    ),
                                    visualDensity: VisualDensity.compact,
                                    selected: assigned == 2,
                                    selectedColor: Colors.blueGrey.withOpacity(0.28),
                                    onSelected: (sel) => setDialogState(() {
                                      if (sel) {
                                        seedAssignments[k] = 2;
                                      } else if (seedAssignments[k] == 2) {
                                        seedAssignments.remove(k);
                                      }
                                    }),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            actions: [
              OutlinedButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('İptal'),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: StudioPalette.emeraldAction,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(ctx, true),
                icon: const Icon(Icons.casino_outlined, size: 18),
                label: const Text('Kurayı Çek'),
              ),
            ],
          );
        },
      ),
    );

    searchCtrl.dispose();
    if (ok != true) return;

    _keepSeeds = keepExisting;
    _avoidSameClub = avoidClub;
    _useRegulationByes = applyRegByes;

    _savedSeedAssignments
      ..clear()
      ..addAll(seedAssignments);

    final seed1List = <Map<String, String>>[];
    final seed2List = <Map<String, String>>[];
    for (final c in candidates) {
      final k = keyOf(c);
      if (_savedSeedAssignments[k] == 1) {
        seed1List.add(c);
      } else if (_savedSeedAssignments[k] == 2) {
        seed2List.add(c);
      }
    }
    t.useSeeds = _savedSeedAssignments.isNotEmpty;

    final baseSnapshotJson = t.toJson();
    final poolSnapshot = [
      for (final item in _drawPool) Map<String, String>.from(item),
    ];
    final currentSig = IlDrawProposal.signatureOf(t.players);
    int drawAttemptCounter = 0;

    IlDrawProposal generateIlProposal({String? previousSignature}) {
      drawAttemptCounter++;
      final probe = Tournament.fromJson(
        Map<String, dynamic>.from(baseSnapshotJson),
        fallbackCategory: t.category,
      );
      probe.useSeeds = _savedSeedAssignments.isNotEmpty;

      // Regulasyon BAY aktifse ve 4'erli tam tablo (4, 8, 16, 32, 64) ise
      // BAY slotlarini kura ONCESI rezerve et ki kura sonrasi yer degisikligi kulup/seri basi duzenini bozmasin!
      Set<String> reservedByes = const <String>{};
      bool regApplied = false;
      if (_useRegulationByes &&
          !probe.isDirectKnockout &&
          probe.groupSize == 4 &&
          RegulationByeTable.fullBracketSizes.contains(probe.players.length) &&
          candidates.length >= RegulationByeTable.minEntries &&
          candidates.length < probe.players.length &&
          RegulationByeTable.drawSizeFor(candidates.length) == probe.players.length) {
        reservedByes = RegulationByeTable.byeSlotCodesFor(
          candidates.length,
          groupSize: 4,
        ).toSet();
        regApplied = reservedByes.isNotEmpty;
      }

      final seedVal = DateTime.now().microsecondsSinceEpoch +
          drawAttemptCounter * 7919;

      probe.drawRemainingPlayers(
        poolSnapshot,
        keepSeeds: _keepSeeds,
        avoidSameClub: _avoidSameClub,
        seed1List: seed1List,
        seed2List: seed2List,
        reservedByeSlots: reservedByes,
        previousSignature: previousSignature,
        seed: seedVal,
      );

      // Eger keepSeeds aciksa ve regulasyon BAY'lari tam konumda degilse guvenlik olarak uygula
      if (_useRegulationByes && !regApplied) {
        regApplied = RegulationByeTable.applyToTournament(
          probe,
          avoidSameClub: _avoidSameClub,
          protectedSeedKeys: _savedSeedAssignments.keys.toSet(),
        );
      }

      final audit = SmartDrawEngine.auditTournament(
        probe,
        avoidSameClub: _avoidSameClub,
        seedAssignments: _savedSeedAssignments,
      );
      final sig = SmartDrawEngine.signatureOf(probe.players);
      return IlDrawProposal(
        players: probe.players,
        conflicts: audit.coachAlerts.length,
        regulationApplied: regApplied,
        signature: sig,
        audit: audit,
      );
    }

    if (!mounted) return;
    final outcome = await showIlAnimatedDrawDialog(
      context: context,
      tournament: t,
      generateProposal: generateIlProposal,
      seedAssignments: Map<String, int>.from(_savedSeedAssignments),
      avoidSameClub: _avoidSameClub,
      keepExisting: _keepSeeds,
      useRegulationByes: _useRegulationByes,
      currentBoardSignature: currentSig,
    );

    if (outcome == null) return;

    t.players = [
      for (final p in outcome.players)
        PlayerEntry(
          kura: p.kura,
          ad: p.ad,
          kulup: p.kulup,
          antrenor: p.antrenor,
        ),
    ];
    t.rebuildFixture(clearResults: true);
    _drawPool.clear();
    widget.onChanged();
    setState(() {});
    if (mounted) {
      final regNote = outcome.regulationApplied
          ? ' (Regülasyon BAY yerleşimi uygulandı)'
          : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            outcome.conflicts > 0
                ? 'Kura çekildi ve fikstür oluşturuldu (${outcome.conflicts} zorunlu kulüp çakışması)$regNote.'
                : 'Kura çekildi ve fikstür çakışmasız oluşturuldu$regNote!',
          ),
        ),
      );
    }
  }

  Future<void> _confirmClearAllGroups() async {
    final t = widget.tournament;
    final groupPlayersCount = t.players
        .where((p) => p.ad.trim().isNotEmpty && !t.isBay(p.kura))
        .length;

    final confirmed = await showStudioConfirmDialog(
      context: context,
      icon: Icons.folder_delete_outlined,
      title: 'Tüm Grupları Temizle',
      subtitle: widget.tournament.category,
      message: 'Bu işlem tüm gruplardaki yerleşmiş kayıtları ve ilgili maç sonuçlarını temizleyecektir.\n\n'
          '• Gruplardaki dolu kayıt: $groupPlayersCount\n'
          '• Havuzdaki sporcular: ${_drawPool.length} (SİLİNMEZ, korunur)\n\n'
          'Tüm grupları temizlemek istediğinize emin misiniz?',
      cancelLabel: 'Vazgeç',
      confirmLabel: 'Evet, Grupları Temizle',
      confirmColor: Colors.deepOrange,
      accentColor: Colors.deepOrange,
    );

    if (confirmed == true) {
      for (final p in widget.tournament.players) {
        if (_isSchoolMode) {
          final roster = SchoolSportsStore.rosterFor(
            category: _storeCat,
            teamCode: p.kura,
          );
          final schoolTitle = roster.schoolName.trim().isNotEmpty
              ? roster.schoolName.trim()
              : p.ad.trim();
          if (schoolTitle.isNotEmpty && !t.isBay(p.kura)) {
            final coachStr = roster.coachName.trim().isNotEmpty
                ? roster.coachName.trim()
                : p.antrenor.trim();
            final rosterText = roster.activePlayers.join(', ');
            final alreadyInPool = _drawPool.any(
              (e) => (e['ad'] ?? '').trim().toUpperCase() == schoolTitle.toUpperCase(),
            );
            if (!alreadyInPool) {
              _drawPool.add({
                'ad': schoolTitle,
                'kulup': p.kulup.trim(),
                'antrenor': coachStr,
                'sporcular': rosterText,
              });
            }
          }
        } else {
          final adClean = p.ad.trim();
          if (adClean.isNotEmpty && !t.isBay(p.kura)) {
            final alreadyInPool = _drawPool.any(
              (e) =>
                  (e['ad'] ?? '').trim().toUpperCase() == adClean.toUpperCase() &&
                  (e['kulup'] ?? '').trim().toUpperCase() == p.kulup.trim().toUpperCase(),
            );
            if (!alreadyInPool) {
              _drawPool.add({
                'ad': adClean,
                'kulup': p.kulup.trim(),
                'antrenor': p.antrenor.trim(),
              });
            }
          }
        }
        p.ad = '';
        p.kulup = '';
        p.antrenor = '';
        if (_isSchoolMode) {
          SchoolSportsStore.saveRoster(
            category: _storeCat,
            roster: SchoolTeamRoster(teamCode: p.kura),
          );
        }
      }
      widget.tournament.rebuildFixture(clearResults: true);
      widget.onChanged();
      setState(() {});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isSchoolMode
                  ? 'Tüm gruplar temizlendi; takımlar Takım Havuzunda korundu.'
                  : 'Tüm gruplar temizlendi; havuzdaki sporcular korundu.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _confirmClearSingleGroup(String groupLetter) async {
    final t = widget.tournament;
    final groupSlots = t.players.where((p) => p.kura.startsWith(groupLetter)).toList();
    final filledInGroup = groupSlots
        .where((p) => p.ad.trim().isNotEmpty && !t.isBay(p.kura))
        .length;

    final confirmed = await showStudioConfirmDialog(
      context: context,
      icon: Icons.delete_outline_rounded,
      title: t.isDirectKnockout
          ? 'Eleme Listesini Temizle'
          : (t.isLeague ? 'Grubu Temizle' : '$groupLetter Grubu Temizle'),
      subtitle: widget.tournament.category,
      message: '${t.isDirectKnockout ? "Eleme tablosundaki" : (t.isLeague ? "Bu gruptaki" : "$groupLetter grubundaki")} yerleşmiş kayıtlar ($filledInGroup dolu / ${groupSlots.length} sıra) ve ilgili maç skorları temizlenecektir.\n\n'
          'Devam etmek istediğinize emin misiniz?',
      cancelLabel: 'Vazgeç',
      confirmLabel: 'Evet, Temizle',
      confirmColor: const Color(0xFFDC2626),
      accentColor: const Color(0xFFEF4444),
    );

    if (confirmed == true) {
      final groupMatchNos = t.isDirectKnockout
          ? t.fixture.map((m) => m.no).toSet()
          : t.fixture
              .where((m) => m.stage == 'G' && m.grup == groupLetter)
              .map((m) => m.no)
              .toSet();
      for (final mNo in groupMatchNos) {
        t.clearResult(mNo);
      }
      for (final p in groupSlots) {
        if (_isSchoolMode) {
          final roster = SchoolSportsStore.rosterFor(
            category: _storeCat,
            teamCode: p.kura,
          );
          final schoolTitle = roster.schoolName.trim().isNotEmpty
              ? roster.schoolName.trim()
              : p.ad.trim();
          if (schoolTitle.isNotEmpty && !t.isBay(p.kura)) {
            final coachStr = roster.coachName.trim().isNotEmpty
                ? roster.coachName.trim()
                : p.antrenor.trim();
            final rosterText = roster.activePlayers.join(', ');
            final alreadyInPool = _drawPool.any(
              (e) => (e['ad'] ?? '').trim().toUpperCase() == schoolTitle.toUpperCase(),
            );
            if (!alreadyInPool) {
              _drawPool.add({
                'ad': schoolTitle,
                'kulup': p.kulup.trim(),
                'antrenor': coachStr,
                'sporcular': rosterText,
              });
            }
          }
        }
        p.ad = '';
        p.kulup = '';
        p.antrenor = '';
        if (_isSchoolMode) {
          SchoolSportsStore.saveRoster(
            category: _storeCat,
            roster: SchoolTeamRoster(teamCode: p.kura),
          );
        }
      }
      t.applyAutoByes();
      widget.onChanged();
      setState(() {});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(t.isLeague ? 'Grup temizlendi.' : '$groupLetter grubu temizlendi.')),
        );
      }
    }
  }

  Future<void> _confirmClearAllDrawSlots() async {
    final t = widget.tournament;
    final filledCount = t.players
        .where((p) => p.ad.trim().isNotEmpty && !t.isBay(p.kura))
        .length;
    final poolCount = _drawPool.length;

    final confirmed = await showStudioConfirmDialog(
      context: context,
      icon: Icons.warning_amber_rounded,
      title: 'Tüm Kuraları Temizle',
      subtitle: widget.tournament.category,
      message: 'Bu işlem tüm kura sıralarını, havuzdaki kayıtları ve maç sonuçlarını temizleyecektir.\n\n'
          '• Yerleşmiş kayıt: $filledCount\n'
          '• Havuzda bekleyen: $poolCount\n\n'
          'Devam etmek istediğinize emin misiniz?',
      cancelLabel: 'Vazgeç',
      confirmLabel: 'Evet, Temizle',
      confirmColor: const Color(0xFFDC2626),
      accentColor: const Color(0xFFEF4444),
    );

    if (confirmed == true) {
      _clearAllDrawSlots();
    }
  }

  void _clearAllDrawSlots() {
    _savedSeedAssignments.clear();
    _drawPool.clear();
    if (_isSchoolMode) {
      SchoolSportsStore.clearCategories([_storeCat]);
    }
    for (final p in widget.tournament.players) {
      p.ad = '';
      p.kulup = '';
      p.antrenor = '';
      if (_isSchoolMode) {
        SchoolSportsStore.saveRoster(
          category: _storeCat,
          roster: SchoolTeamRoster(teamCode: p.kura),
        );
      }
    }
    widget.tournament.rebuildFixture(clearResults: true);
    widget.onChanged();
    setState(() {});
  }

  Future<void> _openAddOrEditTeamDialog({String? initialCode}) async {
    String targetCode = initialCode ?? _findFirstEmptyCode() ?? '';
    if (targetCode.isEmpty && widget.tournament.players.isNotEmpty) {
      targetCode = widget.tournament.players.first.kura;
    }
    if (targetCode.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Önce Turnuva sayfasından grup/takım kapasitesi belirleyin.')),
      );
      return;
    }

    final result = await showDialog<({String slot, SchoolTeamRoster roster})>(
      context: context,
      builder: (_) => _SchoolTeamEditDialog(
        tournament: widget.tournament,
        mode: widget.mode,
        initialCode: initialCode,
        targetCode: targetCode,
      ),
    );

    if (result != null) {
      SchoolSportsStore.saveRoster(
        category: _storeCat,
        roster: result.roster,
      );
      _syncRosterToTournamentSlot(result.slot, result.roster);
      widget.tournament.applyAutoByes();
      widget.onChanged();
      setState(() {});
    }
  }

  Future<void> _confirmClearTeam(String code) async {
    final roster = SchoolSportsStore.rosterFor(category: _storeCat, teamCode: code);
    final slot = widget.tournament.players.cast<PlayerEntry?>().firstWhere(
          (p) => p?.kura == code,
          orElse: () => null,
        );
    final teamName = roster.schoolName.trim().isNotEmpty
        ? roster.schoolName.trim()
        : (slot?.ad.trim() ?? code);

    final confirmed = await showStudioConfirmDialog(
      context: context,
      icon: Icons.delete_outline_rounded,
      title: 'Takımı Temizle',
      subtitle: '$code • ${widget.tournament.category}',
      message: '"$teamName" ($code) takımını ve kadrosunu silmek istediğinize emin misiniz?',
      cancelLabel: 'Vazgeç',
      confirmLabel: 'Evet, Sil',
      confirmColor: const Color(0xFFDC2626),
      accentColor: const Color(0xFFEF4444),
    );
    if (confirmed == true) {
      _clearTeam(code);
    }
  }

  void _clearTeam(String code) {
    final emptyRoster = SchoolTeamRoster(teamCode: code);
    SchoolSportsStore.saveRoster(
      category: _storeCat,
      roster: emptyRoster,
    );
    _syncRosterToTournamentSlot(code, emptyRoster);
    widget.onChanged();
    setState(() {});
  }

  Future<void> _editIndividualPlayer(PlayerEntry entry) async {
    final oldKey =
        '${entry.ad.trim().toUpperCase()}||${entry.kulup.trim().toUpperCase()}';
    final res = await _showPlayerEntryDialog(
      icon: Icons.person_outline_rounded,
      title: widget.tournament.isDoubles
          ? '${entry.kura} — Çift Sporcu Düzenle'
          : '${entry.kura} — Sporcu Düzenle',
      submitLabel: 'Kaydet',
      submitIcon: Icons.check_circle_rounded,
      initialName: entry.ad,
      initialClub: entry.kulup,
      initialCoach: entry.antrenor,
      allowEmptyClear: true,
    );

    if (res != null) {
      final idx = widget.tournament.players.indexWhere((p) => p.kura == entry.kura);
      if (idx != -1) {
        widget.tournament.players[idx] = PlayerEntry(
          kura: entry.kura,
          ad: res.ad,
          kulup: res.kulup,
          antrenor: res.antrenor,
        );
      }
      final newKey = '${res.ad.toUpperCase()}||${res.kulup.toUpperCase()}';
      if (oldKey != newKey && _savedSeedAssignments.containsKey(oldKey)) {
        final seedVal = _savedSeedAssignments.remove(oldKey)!;
        if (res.ad.isNotEmpty) {
          _savedSeedAssignments[newKey] = seedVal;
        }
      }
      widget.tournament.applyAutoByes();
      widget.onChanged();
      setState(() {});
    }
  }

  Future<void> _editPoolPlayerDialog(int poolIdx) async {
    if (poolIdx < 0 || poolIdx >= _drawPool.length) return;
    final item = _drawPool[poolIdx];
    final oldAd = (item['ad'] ?? '').trim();
    final oldClub = (item['kulup'] ?? '').trim();
    final oldKey = '${oldAd.toUpperCase()}||${oldClub.toUpperCase()}';

    final res = await _showPlayerEntryDialog(
      icon: Icons.person_outline_rounded,
      title: widget.tournament.isDoubles
          ? 'Havuzdaki Çift Sporcuyu Düzenle'
          : 'Havuzdaki Sporcuyu Düzenle',
      submitLabel: 'Kaydet',
      submitIcon: Icons.check_circle_rounded,
      initialName: oldAd,
      initialClub: oldClub,
      initialCoach: (item['antrenor'] ?? '').trim(),
    );

    if (res != null && res.ad.isNotEmpty) {
      _drawPool[poolIdx] = {
        ...item,
        'ad': res.ad,
        'kulup': res.kulup,
        'antrenor': res.antrenor,
      };
      final newKey = '${res.ad.toUpperCase()}||${res.kulup.toUpperCase()}';
      if (oldKey != newKey && _savedSeedAssignments.containsKey(oldKey)) {
        final seedVal = _savedSeedAssignments.remove(oldKey)!;
        _savedSeedAssignments[newKey] = seedVal;
      }
      widget.onChanged();
      setState(() {});
    }
  }

  Future<void> _editPoolTeamDialog(int poolIdx) async {
    if (poolIdx < 0 || poolIdx >= _drawPool.length) return;
    final item = _drawPool[poolIdx];
    final existingCoaches = (item['antrenor'] ?? '')
        .split('/')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final existingPlayers = (item['sporcular'] ?? '')
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final teamCtrl = TextEditingController(text: (item['ad'] ?? '').trim());
    final kulupCtrl = TextEditingController(text: (item['kulup'] ?? '').trim());
    final coach1Ctrl = TextEditingController(
      text: existingCoaches.isNotEmpty ? existingCoaches[0] : '',
    );
    final coach2Ctrl = TextEditingController(
      text: existingCoaches.length > 1 ? existingCoaches[1] : '',
    );
    final playerCtrls = List.generate(
      8,
      (i) => TextEditingController(
        text: i < existingPlayers.length ? existingPlayers[i] : '',
      ),
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StudioDialogFrame(
        icon: Icons.school_rounded,
        title: 'Havuzdaki Takımı Düzenle',
        subtitle: widget.tournament.category,
        maxWidth: 620,
        body: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
                TextField(
                  autocorrect: false,
                  enableSuggestions: false,
                  enableIMEPersonalizedLearning: false,
                  spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                  textCapitalization: TextCapitalization.none,
                  inputFormatters: [TrUpperCaseFormatter()],
                  controller: teamCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Takım / Okul Adı ve İli',
                    prefixIcon: Icon(Icons.account_balance_outlined),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  autocorrect: false,
                  enableSuggestions: false,
                  enableIMEPersonalizedLearning: false,
                  spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                  textCapitalization: TextCapitalization.none,
                  inputFormatters: [TrUpperCaseFormatter()],
                  controller: kulupCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Kulüp / İl',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Takım Sporcuları (En Fazla 8 Sporcu)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 8),
                for (int row = 0; row < 4; row++) ...[
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          autocorrect: false,
                          enableSuggestions: false,
                          enableIMEPersonalizedLearning: false,
                          spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                          textCapitalization: TextCapitalization.none,
                          inputFormatters: [TrUpperCaseFormatter()],
                          controller: playerCtrls[row * 2],
                          decoration: InputDecoration(
                            labelText: '${row * 2 + 1}. Sporcu',
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          autocorrect: false,
                          enableSuggestions: false,
                          enableIMEPersonalizedLearning: false,
                          spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                          textCapitalization: TextCapitalization.none,
                          inputFormatters: [TrUpperCaseFormatter()],
                          controller: playerCtrls[row * 2 + 1],
                          decoration: InputDecoration(
                            labelText: '${row * 2 + 2}. Sporcu',
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 4),
                const Text(
                  'Antrenör / İdareci Bilgileri',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        autocorrect: false,
                        enableSuggestions: false,
                        enableIMEPersonalizedLearning: false,
                        spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                        textCapitalization: TextCapitalization.none,
                        inputFormatters: [TrUpperCaseFormatter()],
                        controller: coach1Ctrl,
                        decoration: const InputDecoration(
                          labelText: '1. Antrenör / İdareci',
                          prefixIcon: Icon(Icons.sports_outlined),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        autocorrect: false,
                        enableSuggestions: false,
                        enableIMEPersonalizedLearning: false,
                        spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                        textCapitalization: TextCapitalization.none,
                        inputFormatters: [TrUpperCaseFormatter()],
                        controller: coach2Ctrl,
                        decoration: const InputDecoration(
                          labelText: '2. Antrenör / İdareci',
                          prefixIcon: Icon(Icons.badge_outlined),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('İptal'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: StudioPalette.emeraldAction,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              final cleanTeam = trUpper(teamCtrl.text.trim());
              if (cleanTeam.isEmpty) return;
              final cleanKulup = trUpper(kulupCtrl.text.trim());
              final combinedCoach = [
                if (coach1Ctrl.text.trim().isNotEmpty) trUpper(coach1Ctrl.text.trim()),
                if (coach2Ctrl.text.trim().isNotEmpty) trUpper(coach2Ctrl.text.trim()),
              ].join(' / ');
              final cleanPlayers = [
                for (final c in playerCtrls)
                  if (c.text.trim().isNotEmpty) trUpper(c.text.trim()),
              ];
              _drawPool[poolIdx] = {
                ...item,
                'ad': cleanTeam,
                'kulup': cleanKulup,
                'antrenor': combinedCoach,
                'sporcular': cleanPlayers.join(', '),
              };
              Navigator.pop(ctx, true);
            },
            icon: const Icon(Icons.check),
            label: const Text('Kaydet'),
          ),
        ],
      ),
    );

    teamCtrl.dispose();
    kulupCtrl.dispose();
    coach1Ctrl.dispose();
    coach2Ctrl.dispose();
    for (final c in playerCtrls) {
      c.dispose();
    }

    if (saved == true) {
      widget.onChanged();
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tournament;
    final cs = Theme.of(context).colorScheme;
    final spec = AppUiTemplates.active;
    final bool isCustom = spec.id != 'classic';
    final filledCount = t.players
        .where((p) => p.ad.trim().isNotEmpty && !t.isBay(p.kura))
        .length;

    final headerContent = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: isCustom
                  ? AppUiTemplates.iconPodDecorationFor(
                      spec,
                      bg: spec.primaryColor.withOpacity(0.14),
                      border: spec.primaryColor.withOpacity(0.45),
                    )
                  : BoxDecoration(
                      color: cs.primary.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: cs.primary.withOpacity(0.4)),
                    ),
              child: Icon(
                _isSchoolMode ? Icons.school_rounded : Icons.groups_rounded,
                size: 20,
                color: isCustom
                    ? spec.primaryColor
                    : (_isSchoolMode ? const Color(0xFF00ACC1) : cs.primary),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _isSchoolMode
                        ? '$_entityPlural — ${t.category}'
                        : '${t.category} • Sporcu Kura Listesi',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isCustom ? spec.textPrimaryColor : null,
                    ),
                  ),
                  Text(
                    _isSchoolMode
                        ? 'Kayıtlı $_entitySingular: $filledCount / ${t.players.length} • Havuzda bekleyen: ${_drawPool.length}'
                        : 'Sporcu Havuzu: ${_allIlPlayers().length} sporcu (Gruplarda: $filledCount • Havuzda: ${_drawPool.length} • Kapasite: ${t.players.length})',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (!_isSchoolMode) ...[
              OutlinedButton.icon(
                onPressed: _openAddToPoolDialog,
                icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                label: const Text('Sporcu Ekle'),
              ),
              const SizedBox(width: 8),
            ],
            OutlinedButton.icon(
              onPressed: _openBulkPasteDialog,
              icon: const Icon(Icons.playlist_add, size: 18),
              label: Text(_isSchoolMode ? 'Takım Ekle' : 'Toplu Sporcu Ekle'),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: _runDraw,
              icon: AnimatedDrawIcon(
                size: 20,
                color: cs.onPrimary,
              ),
              label: const Text('Kura Çek'),
            ),
            if (!_isSchoolMode) ...[
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _openRegulationDialog,
                icon: const Icon(Icons.table_chart_outlined, size: 18),
                label: const Text('Regülasyon'),
              ),
            ],
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: () => CoachPrintService.previewGroupPlayers(context, t),
              icon: const Icon(Icons.print_outlined, size: 18),
              label: const Text('Yazdır'),
            ),
            if (filledCount > 0 || _drawPool.isNotEmpty) ...[
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'Tüm Kuraları Temizle',
                icon: const Icon(Icons.delete_sweep_outlined, color: Colors.redAccent),
                onPressed: _confirmClearAllDrawSlots,
              ),
            ],
            if (filledCount > 0) ...[
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Tüm Grupları Temizle',
                icon: const Icon(Icons.folder_delete_outlined, color: Colors.deepOrange),
                onPressed: _confirmClearAllGroups,
              ),
            ],
          ],
        ),
        if (_drawPool.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Chip(
                avatar: const Icon(Icons.hourglass_top_rounded, size: 16),
                label: Text('${_drawPool.length} kayıt kura bekliyor'),
                onDeleted: _confirmClearPool,
              ),
            ],
          ),
        ],
      ],
    );

    return Column(
      children: [
        // Ust Baslik ve Kura Cekim Kontrol Cubugu
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: isCustom
              ? UiThemeSurfaceCard(
                  spec: spec,
                  padding: const EdgeInsets.all(12),
                  borderColorOverride: spec.primaryColor.withOpacity(0.40),
                  child: headerContent,
                )
              : Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: headerContent,
                  ),
                ),
        ),
        _buildPlayerPoolCard(context, t, cs),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            itemCount: t.groups.length,
            itemBuilder: (ctx, gIdx) {
              final g = t.groups[gIdx];
              final groupSlots = t.players
                  .where((p) => p.kura.startsWith(g))
                  .toList();
              final groupFilled = groupSlots
                  .where((p) => p.ad.trim().isNotEmpty && !t.isBay(p.kura))
                  .length;
              final groupEmpty = groupSlots.length - groupFilled;
              final accent = _isSchoolMode ? const Color(0xFF00ACC1) : cs.primary;

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                clipBehavior: Clip.antiAlias,
                child: ExpansionTile(
                  key: PageStorageKey('players_group_${t.category}_$g'),
                  initiallyExpanded: t.isLeague || t.isDirectKnockout,
                  leading: CircleAvatar(
                    backgroundColor: groupFilled > 0
                        ? accent.withOpacity(0.16)
                        : cs.surfaceContainerHigh,
                    foregroundColor: groupFilled > 0
                        ? accent
                        : cs.onSurfaceVariant,
                    child: Text(
                      t.isDirectKnockout ? t.directKnockoutStage : g,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                    ),
                  ),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          t.isDirectKnockout
                              ? '${t.directKnockoutStageName} Eleme Tablosu (${t.directKnockoutSlotCount} ${_isSchoolMode ? "Takım" : "Sporcu"})'
                              : (t.isLeague ? '$g Grubu (Lig Usulü)' : '$g Grubu'),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                      ),
                      if (groupFilled > 0)
                        IconButton(
                          tooltip: t.isDirectKnockout ? 'Eleme Tablosunu Temizle' : '$g Grubunu Temizle',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                          onPressed: () => _confirmClearSingleGroup(g),
                        ),
                    ],
                  ),
                  subtitle: Text(
                    groupFilled == 0
                        ? 'Boş Grup (0 / ${groupSlots.length})'
                        : '$groupFilled / ${groupSlots.length} Dolu${groupEmpty > 0 ? ' • $groupEmpty Boş' : ' • Tamamlandı'}',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  children: [
                    for (final slot in groupSlots)
                      _buildPlayerSlotItem(ctx, t, cs, slot),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildPlayerPoolCard(
    BuildContext context,
    Tournament t,
    ColorScheme cs,
  ) {
    if (_isSchoolMode) {
      final placedTeams = <({
        String ad,
        String kulup,
        String antrenor,
        String sporcular,
        String? kura,
        bool inPool,
        int? poolIdx,
      })>[];

      for (final p in t.players) {
        final roster = SchoolSportsStore.rosterFor(
          category: _storeCat,
          teamCode: p.kura,
        );
        final schoolTitle = roster.schoolName.trim().isNotEmpty
            ? roster.schoolName.trim()
            : p.ad.trim();
        if (schoolTitle.isEmpty || t.isBay(p.kura)) continue;
        final activePlayers = roster.activePlayers;
        final coachStr = roster.coachName.trim().isNotEmpty
            ? roster.coachName.trim()
            : p.antrenor.trim();
        placedTeams.add((
          ad: schoolTitle,
          kulup: p.kulup.trim(),
          antrenor: coachStr,
          sporcular: activePlayers.join(', '),
          kura: p.kura,
          inPool: false,
          poolIdx: null,
        ));
      }

      final poolOnlyTeams = <({
        String ad,
        String kulup,
        String antrenor,
        String sporcular,
        String? kura,
        bool inPool,
        int? poolIdx,
      })>[];

      for (int i = 0; i < _drawPool.length; i++) {
        final item = _drawPool[i];
        final ad = (item['ad'] ?? '').trim();
        if (ad.isEmpty) continue;
        poolOnlyTeams.add((
          ad: ad,
          kulup: (item['kulup'] ?? '').trim(),
          antrenor: (item['antrenor'] ?? '').trim(),
          sporcular: (item['sporcular'] ?? '').trim(),
          kura: null,
          inPool: true,
          poolIdx: i,
        ));
      }

      final allTeams = [...placedTeams, ...poolOnlyTeams]
        ..sort((a, b) {
          final clubCmp = _clubSortKey(a.kulup.isNotEmpty ? a.kulup : a.ad)
              .compareTo(_clubSortKey(b.kulup.isNotEmpty ? b.kulup : b.ad));
          if (clubCmp != 0) return clubCmp;
          return _trCompare(a.ad, b.ad);
        });
      final queryUp = trUpper(_poolSearchQuery.trim());
      final filteredTeams = queryUp.isEmpty
          ? allTeams
          : allTeams.where((tm) {
              return trUpper(tm.ad).contains(queryUp) ||
                  trUpper(tm.kulup).contains(queryUp) ||
                  trUpper(tm.antrenor).contains(queryUp) ||
                  trUpper(tm.sporcular).contains(queryUp) ||
                  trUpper(tm.kura ?? '').contains(queryUp);
            }).toList();
      final poolOnlyCount = poolOnlyTeams.length;
      final placedCount = placedTeams.length;
      const accent = Color(0xFF00ACC1);

      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: () => setState(() => _showPoolPanel = !_showPoolPanel),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      const Icon(Icons.school_rounded, size: 20, color: accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Takım Havuzu (${allTeams.length} Takım • A–Z Sıralı)',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ),
                      Text(
                        'Gruplarda: $placedCount • Kura Bekleyen: $poolOnlyCount',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if (allTeams.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.redAccent,
                            side: BorderSide(color: Colors.redAccent.withOpacity(0.55)),
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            minimumSize: const Size(0, 30),
                          ),
                          onPressed: _confirmClearPool,
                          icon: const Icon(Icons.cleaning_services_rounded, size: 15),
                          label: const Text(
                            'Havuzu Temizle',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                      const SizedBox(width: 6),
                      Icon(
                        _showPoolPanel
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                      ),
                    ],
                  ),
                ),
              ),
              if (_showPoolPanel) ...[
                const Divider(height: 1),
                if (allTeams.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      'Henüz takım eklenmedi. "Takım Ekle" ile havuza takım ekleyebilirsiniz.',
                      style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                    ),
                  )
                else ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            autocorrect: false,
                            enableSuggestions: false,
                            enableIMEPersonalizedLearning: false,
                            spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                            textCapitalization: TextCapitalization.none,
                            inputFormatters: [TrUpperCaseFormatter()],
                            controller: _poolSearchCtrl,
                            onChanged: (v) => setState(() => _poolSearchQuery = v),
                            decoration: InputDecoration(
                              hintText: 'Takım, okul, sporcu veya antrenör ara...',
                              prefixIcon: const Icon(Icons.search_rounded, size: 18),
                              suffixIcon: _poolSearchQuery.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear_rounded, size: 16),
                                      onPressed: () {
                                        _poolSearchCtrl.clear();
                                        setState(() => _poolSearchQuery = '');
                                      },
                                    )
                                  : null,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            ),
                          ),
                        ),
                        if (queryUp.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text(
                              '${filteredTeams.length} / ${allTeams.length}',
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (filteredTeams.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        '"$_poolSearchQuery" aramasına uygun takım bulunamadı.',
                        style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 265),
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        itemCount: filteredTeams.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 5),
                        itemBuilder: (ctx, idx) {
                          final tm = filteredTeams[idx];
                          final poolIdx = tm.poolIdx ?? -1;

                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: cs.surfaceContainerHighest.withOpacity(0.35),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 28,
                                  child: Text(
                                    '${idx + 1}.',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        tm.ad,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      if (tm.sporcular.isNotEmpty)
                                        Text(
                                          'Sporcular: ${tm.sporcular}',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: cs.onSurfaceVariant,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                    ],
                                  ),
                                ),
                                if (tm.antrenor.isNotEmpty) ...[
                                  const SizedBox(width: 8),
                                  Text(
                                    '(${tm.antrenor})',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: cs.onSurfaceVariant,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                                const SizedBox(width: 8),
                                if (tm.inPool)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: accent.withOpacity(0.14),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Text(
                                      'Havuzda',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF00838F),
                                      ),
                                    ),
                                  )
                                else
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.teal.withOpacity(0.16),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      tm.kura ?? '',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.teal.shade800,
                                      ),
                                    ),
                                  ),
                                const SizedBox(width: 4),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  constraints: const BoxConstraints.tightFor(width: 28, height: 28),
                                  padding: EdgeInsets.zero,
                                  tooltip: 'Takımı Düzenle',
                                  icon: Icon(Icons.edit_outlined, size: 16, color: cs.primary),
                                  onPressed: () {
                                    if (tm.inPool && poolIdx >= 0) {
                                      _editPoolTeamDialog(poolIdx);
                                    } else if (tm.kura != null) {
                                      _openAddOrEditTeamDialog(initialCode: tm.kura);
                                    }
                                  },
                                ),
                                if (tm.inPool && poolIdx >= 0) ...[
                                  const SizedBox(width: 2),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    constraints: const BoxConstraints.tightFor(width: 28, height: 28),
                                    padding: EdgeInsets.zero,
                                    tooltip: 'Havuzdan Çıkar',
                                    icon: const Icon(Icons.close_rounded, size: 16, color: Colors.redAccent),
                                    onPressed: () => _confirmRemovePoolItemAt(poolIdx),
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ],
            ],
          ),
        ),
      );
    }

    final allPlayers = _allIlPlayers();
    final poolOnlyCount = _drawPool.length;
    final placedCount = allPlayers.where((p) => !p.inPool).length;
    final distinctClubs = <String>{
      for (final p in allPlayers)
        if (SmartDrawEngine.normalizeClub(p.kulup).isNotEmpty)
          SmartDrawEngine.normalizeClub(p.kulup),
    };
    final queryUp = trUpper(_poolSearchQuery.trim());
    final filteredPlayers = queryUp.isEmpty
        ? allPlayers
        : allPlayers.where((p) {
            return trUpper(p.ad).contains(queryUp) ||
                trUpper(p.kulup).contains(queryUp) ||
                trUpper(p.antrenor).contains(queryUp) ||
                trUpper(p.kura ?? '').contains(queryUp);
          }).toList();

    // Kulup bazli gruplanmis satir listesi (baslik + sporcu satirlari)
    final groupedRows = <({
      bool isHeader,
      String clubTitle,
      int clubCount,
      bool isNeutralClub,
      int displayNo,
      ({
        String ad,
        String kulup,
        String antrenor,
        String? kura,
        bool inPool,
        int? poolIdx,
      })? player,
    })>[];

    final Map<String, List<({
      String ad,
      String kulup,
      String antrenor,
      String? kura,
      bool inPool,
      int? poolIdx,
    })>> byClub = {};
    for (final p in filteredPlayers) {
      final label = _clubGroupLabel(p.kulup);
      byClub.putIfAbsent(label, () => []).add(p);
    }
    int seq = 0;
    for (final entry in byClub.entries) {
      final isNeutral = entry.key == 'FERDİ / KULÜPSÜZ';
      groupedRows.add((
        isHeader: true,
        clubTitle: entry.key,
        clubCount: entry.value.length,
        isNeutralClub: isNeutral,
        displayNo: 0,
        player: null,
      ));
      for (final p in entry.value) {
        seq++;
        groupedRows.add((
          isHeader: false,
          clubTitle: entry.key,
          clubCount: entry.value.length,
          isNeutralClub: isNeutral,
          displayNo: seq,
          player: p,
        ));
      }
    }

    final explicitGenderMap =
        _isMixedCategory ? TournamentStatsCalculator.readGenderMap(t) : const <String, String>{};

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: () => setState(() => _showPoolPanel = !_showPoolPanel),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    Icon(Icons.people_alt_rounded, size: 20, color: cs.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Sporcu Havuzu (${allPlayers.length} Sporcu • Kulübe Göre Sıralı)',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                    ),
                    Text(
                      'Kulüp: ${distinctClubs.length} • Gruplarda: $placedCount • Kura Bekleyen: $poolOnlyCount',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (allPlayers.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.redAccent,
                          side: BorderSide(color: Colors.redAccent.withOpacity(0.55)),
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          minimumSize: const Size(0, 30),
                        ),
                        onPressed: _confirmClearPool,
                        icon: const Icon(Icons.cleaning_services_rounded, size: 15),
                        label: const Text(
                          'Havuzu Temizle',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                    const SizedBox(width: 6),
                    Icon(
                      _showPoolPanel
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                    ),
                  ],
                ),
              ),
            ),
            if (_showPoolPanel) ...[
              const Divider(height: 1),
              if (allPlayers.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    'Henüz sporcu eklenmedi. "Sporcu Ekle" veya "Toplu Sporcu Ekle" ile havuza sporcu ekleyebilirsiniz.',
                    style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                  ),
                )
              else ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          autocorrect: false,
                          enableSuggestions: false,
                          enableIMEPersonalizedLearning: false,
                          spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                          textCapitalization: TextCapitalization.none,
                          inputFormatters: [TrUpperCaseFormatter()],
                          controller: _poolSearchCtrl,
                          onChanged: (v) => setState(() => _poolSearchQuery = v),
                          decoration: InputDecoration(
                            hintText: 'Kulüp, sporcu, antrenör veya kura kodu (örn. A1) ara...',
                            prefixIcon: const Icon(Icons.search_rounded, size: 18),
                            suffixIcon: _poolSearchQuery.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear_rounded, size: 16),
                                    onPressed: () {
                                      _poolSearchCtrl.clear();
                                      setState(() => _poolSearchQuery = '');
                                    },
                                  )
                                : null,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          ),
                        ),
                      ),
                      if (queryUp.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Chip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            '${filteredPlayers.length} / ${allPlayers.length}',
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (groupedRows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      '"$_poolSearchQuery" aramasına uygun sporcu bulunamadı.',
                      style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 275),
                    child: ListView.builder(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                      itemCount: groupedRows.length,
                      itemBuilder: (ctx, rowIdx) {
                        final row = groupedRows[rowIdx];
                        if (row.isHeader) {
                          return Container(
                            margin: EdgeInsets.only(top: rowIdx == 0 ? 2 : 9, bottom: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: row.isNeutralClub
                                  ? cs.surfaceContainerHighest.withOpacity(0.65)
                                  : cs.primary.withOpacity(0.10),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: row.isNeutralClub
                                    ? cs.outlineVariant.withOpacity(0.6)
                                    : cs.primary.withOpacity(0.26),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  row.isNeutralClub
                                      ? Icons.person_outline_rounded
                                      : Icons.shield_rounded,
                                  size: 15,
                                  color: row.isNeutralClub ? cs.onSurfaceVariant : cs.primary,
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                    row.clubTitle,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.3,
                                      color: row.isNeutralClub ? cs.onSurfaceVariant : cs.primary,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: row.isNeutralClub
                                        ? cs.surface
                                        : cs.primary.withOpacity(0.14),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '${row.clubCount} ${t.isDoubles ? "Çift" : "Sporcu"}',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: row.isNeutralClub ? cs.onSurfaceVariant : cs.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        final p = row.player!;
                        final key =
                            '${p.ad.toUpperCase()}||${p.kulup.toUpperCase()}';
                        final seedVal = _savedSeedAssignments[key];
                        final poolIdx = p.poolIdx ?? -1;

                        String mixedGenderSummary = '';
                        if (_isMixedCategory) {
                          final parts = t.isDoubles ? splitPair(p.ad) : <String>[p.ad];
                          final tags = <String>[];
                          for (final part in parts) {
                            final g = explicitGenderMap[trUpper(part.trim()).replaceAll(RegExp(r'\s+'), ' ')];
                            if (g == 'E') tags.add('E');
                            if (g == 'K') tags.add('K');
                          }
                          if (tags.isNotEmpty) {
                            mixedGenderSummary = tags.join('+');
                          }
                        }

                        return Container(
                          margin: const EdgeInsets.only(bottom: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: cs.surfaceContainerHighest.withOpacity(0.35),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 28,
                                child: Text(
                                  '${row.displayNo}.',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  p.ad,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (p.antrenor.isNotEmpty) ...[
                                const SizedBox(width: 8),
                                Text(
                                  '(${p.antrenor})',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: cs.onSurfaceVariant,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                              const SizedBox(width: 8),
                              if (mixedGenderSummary.isNotEmpty)
                                Container(
                                  margin: const EdgeInsets.only(right: 6),
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.purple.withOpacity(0.14),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: Colors.purple.withOpacity(0.35)),
                                  ),
                                  child: Text(
                                    mixedGenderSummary,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.purple.shade700,
                                    ),
                                  ),
                                ),
                              if (seedVal == 1)
                                Container(
                                  margin: const EdgeInsets.only(right: 6),
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.amber.withOpacity(0.24),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: Colors.amber.shade700),
                                  ),
                                  child: Text(
                                    'Seri 1',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.amber.shade900,
                                    ),
                                  ),
                                )
                              else if (seedVal == 2)
                                Container(
                                  margin: const EdgeInsets.only(right: 6),
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.blueGrey.withOpacity(0.20),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: Colors.blueGrey.shade600),
                                  ),
                                  child: Text(
                                    'Seri 2',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.blueGrey.shade800,
                                    ),
                                  ),
                                ),
                              if (p.inPool)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: cs.primary.withOpacity(0.14),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    'Havuzda',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: cs.primary,
                                    ),
                                  ),
                                )
                              else
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.teal.withOpacity(0.16),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    p.kura ?? '',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.teal.shade800,
                                    ),
                                  ),
                                ),
                              const SizedBox(width: 4),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                constraints: const BoxConstraints.tightFor(width: 28, height: 28),
                                padding: EdgeInsets.zero,
                                tooltip: 'Sporcuyu Düzenle',
                                icon: Icon(Icons.edit_outlined, size: 16, color: cs.primary),
                                onPressed: () {
                                  if (p.inPool && poolIdx >= 0) {
                                    _editPoolPlayerDialog(poolIdx);
                                  } else if (p.kura != null) {
                                    final slot = t.players.cast<PlayerEntry?>().firstWhere(
                                          (e) => e?.kura == p.kura,
                                          orElse: () => null,
                                        );
                                    if (slot != null) {
                                      _editIndividualPlayer(slot);
                                    }
                                  }
                                },
                              ),
                              if (p.inPool && poolIdx >= 0) ...[
                                const SizedBox(width: 2),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  constraints: const BoxConstraints.tightFor(width: 28, height: 28),
                                  padding: EdgeInsets.zero,
                                  tooltip: 'Havuzdan Çıkar',
                                  icon: const Icon(Icons.close_rounded, size: 16, color: Colors.redAccent),
                                  onPressed: () => _confirmRemovePoolItemAt(poolIdx),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPlayerSlotItem(
    BuildContext context,
    Tournament t,
    ColorScheme cs,
    PlayerEntry slot,
  ) {
    if (!_isSchoolMode) {
      final hasName = slot.ad.trim().isNotEmpty;
      final slotKey =
          '${slot.ad.trim().toUpperCase()}||${slot.kulup.trim().toUpperCase()}';
      final assignedSeed = hasName ? _savedSeedAssignments[slotKey] : null;
      final isSeed1 = assignedSeed == 1 ||
          (_savedSeedAssignments.isEmpty && t.useSeeds && hasName && slot.kura == 'A1');
      final isSeed2 = assignedSeed == 2 ||
          (_savedSeedAssignments.isEmpty &&
              t.useSeeds &&
              hasName &&
              slot.kura == (t.nGroups >= 2 ? 'B1' : 'A2'));
      return Card(
        margin: const EdgeInsets.only(top: 6),
        elevation: 0,
        color: cs.surfaceContainerHighest.withOpacity(0.32),
        child: ListTile(
          leading: CircleAvatar(
            child: Text(
              slot.kura,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
            ),
          ),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  hasName ? slot.ad : 'Boş Kura Sırası',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: hasName ? null : cs.onSurfaceVariant,
                  ),
                ),
              ),
              if (isSeed1)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.amber.withOpacity(0.22),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.amber.shade700),
                  ),
                  child: Text(
                    '1. Seri Başı',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.amber.shade900,
                    ),
                  ),
                )
              else if (isSeed2)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.blueGrey.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.blueGrey.shade600),
                  ),
                  child: Text(
                    '2. Seri Başı',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.blueGrey.shade800,
                    ),
                  ),
                ),
            ],
          ),
          subtitle: Text(
            [
              if (slot.kulup.trim().isNotEmpty) 'Kulüp: ${slot.kulup.trim()}',
              if (slot.antrenor.trim().isNotEmpty) 'Antrenör: ${slot.antrenor.trim()}',
            ].join(' • ').isEmpty
                ? 'Düzenlemek için sağdaki kalem simgesine tıklayın'
                : [
                    if (slot.kulup.trim().isNotEmpty) 'Kulüp: ${slot.kulup.trim()}',
                    if (slot.antrenor.trim().isNotEmpty) 'Antrenör: ${slot.antrenor.trim()}',
                  ].join(' • '),
          ),
          trailing: IconButton(
            tooltip: 'Sporcu Düzenle',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _editIndividualPlayer(slot),
          ),
        ),
      );
    }

    if (t.isBay(slot.kura)) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      return Card(
        margin: const EdgeInsets.only(top: 8),
        elevation: 0,
        color: Colors.amber.withOpacity(isDark ? 0.16 : 0.14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: Colors.amber.shade700.withOpacity(0.65)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: Colors.amber.shade700,
                foregroundColor: Colors.white,
                child: Text(
                  slot.kura,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade700,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'BAY',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 11,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Hükmen Geçiş Sırası',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Bu sıradaki eşleşmelerde rakip okul takımı otomatik galip sayılır.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => _openAddOrEditTeamDialog(initialCode: slot.kura),
                icon: const Icon(Icons.person_add_alt_1_outlined, size: 17),
                label: const Text('Takım Ata'),
              ),
            ],
          ),
        ),
      );
    }

    final roster = SchoolSportsStore.rosterFor(
      category: _storeCat,
      teamCode: slot.kura,
    );
    final schoolTitle = roster.schoolName.trim().isNotEmpty
        ? roster.schoolName.trim()
        : slot.ad.trim();
    final activePlayers = roster.activePlayers;
    final coachStr = roster.coachName.trim().isNotEmpty
        ? roster.coachName.trim()
        : slot.antrenor.trim();
    final hasTeam = schoolTitle.isNotEmpty;

    return Card(
      margin: const EdgeInsets.only(top: 8),
      elevation: 0,
      color: cs.surfaceContainerHighest.withOpacity(0.32),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: hasTeam
                  ? const Color(0xFF00ACC1).withOpacity(0.16)
                  : cs.surfaceContainerHigh,
              foregroundColor: hasTeam
                  ? const Color(0xFF00838F)
                  : cs.onSurfaceVariant,
              child: Text(
                slot.kura,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hasTeam ? schoolTitle : 'Okul Takımı Tanımlanmadı (${slot.kura})',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: hasTeam ? null : cs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Sporcular (${activePlayers.length}/8): ${activePlayers.isEmpty ? 'Henüz eklenmedi' : activePlayers.join(', ')}',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  if (coachStr.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Antrenör / İdareci: $coachStr',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: cs.primary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => _openAddOrEditTeamDialog(initialCode: slot.kura),
              icon: Icon(
                hasTeam ? Icons.edit_outlined : Icons.person_add_alt_1_outlined,
                size: 18,
              ),
              label: Text(hasTeam ? 'Düzenle' : 'Takım / Kadro Gir'),
            ),
            if (hasTeam) ...[
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'Takımı Temizle',
                icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                onPressed: () => _confirmClearTeam(slot.kura),
              ),
            ],
          ],
        ),
      ),
    );
  }
}


class _SchoolTeamEditDialog extends StatefulWidget {
  final Tournament tournament;
  final TournamentMode mode;
  final String? initialCode;
  final String targetCode;

  const _SchoolTeamEditDialog({
    required this.tournament,
    required this.mode,
    required this.initialCode,
    required this.targetCode,
  });

  @override
  State<_SchoolTeamEditDialog> createState() => _SchoolTeamEditDialogState();
}

class _SchoolTeamEditDialogState extends State<_SchoolTeamEditDialog> {
  late String _selectedSlot;
  late final TextEditingController _schoolCtrl;
  late final FocusNode _schoolFocus;
  late final List<TextEditingController> _playerCtrls;
  late final List<FocusNode> _playerFocuses;
  late final List<TextEditingController> _coachCtrls;
  late final List<FocusNode> _coachFocuses;
  late final List<String> _playerGenders; // '', 'K', 'E' (Karma Takim icin)

  bool get _isMixedTeam =>
      trUpper(widget.tournament.category).contains('KARMA');

  @override
  void initState() {
    super.initState();
    _selectedSlot = widget.targetCode;
    _schoolCtrl = TextEditingController();
    _schoolFocus = FocusNode();
    _playerCtrls = List.generate(8, (_) => TextEditingController());
    _playerFocuses = List.generate(8, (_) => FocusNode());
    _coachCtrls = List.generate(2, (_) => TextEditingController());
    _coachFocuses = List.generate(2, (_) => FocusNode());
    _playerGenders = List.filled(8, '');
    _loadSlot(_selectedSlot, notify: false);
  }

  void _loadSlot(String nextCode, {bool notify = true}) {
    final r = SchoolSportsStore.rosterFor(
      category: widget.mode.storeKey(widget.tournament.category),
      teamCode: nextCode,
    );
    final sl = widget.tournament.players.cast<PlayerEntry?>().firstWhere(
          (p) => p?.kura == nextCode,
          orElse: () => null,
        );
    final genderMap = TournamentStatsCalculator.readGenderMap(widget.tournament);

    void applyValues() {
      _selectedSlot = nextCode;
      _schoolCtrl.text = r.schoolName.trim().isNotEmpty ? r.schoolName : (sl?.ad ?? '');
      for (int i = 0; i < 8; i++) {
        final name = i < r.players.length ? r.players[i] : '';
        _playerCtrls[i].text = name;
        final key = trUpper(name.trim()).replaceAll(RegExp(r'\s+'), ' ');
        _playerGenders[i] = genderMap[key] ?? '';
      }
      for (int i = 0; i < 2; i++) {
        _coachCtrls[i].text = i < r.coaches.length
            ? r.coaches[i]
            : (i == 0 ? (sl?.antrenor ?? '') : '');
      }
    }

    if (notify) {
      setState(applyValues);
    } else {
      applyValues();
    }
  }

  bool _submitting = false;

  void _submit({bool defer = false}) {
    if (_submitting) return;
    _submitting = true;
    final roster = SchoolTeamRoster(
      teamCode: _selectedSlot,
      schoolName: trUpper(_schoolCtrl.text.trim()),
      players: [for (final c in _playerCtrls) trUpper(c.text.trim())],
      coaches: [for (final c in _coachCtrls) trUpper(c.text.trim())],
    );
    if (_isMixedTeam) {
      for (int i = 0; i < 8; i++) {
        final clean = trUpper(_playerCtrls[i].text.trim());
        final g = _playerGenders[i];
        if (clean.isNotEmpty && (g == 'E' || g == 'K')) {
          TournamentStatsCalculator.setAthleteGender(
            tournaments: [widget.tournament],
            athleteName: clean,
            gender: g,
          );
        }
      }
    }
    void doPop() {
      if (mounted) {
        Navigator.of(context).pop((slot: _selectedSlot, roster: roster));
      }
    }
    if (defer) {
      WidgetsBinding.instance.addPostFrameCallback((_) => doPop());
    } else {
      doPop();
    }
  }

  @override
  void dispose() {
    _schoolCtrl.dispose();
    _schoolFocus.dispose();
    for (final c in _playerCtrls) {
      c.dispose();
    }
    for (final f in _playerFocuses) {
      f.dispose();
    }
    for (final c in _coachCtrls) {
      c.dispose();
    }
    for (final f in _coachFocuses) {
      f.dispose();
    }
    super.dispose();
  }

  Widget _buildMiniGenderToggle(int index) {
    final g = _playerGenders[index];
    final isFemale = g == 'K';
    final isMale = g == 'E';
    final color = isFemale
        ? const Color(0xFFDB2777)
        : (isMale ? const Color(0xFF2563EB) : Colors.blueGrey);
    final label = isFemale ? 'Kız' : (isMale ? 'Erk' : 'K/E');
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () {
          setState(() {
            if (_playerGenders[index] == 'K') {
              _playerGenders[index] = 'E';
            } else if (_playerGenders[index] == 'E') {
              _playerGenders[index] = 'K';
            } else {
              _playerGenders[index] = 'K';
            }
          });
        },
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: (isFemale || isMale) ? color : color.withOpacity(0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: (isFemale || isMale) ? Colors.white : color,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StudioDialogFrame(
      icon: Icons.school_rounded,
      title: widget.initialCode == null
          ? 'Takım Ekle'
          : '$_selectedSlot — Takım ve Kadro',
      subtitle: '${widget.tournament.category} • En fazla 8 sporcu ve 2 antrenör',
      maxWidth: 640,
      body: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              value: _selectedSlot,
              decoration: const InputDecoration(
                labelText: 'Kura / Grup Sırası',
                isDense: true,
              ),
              items: [
                for (final p in widget.tournament.players)
                  DropdownMenuItem<String>(
                    value: p.kura,
                    child: Text(
                      p.ad.trim().isEmpty
                          ? '${p.kura} (Boş)'
                          : '${p.kura} — ${p.ad.trim()}',
                    ),
                  ),
              ],
              onChanged: (v) {
                if (v != null) _loadSlot(v);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              autocorrect: false,
              enableSuggestions: false,
              enableIMEPersonalizedLearning: false,
              spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
              textCapitalization: TextCapitalization.none,
              inputFormatters: [TrUpperCaseFormatter()],
              controller: _schoolCtrl,
              focusNode: _schoolFocus,
              autofocus: true,
              textInputAction: TextInputAction.next,
              onSubmitted: (_) => _playerFocuses[0].requestFocus(),
              decoration: const InputDecoration(
                labelText: 'Takım / Okul Adı ve İli (örn. TOPHANE MTAL)',
                prefixIcon: Icon(Icons.account_balance_outlined),
                isDense: true,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Takım Sporcuları (En Fazla 8 Sporcu)',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
            ),
            const SizedBox(height: 8),
            for (int row = 0; row < 4; row++) ...[
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      autocorrect: false,
                      enableSuggestions: false,
                      enableIMEPersonalizedLearning: false,
                      spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                      textCapitalization: TextCapitalization.none,
                      inputFormatters: [TrUpperCaseFormatter()],
                      controller: _playerCtrls[row * 2],
                      focusNode: _playerFocuses[row * 2],
                      textInputAction: TextInputAction.next,
                      onSubmitted: (_) => _playerFocuses[row * 2 + 1].requestFocus(),
                      decoration: InputDecoration(
                        labelText: '${row * 2 + 1}. Sporcu',
                        isDense: true,
                        suffixIcon: _isMixedTeam
                            ? _buildMiniGenderToggle(row * 2)
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      autocorrect: false,
                      enableSuggestions: false,
                      enableIMEPersonalizedLearning: false,
                      spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                      textCapitalization: TextCapitalization.none,
                      inputFormatters: [TrUpperCaseFormatter()],
                      controller: _playerCtrls[row * 2 + 1],
                      focusNode: _playerFocuses[row * 2 + 1],
                      textInputAction: TextInputAction.next,
                      onSubmitted: (_) {
                        final nextIdx = row * 2 + 2;
                        if (nextIdx < 8) {
                          _playerFocuses[nextIdx].requestFocus();
                        } else {
                          _coachFocuses[0].requestFocus();
                        }
                      },
                      decoration: InputDecoration(
                        labelText: '${row * 2 + 2}. Sporcu',
                        isDense: true,
                        suffixIcon: _isMixedTeam
                            ? _buildMiniGenderToggle(row * 2 + 1)
                            : null,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 4),
            const Text(
              'Antrenör / İdareci Bilgileri',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    autocorrect: false,
                    enableSuggestions: false,
                    enableIMEPersonalizedLearning: false,
                    spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                    textCapitalization: TextCapitalization.none,
                    inputFormatters: [TrUpperCaseFormatter()],
                    controller: _coachCtrls[0],
                    focusNode: _coachFocuses[0],
                    textInputAction: TextInputAction.next,
                    onSubmitted: (_) => _coachFocuses[1].requestFocus(),
                    decoration: const InputDecoration(
                      labelText: '1. Antrenör / İdareci',
                      prefixIcon: Icon(Icons.sports_outlined),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    autocorrect: false,
                    enableSuggestions: false,
                    enableIMEPersonalizedLearning: false,
                    spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                    textCapitalization: TextCapitalization.none,
                    inputFormatters: [TrUpperCaseFormatter()],
                    controller: _coachCtrls[1],
                    focusNode: _coachFocuses[1],
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(defer: true),
                    decoration: const InputDecoration(
                      labelText: '2. Antrenör / İdareci',
                      prefixIcon: Icon(Icons.badge_outlined),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('İptal'),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: StudioPalette.emeraldAction,
            foregroundColor: Colors.white,
          ),
          onPressed: _submit,
          icon: const Icon(Icons.check_circle_rounded, size: 18),
          label: const Text(
            'Takımı Kaydet',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}

class _PlayerEntryDialog extends StatefulWidget {
  final Tournament tournament;
  final bool isSchoolMode;
  final String orgLabel;
  final IconData icon;
  final String title;
  final String submitLabel;
  final IconData submitIcon;
  final String initialName;
  final String initialClub;
  final String initialCoach;
  final bool allowEmptyClear;

  const _PlayerEntryDialog({
    required this.tournament,
    required this.isSchoolMode,
    required this.orgLabel,
    required this.icon,
    required this.title,
    required this.submitLabel,
    required this.submitIcon,
    required this.initialName,
    required this.initialClub,
    required this.initialCoach,
    required this.allowEmptyClear,
  });

  @override
  State<_PlayerEntryDialog> createState() => _PlayerEntryDialogState();
}

class _PlayerEntryDialogState extends State<_PlayerEntryDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _p1Ctrl;
  late final TextEditingController _p2Ctrl;
  late final TextEditingController _clubCtrl;
  late final TextEditingController _coachCtrl;

  late final FocusNode _nameFocus;
  late final FocusNode _p1Focus;
  late final FocusNode _p2Focus;
  late final FocusNode _clubFocus;
  late final FocusNode _coachFocus;

  String? _errorMsg;

  bool get _isDoublesEntry =>
      !widget.isSchoolMode && widget.tournament.isDoubles;
  bool get _isMixed =>
      _isDoublesEntry && trUpper(widget.tournament.category).contains('KARIŞIK');
  bool get _isFemaleDbl =>
      _isDoublesEntry &&
      !_isMixed &&
      trUpper(widget.tournament.category).contains('KIZ');

  @override
  void initState() {
    super.initState();
    String initP1 = '';
    String initP2 = '';
    if (_isDoublesEntry) {
      final parts = splitPair(widget.initialName);
      initP1 = parts.isNotEmpty ? parts[0].trim() : '';
      initP2 = parts.length > 1 ? parts[1].trim() : '';
      if (_isMixed && initP1.isNotEmpty && initP2.isNotEmpty) {
        final gMap = TournamentStatsCalculator.readGenderMap(widget.tournament);
        final g1 = gMap[trUpper(initP1).replaceAll(RegExp(r'\s+'), ' ')];
        final g2 = gMap[trUpper(initP2).replaceAll(RegExp(r'\s+'), ' ')];
        if (g1 == 'E' && g2 != 'E') {
          final tmp = initP1;
          initP1 = initP2;
          initP2 = tmp;
        }
      }
    }

    _nameCtrl = TextEditingController(text: widget.initialName);
    _p1Ctrl = TextEditingController(text: initP1);
    _p2Ctrl = TextEditingController(text: initP2);
    _clubCtrl = TextEditingController(text: widget.initialClub);
    _coachCtrl = TextEditingController(text: widget.initialCoach);

    _nameFocus = FocusNode();
    _p1Focus = FocusNode();
    _p2Focus = FocusNode();
    _clubFocus = FocusNode();
    _coachFocus = FocusNode();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _p1Ctrl.dispose();
    _p2Ctrl.dispose();
    _clubCtrl.dispose();
    _coachCtrl.dispose();
    _nameFocus.dispose();
    _p1Focus.dispose();
    _p2Focus.dispose();
    _clubFocus.dispose();
    _coachFocus.dispose();
    super.dispose();
  }

  void _trySubmit() {
    final cleanClub = trUpper(_clubCtrl.text.trim());
    final cleanCoach = trUpper(_coachCtrl.text.trim());
    final leftLabel = _isMixed
        ? 'Kız Sporcu'
        : (_isFemaleDbl ? '1. Sporcu (Kız)' : '1. Sporcu (Erkek)');
    final rightLabel = _isMixed
        ? 'Erkek Sporcu'
        : (_isFemaleDbl ? '2. Sporcu (Kız)' : '2. Sporcu (Erkek)');

    if (_isDoublesEntry) {
      final p1 = trUpper(_p1Ctrl.text.trim());
      final p2 = trUpper(_p2Ctrl.text.trim());
      if (p1.isEmpty && p2.isEmpty) {
        if (widget.allowEmptyClear) {
          Navigator.pop(context, (ad: '', kulup: cleanClub, antrenor: cleanCoach));
          return;
        }
        setState(() => _errorMsg = 'Lütfen çiftin her iki sporcusunu da girin.');
        _p1Focus.requestFocus();
        return;
      }
      if (p1.isEmpty) {
        setState(() => _errorMsg = '$leftLabel alanı boş bırakılamaz!');
        _p1Focus.requestFocus();
        return;
      }
      if (p2.isEmpty) {
        setState(() => _errorMsg = '$rightLabel alanı boş bırakılamaz! 2. sporcuyu unutmayın.');
        _p2Focus.requestFocus();
        return;
      }
      if (_isMixed) {
        TournamentStatsCalculator.setAthleteGender(
          tournaments: [widget.tournament],
          athleteName: p1,
          gender: 'K',
        );
        TournamentStatsCalculator.setAthleteGender(
          tournaments: [widget.tournament],
          athleteName: p2,
          gender: 'E',
        );
      }
      Navigator.pop(
        context,
        (ad: '$p1 - $p2', kulup: cleanClub, antrenor: cleanCoach),
      );
      return;
    }

    final ad = trUpper(_nameCtrl.text.trim());
    if (ad.isEmpty && !widget.allowEmptyClear) {
      setState(() => _errorMsg = 'Lütfen sporcu adını girin.');
      _nameFocus.requestFocus();
      return;
    }
    Navigator.pop(
      context,
      (ad: ad, kulup: cleanClub, antrenor: cleanCoach),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final String leftLabel = _isMixed
        ? 'Kız Sporcu'
        : (_isFemaleDbl ? '1. Sporcu (Kız)' : '1. Sporcu (Erkek)');
    final String rightLabel = _isMixed
        ? 'Erkek Sporcu'
        : (_isFemaleDbl ? '2. Sporcu (Kız)' : '2. Sporcu (Erkek)');
    final IconData leftIcon =
        (_isMixed || _isFemaleDbl) ? Icons.face_3_rounded : Icons.face_rounded;
    final IconData rightIcon =
        _isFemaleDbl ? Icons.face_3_rounded : Icons.face_rounded;
    final Color leftColor = (_isMixed || _isFemaleDbl)
        ? const Color(0xFFDB2777)
        : const Color(0xFF2563EB);
    final Color rightColor =
        _isFemaleDbl ? const Color(0xFFDB2777) : const Color(0xFF2563EB);

    return StudioDialogFrame(
      icon: widget.icon,
      title: widget.title,
      subtitle: widget.tournament.category,
      maxWidth: _isDoublesEntry ? 600 : 500,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_isDoublesEntry) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    autocorrect: false,
                    enableSuggestions: false,
                    enableIMEPersonalizedLearning: false,
                    spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                    textCapitalization: TextCapitalization.none,
                    inputFormatters: [TrUpperCaseFormatter()],
                    controller: _p1Ctrl,
                    focusNode: _p1Focus,
                    autofocus: true,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) {
                      if (_errorMsg != null) setState(() => _errorMsg = null);
                    },
                    onSubmitted: (_) => _p2Focus.requestFocus(),
                    decoration: InputDecoration(
                      labelText: leftLabel,
                      prefixIcon: Icon(leftIcon, size: 19, color: leftColor),
                      isDense: true,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                  child: Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: cs.primary.withOpacity(0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '+',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                        color: cs.primary,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: TextField(
                    autocorrect: false,
                    enableSuggestions: false,
                    enableIMEPersonalizedLearning: false,
                    spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                    textCapitalization: TextCapitalization.none,
                    inputFormatters: [TrUpperCaseFormatter()],
                    controller: _p2Ctrl,
                    focusNode: _p2Focus,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) {
                      if (_errorMsg != null) setState(() => _errorMsg = null);
                    },
                    onSubmitted: (_) => _clubFocus.requestFocus(),
                    decoration: InputDecoration(
                      labelText: rightLabel,
                      prefixIcon: Icon(rightIcon, size: 19, color: rightColor),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
          ] else ...[
            TextField(
              autocorrect: false,
              enableSuggestions: false,
              enableIMEPersonalizedLearning: false,
              spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
              textCapitalization: TextCapitalization.none,
              inputFormatters: [TrUpperCaseFormatter()],
              controller: _nameCtrl,
              focusNode: _nameFocus,
              autofocus: true,
              textInputAction: TextInputAction.next,
              onChanged: (_) {
                if (_errorMsg != null) setState(() => _errorMsg = null);
              },
              onSubmitted: (_) => _clubFocus.requestFocus(),
              decoration: InputDecoration(
                labelText: widget.isSchoolMode
                    ? 'Okul / Takım Adı (örn. TOPHANE MTAL)'
                    : 'Sporcu Adı Soyadı',
                prefixIcon: Icon(
                  widget.isSchoolMode
                      ? Icons.account_balance_outlined
                      : Icons.person_outline_rounded,
                  size: 19,
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          TextField(
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
            textCapitalization: TextCapitalization.none,
            inputFormatters: [TrUpperCaseFormatter()],
            controller: _clubCtrl,
            focusNode: _clubFocus,
            textInputAction: TextInputAction.next,
            onSubmitted: (_) => _coachFocus.requestFocus(),
            decoration: InputDecoration(
              labelText: widget.orgLabel,
              prefixIcon: const Icon(Icons.shield_outlined, size: 19),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
            textCapitalization: TextCapitalization.none,
            inputFormatters: [TrUpperCaseFormatter()],
            controller: _coachCtrl,
            focusNode: _coachFocus,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _trySubmit(),
            decoration: InputDecoration(
              labelText: widget.isSchoolMode ? 'Antrenör / İdareci' : 'Antrenör',
              prefixIcon: const Icon(Icons.sports_outlined, size: 19),
            ),
          ),
          if (_isMixed) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: cs.primaryContainer.withOpacity(0.24),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: cs.primary.withOpacity(0.28)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.face_3_rounded, size: 16, color: Color(0xFFDB2777)),
                  SizedBox(width: 4),
                  Icon(Icons.face_rounded, size: 16, color: Color(0xFF2563EB)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Sol kutu Kız, sağ kutu Erkek sporcu olarak canlı istatistiğe otomatik işlenir. Enter ile hücreler arası hızlıca geçebilirsiniz.',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            const SizedBox(height: 6),
            Text(
              'İpucu: Enter tuşu ile sonraki alana geçebilir, son alanda Enter ile kaydedebilirsiniz.',
              style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
            ),
          ],
          if (_errorMsg != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.10),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: Colors.redAccent.withOpacity(0.55)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline_rounded, size: 16, color: Colors.redAccent),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      _errorMsg!,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.redAccent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('İptal'),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: StudioPalette.emeraldAction,
            foregroundColor: Colors.white,
          ),
          onPressed: _trySubmit,
          icon: Icon(widget.submitIcon, size: 18),
          label: Text(widget.submitLabel),
        ),
      ],
    );
  }
}

class _BulkDoublesPasteDialog extends StatefulWidget {
  final Tournament tournament;

  const _BulkDoublesPasteDialog({required this.tournament});

  @override
  State<_BulkDoublesPasteDialog> createState() =>
      _BulkDoublesPasteDialogState();
}

class _BulkDoublesPasteDialogState extends State<_BulkDoublesPasteDialog> {
  final _clubCtrl = TextEditingController();
  final _coachCtrl = TextEditingController();
  final _clubFocus = FocusNode();
  final _coachFocus = FocusNode();
  final _scrollCtrl = ScrollController();

  final _pairRows = <({
    TextEditingController leftCtrl,
    TextEditingController rightCtrl,
    FocusNode leftFocus,
    FocusNode rightFocus,
  })>[];

  String? _validationError;

  bool get _isMixed =>
      trUpper(widget.tournament.category).contains('KARIŞIK');
  bool get _isFemaleDbl =>
      !_isMixed && trUpper(widget.tournament.category).contains('KIZ');

  String get _leftHeader => _isMixed
      ? 'Kız Sporcu'
      : (_isFemaleDbl ? '1. Sporcu (Kız)' : '1. Sporcu (Erkek)');
  String get _rightHeader => _isMixed
      ? 'Erkek Sporcu'
      : (_isFemaleDbl ? '2. Sporcu (Kız)' : '2. Sporcu (Erkek)');

  @override
  void initState() {
    super.initState();
    for (int i = 0; i < 4; i++) {
      _appendRow();
    }
  }

  void _appendRow() {
    _pairRows.add((
      leftCtrl: TextEditingController(),
      rightCtrl: TextEditingController(),
      leftFocus: FocusNode(),
      rightFocus: FocusNode(),
    ));
  }

  void _addAndFocusNextRow() {
    setState(_appendRow);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_pairRows.isNotEmpty) {
        _pairRows.last.leftFocus.requestFocus();
      }
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _clubCtrl.dispose();
    _coachCtrl.dispose();
    _clubFocus.dispose();
    _coachFocus.dispose();
    _scrollCtrl.dispose();
    for (final r in _pairRows) {
      r.leftCtrl.dispose();
      r.rightCtrl.dispose();
      r.leftFocus.dispose();
      r.rightFocus.dispose();
    }
    super.dispose();
  }

  int _countCompletePairs() {
    int c = 0;
    for (final r in _pairRows) {
      if (r.leftCtrl.text.trim().isNotEmpty &&
          r.rightCtrl.text.trim().isNotEmpty) {
        c++;
      }
    }
    return c;
  }

  void _submit() {
    for (int i = 0; i < _pairRows.length; i++) {
      final l = trUpper(_pairRows[i].leftCtrl.text.trim());
      final r = trUpper(_pairRows[i].rightCtrl.text.trim());
      if (l.isNotEmpty && r.isEmpty) {
        setState(() {
          _validationError =
              '${i + 1}. satırda $_rightHeader eksik! Lütfen 2. sporcuyu da girin.';
        });
        _pairRows[i].rightFocus.requestFocus();
        return;
      }
      if (l.isEmpty && r.isNotEmpty) {
        setState(() {
          _validationError =
              '${i + 1}. satırda $_leftHeader eksik! Lütfen 1. sporcuyu da girin.';
        });
        _pairRows[i].leftFocus.requestFocus();
        return;
      }
    }

    final sharedClub = trUpper(_clubCtrl.text.trim());
    final sharedCoach = trUpper(_coachCtrl.text.trim());
    final out = <Map<String, String>>[];
    for (final row in _pairRows) {
      final l = trUpper(row.leftCtrl.text.trim());
      final r = trUpper(row.rightCtrl.text.trim());
      if (l.isEmpty || r.isEmpty) continue;
      out.add({
        'ad': '$l - $r',
        'kulup': sharedClub,
        'antrenor': sharedCoach,
      });
      if (_isMixed) {
        TournamentStatsCalculator.setAthleteGender(
          tournaments: [widget.tournament],
          athleteName: l,
          gender: 'K',
        );
        TournamentStatsCalculator.setAthleteGender(
          tournaments: [widget.tournament],
          athleteName: r,
          gender: 'E',
        );
      }
    }

    if (out.isEmpty) {
      setState(() {
        _validationError = 'En az 1 tam çift (2 sporcu) girmelisiniz.';
      });
      if (_pairRows.isNotEmpty) {
        _pairRows.first.leftFocus.requestFocus();
      }
      return;
    }

    Navigator.pop(context, out);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final IconData leftIcon =
        (_isMixed || _isFemaleDbl) ? Icons.face_3_rounded : Icons.face_rounded;
    final IconData rightIcon =
        _isFemaleDbl ? Icons.face_3_rounded : Icons.face_rounded;
    final Color leftColor = (_isMixed || _isFemaleDbl)
        ? const Color(0xFFDB2777)
        : const Color(0xFF2563EB);
    final Color rightColor =
        _isFemaleDbl ? const Color(0xFFDB2777) : const Color(0xFF2563EB);
    final completeCount = _countCompletePairs();

    return StudioDialogFrame(
      icon: Icons.playlist_add_rounded,
      title: 'Toplu Çift Sporcu Aktar (Kulüp Bazlı)',
      subtitle: '${widget.tournament.category} • Yan Yana Çift Girişi',
      maxWidth: 700,
      maxHeight: 620,
      headerTrailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.14),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: StudioPalette.heroBorderAccent.withOpacity(0.55),
          ),
        ),
        child: Text(
          '$completeCount çift',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  autocorrect: false,
                  enableSuggestions: false,
                  enableIMEPersonalizedLearning: false,
                  spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                  textCapitalization: TextCapitalization.none,
                  inputFormatters: [TrUpperCaseFormatter()],
                  controller: _clubCtrl,
                  focusNode: _clubFocus,
                  autofocus: true,
                  textInputAction: TextInputAction.next,
                  onSubmitted: (_) => _coachFocus.requestFocus(),
                  decoration: const InputDecoration(
                    labelText: 'Kulüp / İl',
                    hintText: 'Örn: NİLÜFER BELEDİYESPOR',
                    prefixIcon: Icon(Icons.shield_outlined, size: 18),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  autocorrect: false,
                  enableSuggestions: false,
                  enableIMEPersonalizedLearning: false,
                  spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                  textCapitalization: TextCapitalization.none,
                  inputFormatters: [TrUpperCaseFormatter()],
                  controller: _coachCtrl,
                  focusNode: _coachFocus,
                  textInputAction: TextInputAction.next,
                  onSubmitted: (_) {
                    if (_pairRows.isNotEmpty) {
                      _pairRows.first.leftFocus.requestFocus();
                    }
                  },
                  decoration: const InputDecoration(
                    labelText: 'Antrenör',
                    hintText: 'Örn: MEHMET KAYA',
                    prefixIcon: Icon(Icons.sports_outlined, size: 18),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: cs.primaryContainer.withOpacity(0.28),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: cs.primary.withOpacity(0.24)),
            ),
            child: Row(
              children: [
                const SizedBox(
                  width: 28,
                  child: Text(
                    '#',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
                  ),
                ),
                Expanded(
                  child: Row(
                    children: [
                      Icon(leftIcon, size: 16, color: leftColor),
                      const SizedBox(width: 5),
                      Text(
                        _leftHeader,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          color: leftColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: Row(
                    children: [
                      Icon(rightIcon, size: 16, color: rightColor),
                      const SizedBox(width: 5),
                      Text(
                        _rightHeader,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          color: rightColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 30),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Flexible(
            child: ListView.separated(
              controller: _scrollCtrl,
              shrinkWrap: true,
              itemCount: _pairRows.length,
              separatorBuilder: (_, __) => const SizedBox(height: 7),
              itemBuilder: (_, idx) {
                final row = _pairRows[idx];
                final lEmpty = row.leftCtrl.text.trim().isEmpty;
                final rEmpty = row.rightCtrl.text.trim().isEmpty;
                final missingLeft = lEmpty && !rEmpty;
                final missingRight = !lEmpty && rEmpty;

                return Row(
                  children: [
                    SizedBox(
                      width: 28,
                      child: Text(
                        '${idx + 1}.',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        autocorrect: false,
                        enableSuggestions: false,
                        enableIMEPersonalizedLearning: false,
                        spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                        textCapitalization: TextCapitalization.none,
                        inputFormatters: [TrUpperCaseFormatter()],
                        controller: row.leftCtrl,
                        focusNode: row.leftFocus,
                        textInputAction: TextInputAction.next,
                        onChanged: (_) => setState(() => _validationError = null),
                        onSubmitted: (_) => row.rightFocus.requestFocus(),
                        decoration: InputDecoration(
                          hintText: _leftHeader,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                          enabledBorder: missingLeft
                              ? OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: const BorderSide(
                                    color: Colors.amber,
                                    width: 1.6,
                                  ),
                                )
                              : null,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        '+',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                          color: cs.primary,
                        ),
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        autocorrect: false,
                        enableSuggestions: false,
                        enableIMEPersonalizedLearning: false,
                        spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                        textCapitalization: TextCapitalization.none,
                        inputFormatters: [TrUpperCaseFormatter()],
                        controller: row.rightCtrl,
                        focusNode: row.rightFocus,
                        textInputAction: TextInputAction.next,
                        onChanged: (_) => setState(() => _validationError = null),
                        onSubmitted: (_) {
                          if (idx + 1 < _pairRows.length) {
                            _pairRows[idx + 1].leftFocus.requestFocus();
                          } else {
                            _addAndFocusNextRow();
                          }
                        },
                        decoration: InputDecoration(
                          hintText: _rightHeader,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                          enabledBorder: missingRight
                              ? OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: const BorderSide(
                                    color: Colors.amber,
                                    width: 1.6,
                                  ),
                                )
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    SizedBox(
                      width: 28,
                      height: 28,
                      child: _pairRows.length > 1
                          ? IconButton(
                              padding: EdgeInsets.zero,
                              visualDensity: VisualDensity.compact,
                              tooltip: 'Satırı Sil',
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: Colors.redAccent,
                              ),
                              onPressed: () {
                                setState(() {
                                  final removed = _pairRows.removeAt(idx);
                                  removed.leftCtrl.dispose();
                                  removed.rightCtrl.dispose();
                                  removed.leftFocus.dispose();
                                  removed.rightFocus.dispose();
                                  _validationError = null;
                                });
                              },
                            )
                          : null,
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              TextButton.icon(
                onPressed: _addAndFocusNextRow,
                icon: const Icon(Icons.add_circle_outline_rounded, size: 17),
                label: const Text(
                  'Yeni Çift Satırı Ekle',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const Spacer(),
              Flexible(
                child: Text(
                  _isMixed
                      ? 'Enter: Sonraki kutu / yeni satır • Sol: Kız, Sağ: Erkek otomatik kaydedilir'
                      : 'Enter tuşuyla sağdaki sporcuya ve alt satıra otomatik geçilir',
                  style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (_validationError != null) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.10),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: Colors.redAccent.withOpacity(0.55)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    size: 16,
                    color: Colors.redAccent,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      _validationError!,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.redAccent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('İptal'),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: StudioPalette.emeraldAction,
            foregroundColor: Colors.white,
          ),
          onPressed: _submit,
          icon: const Icon(Icons.playlist_add),
          label: const Text('Havuza Aktar'),
        ),
      ],
    );
  }
}

class _BulkSinglesPasteDialog extends StatefulWidget {
  final String category;

  const _BulkSinglesPasteDialog({required this.category});

  @override
  State<_BulkSinglesPasteDialog> createState() =>
      _BulkSinglesPasteDialogState();
}

class _BulkSinglesPasteDialogState extends State<_BulkSinglesPasteDialog> {
  final _clubCtrl = TextEditingController();
  final _coachCtrl = TextEditingController();
  late final TextEditingController _bulkCtrl;
  final _clubFocus = FocusNode();
  final _coachFocus = FocusNode();
  final _bulkFocus = FocusNode();
  bool _isFormatting = false;

  @override
  void initState() {
    super.initState();
    _bulkCtrl = TextEditingController(text: '1. ');
    _bulkCtrl.selection = const TextSelection.collapsed(offset: 3);
  }

  @override
  void dispose() {
    _clubCtrl.dispose();
    _coachCtrl.dispose();
    _bulkCtrl.dispose();
    _clubFocus.dispose();
    _coachFocus.dispose();
    _bulkFocus.dispose();
    super.dispose();
  }

  String _formatNumberedLines(
    String raw, {
    int? activeLineIdx,
    bool uppercaseActiveLine = true,
  }) {
    final lines = raw.split('\n');
    final formatted = <String>[];
    for (int i = 0; i < lines.length; i++) {
      final stripped = lines[i].replaceFirst(RegExp(r'^\s*\d+\.\s*'), '');
      final shouldUpper =
          uppercaseActiveLine || activeLineIdx == null || i != activeLineIdx;
      final content = shouldUpper ? trUpper(stripped) : stripped;
      formatted.add('${i + 1}. $content');
    }
    return formatted.join('\n');
  }

  int _countFilledLines(String raw) {
    int c = 0;
    for (final line in raw.split('\n')) {
      final stripped = line.replaceFirst(RegExp(r'^\s*\d+\.\s*'), '').trim();
      if (stripped.isNotEmpty) c++;
    }
    return c;
  }

  @override
  Widget build(BuildContext context) {
    final enteredCount = _countFilledLines(_bulkCtrl.text);
    return StudioDialogFrame(
      icon: Icons.playlist_add_rounded,
      title: 'Toplu Sporcu Aktar (Kulüp Bazlı)',
      subtitle: '${widget.category} • Kura Havuzu',
      maxWidth: 600,
      headerTrailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.14),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: StudioPalette.heroBorderAccent.withOpacity(0.55),
          ),
        ),
        child: Text(
          '$enteredCount sporcu',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    autocorrect: false,
                    enableSuggestions: false,
                    enableIMEPersonalizedLearning: false,
                    spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                    textCapitalization: TextCapitalization.none,
                    inputFormatters: [TrUpperCaseFormatter()],
                    controller: _clubCtrl,
                    focusNode: _clubFocus,
                    autofocus: true,
                    textInputAction: TextInputAction.next,
                    onSubmitted: (_) => _coachFocus.requestFocus(),
                    decoration: const InputDecoration(
                      labelText: 'Kulüp / İl',
                      hintText: 'Örn: NİLÜFER BELEDİYESPOR',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    autocorrect: false,
                    enableSuggestions: false,
                    enableIMEPersonalizedLearning: false,
                    spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                    textCapitalization: TextCapitalization.none,
                    inputFormatters: [TrUpperCaseFormatter()],
                    controller: _coachCtrl,
                    focusNode: _coachFocus,
                    textInputAction: TextInputAction.next,
                    onSubmitted: (_) {
                      _bulkFocus.requestFocus();
                      _bulkCtrl.selection = TextSelection.collapsed(
                        offset: _bulkCtrl.text.length,
                      );
                    },
                    decoration: const InputDecoration(
                      labelText: 'Antrenör',
                      hintText: 'Örn: MEHMET KAYA',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Sporcu Listesi (Enter ile alt satıra geçin):',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                ),
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    '$enteredCount sporcu',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            TextField(
              autocorrect: false,
              enableSuggestions: false,
              enableIMEPersonalizedLearning: false,
              spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
              textCapitalization: TextCapitalization.none,
              inputFormatters: [TrUpperCaseFormatter()],
              controller: _bulkCtrl,
              focusNode: _bulkFocus,
              maxLines: 10,
              minLines: 8,
              keyboardType: TextInputType.multiline,
              onChanged: (val) {
                if (_isFormatting) return;
                _isFormatting = true;
                final selEnd = _bulkCtrl.selection.baseOffset;
                final beforeCursor = selEnd >= 0 && selEnd <= val.length
                    ? val.substring(0, selEnd)
                    : val;
                final cursorLineIdx = '\n'.allMatches(beforeCursor).length;
                final composing = _bulkCtrl.value.composing;
                final isComposing =
                    composing.isValid && !composing.isCollapsed;
                final formatted = _formatNumberedLines(
                  val,
                  activeLineIdx: cursorLineIdx,
                  uppercaseActiveLine: !Platform.isIOS && !isComposing,
                );

                if (formatted != val) {
                  final formattedLines = formatted.split('\n');
                  int newOffset = 0;
                  for (int i = 0; i < cursorLineIdx && i < formattedLines.length; i++) {
                    newOffset += formattedLines[i].length + 1;
                  }
                  if (cursorLineIdx < formattedLines.length) {
                    final currentOrigLine = val.split('\n')[cursorLineIdx];
                    final origLineStart = beforeCursor.lastIndexOf('\n') + 1;
                    final posInOrigLine = selEnd - origLineStart;
                    final origPrefixLen =
                        RegExp(r'^\s*\d+\.\s*').stringMatch(currentOrigLine)?.length ?? 0;
                    final newPrefixLen = '${cursorLineIdx + 1}. '.length;
                    final delta = newPrefixLen - origPrefixLen;
                    final targetInLine = (posInOrigLine + delta)
                        .clamp(newPrefixLen, formattedLines[cursorLineIdx].length);
                    newOffset += targetInLine;
                  } else {
                    newOffset = formatted.length;
                  }
                  _bulkCtrl.value = TextEditingValue(
                    text: formatted,
                    selection: TextSelection.collapsed(
                      offset: newOffset.clamp(0, formatted.length),
                    ),
                  );
                }
                _isFormatting = false;
                setState(() {});
              },
              decoration: const InputDecoration(
                hintText: '1. ALİ YILMAZ\n2. AYŞE DEMİR\n3. MEHMET ÖZ',
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('İptal'),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: StudioPalette.emeraldAction,
            foregroundColor: Colors.white,
          ),
          onPressed: () {
            final sharedClub = trUpper(_clubCtrl.text.trim());
            final sharedCoach = trUpper(_coachCtrl.text.trim());
            final out = <Map<String, String>>[];

            final lines = _bulkCtrl.text.split(RegExp(r'\r?\n'));
            for (final line in lines) {
              final cleanedLine = line.replaceFirst(RegExp(r'^\s*\d+\.\s*'), '').trim();
              if (cleanedLine.isEmpty) continue;
              final parts = cleanedLine.split(RegExp(r'[;|\t]'));
              final ad = trUpper(parts[0].trim());
              if (ad.isEmpty) continue;
              final kulup = parts.length > 1 && parts[1].trim().isNotEmpty
                  ? trUpper(parts[1].trim())
                  : sharedClub;
              final antrenor = parts.length > 2 && parts[2].trim().isNotEmpty
                  ? trUpper(parts[2].trim())
                  : sharedCoach;
              out.add({
                'ad': ad,
                'kulup': kulup,
                'antrenor': antrenor,
              });
            }
            Navigator.pop(context, out);
          },
          icon: const Icon(Icons.playlist_add),
          label: const Text('Havuza Aktar'),
        ),
      ],
    );
  }
}