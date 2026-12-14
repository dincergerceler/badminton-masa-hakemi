import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/badminton_core.dart';
import 'studio_dialog_frame.dart';

/// Kura cekimine katilacak bir okul takiminin tum kadro ve antrenor bilgileri.
class SchoolDrawTeam {
  final String schoolName;
  final String kulup;
  final List<String> players;
  final List<String> coaches;

  const SchoolDrawTeam({
    required this.schoolName,
    this.kulup = '',
    this.players = const [],
    this.coaches = const [],
  });

  String get coachSummary =>
      coaches.where((c) => c.trim().isNotEmpty).join(' / ');
}

/// Kura cekimi onaylandiginda donen sonuc modeli.
class SchoolDrawOutcome {
  /// Kura kodu (A1, B2...) -> yerlesen takim (null ise BAY).
  final Map<String, SchoolDrawTeam?> assignments;

  /// Kapasite fazlasindan dolayi havuzda kalan takimlar.
  final List<SchoolDrawTeam> overflowTeams;

  /// Kullanicinin sectigi BAY modu (false = Otomatik, true = Manuel).
  final bool manualBayMode;

  /// Secili BAY kura kodlari (orn. {'B2'}).
  final Set<String> baySlots;

  const SchoolDrawOutcome({
    required this.assignments,
    required this.overflowTeams,
    required this.manualBayMode,
    required this.baySlots,
  });
}

/// Okul Sporlari kura algoritmasi (test edilebilir saf yardimci sinif).
class SchoolDrawEngine {
  /// Kapasiteye gore otomatik ve dengeli BAY slotlarini belirler.
  /// Ornegin 2 grup x 4 (8 slot) ve 7 takim -> {'B4'}; 6 takim -> {'B4', 'A4'}.
  static Set<String> computeAutoBaySlots({
    required List<String> groups,
    required int groupSize,
    required int bayCount,
  }) {
    if (bayCount <= 0 || groups.isEmpty || groupSize <= 0) {
      return <String>{};
    }
    final result = <String>{};
    // Direkt eleme modunda (E1..E16) once cift siralari (E2, E4, ...) sondan basa BAY yap ki iki BAY eslesmesin
    if (groups.length == 1 && groups.first == 'E') {
      for (int pos = groupSize; pos >= 1 && result.length < bayCount; pos--) {
        if (pos.isEven) result.add('E$pos');
      }
      for (int pos = groupSize; pos >= 1 && result.length < bayCount; pos--) {
        if (pos.isOdd) result.add('E$pos');
      }
      return result;
    }
    // Sondan basa dogru her grubun en alt sirasindan dengeli sekilde BAY yerlestir
    for (int pos = groupSize; pos >= 1 && result.length < bayCount; pos--) {
      for (int gIdx = groups.length - 1; gIdx >= 0 && result.length < bayCount; gIdx--) {
        result.add('${groups[gIdx]}$pos');
      }
    }
    return result;
  }

  /// Tum takimlari secili BAY slotlari disindaki kura siralarina rastgele dagitir.
  /// [previousSignature] verilirse (ve en az 2 takim varsa) her cekimde farkli bir
  /// dizilim uretmeyi garanti eder; coklu grupta mumkunse grup uyelerini de degistirir.
  static ({Map<String, SchoolDrawTeam?> assignments, List<SchoolDrawTeam> overflow})
      generateDraw({
    required List<String> allSlotCodes,
    required List<SchoolDrawTeam> teams,
    required Set<String> baySlots,
    String? previousSignature,
    math.Random? random,
  }) {
    final rng = random ?? math.Random.secure();
    final activeSlots = allSlotCodes.where((code) => !baySlots.contains(code)).toList();

    List<SchoolDrawTeam> bestShuffled = List<SchoolDrawTeam>.from(teams);
    final int maxAttempts = teams.length > 1 ? 40 : 1;

    Map<String, SchoolDrawTeam?> buildMap(List<SchoolDrawTeam> ordered) {
      final map = <String, SchoolDrawTeam?>{};
      for (final code in allSlotCodes) {
        map[code] = null;
      }
      final count = math.min(activeSlots.length, ordered.length);
      for (int i = 0; i < count; i++) {
        map[activeSlots[i]] = ordered[i];
      }
      return map;
    }

    Map<String, SchoolDrawTeam?>? candidate;
    for (int attempt = 0; attempt < maxAttempts; attempt++) {
      final shuffled = List<SchoolDrawTeam>.from(teams);
      // Fisher-Yates karistirma
      for (int i = shuffled.length - 1; i > 0; i--) {
        final j = rng.nextInt(i + 1);
        final tmp = shuffled[i];
        shuffled[i] = shuffled[j];
        shuffled[j] = tmp;
      }
      final built = buildMap(shuffled);
      final sig = signatureOf(allSlotCodes, built);
      bestShuffled = shuffled;
      candidate = built;
      if (previousSignature == null || sig != previousSignature) {
        break;
      }
    }

    // Son guvenlik: 2+ takim varsa ve sans eseri ayni geldiyse ilk iki takimi yer degistir
    if (candidate != null &&
        previousSignature != null &&
        signatureOf(allSlotCodes, candidate) == previousSignature &&
        bestShuffled.length >= 2 &&
        activeSlots.length >= 2) {
      final tmp = bestShuffled[0];
      bestShuffled[0] = bestShuffled[1];
      bestShuffled[1] = tmp;
      candidate = buildMap(bestShuffled);
    }

    final finalMap = candidate ?? buildMap(bestShuffled);
    final placedCount = math.min(activeSlots.length, bestShuffled.length);
    final overflow = bestShuffled.length > placedCount
        ? bestShuffled.sublist(placedCount)
        : const <SchoolDrawTeam>[];

    return (assignments: finalMap, overflow: overflow);
  }

  static String signatureOf(
    List<String> orderedSlots,
    Map<String, SchoolDrawTeam?> assignments,
  ) {
    return [
      for (final code in orderedSlots)
        '$code=${trUpper((assignments[code]?.schoolName ?? 'BAY').trim())}',
    ].join('|');
  }
}

enum _DrawStage {
  confirmAndSetup,
  animating,
  previewResult,
}

/// Okul Sporlari icin onayli, otomatik/manuel BAY secimli ve canli animasyonlu
/// modern kura cekim penceresi.
Future<SchoolDrawOutcome?> showSchoolDrawStudioDialog({
  required BuildContext context,
  required Tournament tournament,
  required List<SchoolDrawTeam> teams,
  required int currentlyPlacedCount,
  required int poolOnlyCount,
  required bool initialManualBay,
  required Set<String> initialManualBaySlots,
  required String? currentBoardSignature,
}) {
  return showDialog<SchoolDrawOutcome>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _SchoolDrawStudioDialog(
      tournament: tournament,
      teams: teams,
      currentlyPlacedCount: currentlyPlacedCount,
      poolOnlyCount: poolOnlyCount,
      initialManualBay: initialManualBay,
      initialManualBaySlots: initialManualBaySlots,
      currentBoardSignature: currentBoardSignature,
    ),
  );
}

class _SchoolDrawStudioDialog extends StatefulWidget {
  final Tournament tournament;
  final List<SchoolDrawTeam> teams;
  final int currentlyPlacedCount;
  final int poolOnlyCount;
  final bool initialManualBay;
  final Set<String> initialManualBaySlots;
  final String? currentBoardSignature;

  const _SchoolDrawStudioDialog({
    required this.tournament,
    required this.teams,
    required this.currentlyPlacedCount,
    required this.poolOnlyCount,
    required this.initialManualBay,
    required this.initialManualBaySlots,
    required this.currentBoardSignature,
  });

  @override
  State<_SchoolDrawStudioDialog> createState() => _SchoolDrawStudioDialogState();
}

class _SchoolDrawStudioDialogState extends State<_SchoolDrawStudioDialog>
    with TickerProviderStateMixin {
  late final List<String> _allSlotCodes;
  late final int _bayCount;
  late bool _manualBayMode;
  late Set<String> _manualBaySlots;

  _DrawStage _stage = _DrawStage.confirmAndSetup;
  int _drawRound = 0;
  String? _lastSignature;

  Map<String, SchoolDrawTeam?> _finalAssignments = {};
  List<SchoolDrawTeam> _overflowTeams = const [];
  Map<String, String> _displaySlotText = {};
  Set<String> _lockedSlots = {};
  String? _justLockedSlot;
  double _animProgress = 0.0;

  late final AnimationController _drumCtrl;
  Timer? _shuffleTimer;
  Timer? _lockTimer;

  @override
  void initState() {
    super.initState();
    _allSlotCodes = [for (final p in widget.tournament.players) p.kura];
    _bayCount = math.max(0, _allSlotCodes.length - widget.teams.length);
    _manualBayMode = widget.initialManualBay && _bayCount > 0;
    _lastSignature = widget.currentBoardSignature;

    final autoDefaults = SchoolDrawEngine.computeAutoBaySlots(
      groups: widget.tournament.groups,
      groupSize: widget.tournament.effectiveGroupSize,
      bayCount: _bayCount,
    );

    final validInitial = widget.initialManualBaySlots
        .where((c) => _allSlotCodes.contains(c))
        .take(_bayCount)
        .toSet();
    _manualBaySlots = validInitial.length == _bayCount ? validInitial : autoDefaults;

    _drumCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
  }

  @override
  void dispose() {
    _shuffleTimer?.cancel();
    _lockTimer?.cancel();
    _drumCtrl.dispose();
    super.dispose();
  }

  Set<String> get _effectiveBaySlots {
    if (_bayCount <= 0) return const <String>{};
    if (_manualBayMode) return _manualBaySlots;
    return SchoolDrawEngine.computeAutoBaySlots(
      groups: widget.tournament.groups,
      groupSize: widget.tournament.effectiveGroupSize,
      bayCount: _bayCount,
    );
  }

  bool get _canStartDraw {
    if (widget.teams.isEmpty) return false;
    if (_bayCount > 0 && _manualBayMode && _manualBaySlots.length != _bayCount) {
      return false;
    }
    return true;
  }

  void _toggleManualBaySlot(String code) {
    if (_bayCount <= 0) return;
    setState(() {
      if (_manualBaySlots.contains(code)) {
        _manualBaySlots.remove(code);
      } else {
        if (_bayCount == 1) {
          // Tek BAY varsa baska slota tiklayinca tek tikla oraya tasi (orn. B2)
          _manualBaySlots
            ..clear()
            ..add(code);
        } else if (_manualBaySlots.length < _bayCount) {
          _manualBaySlots.add(code);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 2),
              content: Text(
                'En fazla $_bayCount adet BAY seçebilirsiniz. Değiştirmek için önce seçili bir BAY sırasını kaldırın.',
              ),
            ),
          );
        }
      }
    });
  }

  void _startAnimatedDraw() {
    if (!_canStartDraw) return;

    _shuffleTimer?.cancel();
    _lockTimer?.cancel();

    final baySet = _effectiveBaySlots;
    final generated = SchoolDrawEngine.generateDraw(
      allSlotCodes: _allSlotCodes,
      teams: widget.teams,
      baySlots: baySet,
      previousSignature: _lastSignature,
    );

    _finalAssignments = generated.assignments;
    _overflowTeams = generated.overflow;
    _lastSignature = SchoolDrawEngine.signatureOf(_allSlotCodes, _finalAssignments);
    _drawRound++;

    final teamNames = [for (final t in widget.teams) t.schoolName];
    final rng = math.Random();

    setState(() {
      _stage = _DrawStage.animating;
      _lockedSlots = <String>{};
      _justLockedSlot = null;
      _animProgress = 0.05;
      _displaySlotText = {
        for (final code in _allSlotCodes)
          code: baySet.contains(code)
              ? 'BAY'
              : (teamNames.isNotEmpty ? teamNames[rng.nextInt(teamNames.length)] : ''),
      };
    });

    _drumCtrl.repeat();

    // Faz 1: Dengeli ve heyecanli kura karistirma (roulette efekti - ~2.0 sn)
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
          if (baySet.contains(code)) {
            _displaySlotText[code] = 'BAY';
          } else if (teamNames.isNotEmpty) {
            _displaySlotText[code] = teamNames[rng.nextInt(teamNames.length)];
          }
        }
      });

      if (tick >= shuffleTicks) {
        timer.cancel();
        _startStaggeredLockIn(baySet, teamNames);
      }
    });
  }

  static int _lockStepMsForSlotCount(int totalSlots) {
    if (totalSlots <= 8) return 420;
    if (totalSlots <= 16) return 280;
    if (totalSlots <= 32) return 155;
    return 95;
  }

  void _startStaggeredLockIn(Set<String> baySet, List<String> teamNames) {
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
          _stage = _DrawStage.previewResult;
          _justLockedSlot = null;
          _animProgress = 1.0;
        });
        return;
      }

      final code = _allSlotCodes[lockIdx];
      lockIdx++;

      setState(() {
        _lockedSlots.add(code);
        _justLockedSlot = code;
        _displaySlotText[code] = _finalAssignments[code]?.schoolName ?? 'BAY';
        _animProgress = 0.42 + (lockIdx / total) * 0.58;

        // Henuz kilitlenmeyen slotlarda karistirma devam etsin
        for (final other in _allSlotCodes) {
          if (_lockedSlots.contains(other)) continue;
          if (baySet.contains(other)) {
            _displaySlotText[other] = 'BAY';
          } else if (teamNames.isNotEmpty) {
            _displaySlotText[other] = teamNames[rng.nextInt(teamNames.length)];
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
      subtitle: 'Kura Stüdyosu',
      message: 'Mevcut kura önizlemesi iptal edilip tüm takımlar farklı bir sıralama ile yeniden karıştırılacaktır. Onaylıyor musunuz?',
      cancelLabel: 'Vazgeç',
      confirmLabel: 'Evet, Tekrar Çek',
      confirmColor: StudioPalette.emeraldAction,
    );
    if (ok && mounted) {
      _startAnimatedDraw();
    }
  }

  void _applyOutcome() {
    Navigator.of(context).pop(
      SchoolDrawOutcome(
        assignments: _finalAssignments,
        overflowTeams: _overflowTeams,
        manualBayMode: _manualBayMode,
        baySlots: Set<String>.from(_effectiveBaySlots),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final t = widget.tournament;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 880, maxHeight: 720),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Ust modern baslik bandi
            Container(
              padding: const EdgeInsets.fromLTRB(22, 16, 16, 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isDark
                      ? [const Color(0xFF0E1D2F), const Color(0xFF132C38)]
                      : [cs.primary, Color.lerp(cs.primary, const Color(0xFF00ACC1), 0.45)!],
                ),
              ),
              child: Row(
                children: [
                  AnimatedBuilder(
                    animation: _drumCtrl,
                    builder: (_, child) => Transform.rotate(
                      angle: _stage == _DrawStage.animating
                          ? _drumCtrl.value * 2 * math.pi
                          : 0,
                      child: child,
                    ),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white.withOpacity(0.4)),
                      ),
                      child: const Icon(Icons.casino_rounded, color: Colors.white, size: 24),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _stage == _DrawStage.confirmAndSetup
                              ? 'Kura Çekimi Onayı ve BAY Ayarları'
                              : (_stage == _DrawStage.animating
                                  ? 'Kura Çekiliyor... (#$_drawRound)'
                                  : 'Kura Sonucu Hazır (#$_drawRound)'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${t.category} • ${widget.teams.length} Takım • ${t.nGroups} Grup × ${t.groupSize} Sıra${_bayCount > 0 ? ' • $_bayCount BAY' : ''}',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.86),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_stage != _DrawStage.animating)
                    IconButton(
                      tooltip: 'Kapat',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded, color: Colors.white),
                    ),
                ],
              ),
            ),

            // Govde icerigi
            Flexible(
              child: _stage == _DrawStage.confirmAndSetup
                  ? _buildConfirmAndSetupBody(context, cs, isDark)
                  : _buildAnimationAndPreviewBody(context, cs, isDark),
            ),

            const Divider(height: 1),

            // Alt aksiyon cubugu
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
              child: _buildFooterActions(context, cs),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConfirmAndSetupBody(
    BuildContext context,
    ColorScheme cs,
    bool isDark,
  ) {
    final t = widget.tournament;
    final effectiveBays = _effectiveBaySlots;
    final sortedBays = effectiveBays.toList()..sort();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Ozet ve Onay Bilgi Karti
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cs.primaryContainer.withOpacity(isDark ? 0.25 : 0.45),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cs.primary.withOpacity(0.32)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.verified_user_rounded, color: cs.primary, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Kura Çekim Onayı',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Toplam ${widget.teams.length} okul takımı '
                        '(Gruplarda: ${widget.currentlyPlacedCount}, Havuzda: ${widget.poolOnlyCount}) '
                        'tüm gruplara karışık olarak yerleştirilecektir. '
                        'Her takımın kayıtlı sporcu kadrosu ve antrenör bilgileri otomatik olarak yeni kura sırasına taşınır.',
                        style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                      ),
                      if (widget.currentlyPlacedCount > 0) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Not: Kurayı uyguladığınızda mevcut grup yerleşimleri değişir ve eski maç skorları sıfırlanır.',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.amber.shade300 : Colors.orange.shade900,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // BAY Yerlesim Modu (Otomatik / Manuel)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest.withOpacity(isDark ? 0.28 : 0.35),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cs.outlineVariant.withOpacity(0.6)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.event_seat_rounded,
                      size: 20,
                      color: _bayCount > 0 ? Colors.amber.shade700 : cs.primary,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'BAY Yerleşim Seçeneği',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: (_bayCount > 0 ? Colors.amber : Colors.teal).withOpacity(0.18),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _bayCount > 0 ? Colors.amber.shade700 : Colors.teal,
                        ),
                      ),
                      child: Text(
                        _bayCount > 0
                            ? '$_bayCount Adet BAY Gerekli'
                            : 'Kapasite Tam Dolu (BAY Yok)',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: _bayCount > 0
                              ? (isDark ? Colors.amber.shade200 : Colors.amber.shade900)
                              : Colors.teal.shade700,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_bayCount > 0) ...[
                  const SizedBox(height: 12),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment<bool>(
                        value: false,
                        icon: Icon(Icons.auto_fix_high_rounded, size: 17),
                        label: Text('Otomatik BAY'),
                      ),
                      ButtonSegment<bool>(
                        value: true,
                        icon: Icon(Icons.touch_app_rounded, size: 17),
                        label: Text('Manuel BAY Sırası Seç'),
                      ),
                    ],
                    selected: {_manualBayMode},
                    onSelectionChanged: (sel) {
                      setState(() {
                        _manualBayMode = sel.first;
                        if (_manualBayMode && _manualBaySlots.length != _bayCount) {
                          _manualBaySlots = SchoolDrawEngine.computeAutoBaySlots(
                            groups: t.groups,
                            groupSize: t.groupSize,
                            bayCount: _bayCount,
                          );
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _manualBayMode
                        ? 'BAY olmasını istediğiniz grup sırasına tıklayın (örn. B2). Seçili: ${_manualBaySlots.length} / $_bayCount${sortedBays.isNotEmpty ? ' (${sortedBays.join(", ")})' : ''}'
                        : 'Otomatik modda BAY sırası gruplara dengeli şekilde yerleştirilir: ${sortedBays.join(", ")}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: (_manualBayMode && _manualBaySlots.length != _bayCount)
                          ? Colors.redAccent
                          : cs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Grup bazli slot secim kartlari (hem manuel secim hem otomatik onizleme)
                  Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    children: [
                      for (final g in t.groups)
                        Container(
                          width: t.groups.length == 1 ? double.infinity : 255,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: cs.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: cs.outlineVariant.withOpacity(0.6)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t.isDirectKnockout
                                    ? '${t.directKnockoutStageName} (Direkt Eleme)'
                                    : (t.isLeague ? '$g Grubu (Lig)' : '$g Grubu'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (int pos = 1; pos <= t.effectiveGroupSize; pos++)
                                    Builder(
                                      builder: (_) {
                                        final code = '$g$pos';
                                        final isBay = effectiveBays.contains(code);
                                        return InkWell(
                                          borderRadius: BorderRadius.circular(10),
                                          onTap: _manualBayMode
                                              ? () => _toggleManualBaySlot(code)
                                              : null,
                                          child: AnimatedContainer(
                                            duration: const Duration(milliseconds: 140),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isBay
                                                  ? Colors.amber.withOpacity(isDark ? 0.28 : 0.22)
                                                  : cs.surfaceContainerHighest.withOpacity(0.45),
                                              borderRadius: BorderRadius.circular(10),
                                              border: Border.all(
                                                color: isBay
                                                    ? Colors.amber.shade700
                                                    : cs.outlineVariant,
                                                width: isBay ? 1.6 : 1,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  code,
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w900,
                                                    fontSize: 12,
                                                    color: isBay
                                                        ? (isDark
                                                            ? Colors.amber.shade200
                                                            : Colors.amber.shade900)
                                                        : cs.onSurface,
                                                  ),
                                                ),
                                                if (isBay) ...[
                                                  const SizedBox(width: 4),
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(
                                                      horizontal: 5,
                                                      vertical: 1,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: Colors.amber.shade700,
                                                      borderRadius: BorderRadius.circular(6),
                                                    ),
                                                    child: const Text(
                                                      'BAY',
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
                                          ),
                                        );
                                      },
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Kuraya Girecek Takimlar Listesi
          Text(
            'Kuraya Girecek Okul Takımları (${widget.teams.length})',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (int i = 0; i < widget.teams.length; i++)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest.withOpacity(0.4),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: cs.outlineVariant.withOpacity(0.55)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(
                        radius: 10,
                        backgroundColor: cs.primary.withOpacity(0.16),
                        child: Text(
                          '${i + 1}',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            color: cs.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        widget.teams[i].schoolName,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAnimationAndPreviewBody(
    BuildContext context,
    ColorScheme cs,
    bool isDark,
  ) {
    final t = widget.tournament;
    final baySet = _effectiveBaySlots;
    final isAnimating = _stage == _DrawStage.animating;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Canli Kura Durum & Animasyon Cubugu
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isAnimating
                    ? [cs.primary.withOpacity(0.14), const Color(0xFF00ACC1).withOpacity(0.14)]
                    : [Colors.teal.withOpacity(0.14), cs.primary.withOpacity(0.10)],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isAnimating ? cs.primary.withOpacity(0.5) : Colors.teal.withOpacity(0.5),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 34,
                      height: 34,
                      child: CustomPaint(
                        painter: _DrawDrumPainter(
                          progress: isAnimating ? _drumCtrl.value : 1.0,
                          accent: isAnimating ? cs.primary : Colors.teal,
                          done: !isAnimating,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isAnimating
                                ? (_lockedSlots.isEmpty
                                    ? 'Takımlar kura torbasında karıştırılıyor...'
                                    : 'Kura sıraları açılıyor (${_lockedSlots.length} / ${_allSlotCodes.length})')
                                : 'Kura tamamlandı! Beğenmediyseniz "Tekrar Kura Çek" ile yeni dizilim oluşturabilirsiniz.',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                          if (baySet.isNotEmpty)
                            Text(
                              '${_manualBayMode ? "Manuel" : "Otomatik"} BAY: ${(baySet.toList()..sort()).join(", ")}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: _animProgress.clamp(0.0, 1.0),
                    minHeight: 6,
                    backgroundColor: cs.outlineVariant.withOpacity(0.35),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Grup Kartlari (canli dolan kura tablosu)
          Wrap(
            spacing: 14,
            runSpacing: 14,
            children: [
              for (final g in t.groups)
                SizedBox(
                  width: t.groups.length == 1 ? double.infinity : 405,
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cs.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: cs.outlineVariant.withOpacity(0.7)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(isDark ? 0.22 : 0.04),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 15,
                              backgroundColor: cs.primary.withOpacity(0.15),
                              child: Text(
                                g,
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                  color: cs.primary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 9),
                            Text(
                              t.isDirectKnockout
                                  ? '${t.directKnockoutStageName} (Direkt Eleme)'
                                  : (t.isLeague ? '$g Grubu (Lig Usulü)' : '$g Grubu'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 14.5,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        for (int pos = 1; pos <= t.effectiveGroupSize; pos++) ...[
                          if (pos > 1) const SizedBox(height: 7),
                          _buildAnimatedSlotRow(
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
          ),

          if (_overflowTeams.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.orange.shade400),
              ),
              child: Text(
                'Kapasite fazlası nedeniyle havuzda kalacak takımlar (${_overflowTeams.length}): '
                '${_overflowTeams.map((e) => e.schoolName).join(", ")}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAnimatedSlotRow({
    required BuildContext context,
    required String code,
    required ColorScheme cs,
    required bool isDark,
  }) {
    final isLocked = _lockedSlots.contains(code);
    final isJustLocked = _justLockedSlot == code;
    final text = _displaySlotText[code] ?? '';
    final isBay = text == 'BAY';

    final Color bgColor;
    final Color borderColor;
    if (isBay && isLocked) {
      bgColor = Colors.amber.withOpacity(isDark ? 0.20 : 0.16);
      borderColor = Colors.amber.shade700;
    } else if (isJustLocked) {
      bgColor = cs.primary.withOpacity(0.20);
      borderColor = cs.primary;
    } else if (isLocked) {
      bgColor = Colors.teal.withOpacity(isDark ? 0.14 : 0.08);
      borderColor = Colors.teal.withOpacity(0.55);
    } else {
      bgColor = cs.surfaceContainerHighest.withOpacity(0.35);
      borderColor = cs.outlineVariant.withOpacity(0.6);
    }

    return AnimatedScale(
      scale: isJustLocked ? 1.03 : 1.0,
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutBack,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor, width: isJustLocked ? 1.8 : 1.1),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isBay
                    ? Colors.amber.shade700
                    : (isLocked ? cs.primary : cs.surfaceContainerHigh),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                code,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w900,
                  color: (isBay || isLocked) ? Colors.white : cs.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                isBay ? 'BAY (Hükmen Geçiş)' : text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isLocked ? FontWeight.w800 : FontWeight.w500,
                  color: isBay
                      ? (isDark ? Colors.amber.shade200 : Colors.amber.shade900)
                      : (isLocked ? cs.onSurface : cs.onSurfaceVariant),
                ),
              ),
            ),
            if (isLocked)
              Icon(
                isBay ? Icons.fast_forward_rounded : Icons.check_circle_rounded,
                size: 18,
                color: isBay ? Colors.amber.shade700 : Colors.teal,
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
      ),
    );
  }

  Widget _buildFooterActions(BuildContext context, ColorScheme cs) {
    if (_stage == _DrawStage.confirmAndSetup) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Vazgeç'),
          ),
          const SizedBox(width: 10),
          FilledButton.icon(
            onPressed: _canStartDraw ? _startAnimatedDraw : null,
            icon: const Icon(Icons.casino_rounded, size: 19),
            label: const Text('Onayla ve Kurayı Çek'),
          ),
        ],
      );
    }

    if (_stage == _DrawStage.animating) {
      return Row(
        children: [
          Icon(Icons.auto_awesome_rounded, size: 18, color: cs.primary),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Kura çekimi animasyonu devam ediyor, lütfen bekleyin...',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      );
    }

    return Wrap(
      spacing: 10,
      runSpacing: 8,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (_bayCount > 0)
          OutlinedButton.icon(
            onPressed: () => setState(() => _stage = _DrawStage.confirmAndSetup),
            icon: const Icon(Icons.tune_rounded, size: 18),
            label: const Text('BAY Ayarını Değiştir'),
          ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('İptal'),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: _confirmAndReroll,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Tekrar Kura Çek'),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: _applyOutcome,
              icon: const Icon(Icons.check_circle_rounded, size: 18),
              label: const Text('Bu Kurayı Uygula'),
            ),
          ],
        ),
      ],
    );
  }
}

class _DrawDrumPainter extends CustomPainter {
  final double progress;
  final Color accent;
  final bool done;

  _DrawDrumPainter({
    required this.progress,
    required this.accent,
    required this.done,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.44;

    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = accent.withOpacity(0.16)
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    if (done) {
      final check = Path()
        ..moveTo(c.dx - r * 0.42, c.dy + r * 0.02)
        ..lineTo(c.dx - r * 0.10, c.dy + r * 0.34)
        ..lineTo(c.dx + r * 0.44, c.dy - r * 0.28);
      canvas.drawPath(
        check,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      return;
    }

    // Donen kura toplari
    const ballColors = [Color(0xFF00ACC1), Color(0xFFFFB300), Color(0xFFEC4899)];
    for (int i = 0; i < 3; i++) {
      final angle = progress * 2 * math.pi + i * (2 * math.pi / 3);
      final pt = Offset(
        c.dx + r * 0.48 * math.cos(angle),
        c.dy + r * 0.48 * math.sin(angle),
      );
      canvas.drawCircle(pt, 3.8, Paint()..color = ballColors[i]);
    }
  }

  @override
  bool shouldRepaint(covariant _DrawDrumPainter old) =>
      old.progress != progress || old.done != done || old.accent != accent;
}
