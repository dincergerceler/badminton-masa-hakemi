import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/badminton_core.dart';
import '../core/team_match_model.dart';
import '../core/ui_sound_service.dart';
import 'studio_dialog_frame.dart';
import 'theme_cinematic_kit.dart';

/// Kaydirmasiz, tam ekran gorunumlu, yayin kalitesinde modern Okul Sporlari /
/// Takim Musabakasi Skor Giris Studyosu.
Future<TeamMatchSheet?> showTeamScoreStudioDialog({
  required BuildContext context,
  required Tournament tournament,
  required MatchDef match,
  required TeamMatchSheet initialSheet,
}) {
  return showDialog<TeamMatchSheet>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _TeamScoreStudioDialog(
      tournament: tournament,
      match: match,
      initialSheet: initialSheet,
    ),
  );
}

class _TeamScoreStudioDialog extends StatefulWidget {
  final Tournament tournament;
  final MatchDef match;
  final TeamMatchSheet initialSheet;

  const _TeamScoreStudioDialog({
    required this.tournament,
    required this.match,
    required this.initialSheet,
  });

  @override
  State<_TeamScoreStudioDialog> createState() => _TeamScoreStudioDialogState();
}

class _TeamScoreStudioDialogState extends State<_TeamScoreStudioDialog> {
  late final TeamMatchSheet _draft;
  late final List<List<List<TextEditingController>>> _ctrls;
  late final int _targetPts;
  late final bool _requireAllFive;

  @override
  void initState() {
    super.initState();
    _draft = TeamMatchSheet.fromJson(widget.initialSheet.toJson());
    _targetPts = widget.tournament.effectiveSetPoints;
    _requireAllFive = widget.tournament.teamStageRequiresAllFive(widget.match.stage);

    _ctrls = List.generate(
      _draft.subMatches.length,
      (rIdx) {
        final sm = _draft.subMatches[rIdx];
        return List.generate(
          3,
          (sIdx) {
            final aVal = sm.sets.length > sIdx && sm.sets[sIdx].isNotEmpty
                ? '${sm.sets[sIdx][0]}'
                : '';
            final bVal = sm.sets.length > sIdx && sm.sets[sIdx].length > 1
                ? '${sm.sets[sIdx][1]}'
                : '';
            return [
              TextEditingController(text: aVal),
              TextEditingController(text: bVal),
            ];
          },
        );
      },
    );
  }

  @override
  void dispose() {
    for (final row in _ctrls) {
      for (final pair in row) {
        for (final c in pair) {
          c.dispose();
        }
      }
    }
    super.dispose();
  }

  String? _subWinner(TeamSubMatchEntry entry) {
    return entry.walkoverWinner ??
        TeamSubMatchEntry.schoolSubMatchWinner(
          entry.sets,
          targetPoints: _targetPts,
        );
  }

  (int, int) _subSetWins(TeamSubMatchEntry entry) {
    int aW = 0;
    int bW = 0;
    for (final s in entry.sets) {
      if (s.length >= 2 &&
          TeamSubMatchEntry.schoolSetFinished(
            s[0],
            s[1],
            targetPoints: _targetPts,
          )) {
        if (s[0] > s[1]) aW++;
        if (s[1] > s[0]) bW++;
      }
    }
    return (aW, bW);
  }

  int _winsForSide(String side) {
    int count = 0;
    for (final sm in _draft.subMatches) {
      if (_subWinner(sm) == side) count++;
    }
    return count;
  }

  String? _overallWinner() {
    return widget.tournament.decideTeamMatchWinner(
      stage: widget.match.stage,
      winsA: _winsForSide('A'),
      winsB: _winsForSide('B'),
    );
  }

  int _pointsAgainst(String side) {
    int total = 0;
    for (final sm in _draft.subMatches) {
      for (final s in sm.sets) {
        if (s.length >= 2) {
          total += side == 'A' ? s[1] : s[0];
        }
      }
    }
    return total;
  }

  void _syncRow(int rIdx) {
    final parsed = <List<int>>[];
    for (final pair in _ctrls[rIdx]) {
      final aV = int.tryParse(pair[0].text.trim());
      final bV = int.tryParse(pair[1].text.trim());
      if (aV != null && bV != null) {
        parsed.add([aV, bV]);
      }
    }
    _draft.subMatches[rIdx].sets = parsed;
    _draft.subMatches[rIdx].walkoverWinner = null;
    setState(() {});
  }

  void _toggleSubWalkover(int rIdx, String side) {
    UiSoundService.play(UiSoundEvent.buttonTap);
    final entry = _draft.subMatches[rIdx];
    final rowCtrls = _ctrls[rIdx];

    if (entry.walkoverWinner == side) {
      for (final pair in rowCtrls) {
        pair[0].clear();
        pair[1].clear();
      }
      entry.sets = [];
      entry.walkoverWinner = null;
      setState(() {});
      return;
    }

    final aPts = side == 'A' ? _targetPts : 0;
    final bPts = side == 'B' ? _targetPts : 0;

    rowCtrls[0][0].text = '$aPts';
    rowCtrls[0][1].text = '$bPts';
    rowCtrls[1][0].text = '$aPts';
    rowCtrls[1][1].text = '$bPts';
    rowCtrls[2][0].clear();
    rowCtrls[2][1].clear();

    entry.sets = [
      [aPts, bPts],
      [aPts, bPts],
    ];
    entry.walkoverWinner = side;
    setState(() {});
  }

  Future<void> _confirmAndClearAllScores() async {
    final hasAnyScore = _ctrls.any(
          (row) => row.any((pair) => pair[0].text.trim().isNotEmpty || pair[1].text.trim().isNotEmpty),
        ) ||
        _draft.subMatches.any((sm) => sm.walkoverWinner != null);
    if (!hasAnyScore) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Temizlenecek girilmiş skor bulunmuyor.')),
      );
      return;
    }

    final ok = await showStudioConfirmDialog(
      context: context,
      icon: Icons.cleaning_services_rounded,
      title: 'Tüm Skorları Temizle',
      subtitle: 'Maç #${_draft.matchNo} • ${_draft.teamA} — ${_draft.teamB}',
      message:
          'Bu takım karşılaşmasındaki tüm alt maç (1. Tek, 2. Tek, 3. Tek, 1. Çift, 2. Çift) set skorları temizlenecektir.\n\nDevam etmek istediğinize emin misiniz?',
      cancelLabel: 'Vazgeç',
      confirmLabel: 'Evet, Skorları Temizle',
      confirmColor: Colors.red.shade700,
      accentColor: Colors.redAccent,
    );
    if (ok && mounted) {
      _clearAllScores();
    }
  }

  void _clearAllScores() {
    for (int r = 0; r < _ctrls.length; r++) {
      for (final pair in _ctrls[r]) {
        pair[0].clear();
        pair[1].clear();
      }
      _draft.subMatches[r].sets = [];
      _draft.subMatches[r].walkoverWinner = null;
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenSize = MediaQuery.of(context).size;

    final wA = _winsForSide('A');
    final wB = _winsForSide('B');
    final overallW = _overallWinner();
    final tourPtsA = overallW == 'A' ? 2 : 0;
    final tourPtsB = overallW == 'B' ? 2 : 0;

    final double dialogW = (screenSize.width - 80).clamp(860.0, 1080.0);
    final double dialogH = (screenSize.height - 24).clamp(580.0, 920.0);
    final dStyle = UiThemeDialogStyle.of(
      context,
      accentOverride: overallW != null ? const Color(0xFF10B981) : null,
    );

    return UiThemeDialogEntrance(
      templateId: dStyle.templateId,
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        backgroundColor: dStyle.canvasColor,
        shape: dStyle.dialogShape,
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: dialogW,
          height: dialogH,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1) UST YAYIN SKORBOARD BASLIK BANDI
              _buildBroadcastHeroHeader(
                context: context,
                wA: wA,
                wB: wB,
                overallW: overallW,
                tourPtsA: tourPtsA,
                tourPtsB: tourPtsB,
              ),

              // 2) MERKEZ: TUM 5 ALT MAC KAYDIRMASIZ TEK EKRANDA
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (int idx = 0; idx < _draft.subMatches.length; idx++) ...[
                        if (idx > 0) const SizedBox(height: 6),
                        Expanded(
                          child: _buildBroadcastSubMatchCard(
                            context: context,
                            idx: idx,
                            cs: cs,
                            isDark: isDark,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // 3) ALT CANLI PUAN / AVERAJ & AKSIYON DOCK'U
              _buildBottomStandingsAndActionBar(
                context: context,
                cs: cs,
                isDark: isDark,
                wA: wA,
                wB: wB,
                overallW: overallW,
                tourPtsA: tourPtsA,
                tourPtsB: tourPtsB,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBroadcastHeroHeader({
    required BuildContext context,
    required int wA,
    required int wB,
    required String? overallW,
    required int tourPtsA,
    required int tourPtsB,
  }) {
    final stageLabel = widget.match.stage == 'G'
        ? (widget.tournament.isLeague ? 'LİG USULÜ' : '${widget.match.grup} GRUBU')
        : (kStageNames[widget.match.stage] ?? widget.match.stage).toUpperCase();
    final dStyle = UiThemeDialogStyle.of(
      context,
      accentOverride: overallW != null ? const Color(0xFF10B981) : null,
    );

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dStyle.headerGradient,
        ),
        border: Border(
          bottom: BorderSide(
            color: overallW != null
                ? const Color(0xFF10B981)
                : dStyle.accentColor.withOpacity(0.75),
            width: dStyle.borderWidth,
          ),
        ),
      ),
      child: Stack(
        children: [
          if (dStyle.templateId != 'classic')
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: UiThemeHeaderPatternPainter(
                    templateId: dStyle.templateId,
                    accent: dStyle.accentColor,
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 12, 12),
            child: Row(
        children: [
          // SOL TAKIM (A)
          Expanded(
            child: _buildHeroTeamHeader(
              teamName: _draft.teamA,
              code: _draft.codeA,
              isWinner: overallW == 'A',
              isLoser: overallW == 'B',
              alignRight: true,
              pts: tourPtsA,
              ptDiff: _draft.pointDiffA,
            ),
          ),

          const SizedBox(width: 16),

          // MERKEZ CANLI SKOR KAPSULU
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: overallW != null
                    ? const Color(0xFF34D399).withOpacity(0.85)
                    : Colors.white.withOpacity(0.22),
                width: 1.4,
              ),
              boxShadow: [
                BoxShadow(
                  color: (overallW != null
                          ? const Color(0xFF10B981)
                          : const Color(0xFF00ACC1))
                      .withOpacity(0.22),
                  blurRadius: 16,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$wA',
                      style: TextStyle(
                        fontSize: 30,
                        height: 1.0,
                        fontWeight: FontWeight.w900,
                        color: overallW == 'A'
                            ? const Color(0xFF34D399)
                            : Colors.white,
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        ':',
                        style: TextStyle(
                          fontSize: 24,
                          height: 1.0,
                          fontWeight: FontWeight.w900,
                          color: Colors.white54,
                        ),
                      ),
                    ),
                    Text(
                      '$wB',
                      style: TextStyle(
                        fontSize: 30,
                        height: 1.0,
                        fontWeight: FontWeight.w900,
                        color: overallW == 'B'
                            ? const Color(0xFF34D399)
                            : Colors.white,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF00ACC1).withOpacity(0.24),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '$stageLabel • MAÇ #${_draft.matchNo} • $_targetPts SAYI • ${_requireAllFive ? "5 MAÇ" : "3 GALİBİYET"}',
                    style: const TextStyle(
                      color: Color(0xFFBAE6FD),
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 16),

          // SAG TAKIM (B)
          Expanded(
            child: _buildHeroTeamHeader(
              teamName: _draft.teamB,
              code: _draft.codeB,
              isWinner: overallW == 'B',
              isLoser: overallW == 'A',
              alignRight: false,
              pts: tourPtsB,
              ptDiff: _draft.pointDiffB,
            ),
          ),

          const SizedBox(width: 6),

          IconButton(
            tooltip: 'Kapat',
            onPressed: () {
              UiSoundService.play(UiSoundEvent.buttonTap);
              Navigator.of(context).pop();
            },
            icon: const Icon(Icons.close_rounded, color: Colors.white70),
          ),
        ],
      ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroTeamHeader({
    required String teamName,
    required String code,
    required bool isWinner,
    required bool isLoser,
    required bool alignRight,
    required int pts,
    required int ptDiff,
  }) {
    final diffStr = ptDiff >= 0 ? '+$ptDiff' : '$ptDiff';
    final align = alignRight ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    final rowAlign = alignRight ? MainAxisAlignment.end : MainAxisAlignment.start;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: align,
      children: [
        Row(
          mainAxisAlignment: rowAlign,
          children: [
            if (!alignRight && isWinner) ...[
              _buildHeroWinnerPill(),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                teamName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: alignRight ? TextAlign.right : TextAlign.left,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.3,
                  color: isWinner
                      ? const Color(0xFF34D399)
                      : (isLoser ? Colors.white60 : Colors.white),
                ),
              ),
            ),
            if (alignRight && isWinner) ...[
              const SizedBox(width: 8),
              _buildHeroWinnerPill(),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: rowAlign,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                code,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'Puan: $pts • Sayı Av.: $diffStr',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isWinner ? const Color(0xFFA7F3D0) : Colors.white60,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildHeroWinnerPill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF059669), Color(0xFF10B981)],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF10B981).withOpacity(0.45),
            blurRadius: 8,
          ),
        ],
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.emoji_events_rounded, size: 13, color: Colors.amberAccent),
          SizedBox(width: 4),
          Text(
            'KAZANAN',
            style: TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBroadcastSubMatchCard({
    required BuildContext context,
    required int idx,
    required ColorScheme cs,
    required bool isDark,
  }) {
    final entry = _draft.subMatches[idx];
    final subWinner = _subWinner(entry);
    final (setsA, setsB) = _subSetWins(entry);
    final isDoubles = entry.isDoubles;

    final pairA = entry.playersA.where((e) => e.trim().isNotEmpty).join(' / ');
    final pairB = entry.playersB.where((e) => e.trim().isNotEmpty).join(' / ');
    final leftTitle = pairA;
    final rightTitle = pairB;

    final Color slotAccent = isDoubles ? const Color(0xFF7C3AED) : const Color(0xFF0284C7);
    final Color winColor = isDark ? const Color(0xFF34D399) : const Color(0xFF047857);

    final Color cardBg = subWinner != null
        ? (isDark ? const Color(0xFF0F2420) : const Color(0xFFF0FDF7))
        : (isDark ? const Color(0xFF151E2E) : Colors.white);
    final Color cardBorder = subWinner != null
        ? const Color(0xFF10B981).withOpacity(isDark ? 0.65 : 0.55)
        : (isDark ? const Color(0xFF253248) : const Color(0xFFDCE4EE));

    final isWoA = entry.walkoverWinner == 'A';
    final isWoB = entry.walkoverWinner == 'B';
    final statusLabel = entry.walkoverWinner != null
        ? 'Hükmen ($setsA-$setsB)'
        : ((setsA > 0 || setsB > 0) ? 'Set $setsA-$setsB' : 'Bekliyor');

    Widget walkoverButton({
      required String side,
      required bool active,
      required String label,
    }) {
      const activeBg = Color(0xFFD97706);
      final fg = active
          ? Colors.white
          : (isDark ? Colors.amber.shade200 : const Color(0xFFB45309));
      final bg = active
          ? activeBg
          : Colors.amber.withOpacity(isDark ? 0.14 : 0.10);
      final border = active
          ? activeBg
          : Colors.amber.shade700.withOpacity(0.45);
      return Tooltip(
        message: active
            ? 'Hükmen galibiyeti kaldırmak için tekrar tıklayın'
            : '${side == "A" ? _draft.teamA : _draft.teamB} lehine $_targetPts-0, $_targetPts-0 hükmen galip işaretle',
        child: Material(
          color: bg,
          borderRadius: BorderRadius.circular(7),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _toggleSubWalkover(idx, side),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: border, width: active ? 1.2 : 0.9),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    active ? Icons.gavel_rounded : Icons.flag_outlined,
                    size: 12,
                    color: fg,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: fg,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cardBorder, width: subWinner != null ? 1.5 : 1.1),
        boxShadow: [
          BoxShadow(
            color: (subWinner != null ? const Color(0xFF10B981) : Colors.black)
                .withOpacity(isDark ? 0.16 : 0.045),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // SOL: KATEGORI ROZETI & SET SKORU
              SizedBox(
                width: 88,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: slotAccent.withOpacity(isDark ? 0.24 : 0.12),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: slotAccent.withOpacity(0.45)),
                      ),
                      child: Text(
                        entry.slot,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: isDark ? Colors.white : slotAccent,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Icon(
                          subWinner != null
                              ? Icons.check_circle_rounded
                              : Icons.sports_tennis_rounded,
                          size: 12.5,
                          color: subWinner != null ? winColor : cs.onSurfaceVariant,
                        ),
                        const SizedBox(width: 3),
                        Flexible(
                          child: Text(
                            statusLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: subWinner != null ? winColor : cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              // TARAF A SPORCU KUTUSU
              Expanded(
                flex: 5,
                child: _buildPlayerSideBanner(
                  title: leftTitle,
                  isWinner: subWinner == 'A',
                  isLoser: subWinner == 'B',
                  alignRight: true,
                  isDark: isDark,
                  winColor: winColor,
                  cs: cs,
                ),
              ),

              const SizedBox(width: 10),

              // MERKEZ: 3 MODERN SET PODU (S1, S2, S3)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int sIdx = 0; sIdx < 3; sIdx++) ...[
                    if (sIdx > 0) const SizedBox(width: 6),
                    _buildSetScorePod(
                      rIdx: idx,
                      sIdx: sIdx,
                      cs: cs,
                      isDark: isDark,
                    ),
                  ],
                ],
              ),

              const SizedBox(width: 10),

              // TARAF B SPORCU KUTUSU
              Expanded(
                flex: 5,
                child: _buildPlayerSideBanner(
                  title: rightTitle,
                  isWinner: subWinner == 'B',
                  isLoser: subWinner == 'A',
                  alignRight: false,
                  isDark: isDark,
                  winColor: winColor,
                  cs: cs,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          // ALT SERIT: HUKMEN GALIP SECENEKLERI (15-0 veya 21-0)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              walkoverButton(
                side: 'A',
                active: isWoA,
                label: 'Hükmen Galip ${_draft.codeA} ($_targetPts-0)',
              ),
              const SizedBox(width: 10),
              walkoverButton(
                side: 'B',
                active: isWoB,
                label: 'Hükmen Galip ${_draft.codeB} ($_targetPts-0)',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPlayerSideBanner({
    required String title,
    required bool isWinner,
    required bool isLoser,
    required bool alignRight,
    required bool isDark,
    required Color winColor,
    required ColorScheme cs,
  }) {
    if (!isWinner) {
      return Container(
        constraints: const BoxConstraints(minHeight: 38),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withOpacity(0.03)
              : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark ? Colors.white10 : const Color(0xFFE6EDF5),
          ),
        ),
        alignment: alignRight ? Alignment.centerRight : Alignment.centerLeft,
        child: Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: alignRight ? TextAlign.right : TextAlign.left,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: isLoser
                ? cs.onSurfaceVariant.withOpacity(0.55)
                : cs.onSurface,
          ),
        ),
      );
    }

    return Container(
      constraints: const BoxConstraints(minHeight: 38),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: alignRight ? Alignment.centerRight : Alignment.centerLeft,
          end: alignRight ? Alignment.centerLeft : Alignment.centerRight,
          colors: isDark
              ? [const Color(0xFF065F46).withOpacity(0.65), const Color(0xFF064E3B).withOpacity(0.32)]
              : [const Color(0xFFD1FAE5), const Color(0xFFECFDF5)],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFF10B981),
          width: 1.5,
        ),
      ),
      child: Row(
        mainAxisAlignment: alignRight ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (!alignRight) ...[
            _buildMicroWinBadge(),
            const SizedBox(width: 7),
          ],
          Flexible(
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: alignRight ? TextAlign.right : TextAlign.left,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w900,
                color: winColor,
              ),
            ),
          ),
          if (alignRight) ...[
            const SizedBox(width: 7),
            _buildMicroWinBadge(),
          ],
        ],
      ),
    );
  }

  Widget _buildMicroWinBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
      decoration: BoxDecoration(
        color: const Color(0xFF059669),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_rounded, size: 12, color: Colors.white),
          SizedBox(width: 2),
          Text(
            'KAZANDI',
            style: TextStyle(
              color: Colors.white,
              fontSize: 9.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSetScorePod({
    required int rIdx,
    required int sIdx,
    required ColorScheme cs,
    required bool isDark,
  }) {
    final aCtrl = _ctrls[rIdx][sIdx][0];
    final bCtrl = _ctrls[rIdx][sIdx][1];
    final aVal = int.tryParse(aCtrl.text.trim());
    final bVal = int.tryParse(bCtrl.text.trim());
    final isFinished = aVal != null &&
        bVal != null &&
        TeamSubMatchEntry.schoolSetFinished(aVal, bVal, targetPoints: _targetPts);
    final aWonSet = isFinished && aVal > bVal;
    final bWonSet = isFinished && bVal > aVal;

    final podBg = isFinished
        ? (isDark ? const Color(0xFF132C26) : const Color(0xFFEBFBF3))
        : (isDark ? const Color(0xFF0E1624) : const Color(0xFFF1F5F9));
    final podBorder = isFinished
        ? const Color(0xFF10B981).withOpacity(0.75)
        : (isDark ? const Color(0xFF283750) : const Color(0xFFCBD5E1));

    Widget scoreInput(TextEditingController ctrl, bool wonSide) {
      return SizedBox(
        width: 40,
        height: 28,
        child: TextField(
          controller: ctrl,
          textAlign: TextAlign.center,
          textAlignVertical: TextAlignVertical.center,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(2),
          ],
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w900,
            color: wonSide
                ? (isDark ? const Color(0xFF34D399) : const Color(0xFF047857))
                : (isDark ? Colors.white : const Color(0xFF0F172A)),
          ),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: wonSide
                ? const Color(0xFF10B981).withOpacity(isDark ? 0.22 : 0.16)
                : (isDark ? const Color(0xFF1B263B) : Colors.white),
            contentPadding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(
                color: wonSide
                    ? const Color(0xFF10B981)
                    : (isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(
                color: wonSide
                    ? const Color(0xFF10B981)
                    : (isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: cs.primary, width: 1.8),
            ),
          ),
          onChanged: (_) => _syncRow(rIdx),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(5, 3, 5, 4),
      decoration: BoxDecoration(
        color: podBg,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: podBorder, width: isFinished ? 1.3 : 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${sIdx + 1}. SET',
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.4,
              color: isFinished
                  ? (isDark ? const Color(0xFF34D399) : const Color(0xFF047857))
                  : cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              scoreInput(aCtrl, aWonSet),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Text(
                  ':',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
              scoreInput(bCtrl, bWonSet),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBottomStandingsAndActionBar({
    required BuildContext context,
    required ColorScheme cs,
    required bool isDark,
    required int wA,
    required int wB,
    required String? overallW,
    required int tourPtsA,
    required int tourPtsB,
  }) {
    final ptsForA = _draft.totalPointsA;
    final ptsAgA = _pointsAgainst('A');
    final ptsForB = _draft.totalPointsB;
    final ptsAgB = _pointsAgainst('B');

    Widget compactTeamStat({
      required String name,
      required bool isWinner,
      required bool isLoser,
      required int tourPts,
      required int wins,
      required int losses,
      required int ptsFor,
      required int ptsAg,
      required int ptDiff,
    }) {
      final diffStr = ptDiff >= 0 ? '+$ptDiff' : '$ptDiff';
      final winColor = isDark ? const Color(0xFF34D399) : const Color(0xFF047857);
      final status = isWinner
          ? 'GALİP'
          : (isLoser ? 'MAĞLUP' : (wins > 0 || losses > 0 ? 'DEVAM' : 'BEKLİYOR'));

      return Expanded(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: isWinner
                ? Colors.green.withOpacity(isDark ? 0.22 : 0.14)
                : (isDark ? const Color(0xFF151E2E) : Colors.white),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isWinner
                  ? const Color(0xFF10B981)
                  : (isDark ? const Color(0xFF253248) : const Color(0xFFD5DFEA)),
              width: isWinner ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              if (isWinner) ...[
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: const Color(0xFF059669),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Icon(
                    Icons.emoji_events_rounded,
                    size: 17,
                    color: Colors.amberAccent,
                  ),
                ),
                const SizedBox(width: 9),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 12.5,
                              color: isWinner ? winColor : cs.onSurface,
                            ),
                          ),
                        ),
                        if (isWinner) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFF059669),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'KAZANAN',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$status • Alt Maç: $wins-$losses • Sayı: $ptsFor-$ptsAg ($diffStr)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: isWinner ? FontWeight.w700 : FontWeight.w500,
                        color: isWinner ? winColor : cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: isWinner
                      ? const Color(0xFF059669)
                      : cs.surfaceContainerHighest.withOpacity(0.7),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$tourPts P',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                    color: isWinner ? Colors.white : cs.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0B111C) : Colors.white,
        border: Border(
          top: BorderSide(
            color: isDark ? const Color(0xFF1F2B3E) : const Color(0xFFDCE4EE),
          ),
        ),
      ),
      child: Row(
        children: [
          compactTeamStat(
            name: _draft.teamA,
            isWinner: overallW == 'A',
            isLoser: overallW == 'B',
            tourPts: tourPtsA,
            wins: wA,
            losses: wB,
            ptsFor: ptsForA,
            ptsAg: ptsAgA,
            ptDiff: _draft.pointDiffA,
          ),
          const SizedBox(width: 10),
          compactTeamStat(
            name: _draft.teamB,
            isWinner: overallW == 'B',
            isLoser: overallW == 'A',
            tourPts: tourPtsB,
            wins: wB,
            losses: wA,
            ptsFor: ptsForB,
            ptsAg: ptsAgB,
            ptDiff: _draft.pointDiffB,
          ),
          const SizedBox(width: 14),
          IconButton(
            tooltip: 'Tüm Skorları Temizle',
            onPressed: _confirmAndClearAllScores,
            icon: const Icon(Icons.cleaning_services_rounded, size: 20),
          ),
          const SizedBox(width: 4),
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('İptal'),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF059669),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            ),
            onPressed: () => Navigator.of(context).pop(_draft),
            icon: const Icon(Icons.check_circle_rounded, size: 19),
            label: const Text(
              'Skorları Kaydet',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}
