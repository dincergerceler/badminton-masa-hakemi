import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/badminton_core.dart';
import '../core/smart_draw_engine.dart';
import 'studio_dialog_frame.dart';

/// Il Birinciligi kura motorunun (ayni kulup ayrimi, seri basi, regulasyon BAY)
/// urettigi bir kura onizleme sonucu.
class IlDrawProposal {
  final List<PlayerEntry> players;
  final int conflicts;
  final bool regulationApplied;
  final String signature;
  final DrawAuditReport audit;

  const IlDrawProposal({
    required this.players,
    required this.conflicts,
    required this.regulationApplied,
    required this.signature,
    this.audit = const DrawAuditReport(conflicts: [], totalPenalty: 0),
  });

  static String signatureOf(List<PlayerEntry> players) {
    return SmartDrawEngine.signatureOf(players);
  }
}

/// Il Birinciligi modu icin tum kulup/seri basi/regulasyon BAY ayarlarini koruyan
/// animasyonlu Broadcast Studio kura cekim penceresi.
Future<IlDrawProposal?> showIlAnimatedDrawDialog({
  required BuildContext context,
  required Tournament tournament,
  required IlDrawProposal Function({String? previousSignature}) generateProposal,
  required Map<String, int> seedAssignments,
  required bool avoidSameClub,
  required bool keepExisting,
  required bool useRegulationByes,
  String? currentBoardSignature,
}) {
  return showDialog<IlDrawProposal>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _IlAnimatedDrawStudioDialog(
      tournament: tournament,
      generateProposal: generateProposal,
      seedAssignments: seedAssignments,
      avoidSameClub: avoidSameClub,
      keepExisting: keepExisting,
      useRegulationByes: useRegulationByes,
      currentBoardSignature: currentBoardSignature,
    ),
  );
}

class _IlAnimatedDrawStudioDialog extends StatefulWidget {
  final Tournament tournament;
  final IlDrawProposal Function({String? previousSignature}) generateProposal;
  final Map<String, int> seedAssignments;
  final bool avoidSameClub;
  final bool keepExisting;
  final bool useRegulationByes;
  final String? currentBoardSignature;

  const _IlAnimatedDrawStudioDialog({
    required this.tournament,
    required this.generateProposal,
    required this.seedAssignments,
    required this.avoidSameClub,
    required this.keepExisting,
    required this.useRegulationByes,
    required this.currentBoardSignature,
  });

  @override
  State<_IlAnimatedDrawStudioDialog> createState() =>
      _IlAnimatedDrawStudioDialogState();
}

class _IlAnimatedDrawStudioDialogState extends State<_IlAnimatedDrawStudioDialog>
    with TickerProviderStateMixin {
  late final List<String> _allSlotCodes;
  late final AnimationController _drumCtrl;

  Timer? _shuffleTimer;
  Timer? _lockTimer;

  bool _isAnimating = true;
  int _drawRound = 0;
  String? _lastSignature;

  IlDrawProposal? _proposal;
  Map<String, PlayerEntry> _byCode = {};
  Map<String, String> _displayName = {};
  Set<String> _lockedSlots = {};
  String? _justLockedSlot;
  double _animProgress = 0.0;

  @override
  void initState() {
    super.initState();
    _allSlotCodes = [for (final p in widget.tournament.players) p.kura];
    _lastSignature = widget.currentBoardSignature;
    _drumCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _startAnimatedDraw();
    });
  }

  @override
  void dispose() {
    _shuffleTimer?.cancel();
    _lockTimer?.cancel();
    _drumCtrl.dispose();
    super.dispose();
  }

  static bool _isEntryBay(PlayerEntry? p) {
    if (p == null) return true;
    final up = p.ad.trim().toUpperCase();
    return up.isEmpty || up == 'BAY' || up == 'BYE';
  }

  static int _lockStepMsForSlotCount(int totalSlots) {
    if (totalSlots <= 8) return 420;
    if (totalSlots <= 16) return 280;
    if (totalSlots <= 32) return 155;
    return 95;
  }

  String _seedKeyOf(PlayerEntry p) =>
      '${p.ad.trim().toUpperCase()}||${p.kulup.trim().toUpperCase()}';

  void _startAnimatedDraw() {
    _shuffleTimer?.cancel();
    _lockTimer?.cancel();

    final nextProposal = widget.generateProposal(previousSignature: _lastSignature);
    _proposal = nextProposal;
    _lastSignature = nextProposal.signature;
    _byCode = {for (final p in nextProposal.players) p.kura: p};
    _drawRound++;

    final realNames = [
      for (final p in nextProposal.players)
        if (!_isEntryBay(p)) p.ad.trim(),
    ];
    final bayCodes = <String>{
      for (final code in _allSlotCodes)
        if (_isEntryBay(_byCode[code])) code,
    };

    final rng = math.Random();
    setState(() {
      _isAnimating = true;
      _lockedSlots = <String>{};
      _justLockedSlot = null;
      _animProgress = 0.05;
      _displayName = {
        for (final code in _allSlotCodes)
          code: bayCodes.contains(code)
              ? 'BAY'
              : (realNames.isNotEmpty ? realNames[rng.nextInt(realNames.length)] : ''),
      };
    });

    _drumCtrl.repeat();

    // Faz 1: Dengeli ve heyecanli kura karistirma (~2.0 sn)
    int tick = 0;
    const int shuffleTicks = 18;
    _shuffleTimer = Timer.periodic(const Duration(milliseconds: 110), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      tick++;
      setState(() {
        _animProgress = (tick / shuffleTicks) * 0.42;
        for (final code in _allSlotCodes) {
          if (_lockedSlots.contains(code)) continue;
          if (bayCodes.contains(code)) {
            _displayName[code] = 'BAY';
          } else if (realNames.isNotEmpty) {
            _displayName[code] = realNames[rng.nextInt(realNames.length)];
          }
        }
      });

      if (tick >= shuffleTicks) {
        timer.cancel();
        _startStaggeredLockIn(bayCodes, realNames);
      }
    });
  }

  void _startStaggeredLockIn(Set<String> bayCodes, List<String> realNames) {
    final rng = math.Random();
    int lockIdx = 0;
    final total = _allSlotCodes.length;
    final stepMs = _lockStepMsForSlotCount(total);

    _lockTimer = Timer.periodic(Duration(milliseconds: stepMs), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (lockIdx >= total) {
        timer.cancel();
        _drumCtrl.stop();
        setState(() {
          _isAnimating = false;
          _justLockedSlot = null;
          _animProgress = 1.0;
        });
        return;
      }

      final code = _allSlotCodes[lockIdx];
      lockIdx++;

      final entry = _byCode[code];
      setState(() {
        _lockedSlots.add(code);
        _justLockedSlot = code;
        _displayName[code] = _isEntryBay(entry) ? 'BAY' : entry!.ad.trim();
        _animProgress = 0.42 + (lockIdx / total) * 0.58;

        for (final other in _allSlotCodes) {
          if (_lockedSlots.contains(other)) continue;
          if (bayCodes.contains(other)) {
            _displayName[other] = 'BAY';
          } else if (realNames.isNotEmpty) {
            _displayName[other] = realNames[rng.nextInt(realNames.length)];
          }
        }
      });
    });
  }

  Future<void> _confirmAndReroll() async {
    final ok = await showStudioConfirmDialog(
      context: context,
      icon: Icons.casino_rounded,
      title: 'Tekrar Kura Çekilsin mi?',
      subtitle: '${widget.tournament.category} • Kura Stüdyosu',
      message:
          'Mevcut kura önizlemesi iptal edilip aynı kulüp ayrımı, seri başı ve regülasyon ayarları korunarak sporcular yeniden karıştırılacaktır.\n\nOnaylıyor musunuz?',
      cancelLabel: 'Vazgeç',
      confirmLabel: 'Evet, Tekrar Çek',
      confirmColor: StudioPalette.emeraldAction,
    );
    if (ok && mounted) {
      _startAnimatedDraw();
    }
  }

  Widget _buildActiveRuleChip({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withOpacity(0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSlotRow({
    required BuildContext context,
    required String code,
    required ColorScheme cs,
    required bool isDark,
  }) {
    final isLocked = _lockedSlots.contains(code);
    final isJustLocked = _justLockedSlot == code;
    final entry = _byCode[code];
    final finalIsBay = _isEntryBay(entry);
    final shownText = _displayName[code] ?? (finalIsBay ? 'BAY' : '');
    final isBayVisual = (isLocked && finalIsBay) || (!isLocked && shownText == 'BAY');
    final clubText = (isLocked && !finalIsBay) ? (entry?.kulup.trim() ?? '') : '';
    final seedLevel =
        (isLocked && !finalIsBay && entry != null) ? widget.seedAssignments[_seedKeyOf(entry)] : null;
    final hasConflictHere =
        !_isAnimating &&
        isLocked &&
        !finalIsBay &&
        (_proposal?.audit.affectedSlotCodes.contains(code) ?? false);

    final Color cardBg;
    final Color borderColor;
    if (isBayVisual) {
      cardBg = Colors.amber.withOpacity(isDark ? 0.16 : 0.12);
      borderColor = Colors.amber.shade700.withOpacity(isJustLocked ? 0.95 : 0.55);
    } else if (hasConflictHere) {
      cardBg = Colors.deepOrange.withOpacity(isDark ? 0.20 : 0.10);
      borderColor = Colors.deepOrange.shade600;
    } else if (isJustLocked) {
      cardBg = StudioPalette.emeraldAction.withOpacity(isDark ? 0.28 : 0.16);
      borderColor = StudioPalette.emeraldAction;
    } else if (isLocked) {
      cardBg = isDark ? StudioPalette.darkSurface : Colors.white;
      borderColor = StudioPalette.emeraldAction.withOpacity(0.45);
    } else {
      cardBg = cs.surfaceContainerHighest.withOpacity(isDark ? 0.30 : 0.45);
      borderColor = cs.outlineVariant.withOpacity(0.5);
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: borderColor,
          width: isJustLocked ? 2.0 : 1.1,
        ),
        boxShadow: isJustLocked
            ? [
                BoxShadow(
                  color: (isBayVisual ? Colors.amber : StudioPalette.emeraldAction)
                      .withOpacity(0.30),
                  blurRadius: 12,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isBayVisual
                  ? Colors.amber.shade700
                  : (isLocked
                      ? StudioPalette.emeraldAction
                      : cs.primary.withOpacity(0.16)),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Text(
              code,
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 11.5,
                color: (isBayVisual || isLocked) ? Colors.white : cs.primary,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  shownText.isEmpty ? '—' : shownText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: isLocked ? FontWeight.w800 : FontWeight.w600,
                    fontSize: 12.5,
                    color: isBayVisual
                        ? (isDark ? Colors.amber.shade200 : Colors.amber.shade900)
                        : cs.onSurface,
                  ),
                ),
                if (clubText.isNotEmpty)
                  Text(
                    clubText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          if (seedLevel != null) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: seedLevel == 1
                    ? Colors.amber.withOpacity(0.24)
                    : Colors.blueGrey.withOpacity(0.20),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: seedLevel == 1
                      ? Colors.amber.shade700.withOpacity(0.65)
                      : Colors.blueGrey.withOpacity(0.55),
                ),
              ),
              child: Text(
                'S$seedLevel',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  color: seedLevel == 1
                      ? (isDark ? Colors.amber.shade200 : Colors.amber.shade900)
                      : (isDark ? Colors.blueGrey.shade200 : Colors.blueGrey.shade800),
                ),
              ),
            ),
          ],
          if (hasConflictHere) ...[
            const SizedBox(width: 5),
            Tooltip(
              message: 'Mecburi kulüp / eleme eşleşmesi — Antrenörü bilgilendirin',
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.deepOrange.shade600,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  '⚠ MECBURİ',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(width: 6),
          if (isLocked)
            Icon(
              hasConflictHere
                  ? Icons.warning_amber_rounded
                  : (isBayVisual ? Icons.beach_access_rounded : Icons.check_circle_rounded),
              size: 16,
              color: hasConflictHere
                  ? Colors.deepOrange.shade600
                  : (isBayVisual ? Colors.amber.shade700 : StudioPalette.emeraldAction),
            )
          else
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: cs.primary.withOpacity(0.65),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tournament;
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final proposal = _proposal;
    final totalReal = proposal == null
        ? 0
        : proposal.players.where((p) => !_isEntryBay(p)).length;
    final totalBay = _allSlotCodes.length - totalReal;

    return StudioDialogFrame(
      icon: Icons.casino_rounded,
      title: 'Kura Çekim Stüdyosu — ${t.category}',
      subtitle: _isAnimating
          ? 'Kura #$_drawRound çekiliyor... Sporcular kurallara göre yerleştiriliyor'
          : 'Kura #$_drawRound hazır • $totalReal Sporcu • $totalBay BAY',
      fullViewport: true,
      headerTrailing: RotationTransition(
        turns: _drumCtrl,
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withOpacity(0.14),
            border: Border.all(
              color: StudioPalette.heroBorderAccent.withOpacity(0.75),
            ),
          ),
          child: const Icon(
            Icons.auto_awesome_rounded,
            color: Colors.white,
            size: 18,
          ),
        ),
      ),
      bodyPadding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Durum & aktif kurallar cubugu
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isDark ? StudioPalette.darkSurface : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isDark ? StudioPalette.darkBorder : StudioPalette.lightBorder,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (widget.avoidSameClub)
                      _buildActiveRuleChip(
                        icon: Icons.shield_outlined,
                        label: 'Aynı Kulüp Ayrımı Aktif',
                        color: StudioPalette.emeraldAction,
                      ),
                    if (widget.keepExisting)
                      _buildActiveRuleChip(
                        icon: Icons.lock_outline_rounded,
                        label: 'Mevcut Yerler Korundu',
                        color: const Color(0xFF0284C7),
                      ),
                    if (widget.useRegulationByes)
                      _buildActiveRuleChip(
                        icon: Icons.table_chart_outlined,
                        label: 'Regülasyon BAY Aktif',
                        color: const Color(0xFFD97706),
                      ),
                    if (widget.seedAssignments.isNotEmpty)
                      _buildActiveRuleChip(
                        icon: Icons.stars_rounded,
                        label: '${widget.seedAssignments.length} Seri Başı',
                        color: const Color(0xFF7C3AED),
                      ),
                    if (!_isAnimating && proposal != null)
                      _buildActiveRuleChip(
                        icon: !proposal.audit.hasCoachAlerts
                            ? Icons.verified_rounded
                            : Icons.warning_amber_rounded,
                        label: !proposal.audit.hasCoachAlerts
                            ? 'Kulüp Çakışması Yok • Seri Başları Finalde'
                            : '${proposal.audit.coachAlerts.length} Mecburi Eşleşme Uyarısı',
                        color: !proposal.audit.hasCoachAlerts
                            ? StudioPalette.emeraldAction
                            : Colors.deepOrange.shade700,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    minHeight: 7,
                    value: _animProgress.clamp(0.0, 1.0),
                    backgroundColor: cs.surfaceContainerHighest,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      _isAnimating
                          ? StudioPalette.heroBorderAccent
                          : (proposal?.audit.hasCoachAlerts == true
                              ? Colors.deepOrange.shade600
                              : StudioPalette.emeraldAction),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (!_isAnimating && proposal != null && proposal.audit.hasCoachAlerts) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              decoration: BoxDecoration(
                color: Colors.deepOrange.withOpacity(isDark ? 0.18 : 0.09),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.deepOrange.shade600,
                  width: 1.5,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.campaign_rounded,
                        color: isDark ? Colors.orange.shade300 : Colors.deepOrange.shade700,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'MECBURİ EŞLEŞME BİLDİRİMİ — ANTRENÖR BİLGİLENDİRİLMELİ (${proposal.audit.coachAlerts.length})',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 12.5,
                            color: isDark ? Colors.orange.shade200 : Colors.deepOrange.shade900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 112),
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final alert in proposal.audit.coachAlerts)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '• ',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      color: isDark
                                          ? Colors.orange.shade300
                                          : Colors.deepOrange.shade800,
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(
                                      alert.reason,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: isDark
                                            ? Colors.orange.shade100
                                            : Colors.deepOrange.shade900,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),

          // Gruplar / Eleme tablosu canli kura yerlesimi
          Expanded(
            child: SingleChildScrollView(
              child: LayoutBuilder(
                builder: (gridCtx, constraints) {
                  final groupCount = t.groups.length;
                  final int cols = groupCount == 1
                      ? 1
                      : (constraints.maxWidth >= 1040
                          ? math.min(4, groupCount)
                          : (constraints.maxWidth >= 680 ? math.min(2, groupCount) : 1));
                  final cardWidth =
                      (constraints.maxWidth - (cols - 1) * 10) / cols;

                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final g in t.groups)
                        SizedBox(
                          width: cardWidth,
                          child: Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? StudioPalette.darkSurface.withOpacity(0.75)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(
                                color: isDark
                                    ? StudioPalette.darkBorder
                                    : StudioPalette.lightBorder,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 14,
                                      backgroundColor: StudioPalette.emeraldAction
                                          .withOpacity(0.15),
                                      child: Text(
                                        t.isDirectKnockout
                                            ? t.directKnockoutStage
                                            : g,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 11.5,
                                          color: StudioPalette.emeraldAction,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        t.isDirectKnockout
                                            ? '${t.directKnockoutStageName} (Direkt Eleme)'
                                            : (t.isLeague
                                                ? '$g Grubu (Lig Usulü)'
                                                : '$g Grubu'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w900,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                for (int pos = 1;
                                    pos <= t.effectiveGroupSize;
                                    pos++) ...[
                                  if (pos > 1) const SizedBox(height: 6),
                                  _buildSlotRow(
                                    context: context,
                                    code: '$g$pos',
                                    cs: cs,
                                    isDark: isDark,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
      footerLeading: _isAnimating
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: StudioPalette.heroBorderAccent,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Kura çekimi sürüyor (${_lockedSlots.length} / ${_allSlotCodes.length})...',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
              ],
            )
          : Text(
              'Beğenmezseniz "Tekrar Kura Çek" ile kuralları koruyarak yeni kura çekebilirsiniz.',
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: const Text('İptal'),
        ),
        OutlinedButton.icon(
          onPressed: _isAnimating ? null : _confirmAndReroll,
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: const Text('Tekrar Kura Çek'),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: StudioPalette.emeraldAction,
            foregroundColor: Colors.white,
          ),
          onPressed: (_isAnimating || _proposal == null)
              ? null
              : () => Navigator.of(context).pop(_proposal),
          icon: const Icon(Icons.check_circle_rounded, size: 18),
          label: const Text(
            'Kurayı Onayla ve Uygula',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }
}
