import 'package:flutter/material.dart';
import '../../core/tr_upper_formatter.dart';
import '../../core/badminton_core.dart';
import '../../core/school_sports_mode.dart';
import '../../core/team_match_model.dart';
import '../studio_dialog_frame.dart';
import '../team_score_studio_dialog.dart';
import '../theme_cinematic_kit.dart';
import '../ui_template_shell.dart';
import '../../core/pdf_service.dart';

class MatchesTab extends StatefulWidget {
  final Tournament tournament;
  final VoidCallback onChanged;
  final TournamentMode mode;

  const MatchesTab({
    super.key,
    required this.tournament,
    required this.onChanged,
    this.mode = TournamentMode.ilBirinciligi,
  });

  @override
  State<MatchesTab> createState() => _MatchesTabState();
}

class _MatchesTabState extends State<MatchesTab> {
  String _filter = 'ALL'; // ALL, G, KO, PENDING
  final Set<int> _selectedMatchNos = <int>{};
  bool _selectionMode = false;

  List<MatchDef> get _filtered {
    final list = widget.tournament.fixture;
    final activeFilter =
        (widget.tournament.isDirectKnockout && _filter == 'G') ? 'ALL' : _filter;
    switch (activeFilter) {
      case 'G':
        return list.where((m) => m.stage == 'G').toList();
      case 'KO':
        return list.where((m) => m.stage != 'G').toList();
      case 'PENDING':
        return list.where((m) {
          final r = widget.tournament.resultOf(m.no);
          return r == null || (!r.bye && r.winner == null);
        }).toList();
      default:
        return list;
    }
  }

  void _toggleSelect(int matchNo) {
    setState(() {
      if (_selectedMatchNos.contains(matchNo)) {
        _selectedMatchNos.remove(matchNo);
        if (_selectedMatchNos.isEmpty) {
          _selectionMode = false;
        }
      } else {
        _selectedMatchNos.add(matchNo);
      }
    });
  }

  void _selectAllFiltered() {
    final visibleNos = _filtered.map((m) => m.no).toList();
    setState(() {
      if (_selectedMatchNos.length == visibleNos.length && visibleNos.isNotEmpty) {
        _selectedMatchNos.clear();
        _selectionMode = false;
      } else {
        _selectedMatchNos
          ..clear()
          ..addAll(visibleNos);
        _selectionMode = visibleNos.isNotEmpty;
      }
    });
  }

  void _clearSelection() {
    setState(() {
      _selectedMatchNos.clear();
      _selectionMode = false;
    });
  }

  Future<void> _openSelectedSheets() async {
    if (_selectedMatchNos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen önce yazdırılacak maç kağıtlarını seçin.')),
      );
      return;
    }
    final t = widget.tournament;
    final ordered = <int>[];
    // Grup grup sirala (A Grubu 1..6, B Grubu 1..6 ...) sonra Eleme turlari
    for (final g in t.groups) {
      for (final m in t.fixture) {
        if (m.stage == 'G' && m.grup == g && _selectedMatchNos.contains(m.no)) {
          ordered.add(m.no);
        }
      }
    }
    const koOrder = ['R32', 'R16', 'QF', 'SF', 'B34', 'F'];
    for (final st in koOrder) {
      for (final m in t.fixture) {
        if (m.stage == st && _selectedMatchNos.contains(m.no)) {
          ordered.add(m.no);
        }
      }
    }
    if (ordered.isEmpty) return;
    await PdfService.previewMatchSheets(context, t, ordered);
  }

  bool get _isSchoolMode => widget.mode.isTeamMode;
  String get _storeCat => widget.mode.storeKey(widget.tournament.category);
  int _displayMatchNoForSection(String secKey, MatchDef m, List<MatchDef> secMatches) {
    if (!_isSchoolMode) return m.no;
    if (secKey.startsWith('G_')) {
      final allGroupMatches = widget.tournament.fixture
          .where((item) => item.stage == 'G' && item.grup == m.grup)
          .toList();
      final idx = allGroupMatches.indexWhere((item) => item.no == m.no);
      return idx >= 0 ? idx + 1 : m.no;
    }
    final idx = secMatches.indexWhere((item) => item.no == m.no);
    return idx >= 0 ? idx + 1 : m.no;
  }

  String _sheetStorageKeyForSection(String secKey, MatchDef m, List<MatchDef> secMatches) {
    final dispNo = _displayMatchNoForSection(secKey, m, secMatches);
    return _isSchoolMode ? '${m.grup.isNotEmpty ? m.grup : m.stage}_$dispNo' : '${m.no}';
  }


  int _schoolGroupMatchIndex(MatchDef m) {
    if (m.stage == 'G' && m.grup.isNotEmpty) {
      final groupList = widget.tournament.fixture
          .where((item) => item.stage == 'G' && item.grup == m.grup)
          .toList();
      final idx = groupList.indexWhere((item) => item.no == m.no);
      return idx >= 0 ? idx + 1 : m.no;
    }
    final stageList = widget.tournament.fixture
        .where((item) => item.stage == m.stage)
        .toList();
    final idx = stageList.indexWhere((item) => item.no == m.no);
    return idx >= 0 ? idx + 1 : m.no;
  }

  TeamMatchSheet _sheetForMatch(MatchDef m) {
    final t = widget.tournament;
    final ka = t.resolve(m.a) ?? m.a.code;
    final kb = t.resolve(m.b) ?? m.b.code;
    final teamA = t.nameOf(ka).trim().isNotEmpty ? t.nameOf(ka).trim() : ka;
    final teamB = t.nameOf(kb).trim().isNotEmpty ? t.nameOf(kb).trim() : kb;
    final rosterA = SchoolSportsStore.rosterFor(category: _storeCat, teamCode: ka).activePlayers;
    final rosterB = SchoolSportsStore.rosterFor(category: _storeCat, teamCode: kb).activePlayers;
    final effectiveNo = _isSchoolMode ? _schoolGroupMatchIndex(m) : m.no;

    return TeamMatchStore.sheetFor(
      category: _storeCat,
      matchNo: effectiveNo,
      storageMatchNo: m.no,
      groupLabel: m.grup,
      codeA: ka,
      teamA: teamA,
      codeB: kb,
      teamB: teamB,
      rosterA: rosterA,
      rosterB: rosterB,
    );
  }

  Future<void> _openTeamMatchDialog(MatchDef m) async {
    final t = widget.tournament;
    final ka = t.resolve(m.a);
    final kb = t.resolve(m.b);
    if (ka == null || kb == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Önceki tur sonuçları henüz netleşmedi.')),
      );
      return;
    }

    final sheet = _sheetForMatch(m);
    final draft = TeamMatchSheet.fromJson(sheet.toJson());

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (innerCtx, setDlg) {
          final warnings = draft.allRosterWarnings();
          final isDark = Theme.of(innerCtx).brightness == Brightness.dark;

          return StudioDialogFrame(
            icon: Icons.swap_horiz_rounded,
            title: 'Eşleştirme • Maç #${sheet.matchNo}',
            subtitle: '${draft.teamA}  VS  ${draft.teamB}',
            fullViewport: true,
            bodyPadding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Ust Takim Baslik Seridi
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: isDark ? StudioPalette.darkSurface : Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isDark ? StudioPalette.darkBorder : StudioPalette.lightBorder,
                    ),
                  ),
                  child: Row(
                    children: [
                      const SizedBox(width: 96),
                      Expanded(
                        child: Text(
                          draft.teamA,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      const SizedBox(width: 44),
                      Expanded(
                        child: Text(
                          draft.teamB,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (warnings.isNotEmpty) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.redAccent),
                    ),
                    child: Text(
                      warnings.first,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.red.shade200 : Colors.red.shade900,
                      ),
                    ),
                  ),
                ],
                // 5 Alt Mac kaydirmasiz tek ekranda
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (int idx = 0; idx < draft.subMatches.length; idx++) ...[
                        if (idx > 0) const SizedBox(height: 8),
                        Expanded(
                          child: _buildCompactPairingRow(
                            context: innerCtx,
                            draft: draft,
                            entry: draft.subMatches[idx],
                            onUpdated: () => setDlg(() {}),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            footerLeading: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                OutlinedButton.icon(
                  onPressed: () {
                    TeamMatchStore.saveSheet(_storeCat, m.no, draft);
                    widget.onChanged();
                    PdfService.previewSchoolTeamFixtureSheet(context, t, draft);
                  },
                  icon: const Icon(Icons.print_rounded, size: 17),
                  label: const Text('Takım Fikstürü'),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    final currentWarnings = draft.allRosterWarnings();
                    if (currentWarnings.isNotEmpty) {
                      setDlg(() {});
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: Colors.red.shade800,
                          content: Text(currentWarnings.first),
                        ),
                      );
                      return;
                    }
                    TeamMatchStore.saveSheet(_storeCat, m.no, draft);
                    widget.onChanged();
                    PdfService.previewSchoolFiveMatchSheets(
                      context,
                      t,
                      draft,
                      match: m,
                    );
                  },
                  icon: const Icon(Icons.description_outlined, size: 17),
                  label: const Text('Maç Kağıtları'),
                ),
              ],
            ),
            actions: [
              OutlinedButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('İptal'),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: StudioPalette.emeraldAction,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
                ),
                onPressed: () {
                  final currentWarnings = draft.allRosterWarnings();
                  if (currentWarnings.isNotEmpty) {
                    setDlg(() {});
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: Colors.red.shade800,
                        content: Text(currentWarnings.first),
                      ),
                    );
                    return;
                  }
                  TeamMatchStore.saveSheet(_storeCat, m.no, draft);
                  widget.onChanged();
                  setState(() {});
                  Navigator.pop(ctx);
                },
                icon: const Icon(Icons.check_circle_rounded, size: 18),
                label: const Text(
                  'Kaydet',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  bool optionsContains(List<String> list, String item) {
    final u = item.trim().toUpperCase();
    return list.any((e) => e.trim().toUpperCase() == u);
  }

  Future<void> _pickPlayerFromClubDialog({
    required BuildContext context,
    required String clubName,
    required List<String> rosterOptions,
    required String currentValue,
    required ValueChanged<String> onSelected,
  }) async {
    final uniquePlayers = <String>[];
    for (final r in rosterOptions) {
      final clean = trUpper(r.trim());
      if (clean.isNotEmpty && !optionsContains(uniquePlayers, clean)) {
        uniquePlayers.add(clean);
      }
    }

    await showDialog<void>(
      context: context,
      builder: (ctx) => StudioDialogFrame(
        icon: Icons.person_search_rounded,
        title: clubName.trim().isEmpty ? 'Sporcu Seç' : clubName,
        subtitle: 'Takım kadrosundan sporcu seçin',
        maxWidth: 460,
        body: uniquePlayers.isEmpty
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'Bu kulübe kayıtlı sporcu bulunamadı.',
                  style: TextStyle(fontSize: 13),
                ),
              )
            : ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 340),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: uniquePlayers.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 6),
                  itemBuilder: (_, idx) {
                    final pName = uniquePlayers[idx];
                    final isSelected = trUpper(currentValue.trim()) == pName;
                    return Material(
                      color: isSelected
                          ? StudioPalette.emeraldGlow.withOpacity(0.14)
                          : Theme.of(ctx).colorScheme.surface,
                      borderRadius: BorderRadius.circular(12),
                      child: ListTile(
                        dense: true,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: isSelected
                                ? StudioPalette.emeraldGlow
                                : Theme.of(ctx).colorScheme.outlineVariant.withOpacity(0.5),
                          ),
                        ),
                        leading: CircleAvatar(
                          radius: 13,
                          backgroundColor: isSelected
                              ? StudioPalette.emeraldAction
                              : Theme.of(ctx).colorScheme.primaryContainer,
                          foregroundColor: isSelected
                              ? Colors.white
                              : Theme.of(ctx).colorScheme.primary,
                          child: Text('${idx + 1}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                        ),
                        title: Text(
                          pName,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                        ),
                        trailing: isSelected
                            ? const Icon(Icons.check_circle_rounded, size: 18, color: StudioPalette.emeraldAction)
                            : null,
                        onTap: () {
                          onSelected(pName);
                          Navigator.pop(ctx);
                        },
                      ),
                    );
                  },
                ),
              ),
        actions: [
          OutlinedButton(
            onPressed: () {
              onSelected('');
              Navigator.pop(ctx);
            },
            child: const Text('Boşalt'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Kapat'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptySlotBox({
    required BuildContext context,
    required String clubName,
    required List<String> rosterOptions,
    required String value,
    required ValueChanged<String> onChanged,
  }) {
    final cleanVal = trUpper(value.trim());

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _pickPlayerFromClubDialog(
        context: context,
        clubName: clubName,
        rosterOptions: rosterOptions,
        currentValue: cleanVal,
        onSelected: onChanged,
      ),
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.45),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: cleanVal.isNotEmpty
                ? const Color(0xFF00ACC1)
                : Theme.of(context).colorScheme.outlineVariant,
            width: cleanVal.isNotEmpty ? 1.4 : 1,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                cleanVal,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
            ),
            const Icon(Icons.arrow_drop_down_rounded, size: 20),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildCompactPairingRow({
    required BuildContext context,
    required TeamMatchSheet draft,
    required TeamSubMatchEntry entry,
    required VoidCallback onUpdated,
  }) {
    final isDoubles = entry.isDoubles;
    String a1 = entry.playersA.isNotEmpty ? entry.playersA[0] : '';
    String a2 = entry.playersA.length > 1 ? entry.playersA[1] : '';
    String b1 = entry.playersB.isNotEmpty ? entry.playersB[0] : '';
    String b2 = entry.playersB.length > 1 ? entry.playersB[1] : '';

    void commitPlayers() {
      entry.playersA = [
        if (a1.trim().isNotEmpty) trUpper(a1.trim()),
        if (isDoubles && a2.trim().isNotEmpty) trUpper(a2.trim()),
      ];
      entry.playersB = [
        if (b1.trim().isNotEmpty) trUpper(b1.trim()),
        if (isDoubles && b2.trim().isNotEmpty) trUpper(b2.trim()),
      ];
      onUpdated();
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final slotAccent = isDoubles ? const Color(0xFF7C3AED) : const Color(0xFF0284C7);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? StudioPalette.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? StudioPalette.darkBorder : StudioPalette.lightBorder,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.16 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 90,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: slotAccent.withOpacity(isDark ? 0.24 : 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: slotAccent.withOpacity(0.45)),
                ),
                child: Text(
                  entry.slot,
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                    color: isDark ? Colors.white : slotAccent,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildEmptySlotBox(
                  context: context,
                  clubName: draft.teamA,
                  rosterOptions: draft.rosterA,
                  value: a1,
                  onChanged: (v) {
                    a1 = v;
                    commitPlayers();
                  },
                ),
                if (isDoubles) ...[
                  const SizedBox(height: 6),
                  _buildEmptySlotBox(
                    context: context,
                    clubName: draft.teamA,
                    rosterOptions: draft.rosterA,
                    value: a2,
                    onChanged: (v) {
                      a2 = v;
                      commitPlayers();
                    },
                  ),
                ],
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Text('VS', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildEmptySlotBox(
                  context: context,
                  clubName: draft.teamB,
                  rosterOptions: draft.rosterB,
                  value: b1,
                  onChanged: (v) {
                    b1 = v;
                    commitPlayers();
                  },
                ),
                if (isDoubles) ...[
                  const SizedBox(height: 6),
                  _buildEmptySlotBox(
                    context: context,
                    clubName: draft.teamB,
                    rosterOptions: draft.rosterB,
                    value: b2,
                    onChanged: (v) {
                      b2 = v;
                      commitPlayers();
                    },
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openTeamScoreDialog(MatchDef m) async {
    final t = widget.tournament;
    final ka = t.resolve(m.a);
    final kb = t.resolve(m.b);
    if (ka == null || kb == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Önceki tur sonuçları henüz netleşmedi.')),
      );
      return;
    }

    final sheet = _sheetForMatch(m);
    final savedDraft = await showTeamScoreStudioDialog(
      context: context,
      tournament: t,
      match: m,
      initialSheet: sheet,
    );

    if (savedDraft == null || !mounted) return;

    final int targetPts = t.effectiveSetPoints;
    int winsOf(String side) {
      int c = 0;
      for (final sm in savedDraft.subMatches) {
        final w = sm.walkoverWinner ??
            TeamSubMatchEntry.schoolSubMatchWinner(sm.sets, targetPoints: targetPts);
        if (w == side) c++;
      }
      return c;
    }

    TeamMatchStore.saveSheet(_storeCat, m.no, savedDraft);
    final wA = winsOf('A');
    final wB = winsOf('B');
    final sets = [[wA, wB]];
    final String? winSide = t.decideTeamMatchWinner(
      stage: m.stage,
      winsA: wA,
      winsB: wB,
    );
    if (winSide != null) {
      t.setResult(m.no, sets, wo: false);
      t.results[m.no] = MatchResult(
        sets: sets,
        bye: false,
        walkoverWinner: winSide,
      );
    } else if (wA > 0 || wB > 0) {
      t.matchRecord(m.no).sets = sets;
      t.matchRecord(m.no).wo = false;
      t.results[m.no] = MatchResult(
        sets: sets,
        bye: false,
        walkoverWinner: null,
      );
    } else {
      t.clearResult(m.no);
    }
    widget.onChanged();
    setState(() {});
  }

  int _pointsAgainstBy(TeamMatchSheet sheet, String side) {
    int total = 0;
    for (final sm in sheet.subMatches) {
      for (final s in sm.sets) {
        if (s.length >= 2) {
          total += side == 'A' ? s[1] : s[0];
        }
      }
    }
    return total;
  }

  Widget _buildLiveTeamStandingTile({
    required BuildContext context,
    required TeamMatchSheet draft,
    required String side,
    required String teamName,
    required int tourPts,
    required int wins,
    required int losses,
    required int matchDiff,
    required int pointDiff,
    required String? overallWinner,
    required bool isLeader,
  }) {
    final mAvStr = matchDiff >= 0 ? '+$matchDiff' : '$matchDiff';
    final pAvStr = pointDiff >= 0 ? '+$pointDiff' : '$pointDiff';
    final ptsFor = side == 'A' ? draft.totalPointsA : draft.totalPointsB;
    final ptsAgainst = _pointsAgainstBy(draft, side);
    final isLoser = (side == 'A' && overallWinner == 'B') ||
        (side == 'B' && overallWinner == 'A');
    final galibiyetDurumu = isLeader
        ? 'GALİP'
        : (isLoser ? 'MAĞLUP' : (wins > 0 || losses > 0 ? 'DEVAM EDİYOR' : 'BEKLİYOR'));

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final winColor = isDark ? const Color(0xFF34D399) : Colors.green.shade800;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: isLeader
            ? Colors.green.withOpacity(isDark ? 0.22 : 0.14)
            : Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isLeader
              ? (isDark ? const Color(0xFF34D399) : Colors.green.shade700)
              : Theme.of(context).colorScheme.outlineVariant,
          width: isLeader ? 2.2 : 1,
        ),
        boxShadow: isLeader
            ? [
                BoxShadow(
                  color: Colors.green.withOpacity(isDark ? 0.26 : 0.16),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (isLeader) ...[
                Icon(Icons.emoji_events_rounded, size: 17, color: Colors.amber.shade700),
                const SizedBox(width: 5),
              ],
              Expanded(
                child: Text(
                  teamName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 12.5,
                    color: isLeader ? winColor : null,
                  ),
                ),
              ),
              if (isLeader) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.green.shade700,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_circle_rounded, size: 12, color: Colors.white),
                      SizedBox(width: 3),
                      Text(
                        'KAZANAN',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(width: 6),
              Chip(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                backgroundColor: isLeader ? Colors.green.withOpacity(0.18) : null,
                label: Text(
                  '$tourPts PUAN',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 11,
                    color: isLeader ? winColor : null,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            'Galibiyet: $galibiyetDurumu • Puan: $tourPts • Alt Maç: $wins G - $losses M',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: isLeader ? FontWeight.w800 : FontWeight.w600,
              color: isLeader ? winColor : null,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Atılan: $ptsFor • Yenilen: $ptsAgainst • Sayı Av.: $pAvStr • Maç Av.: $mAvStr',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10.5),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactScoreRowWithControllers({
    required BuildContext context,
    required TeamMatchSheet draft,
    required TeamSubMatchEntry entry,
    required List<List<TextEditingController>> ctrls,
    String? subWinner,
    int setsWonA = 0,
    int setsWonB = 0,
    required VoidCallback onUpdated,
  }) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pairA = entry.playersA.where((e) => e.trim().isNotEmpty).join(' / ');
    final pairB = entry.playersB.where((e) => e.trim().isNotEmpty).join(' / ');
    final leftPlayerTitle = pairA.isNotEmpty ? pairA : draft.teamA;
    final rightPlayerTitle = pairB.isNotEmpty ? pairB : draft.teamB;
    final winColor = isDark ? const Color(0xFF34D399) : Colors.green.shade800;

    Widget buildSideChip({
      required String title,
      required bool isWinner,
      required bool isLoser,
      required TextAlign align,
      required MainAxisAlignment rowAlign,
    }) {
      if (!isWinner) {
        return Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: align,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 13,
            color: isLoser ? cs.onSurfaceVariant.withOpacity(0.65) : null,
          ),
        );
      }
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.green.withOpacity(isDark ? 0.22 : 0.14),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isDark ? const Color(0xFF34D399) : Colors.green.shade700,
            width: 1.3,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: rowAlign,
          children: [
            Icon(Icons.check_circle_rounded, size: 15, color: winColor),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                  color: winColor,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: Colors.green.shade700,
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'KAZANDI',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      );
    }

    void syncSetsFromInputs() {
      final parsed = <List<int>>[];
      for (final pair in ctrls) {
        final aV = int.tryParse(pair[0].text.trim());
        final bV = int.tryParse(pair[1].text.trim());
        if (aV != null && bV != null) {
          parsed.add([aV, bV]);
        }
      }
      entry.sets = parsed;
      entry.walkoverWinner = null;
      onUpdated();
    }

    Widget setScoreCell(int sIdx, int sideIdx) {
      final hasVal = ctrls[sIdx][sideIdx].text.trim().isNotEmpty;
      final borderCol = hasVal
          ? cs.primary.withOpacity(0.85)
          : (isDark ? cs.outline : const Color(0xFF94A3B8));
      final fillCol = isDark ? const Color(0xFF1E293B) : Colors.white;
      final txtCol = isDark ? Colors.white : const Color(0xFF0F172A);

      return SizedBox(
        width: 56,
        height: 32,
        child: TextField(
          controller: ctrls[sIdx][sideIdx],
          textAlign: TextAlign.center,
          textAlignVertical: TextAlignVertical.center,
          keyboardType: TextInputType.number,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w900,
            color: txtCol,
          ),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: fillCol,
            contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: borderCol, width: 1.2),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: borderCol, width: 1.2),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: cs.primary, width: 1.8),
            ),
          ),
          onChanged: (_) => syncSetsFromInputs(),
        ),
      );
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: subWinner != null
            ? Colors.green.withOpacity(isDark ? 0.08 : 0.05)
            : cs.surfaceContainerHighest.withOpacity(0.32),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: subWinner != null
              ? Colors.green.shade600.withOpacity(0.55)
              : Colors.transparent,
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 96,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.slot,
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13.5),
                    ),
                    if (setsWonA > 0 || setsWonB > 0)
                      Text(
                        'Set: $setsWonA - $setsWonB',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: subWinner != null ? winColor : cs.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: buildSideChip(
                          title: leftPlayerTitle,
                          isWinner: subWinner == 'A',
                          isLoser: subWinner == 'B',
                          align: TextAlign.right,
                          rowAlign: MainAxisAlignment.end,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    const Text(
                      'VS',
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: buildSideChip(
                          title: rightPlayerTitle,
                          isWinner: subWinner == 'B',
                          isLoser: subWinner == 'A',
                          align: TextAlign.left,
                          rowAlign: MainAxisAlignment.start,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (int sIdx = 0; sIdx < 3; sIdx++) ...[
                if (sIdx > 0) const SizedBox(width: 18),
                setScoreCell(sIdx, 0),
                const SizedBox(width: 4),
                setScoreCell(sIdx, 1),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (int sIdx = 0; sIdx < 3; sIdx++) ...[
                if (sIdx > 0) const SizedBox(width: 18),
                SizedBox(
                  width: 120,
                  child: Text(
                    '${sIdx + 1}.SET',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _openScore(MatchDef m) async {
    if (_isSchoolMode) {
      await _openTeamMatchDialog(m);
      return;
    }
    final t = widget.tournament;
    final ka = t.resolve(m.a);
    final kb = t.resolve(m.b);
    if (ka == null || kb == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Önceki tur sonuçları henüz netleşmedi.')),
      );
      return;
    }

    final existing = t.resultOf(m.no);
    final existingRec = t.matchRecords[m.no];
    final initialWo = (existing?.walkoverWinner != null) || (existingRec?.wo == true);

    final outcome = await showDialog<_ScoreDialogResult>(
      context: context,
      builder: (_) => _ScoreDialog(
        matchNo: m.no,
        sideALabel: '${ka} — ${t.nameOf(ka)}',
        sideBLabel: '${kb} — ${t.nameOf(kb)}',
        initialSets: existing?.sets,
        initialWo: initialWo,
        initialWoWinner: existing?.walkoverWinner,
        targetPoints: t.effectiveSetPoints,
      ),
    );
    if (outcome == null) return;

    if (outcome.cleared) {
      t.clearResult(m.no);
    } else {
      t.setResult(m.no, outcome.sets, wo: outcome.wo);
    }
    widget.onChanged();
    setState(() {});
  }

  Widget _buildMatchSideLabel({
    required String text,
    required bool isWinner,
    required bool isDark,
  }) {
    if (!isWinner) {
      return Text(
        text,
        style: const TextStyle(fontWeight: FontWeight.w600),
      );
    }
    final Color winColor = isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: winColor.withOpacity(isDark ? 0.18 : 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: winColor.withOpacity(isDark ? 0.75 : 0.65),
          width: 1.2,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.check_circle_rounded,
            size: 16,
            color: winColor,
          ),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: winColor,
            ),
          ),
        ],
      ),
    );
  }

  String _stageText(MatchDef m) {
    if (m.stage == 'G') {
      return widget.tournament.isLeague ? 'Lig Usulü' : '${m.grup} Grubu';
    }
    return kStageNames[m.stage] ?? m.stage;
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tournament;
    final list = _filtered;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    final spec = AppUiTemplates.active;
    final bool isCustom = spec.id != 'classic';

    final totalCount = t.fixture.length;
    final pendingCount = t.fixture.where((m) {
      final r = t.resultOf(m.no);
      return r == null || (!r.bye && r.winner == null);
    }).length;

    final filterBarContent = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            FilterChip(
              label: Text('Tüm Maçlar ($totalCount)'),
              selected: _filter == 'ALL',
              onSelected: (_) => setState(() => _filter = 'ALL'),
            ),
            if (!t.isLeague && !t.isDirectKnockout)
              FilterChip(
                label: const Text('Grup Maçları'),
                selected: _filter == 'G',
                onSelected: (_) => setState(() => _filter = 'G'),
              ),
            if (!t.isLeague && !t.isDirectKnockout)
              FilterChip(
                label: const Text('Eleme Turu'),
                selected: _filter == 'KO',
                onSelected: (_) => setState(() => _filter = 'KO'),
              ),
            FilterChip(
              label: Text('Bekleyenler ($pendingCount)'),
              selected: _filter == 'PENDING',
              onSelected: (_) => setState(() => _filter = 'PENDING'),
            ),
          ],
        ),
        OutlinedButton.icon(
          onPressed: () => PdfService.previewMatchSheet(context, t, 0),
          icon: const Icon(Icons.note_add_outlined, size: 18),
          label: const Text('Boş Maç Kağıdı'),
        ),
        if (_selectionMode) ...[
          FilledButton.icon(
            onPressed: _openSelectedSheets,
            icon: const Icon(Icons.print, size: 18),
            label: Text('Seçilenleri Yazdır (${_selectedMatchNos.length})'),
          ),
          TextButton.icon(
            onPressed: _selectAllFiltered,
            icon: const Icon(Icons.select_all, size: 18),
            label: const Text('Tümünü Seç'),
          ),
          IconButton(
            tooltip: 'Seçimi Temizle',
            onPressed: _clearSelection,
            icon: const Icon(Icons.close),
          ),
        ] else ...[
          OutlinedButton.icon(
            onPressed: () {
              setState(() {
                _selectionMode = true;
                if (_selectedMatchNos.isEmpty && list.isNotEmpty) {
                  _selectedMatchNos.add(list.first.no);
                }
              });
            },
            icon: const Icon(Icons.checklist_rounded, size: 18),
            label: const Text('Toplu Maç Kağıdı'),
          ),
          FilledButton.icon(
            onPressed: () => PdfService.previewGroupedMatchFixtureList(
              context,
              t,
              matches: list,
            ),
            icon: const Icon(Icons.print_outlined, size: 18),
            label: const Text('Listeyi Önizle / Yazdır'),
          ),
        ],
      ],
    );

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: isCustom
              ? UiThemeSurfaceCard(
                  spec: spec,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  borderColorOverride: spec.primaryColor.withOpacity(0.35),
                  child: filterBarContent,
                )
              : filterBarContent,
        ),
        if (_selectionMode)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: cs.primary.withOpacity(0.10),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: cs.primary.withOpacity(0.35)),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, size: 18, color: cs.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Yazdırmak istediğiniz maç kağıtlarını işaretleyin (${_selectedMatchNos.length} maç seçili).',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: cs.primary),
                  ),
                ),
                TextButton(
                  onPressed: _openSelectedSheets,
                  child: const Text('Önizlemeyi Aç'),
                ),
              ],
            ),
          ),
        Expanded(
          child: _buildGroupedMatchList(context, t, list, isDark, cs),
        ),
      ],
    );
  }

  Widget _buildGroupedMatchList(
    BuildContext context,
    Tournament t,
    List<MatchDef> list,
    bool isDark,
    ColorScheme cs,
  ) {
    final sections = <({
      String key,
      String badge,
      String title,
      String subtitle,
      bool isGroup,
      List<MatchDef> matches,
    })>[];

    // 1. Grup maclari (her grup ayri baslik altinda)
    for (final g in t.groups) {
      final gMatches = list.where((m) => m.stage == 'G' && m.grup == g).toList();
      if (gMatches.isEmpty) continue;
      final doneCount = gMatches.where((m) {
        final r = t.resultOf(m.no);
        return r != null && (r.bye || r.winner != null);
      }).length;
      final filledPlayers = t.players
          .where((p) => p.kura.startsWith(g) && p.ad.trim().isNotEmpty && !t.isBay(p.kura))
          .length;
      sections.add((
        key: 'G_$g',
        badge: g,
        title: t.isLeague ? '$g Grubu (Lig Usulü)' : '$g Grubu',
        subtitle:
            '$doneCount / ${gMatches.length} Maç Tamamlandı • $filledPlayers / ${t.groupSize} Sporcu',
        isGroup: true,
        matches: gMatches,
      ));
    }

    // 2. Eleme turu maclari (tur bazli)
    const koOrder = ['R32', 'R16', 'QF', 'SF', 'B34', 'F'];
    for (final st in koOrder) {
      final sMatches = list.where((m) => m.stage == st).toList();
      if (sMatches.isEmpty) continue;
      final doneCount = sMatches.where((m) {
        final r = t.resultOf(m.no);
        return r != null && (r.bye || r.winner != null);
      }).length;
      sections.add((
        key: 'KO_$st',
        badge: st,
        title: kStageNames[st] ?? st,
        subtitle: '$doneCount / ${sMatches.length} Maç Tamamlandı',
        isGroup: false,
        matches: sMatches,
      ));
    }

    if (sections.isEmpty) {
      return const Center(
        child: Text('Bu filtrede gösterilecek maç bulunmuyor.'),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      itemCount: sections.length,
      itemBuilder: (ctx, sIdx) {
        final sec = sections[sIdx];
        final allDone = sec.matches.every((m) {
          final r = t.resultOf(m.no);
          return r != null && (r.bye || r.winner != null);
        });
        final Color headColor = allDone
            ? Colors.teal
            : (sec.isGroup ? cs.primary : Colors.deepOrange);

        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            key: PageStorageKey('matches_sec_${t.category}_${_filter}_${sec.key}'),
            initiallyExpanded: t.isLeague || sections.length == 1 || (t.isDirectKnockout && sIdx == 0),
            leading: CircleAvatar(
              backgroundColor: headColor.withOpacity(isDark ? 0.24 : 0.14),
              foregroundColor: headColor,
              child: Text(
                sec.badge,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ),
            title: Text(
              sec.title,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            subtitle: Text(
              sec.subtitle,
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            children: [
              for (final m in sec.matches)
                _buildMatchCard(
                  ctx,
                  t,
                  m,
                  isDark,
                  cs,
                  displayNo: _displayMatchNoForSection(sec.key, m, sec.matches),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMatchCard(
    BuildContext context,
    Tournament t,
    MatchDef m,
    bool isDark,
    ColorScheme cs, {
    int? displayNo,
  }) {
    final shownNo = displayNo ?? m.no;
    final res = t.resultOf(m.no);
    final rec = t.matchRecords[m.no];
    final isSelected = _selectedMatchNos.contains(m.no);
    final sideAText = t.displaySide(m.a);
    final sideBText = t.displaySide(m.b);
    final isResolved = !sideAText.contains('#') && !sideBText.contains('#');
    String? winnerSide = res?.winner;
    if (_isSchoolMode && res != null && !res.bye) {
      final hasTeamSubMatchScore = res.sets.length == 1 &&
          res.sets.first.length >= 2 &&
          (res.sets.first[0] > 0 || res.sets.first[1] > 0);
      if (hasTeamSubMatchScore) {
        final sA = res.sets.first[0];
        final sB = res.sets.first[1];
        winnerSide = t.decideTeamMatchWinner(stage: m.stage, winsA: sA, winsB: sB);
      } else if (res.walkoverWinner != null && res.sets.isEmpty) {
        winnerSide = null;
      }
    }
    final isFinished = _isSchoolMode
        ? (res != null && (res.bye || winnerSide != null))
        : (res != null && (res.bye || res.winner != null));

    final spec = AppUiTemplates.active;
    final bool isCustomTheme = spec.id != 'classic';
    final bool leftStripeStyle = spec.id == 'solar_rally' ||
        spec.id == 'crimson_smash' ||
        spec.id == 'emerald_court' ||
        spec.id == 'violet_ace';

    final Color badgeBg = isFinished
        ? (isCustomTheme
            ? spec.primaryColor.withOpacity(isDark ? 0.28 : 0.16)
            : Colors.teal.withOpacity(isDark ? 0.24 : 0.16))
        : isResolved
            ? cs.primary.withOpacity(isDark ? 0.22 : 0.13)
            : cs.surfaceContainerHigh;
    final Color badgeFg = isFinished
        ? (isCustomTheme ? spec.primaryColor : Colors.teal)
        : isResolved
            ? cs.primary
            : cs.onSurfaceVariant;

    final Color? cardColor = isSelected
        ? cs.primary.withOpacity(isDark ? 0.18 : 0.08)
        : (isCustomTheme
            ? spec.surfaceColor
            : cs.surfaceContainerHighest.withOpacity(0.28));

    final OutlinedBorder cardShape = isSelected
        ? RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: cs.primary, width: 1.6),
          )
        : (isCustomTheme
            ? AppUiTemplates.cardShapeFor(
                spec,
                borderOverride: isFinished
                    ? spec.accentColor.withOpacity(0.60)
                    : spec.borderColor,
              )
            : RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ));

    return Card(
      margin: const EdgeInsets.only(top: 6),
      elevation: (isCustomTheme && !spec.forceDark) ? 0.6 : 0,
      clipBehavior: Clip.antiAlias,
      color: cardColor,
      shape: cardShape,
      child: Container(
        decoration: leftStripeStyle
            ? BoxDecoration(
                border: Border(
                  left: BorderSide(
                    color: isFinished
                        ? spec.accentColor
                        : spec.primaryColor.withOpacity(0.45),
                    width: 4,
                  ),
                ),
              )
            : null,
        child: ListTile(
        onTap: _selectionMode ? () => _toggleSelect(m.no) : null,
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_selectionMode)
              Checkbox(
                value: isSelected,
                onChanged: (_) => _toggleSelect(m.no),
              ),
            CircleAvatar(
              backgroundColor: badgeBg,
              foregroundColor: badgeFg,
              child: Text(
                '#$shownNo',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
              ),
            ),
          ],
        ),
        title: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            _buildMatchSideLabel(
              text: sideAText,
              isWinner: winnerSide == 'A',
              isDark: isDark,
            ),
            Text(
              'vs',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: cs.onSurfaceVariant,
              ),
            ),
            _buildMatchSideLabel(
              text: sideBText,
              isWinner: winnerSide == 'B',
              isDark: isDark,
            ),
          ],
        ),
        subtitle: Text(
          [
            _stageText(m),
            if (_isSchoolMode && res != null && !res.bye && res.sets.length == 1 && res.sets.first.length >= 2 && (res.sets.first[0] > 0 || res.sets.first[1] > 0))
              'Alt Maç: ${res.sets.first[0]}-${res.sets.first[1]}'
            else if (res != null && res.scoreText(setPoints: t.effectiveSetPoints).isNotEmpty)
              res.scoreText(setPoints: t.effectiveSetPoints)
            else
              'Oynanmadı',
            if (rec != null && rec.kort.trim().isNotEmpty) 'Saha: ${rec.kort.trim()}',
            if (rec != null && rec.hakem.trim().isNotEmpty) 'Hakem: ${rec.hakem.trim()}',
          ].join(' • '),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Tooltip(
              message: _isSchoolMode ? '5 Maç Kağıdı PDF' : 'Resmi Maç Kağıdı PDF',
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    if (_isSchoolMode) {
                      final ka = t.resolve(m.a);
                      final kb = t.resolve(m.b);
                      if (ka == null || kb == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Önceki tur sonuçları henüz netleşmedi.'),
                          ),
                        );
                        return;
                      }
                      final sheet = _sheetForMatch(m);
                      PdfService.previewSchoolFiveMatchSheets(
                        context,
                        t,
                        sheet,
                        match: m,
                      );
                    } else {
                      PdfService.previewMatchSheet(context, t, m.no);
                    }
                  },
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    child: _StylishPdfBadge(size: 26),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            if (_isSchoolMode) ...[
              OutlinedButton(
                onPressed: () => _openTeamMatchDialog(m),
                child: const Text('Eşleştir'),
              ),
              const SizedBox(width: 6),
              FilledButton.tonal(
                onPressed: () => _openTeamScoreDialog(m),
                child: Text(res != null && res.scoreText().isNotEmpty ? 'Skor Düzenle' : 'Skor Gir'),
              ),
            ] else
              FilledButton.tonal(
                onPressed: () => _openScore(m),
                child: Text(res != null && res.scoreText().isNotEmpty ? 'Düzenle' : 'Skor Gir'),
              ),
          ],
        ),
      ),
      ),
    );
  }
}

class _StylishPdfBadge extends StatelessWidget {
  final double size;

  const _StylishPdfBadge({this.size = 26});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _StylishPdfBadgePainter(isDark: isDark),
      ),
    );
  }
}

class _StylishPdfBadgePainter extends CustomPainter {
  final bool isDark;

  const _StylishPdfBadgePainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final foldSize = w * 0.25;
    final left = w * 0.14;
    final right = w * 0.86;
    final top = h * 0.08;
    final bottom = h * 0.92;

    // Hafif golge
    final shadowPath = Path()
      ..moveTo(left + 1.0, top + 1.5)
      ..lineTo(right - foldSize + 1.0, top + 1.5)
      ..lineTo(right + 1.0, top + foldSize + 1.5)
      ..lineTo(right + 1.0, bottom + 1.5)
      ..lineTo(left + 1.0, bottom + 1.5)
      ..close();
    canvas.drawPath(
      shadowPath,
      Paint()..color = Colors.black.withOpacity(isDark ? 0.35 : 0.14),
    );

    // Kagit govdesi (kirmizi-mercan gradyan)
    final pagePath = Path()
      ..moveTo(left, top)
      ..lineTo(right - foldSize, top)
      ..lineTo(right, top + foldSize)
      ..lineTo(right, bottom)
      ..lineTo(left, bottom)
      ..close();

    final rect = Rect.fromLTRB(left, top, right, bottom);
    canvas.drawPath(
      pagePath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFF5252), Color(0xFFD32F2F), Color(0xFF9A0007)],
        ).createShader(rect),
    );

    // Katlanmis sag ust kose
    final foldPath = Path()
      ..moveTo(right - foldSize, top)
      ..lineTo(right - foldSize, top + foldSize)
      ..lineTo(right, top + foldSize)
      ..close();
    canvas.drawPath(
      foldPath,
      Paint()..color = const Color(0xFFFFCDD2).withOpacity(0.92),
    );

    // Ince parlak cerceve
    canvas.drawPath(
      pagePath,
      Paint()
        ..color = Colors.white.withOpacity(0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.85,
    );

    // Alt kisma zarif PDF etiketi
    final textPainter = TextPainter(
      text: TextSpan(
        text: 'PDF',
        style: TextStyle(
          color: Colors.white,
          fontSize: w * 0.27,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.4,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    textPainter.paint(
      canvas,
      Offset(
        (w - textPainter.width) / 2,
        top + (bottom - top) * 0.46,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant _StylishPdfBadgePainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}


class _ScoreDialogResult {
  final List<List<int>> sets;
  final bool wo;
  final bool cleared;

  const _ScoreDialogResult({
    this.sets = const [],
    this.wo = false,
    this.cleared = false,
  });
}

class _ScoreDialog extends StatefulWidget {
  final int matchNo;
  final String sideALabel;
  final String sideBLabel;
  final List<List<int>>? initialSets;
  final bool initialWo;
  final String? initialWoWinner;
  final int targetPoints;

  const _ScoreDialog({
    required this.matchNo,
    required this.sideALabel,
    required this.sideBLabel,
    this.initialSets,
    this.initialWo = false,
    this.initialWoWinner,
    this.targetPoints = 21,
  });

  @override
  State<_ScoreDialog> createState() => _ScoreDialogState();
}

class _ScoreDialogState extends State<_ScoreDialog> {
  late bool _wo;
  String? _woWinner; // 'A', 'B' veya null
  int _activeSet = 0; // 0, 1, 2
  late List<List<TextEditingController>> _controllers;

  @override
  void initState() {
    super.initState();
    _wo = widget.initialWo;
    final init = widget.initialSets ?? const <List<int>>[];

    if (_wo) {
      if (widget.initialWoWinner == 'A' || widget.initialWoWinner == 'B') {
        _woWinner = widget.initialWoWinner;
      } else if (init.isNotEmpty && init.first.length >= 2) {
        _woWinner = init.first[1] > init.first[0] ? 'B' : 'A';
      } else {
        _woWinner = 'A';
      }
    }

    _controllers = List.generate(3, (s) {
      final aVal = (s < init.length && init[s].isNotEmpty) ? '${init[s][0]}' : '';
      final bVal = (s < init.length && init[s].length > 1) ? '${init[s][1]}' : '';
      return [
        TextEditingController(text: aVal),
        TextEditingController(text: bVal),
      ];
    });

    if (_wo && _woWinner != null && init.isEmpty) {
      _fillWalkoverScores(_woWinner!);
    }

    // Ilk bos veya oynanmakta olan seti aktif yap
    for (int s = 0; s < 3; s++) {
      final a = int.tryParse(_controllers[s][0].text.trim());
      final b = int.tryParse(_controllers[s][1].text.trim());
      if (a == null || b == null || !setFinished(a, b, targetPoints: widget.targetPoints)) {
        _activeSet = s;
        break;
      }
    }
  }

  @override
  void dispose() {
    for (final pair in _controllers) {
      for (final c in pair) {
        c.dispose();
      }
    }
    super.dispose();
  }

  void _fillWalkoverScores(String side) {
    final aWin = side == 'A';
    final pts = '${widget.targetPoints}';
    _controllers[0][0].text = aWin ? pts : '0';
    _controllers[0][1].text = aWin ? '0' : pts;
    _controllers[1][0].text = aWin ? pts : '0';
    _controllers[1][1].text = aWin ? '0' : pts;
    _controllers[2][0].text = '';
    _controllers[2][1].text = '';
  }

  void _toggleWalkover(String side, bool selected) {
    setState(() {
      if (selected) {
        _wo = true;
        _woWinner = side;
        _activeSet = 0;
        _fillWalkoverScores(side);
      } else {
        _wo = false;
        _woWinner = null;
        for (final pair in _controllers) {
          pair[0].text = '';
          pair[1].text = '';
        }
      }
    });
  }

  Future<void> _confirmAndClearAllScores() async {
    final hasAny = _wo ||
        _controllers.any(
          (pair) => pair[0].text.trim().isNotEmpty || pair[1].text.trim().isNotEmpty,
        );
    if (!hasAny) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Temizlenecek girilmiş skor bulunmuyor.')),
      );
      return;
    }
    final ok = await showStudioConfirmDialog(
      context: context,
      icon: Icons.cleaning_services_rounded,
      title: 'Maç Skorunu Temizle',
      subtitle: 'Maç #${widget.matchNo}',
      message: 'Bu maç için girilen tüm set skorları temizlenecektir. Onaylıyor musunuz?',
      confirmLabel: 'Evet, Temizle',
      confirmColor: Colors.red.shade700,
      accentColor: Colors.redAccent,
    );
    if (ok && mounted) {
      _clearAllScores();
    }
  }

  void _clearAllScores() {
    setState(() {
      _wo = false;
      _woWinner = null;
      _activeSet = 0;
      for (final pair in _controllers) {
        pair[0].clear();
        pair[1].clear();
      }
    });
  }

  int _valOf(int setIdx, int sideIdx) {
    return int.tryParse(_controllers[setIdx][sideIdx].text.trim()) ?? 0;
  }

  void _stepScore(int setIdx, int sideIdx, int delta) {
    final cap = widget.targetPoints == 15 ? 21 : 30;
    final next = (_valOf(setIdx, sideIdx) + delta).clamp(0, cap);
    setState(() {
      _wo = false;
      _woWinner = null;
      _controllers[setIdx][sideIdx].text = '$next';
      if (_controllers[setIdx][1 - sideIdx].text.trim().isEmpty) {
        _controllers[setIdx][1 - sideIdx].text = '0';
      }
    });
  }

  (int, int) _setsWonCount() {
    if (_wo && _woWinner != null) {
      return _woWinner == 'A' ? (2, 0) : (0, 2);
    }
    int aW = 0;
    int bW = 0;
    for (int s = 0; s < 3; s++) {
      final a = int.tryParse(_controllers[s][0].text.trim());
      final b = int.tryParse(_controllers[s][1].text.trim());
      if (a != null && b != null && setFinished(a, b, targetPoints: widget.targetPoints)) {
        if (a > b) aW++;
        if (b > a) bW++;
      }
    }
    return (aW, bW);
  }

  void _save() {
    if (_wo && _woWinner != null) {
      final pts = widget.targetPoints;
      final woSets = _woWinner == 'A'
          ? [
              [pts, 0],
              [pts, 0],
            ]
          : [
              [0, pts],
              [0, pts],
            ];
      Navigator.pop(context, _ScoreDialogResult(sets: woSets, wo: true));
      return;
    }

    final parsedSets = <List<int>>[];
    for (final pair in _controllers) {
      final aTxt = pair[0].text.trim();
      final bTxt = pair[1].text.trim();
      if (aTxt.isEmpty && bTxt.isEmpty) continue;
      final aScore = int.tryParse(aTxt);
      final bScore = int.tryParse(bTxt);
      if (aScore == null || bScore == null || aScore < 0 || bScore < 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Lütfen geçerli set skorları girin.')),
        );
        return;
      }
      parsedSets.add([aScore, bScore]);
    }

    if (parsedSets.isEmpty) {
      Navigator.pop(context, const _ScoreDialogResult(cleared: true));
      return;
    }

    Navigator.pop(context, _ScoreDialogResult(sets: parsedSets, wo: false));
  }

  Widget _buildLivePlayerBox({
    required String label,
    required String badge,
    required String sideKey,
    required int sideIdx,
    required Color accentColor,
    required bool isLeading,
  }) {
    final cs = Theme.of(context).colorScheme;
    final currentScore = _valOf(_activeSet, sideIdx);
    final isWoSelected = _wo && _woWinner == sideKey;

    return Expanded(
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(
              color: (isLeading || isWoSelected)
                  ? accentColor.withOpacity(0.10)
                  : cs.surfaceContainerHighest.withOpacity(0.35),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: (isLeading || isWoSelected)
                    ? accentColor.withOpacity(0.75)
                    : cs.outlineVariant,
                width: (isLeading || isWoSelected) ? 1.5 : 1,
              ),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: accentColor.withOpacity(0.16),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    badge,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: accentColor,
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 6),
                Text(
                  '$currentScore',
                  style: TextStyle(
                    fontSize: 96,
                    fontWeight: FontWeight.w900,
                    height: 1.0,
                    color: accentColor,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton.filledTonal(
                      padding: EdgeInsets.zero,
                      iconSize: 13,
                      constraints: const BoxConstraints.tightFor(width: 24, height: 24),
                      style: IconButton.styleFrom(
                        minimumSize: const Size(24, 24),
                        fixedSize: const Size(24, 24),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        padding: EdgeInsets.zero,
                      ),
                      onPressed: () => _stepScore(_activeSet, sideIdx, -1),
                      icon: const Icon(Icons.remove_rounded),
                      tooltip: '1 Azalt',
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      padding: EdgeInsets.zero,
                      iconSize: 13,
                      constraints: const BoxConstraints.tightFor(width: 24, height: 24),
                      style: IconButton.styleFrom(
                        minimumSize: const Size(24, 24),
                        fixedSize: const Size(24, 24),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        padding: EdgeInsets.zero,
                        backgroundColor: accentColor,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => _stepScore(_activeSet, sideIdx, 1),
                      icon: const Icon(Icons.add_rounded),
                      tooltip: '1 Artır',
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => _toggleWalkover(sideKey, !isWoSelected),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: Checkbox(
                      value: isWoSelected,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      activeColor: accentColor,
                      onChanged: (v) => _toggleWalkover(sideKey, v ?? false),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Hükmen Galip (${widget.targetPoints}-0)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: isWoSelected ? FontWeight.bold : FontWeight.w600,
                      color: isWoSelected ? accentColor : cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (setsA, setsB) = _setsWonCount();
    final winnerSide = setsA >= 2 ? 'A' : (setsB >= 2 ? 'B' : null);
    const colorA = Color(0xFF059669);
    const colorB = Color(0xFF0284C7);

    return StudioDialogFrame(
      icon: Icons.scoreboard_rounded,
      title: 'Maç #${widget.matchNo} • Skor Stüdyosu (${widget.targetPoints} Sayı)',
      subtitle: '${widget.sideALabel}  VS  ${widget.sideBLabel}',
      accentColor: winnerSide != null ? StudioPalette.emeraldGlow : StudioPalette.heroBorderAccent,
      maxWidth: 640,
      headerTrailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: winnerSide != null
              ? StudioPalette.emeraldAction
              : Colors.white.withOpacity(0.14),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: winnerSide != null ? StudioPalette.emeraldLight : Colors.white24,
          ),
        ),
        child: Text(
          'SET $setsA : $setsB',
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 12.5,
            color: Colors.white,
          ),
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Aktif Set Secici
            SegmentedButton<int>(
              segments: const [
                ButtonSegment<int>(value: 0, label: Text('1. Set')),
                ButtonSegment<int>(value: 1, label: Text('2. Set')),
                ButtonSegment<int>(value: 2, label: Text('3. Set')),
              ],
              selected: {_activeSet},
              onSelectionChanged: (sel) => setState(() => _activeSet = sel.first),
            ),
            const SizedBox(height: 12),
            // Canli + / - Skor Tabelasi + Altinda Hukmen Galip Kutucuklari
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildLivePlayerBox(
                  label: widget.sideALabel,
                  badge: winnerSide == 'A' ? '✓ KAZANDI' : 'TARAF A',
                  sideKey: 'A',
                  sideIdx: 0,
                  accentColor: colorA,
                  isLeading: winnerSide == 'A' || _valOf(_activeSet, 0) > _valOf(_activeSet, 1),
                ),
                const Padding(
                  padding: EdgeInsets.only(left: 8, right: 8, top: 64),
                  child: Text(
                    ':',
                    style: TextStyle(fontSize: 36, fontWeight: FontWeight.w900),
                  ),
                ),
                _buildLivePlayerBox(
                  label: widget.sideBLabel,
                  badge: winnerSide == 'B' ? '✓ KAZANDI' : 'TARAF B',
                  sideKey: 'B',
                  sideIdx: 1,
                  accentColor: colorB,
                  isLeading: winnerSide == 'B' || _valOf(_activeSet, 1) > _valOf(_activeSet, 0),
                ),
              ],
            ),
            const SizedBox(height: 14),
            // Modern Set Podlari (1. SET, 2. SET, 3. SET yan yana)
            Row(
              children: [
                for (int s = 0; s < 3; s++) ...[
                  if (s > 0) const SizedBox(width: 8),
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() => _activeSet = s),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                        decoration: BoxDecoration(
                          color: _activeSet == s
                              ? StudioPalette.emeraldGlow.withOpacity(isDark ? 0.16 : 0.10)
                              : (isDark ? StudioPalette.darkSurface : Colors.white),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _activeSet == s
                                ? StudioPalette.emeraldGlow
                                : (isDark ? StudioPalette.darkBorder : StudioPalette.lightBorder),
                            width: _activeSet == s ? 1.5 : 1,
                          ),
                        ),
                        child: Column(
                          children: [
                            Text(
                              '${s + 1}. SET',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w900,
                                color: _activeSet == s ? StudioPalette.emeraldAction : cs.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 5),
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
                                    controller: _controllers[s][0],
                                    keyboardType: TextInputType.number,
                                    textAlign: TextAlign.center,
                                    onTap: () => setState(() => _activeSet = s),
                                    onChanged: (_) => setState(() {
                                      _wo = false;
                                      _woWinner = null;
                                    }),
                                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                                    decoration: const InputDecoration(
                                      isDense: true,
                                      contentPadding: EdgeInsets.symmetric(vertical: 7),
                                    ),
                                  ),
                                ),
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 5),
                                  child: Text(':', style: TextStyle(fontWeight: FontWeight.w900)),
                                ),
                                Expanded(
                                  child: TextField(
                                    autocorrect: false,
                                    enableSuggestions: false,
                                    enableIMEPersonalizedLearning: false,
                                    spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                                    textCapitalization: TextCapitalization.none,
                                    inputFormatters: [TrUpperCaseFormatter()],
                                    controller: _controllers[s][1],
                                    keyboardType: TextInputType.number,
                                    textAlign: TextAlign.center,
                                    onTap: () => setState(() => _activeSet = s),
                                    onChanged: (_) => setState(() {
                                      _wo = false;
                                      _woWinner = null;
                                    }),
                                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                                    decoration: const InputDecoration(
                                      isDense: true,
                                      contentPadding: EdgeInsets.symmetric(vertical: 7),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
      footerLeading: Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: _confirmAndClearAllScores,
          icon: const Icon(Icons.cleaning_services_rounded, size: 17),
          label: const Text('Skoru Temizle'),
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
          onPressed: _save,
          icon: const Icon(Icons.check_circle_rounded, size: 18),
          label: const Text(
            'Kaydet',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}
