import 'package:flutter/material.dart';
import '../../core/badminton_core.dart';
import '../../core/school_sports_mode.dart';
import '../../core/group_16_support.dart';
import '../../core/pdf_service.dart';
import '../../core/tournament_stats.dart';
import '../../core/tr_upper_formatter.dart';
import '../ui_template_shell.dart';
import '../studio_dialog_frame.dart';
import '../theme_cinematic_kit.dart';
import 'players_tab.dart';

class InfoTab extends StatefulWidget {
  final Tournament tournament;
  final Map<String, Tournament>? allTournaments;
  final VoidCallback onChanged;
  final ValueChanged<Map<String, String>> onSharedInfoChanged;
  final VoidCallback? onOpenAllResults;
  final VoidCallback? onExportBackup;
  final VoidCallback? onImportBackup;
  final VoidCallback? onOpenBackupVault;
  final VoidCallback? onResetAll;

  const InfoTab({
    super.key,
    required this.tournament,
    this.allTournaments,
    required this.onChanged,
    required this.onSharedInfoChanged,
    this.onOpenAllResults,
    this.onExportBackup,
    this.onImportBackup,
    this.onOpenBackupVault,
    this.onResetAll,
    this.mode = TournamentMode.ilBirinciligi,
  });

  final TournamentMode mode;

  @override
  State<InfoTab> createState() => _InfoTabState();
}

class _InfoTabState extends State<InfoTab> {
  late final TextEditingController _kapsamCtrl;
  late final TextEditingController _adCtrl;
  late final TextEditingController _tarihCtrl;
  late final TextEditingController _yerCtrl;
  late final TextEditingController _bashakemCtrl;

  @override
  void initState() {
    super.initState();
    _kapsamCtrl = TextEditingController();
    _adCtrl = TextEditingController();
    _tarihCtrl = TextEditingController();
    _yerCtrl = TextEditingController();
    _bashakemCtrl = TextEditingController();
    _syncFromModel();
  }

  @override
  void didUpdateWidget(covariant InfoTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tournament.category != widget.tournament.category ||
        oldWidget.mode != widget.mode) {
      _syncFromModel();
    }
  }

  void _syncFromModel() {
    const defaultKapsam = 'TÜRKİYE BADMİNTON FEDERASYONU';
    final i = widget.tournament.info;
    if ((i['kapsam'] ?? '').trim().isEmpty) {
      i['kapsam'] = defaultKapsam;
    }
    _kapsamCtrl.text = i['kapsam'] ?? defaultKapsam;

    final defaultAd = widget.mode.defaultTournamentName;
    final currentAd = (i['ad'] ?? '').trim();
    if (defaultAd.isNotEmpty &&
        (currentAd.isEmpty ||
            (widget.mode == TournamentMode.okulSporlari &&
                currentAd == 'OKUL SPORLARI LİGİ'))) {
      i['ad'] = defaultAd;
    }
    _adCtrl.text = i['ad'] ?? '';
    _tarihCtrl.text = i['tarih'] ?? '';
    _yerCtrl.text = i['yer'] ?? '';
    _bashakemCtrl.text = i['bashakem'] ?? '';
  }

  Map<String, String> _currentSharedInfoMap() => {
        'kapsam': trUpper(_kapsamCtrl.text.trim()),
        'ad': trUpper(_adCtrl.text.trim()),
        'tarih': trUpper(_tarihCtrl.text.trim()),
        'yer': trUpper(_yerCtrl.text.trim()),
        'bashakem': trUpper(_bashakemCtrl.text.trim()),
      };

  /// Kullanici "Bilgileri Kaydet"e basmadan baska kategoriye gecse bile
  /// yazilanlarin silinmemesi icin her degisiklikte tum kategorilere anlik isler.
  void _syncToModelLive({bool notifyParent = true}) {
    final shared = _currentSharedInfoMap();
    widget.tournament.info.addAll(shared);
    if (widget.allTournaments != null) {
      for (final item in widget.allTournaments!.values) {
        item.info.addAll(shared);
      }
    }
    if (notifyParent && mounted) {
      widget.onChanged();
    }
  }

  void _saveInfo({bool showFeedback = true}) {
    final shared = _currentSharedInfoMap();
    _syncToModelLive();
    widget.onSharedInfoChanged(shared);
    if (showFeedback && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Turnuva bilgileri tüm kategoriler için kaydedildi.')),
      );
    }
  }

  Future<void> _changeConfig(int newGroups, int newSize) async {
    final t = widget.tournament;
    final bool isSchool = widget.mode.isTeamMode;
    final clampedSize = isSchool ? newSize.clamp(1, 8) : newSize.clamp(kMinSize, kMaxSize);
    if (!t.isDirectKnockout && newGroups == t.nGroups && clampedSize == t.groupSize) return;
    newSize = clampedSize;
    final ok = await showStudioConfirmDialog(
      context: context,
      icon: Icons.grid_view_rounded,
      title: 'Grup Yapısı Değişsin mi?',
      subtitle: t.category,
      message: newGroups == 1
          ? 'Yeni yapı: Lig Usulü (Tek Grup) x $newSize ${isSchool ? 'takım' : (t.isDoubles ? 'çift sporcu' : 'sporcu')}.\n'
            'Bu kategorideki mevcut maç skorları sıfırlanacaktır (${isSchool ? 'takım listesi' : 'oyuncu listesi'} korunur).'
          : 'Yeni yapı: $newGroups grup x $newSize ${isSchool ? 'takım' : (t.isDoubles ? 'çift sporcu' : 'sporcu')}.\n'
            'Bu kategorideki mevcut maç skorları sıfırlanacaktır (${isSchool ? 'takım listesi' : 'oyuncu listesi'} korunur).',
      cancelLabel: 'İptal',
      confirmLabel: 'Uygula',
      confirmColor: StudioPalette.emeraldAction,
    );
    if (ok == true) {
      t.setConfig(newGroups, newSize);
      widget.onChanged();
      if (mounted) setState(() {});
    }
  }

  Future<void> _changeDirectKnockout(String stage) async {
    final t = widget.tournament;
    if (t.isDirectKnockout && t.directKnockoutStage == stage) return;
    final bool isSchool = widget.mode.isTeamMode;
    final slotCount = Tournament.slotCountForDirectStage(stage);
    final stageName = kStageNames[stage] ?? stage;
    final unit = isSchool ? 'takım' : (t.isDoubles ? 'çift sporcu' : 'sporcu');

    final ok = await showStudioConfirmDialog(
      context: context,
      icon: Icons.account_tree_rounded,
      title: 'Direkt Eleme Moduna Geçilsin mi?',
      subtitle: '${t.category} • $stageName',
      message: 'Yeni yapı: Direkt Eleme — $stageName ($slotCount $unit).\n'
          'Grup aşaması olmadan doğrudan eleme eşleşmeleri oluşturulacaktır.\n'
          'Bu kategorideki mevcut maç skorları sıfırlanacaktır (${isSchool ? 'takım listesi' : 'sporcu listesi'} korunur).',
      cancelLabel: 'İptal',
      confirmLabel: 'Uygula',
      confirmColor: StudioPalette.emeraldAction,
    );
    if (ok == true) {
      t.setDirectKnockout(stage);
      widget.onChanged();
      if (mounted) setState(() {});
    }
  }

  Future<void> _openEditableResultsDialog() async {
    final allMap = widget.allTournaments;
    if (allMap == null || allMap.isEmpty) {
      widget.onOpenAllResults?.call();
      return;
    }

    final orderedKeys = PdfService.resultCategoryOrderFor(allMap);

    final sampleInfo = widget.tournament.info;
    final kurumCtrl = TextEditingController(
      text: 'BURSA GENÇLİK VE SPOR İL MÜDÜRLÜĞÜNE',
    );
    final girisCtrl = TextEditingController(
      text: PdfService.buildOfficialIntroSentence(sampleInfo),
    );
    final bashakemCtrl = TextEditingController(
      text: (sampleInfo['bashakem'] ?? '').trim(),
    );

    final Map<String, List<List<String>>> working = {
      for (final cat in orderedKeys)
        cat: PdfService.autoRowsForCategory(allMap[cat] ?? Tournament(category: cat))
            .map((r) => [r[0], r.length > 1 ? r[1] : '', r.length > 2 ? r[2] : ''])
            .toList(),
    };

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          return StudioDialogFrame(
            icon: Icons.emoji_events_rounded,
            title: 'Müsabaka Sonuç Listesi — Düzenle ve Yazdır',
            subtitle: '${widget.mode.chipLabel} • Tüm Kategoriler',
            fullViewport: true,
            bodyPadding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            body: ListView(
              children: [
                  Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Üst Turnuva Bilgileri ve Başlık Metni',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                              TextButton.icon(
                                onPressed: () {
                                  setDlg(() {
                                    kurumCtrl.text = 'BURSA GENÇLİK VE SPOR İL MÜDÜRLÜĞÜNE';
                                    girisCtrl.text = PdfService.buildOfficialIntroSentence(sampleInfo);
                                    bashakemCtrl.text = (sampleInfo['bashakem'] ?? '').trim();
                                  });
                                },
                                icon: const Icon(Icons.auto_fix_high, size: 16),
                                label: const Text('Künyeden Otomatik Doldur'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: kurumCtrl,
                            autocorrect: false,
                            enableSuggestions: false,
                            enableIMEPersonalizedLearning: false,
                            spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                            textCapitalization: TextCapitalization.none,
                            inputFormatters: [TrUpperCaseFormatter()],
                            decoration: const InputDecoration(
                              labelText: 'Üst Kurum Başlığı (Örn: BURSA GENÇLİK VE SPOR İL MÜDÜRLÜĞÜNE)',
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
                            controller: girisCtrl,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Turnuva İsim, Tarih ve Salon Giriş Metni',
                              isDense: true,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: bashakemCtrl,
                            autocorrect: false,
                            enableSuggestions: false,
                            enableIMEPersonalizedLearning: false,
                            spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                            textCapitalization: TextCapitalization.none,
                            inputFormatters: [TrUpperCaseFormatter()],
                            decoration: const InputDecoration(
                              labelText: 'Alt Turnuva Başhakemi Adı',
                              isDense: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Text(
                    'Netleşen sonuçlar otomatik listelenir. Elle düzeltmek, eklemek veya çıkarmak istediğiniz satırları doğrudan düzenleyebilirsiniz.',
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  for (final cat in orderedKeys) ...[
                    Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  cat,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                ),
                                Row(
                                  children: [
                                    TextButton.icon(
                                      onPressed: () {
                                        setDlg(() {
                                          working[cat] = PdfService.autoRowsForCategory(
                                            allMap[cat] ?? Tournament(category: cat),
                                          )
                                              .map((r) => [
                                                    r[0],
                                                    r.length > 1 ? r[1] : '',
                                                    r.length > 2 ? r[2] : '',
                                                  ])
                                              .toList();
                                        });
                                      },
                                      icon: const Icon(Icons.refresh, size: 16),
                                      label: const Text('Otomatik Al'),
                                    ),
                                    TextButton.icon(
                                      onPressed: () {
                                        setDlg(() {
                                          final nextNo = '${working[cat]!.length + 1}';
                                          working[cat]!.add([nextNo, '', '']);
                                        });
                                      },
                                      icon: const Icon(Icons.add, size: 16),
                                      label: const Text('Satır Ekle'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            for (int i = 0; i < working[cat]!.length; i++)
                              Padding(
                                key: ObjectKey(working[cat]![i]),
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 66,
                                      child: TextFormField(
                                        initialValue: working[cat]![i][0],
                                        textAlign: TextAlign.center,
                                        autocorrect: false,
                                        enableSuggestions: false,
                                        enableIMEPersonalizedLearning: false,
                                        spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                                        textCapitalization: TextCapitalization.none,
                                        inputFormatters: [TrUpperCaseFormatter()],
                                        decoration: const InputDecoration(
                                          labelText: 'Sıra',
                                          isDense: true,
                                        ),
                                        onChanged: (v) => working[cat]![i][0] = trUpper(v),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      flex: 5,
                                      child: TextFormField(
                                        initialValue: working[cat]![i][1],
                                        autocorrect: false,
                                        enableSuggestions: false,
                                        enableIMEPersonalizedLearning: false,
                                        spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                                        textCapitalization: TextCapitalization.none,
                                        inputFormatters: [TrUpperCaseFormatter()],
                                        decoration: InputDecoration(
                                          labelText: widget.mode.isTeamMode
                                              ? 'Okul / Takım Adı'
                                              : 'Sporcu Adı',
                                          isDense: true,
                                        ),
                                        onChanged: (v) => working[cat]![i][1] = trUpper(v),
                                      ),
                                    ),
                                    if (!widget.mode.isTeamMode) ...[
                                      const SizedBox(width: 8),
                                      Expanded(
                                        flex: 4,
                                        child: TextFormField(
                                          initialValue: working[cat]![i].length > 2
                                              ? working[cat]![i][2]
                                              : '',
                                          autocorrect: false,
                                          enableSuggestions: false,
                                          enableIMEPersonalizedLearning: false,
                                          spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                                          textCapitalization: TextCapitalization.none,
                                          inputFormatters: [TrUpperCaseFormatter()],
                                          decoration: const InputDecoration(
                                            labelText: 'Kulübü',
                                            isDense: true,
                                          ),
                                          onChanged: (v) {
                                            while (working[cat]![i].length < 3) {
                                              working[cat]![i].add('');
                                            }
                                            working[cat]![i][2] = trUpper(v);
                                          },
                                        ),
                                      ),
                                    ],
                                    IconButton(
                                      tooltip: 'Satırı Sil',
                                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                                      onPressed: () {
                                        setDlg(() => working[cat]!.removeAt(i));
                                      },
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            actions: [
              OutlinedButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Kapat'),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: StudioPalette.emeraldAction,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  final customHeader = {
                    'kapsam': trUpper(kurumCtrl.text.trim()),
                    'giris': girisCtrl.text.trim(),
                    'bashakem': trUpper(bashakemCtrl.text.trim()),
                  };
                  Navigator.pop(ctx);
                  PdfService.previewAllResults(
                    context,
                    allMap,
                    manualOverrides: working,
                    headerOverride: customHeader,
                  );
                },
                icon: const Icon(Icons.print),
                label: const Text('Önizle / Yazdır'),
              ),
            ],
          );
        },
      ),
    );
  }

  String _fmtDateDdMmYyyy(DateTime d) {
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd.$mm.${d.year}';
  }

  String _formatSelectedDates(Set<DateTime> selected) {
    if (selected.isEmpty) return '';
    final sorted = selected.toList()..sort();
    // Tek blok halinde ardisik gunler secildiyse "GG.AA.YYYY - GG.AA.YYYY" seklinde yaz,
    // aksi halde secili tum gunleri sirasiyla virgulle ayirarak yaz.
    bool consecutive = true;
    for (int i = 1; i < sorted.length; i++) {
      if (sorted[i].difference(sorted[i - 1]).inDays != 1) {
        consecutive = false;
        break;
      }
    }
    if (sorted.length >= 2 && consecutive) {
      return '${_fmtDateDdMmYyyy(sorted.first)} - ${_fmtDateDdMmYyyy(sorted.last)}';
    }
    return sorted.map(_fmtDateDdMmYyyy).join(', ');
  }

  Set<DateTime> _parseInitialDatesFromText(String raw) {
    final out = <DateTime>{};
    final matches = RegExp(r'(\d{1,2})[./-](\d{1,2})[./-](\d{4})').allMatches(raw);
    for (final m in matches) {
      final day = int.tryParse(m.group(1) ?? '');
      final month = int.tryParse(m.group(2) ?? '');
      final year = int.tryParse(m.group(3) ?? '');
      if (day != null && month != null && year != null && month >= 1 && month <= 12) {
        final maxD = DateTime(year, month + 1, 0).day;
        if (day >= 1 && day <= maxD) {
          out.add(DateTime(year, month, day));
        }
      }
    }
    return out;
  }

  Future<void> _openMultiDateCalendarDialog() async {
    final cs = Theme.of(context).colorScheme;
    final selectedDates = _parseInitialDatesFromText(_tarihCtrl.text);
    final seedDate = selectedDates.isNotEmpty ? selectedDates.first : DateTime.now();
    DateTime displayMonth = DateTime(seedDate.year, seedDate.month, 1);

    const monthNames = <String>[
      'OCAK', 'ŞUBAT', 'MART', 'NİSAN', 'MAYIS', 'HAZİRAN',
      'TEMMUZ', 'AĞUSTOS', 'EYLÜL', 'EKİM', 'KASIM', 'ARALIK',
    ];
    const weekDays = <String>['PZT', 'SAL', 'ÇAR', 'PER', 'CUM', 'CMT', 'PAZ'];

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (innerCtx, setDlg) {
          final daysInMonth = DateTime(displayMonth.year, displayMonth.month + 1, 0).day;
          final leadingEmpty = (displayMonth.weekday - 1).clamp(0, 6);
          final totalCells = ((leadingEmpty + daysInMonth + 6) ~/ 7) * 7;
          final now = DateTime.now();

          return StudioDialogFrame(
            icon: Icons.calendar_month_rounded,
            title: 'Maç Günlerini Seçin',
            subtitle: 'MÜSABAKA TARİHLERİNİ SEÇMEK İÇİN TIKLAYINIZ',
            maxWidth: 490,
            maxHeight: 610,
            headerTrailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.15),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: StudioPalette.heroBorderAccent.withOpacity(0.65),
                ),
              ),
              child: Text(
                '${selectedDates.length} Gün',
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 12,
                  color: Colors.white,
                ),
              ),
            ),
            bodyPadding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
            body: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                          // Ay ve Yil Gezinme Kontrolu
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                            decoration: BoxDecoration(
                              color: cs.surfaceContainerHighest.withOpacity(0.45),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: cs.outlineVariant.withOpacity(0.45),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                IconButton.filledTonal(
                                  tooltip: 'Önceki Ay',
                                  onPressed: () => setDlg(() {
                                    displayMonth = DateTime(displayMonth.year, displayMonth.month - 1, 1);
                                  }),
                                  icon: const Icon(Icons.chevron_left_rounded),
                                ),
                                InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () => setDlg(() {
                                    displayMonth = DateTime(now.year, now.month, 1);
                                  }),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    child: Column(
                                      children: [
                                        Text(
                                          '${monthNames[displayMonth.month - 1]} ${displayMonth.year}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w900,
                                            fontSize: 15.5,
                                            letterSpacing: 0.7,
                                          ),
                                        ),
                                        Text(
                                          'Bu aya dönmek için dokunun',
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: cs.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                IconButton.filledTonal(
                                  tooltip: 'Sonraki Ay',
                                  onPressed: () => setDlg(() {
                                    displayMonth = DateTime(displayMonth.year, displayMonth.month + 1, 1);
                                  }),
                                  icon: const Icon(Icons.chevron_right_rounded),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          // Haftanin Gunleri Basliklari
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            decoration: BoxDecoration(
                              color: cs.surfaceContainerHighest.withOpacity(0.25),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                for (int wd = 0; wd < 7; wd++)
                                  Expanded(
                                    child: Center(
                                      child: Text(
                                        weekDays[wd],
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w900,
                                          color: wd >= 5 ? cs.primary : cs.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          // Takvim Gun Izgarasi
                          GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: totalCells,
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 7,
                              mainAxisSpacing: 6,
                              crossAxisSpacing: 6,
                              childAspectRatio: 1.12,
                            ),
                            itemBuilder: (_, cellIdx) {
                              final dayNum = cellIdx - leadingEmpty + 1;
                              if (dayNum < 1 || dayNum > daysInMonth) {
                                return const SizedBox.shrink();
                              }
                              final cellDate = DateTime(displayMonth.year, displayMonth.month, dayNum);
                              final isSelected = selectedDates.contains(cellDate);
                              final isToday = now.year == cellDate.year &&
                                  now.month == cellDate.month &&
                                  now.day == cellDate.day;
                              final isWeekend = cellDate.weekday == DateTime.saturday ||
                                  cellDate.weekday == DateTime.sunday;

                              return Material(
                                color: isSelected
                                    ? cs.primary
                                    : (isToday
                                        ? cs.primaryContainer.withOpacity(0.55)
                                        : (isWeekend
                                            ? cs.surfaceContainerHighest.withOpacity(0.45)
                                            : cs.surfaceContainerHighest.withOpacity(0.24))),
                                borderRadius: BorderRadius.circular(14),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: () => setDlg(() {
                                    if (isSelected) {
                                      selectedDates.remove(cellDate);
                                    } else {
                                      selectedDates.add(cellDate);
                                    }
                                  }),
                                  child: Container(
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: isSelected
                                            ? cs.primary
                                            : (isToday
                                                ? cs.primary
                                                : cs.outlineVariant.withOpacity(0.45)),
                                        width: (isSelected || isToday) ? 1.6 : 1,
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          '$dayNum',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w900,
                                            fontSize: 13.5,
                                            color: isSelected
                                                ? cs.onPrimary
                                                : (isToday
                                                    ? cs.primary
                                                    : (isWeekend ? cs.primary.withOpacity(0.85) : cs.onSurface)),
                                          ),
                                        ),
                                        if (isSelected)
                                          Container(
                                            margin: const EdgeInsets.only(top: 2),
                                            width: 6,
                                            height: 6,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: cs.onPrimary,
                                            ),
                                          )
                                        else if (isToday)
                                          Container(
                                            margin: const EdgeInsets.only(top: 2),
                                            width: 5,
                                            height: 5,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: cs.primary,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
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
                onPressed: () => Navigator.pop(ctx, true),
                icon: const Icon(Icons.check_rounded, size: 18),
                label: const Text('Tarih Kutusuna İşle'),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed == true) {
      final formatted = _formatSelectedDates(selectedDates);
      setState(() => _tarihCtrl.text = formatted);
      _saveInfo(showFeedback: false);
      widget.tournament.info['tarih'] = formatted;
      widget.onChanged();
    }
  }

  @override
  void dispose() {
    _syncToModelLive(notifyParent: false);
    _kapsamCtrl.dispose();
    _adCtrl.dispose();
    _tarihCtrl.dispose();
    _yerCtrl.dispose();
    _bashakemCtrl.dispose();
    super.dispose();
  }

  Widget _buildDargSectionBanner({
    required UiTemplateSpec spec,
    required IconData icon,
    required Color iconBg,
    required Color iconFg,
    required Color borderColor,
    required String title,
    required String subtitle,
    Widget? trailing,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: spec.subPanelColor,
        border: Border(
          bottom: BorderSide(color: spec.borderColor),
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: UiThemeHeaderPatternPainter(
                  templateId: spec.id,
                  accent: spec.primaryColor,
                ),
              ),
            ),
          ),
          if (spec.id == 'crimson_smash' || spec.id == 'indigo_tempo')
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 4,
              child: Container(color: spec.primaryColor),
            ),
          if (spec.id == 'emerald_court' || spec.id == 'gold_podium')
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 3,
              child: Container(color: spec.accentColor),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: AppUiTemplates.iconPodDecorationFor(
                    spec,
                    bg: iconBg,
                    border: borderColor,
                  ),
                  child: Icon(icon, size: 19, color: iconFg),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          color: spec.textPrimaryColor,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: spec.textMutedColor,
                        ),
                      ),
                    ],
                  ),
                ),
                if (trailing != null) trailing,
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDargCard({
    required UiTemplateSpec spec,
    required Widget header,
    required Widget body,
  }) {
    return Material(
      color: spec.surfaceColor,
      elevation: spec.forceDark ? 4 : 1.5,
      shadowColor: Colors.black.withOpacity(spec.forceDark ? 0.32 : 0.08),
      shape: AppUiTemplates.cardShapeFor(spec),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          header,
          Padding(
            padding: const EdgeInsets.all(16),
            child: body,
          ),
        ],
      ),
    );
  }

  TournamentLiveStats _computeLiveStats() {
    final t = widget.tournament;
    return TournamentStatsCalculator.compute(
      mode: widget.mode,
      allTournaments: widget.allTournaments ?? {t.category: t},
      poolProvider: (cat) => PlayersTab.drawPoolEntriesFor(widget.mode, cat),
    );
  }

  Future<void> _openGenderManagerDialog() async {
    final targetTournaments = (widget.allTournaments?.values.toList() ?? [widget.tournament]);
    final initialStats = _computeLiveStats();
    bool onlyMixedOrUnspecified = initialStats.mixedCheckCount > 0;
    final searchCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (innerCtx, setDlg) {
          final cs = Theme.of(innerCtx).colorScheme;
          final liveStats = _computeLiveStats();
          final q = trUpper(searchCtrl.text.trim());
          final visible = liveStats.athletes.where((a) {
            if (onlyMixedOrUnspecified && !a.needsGenderCheck && !a.isMixedOnly) {
              return false;
            }
            if (q.isNotEmpty) {
              final hitName = trUpper(a.name).contains(q);
              final hitClub = trUpper(a.club).contains(q);
              final hitCat = a.categories.any((c) => trUpper(c).contains(q));
              if (!hitName && !hitClub && !hitCat) return false;
            }
            return true;
          }).toList();

          return StudioDialogFrame(
            icon: Icons.supervisor_account_rounded,
            title: 'Sporcu Cinsiyet Kontrolü ve Belirleme',
            subtitle: 'Karışık Çiftler / Karma Takım ve tüm sporcuların Kız / Erkek sayımı',
            maxWidth: 760,
            maxHeight: 620,
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Canli Ozet Cubugu
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: cs.primaryContainer.withOpacity(0.26),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: cs.primary.withOpacity(0.28)),
                  ),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _dialogStatChip(
                        icon: Icons.people_alt_rounded,
                        label: 'Toplam: ${liveStats.totalAthletes}',
                        color: cs.primary,
                      ),
                      _dialogStatChip(
                        icon: Icons.face_3_rounded,
                        label: 'Kız: ${liveStats.femaleAthletes}',
                        color: const Color(0xFFDB2777),
                      ),
                      _dialogStatChip(
                        icon: Icons.face_rounded,
                        label: 'Erkek: ${liveStats.maleAthletes}',
                        color: const Color(0xFF2563EB),
                      ),
                      if (liveStats.unspecifiedAthletes > 0)
                        _dialogStatChip(
                          icon: Icons.help_outline_rounded,
                          label: 'Belirsiz: ${liveStats.unspecifiedAthletes}',
                          color: Colors.deepOrange,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                // Filtre & Arama Cubugu
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ChoiceChip(
                      selected: onlyMixedOrUnspecified,
                      label: Text(
                        'Karışık / Kontrol (${liveStats.athletes.where((a) => a.needsGenderCheck || a.isMixedOnly).length})',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                      ),
                      onSelected: (_) => setDlg(() => onlyMixedOrUnspecified = true),
                    ),
                    ChoiceChip(
                      selected: !onlyMixedOrUnspecified,
                      label: Text(
                        'Tüm Sporcular (${liveStats.totalAthletes})',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                      ),
                      onSelected: (_) => setDlg(() => onlyMixedOrUnspecified = false),
                    ),
                    SizedBox(
                      width: 240,
                      child: TextField(
                        autocorrect: false,
                        enableSuggestions: false,
                        enableIMEPersonalizedLearning: false,
                        spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                        textCapitalization: TextCapitalization.none,
                        inputFormatters: [TrUpperCaseFormatter()],
                        controller: searchCtrl,
                        onChanged: (_) => setDlg(() {}),
                        decoration: InputDecoration(
                          hintText: 'Sporcu veya kulüp ara...',
                          prefixIcon: const Icon(Icons.search_rounded, size: 17),
                          suffixIcon: searchCtrl.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear_rounded, size: 16),
                                  onPressed: () {
                                    searchCtrl.clear();
                                    setDlg(() {});
                                  },
                                )
                              : null,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: visible.isEmpty
                      ? Center(
                          child: Text(
                            onlyMixedOrUnspecified
                                ? 'Karışık kategoride kontrol bekleyen sporcu bulunmuyor. Tüm sporcuları görmek için "Tüm Sporcular" sekmesine geçebilirsiniz.'
                                : 'Kayıtlı sporcu bulunamadı.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                          ),
                        )
                      : ListView.separated(
                          itemCount: visible.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 6),
                          itemBuilder: (_, idx) {
                            final rec = visible[idx];
                            final isFemale = rec.gender == 'K';
                            final isMale = rec.gender == 'E';
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: rec.needsGenderCheck
                                    ? Colors.amber.withOpacity(0.10)
                                    : cs.surfaceContainerHighest.withOpacity(0.32),
                                borderRadius: BorderRadius.circular(11),
                                border: Border.all(
                                  color: rec.needsGenderCheck
                                      ? Colors.amber.shade700.withOpacity(0.45)
                                      : cs.outlineVariant.withOpacity(0.55),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                rec.name,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 13,
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            if (rec.isMixedOnly) ...[
                                              const SizedBox(width: 6),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                                decoration: BoxDecoration(
                                                  color: Colors.purple.withOpacity(0.14),
                                                  borderRadius: BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  'Sadece Karışık',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w800,
                                                    color: Colors.purple.shade700,
                                                  ),
                                                ),
                                              ),
                                            ],
                                            if (rec.isExplicit) ...[
                                              const SizedBox(width: 5),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                                decoration: BoxDecoration(
                                                  color: Colors.teal.withOpacity(0.14),
                                                  borderRadius: BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  'Onaylı',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w800,
                                                    color: Colors.teal.shade800,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          [
                                            if (rec.club.isNotEmpty) rec.club,
                                            rec.categories.join(', '),
                                          ].join(' • '),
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
                                  const SizedBox(width: 10),
                                  _genderToggleBtn(
                                    label: 'Kız',
                                    icon: Icons.face_3_rounded,
                                    selected: isFemale,
                                    activeColor: const Color(0xFFDB2777),
                                    onTap: () {
                                      TournamentStatsCalculator.setAthleteGender(
                                        tournaments: targetTournaments,
                                        athleteName: rec.name,
                                        gender: 'K',
                                      );
                                      widget.onChanged();
                                      setDlg(() {});
                                      if (mounted) setState(() {});
                                    },
                                  ),
                                  const SizedBox(width: 6),
                                  _genderToggleBtn(
                                    label: 'Erkek',
                                    icon: Icons.face_rounded,
                                    selected: isMale,
                                    activeColor: const Color(0xFF2563EB),
                                    onTap: () {
                                      TournamentStatsCalculator.setAthleteGender(
                                        tournaments: targetTournaments,
                                        athleteName: rec.name,
                                        gender: 'E',
                                      );
                                      widget.onChanged();
                                      setDlg(() {});
                                      if (mounted) setState(() {});
                                    },
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
            actions: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: StudioPalette.emeraldAction,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(ctx),
                icon: const Icon(Icons.check_rounded, size: 18),
                label: const Text('Tamam'),
              ),
            ],
          );
        },
      ),
    );

    searchCtrl.dispose();
  }

  Widget _dialogStatChip({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 12,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _genderToggleBtn({
    required String label,
    required IconData icon,
    required bool selected,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? activeColor : activeColor.withOpacity(0.08),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? activeColor : activeColor.withOpacity(0.35),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: selected ? Colors.white : activeColor),
            const SizedBox(width: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: selected ? Colors.white : activeColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatMetricTile({
    required BuildContext context,
    required UiTemplateSpec spec,
    required bool isDarg,
    required IconData icon,
    required String label,
    required int value,
    required Color accent,
    String? subtitle,
  }) {
    final cs = Theme.of(context).colorScheme;
    final dark = isDarg ? spec.forceDark : Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: 178,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: dark ? accent.withOpacity(0.14) : accent.withOpacity(0.08),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: accent.withOpacity(dark ? 0.38 : 0.28)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: accent.withOpacity(dark ? 0.25 : 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 20, color: accent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$value',
                  style: TextStyle(
                    fontSize: 20,
                    height: 1.05,
                    fontWeight: FontWeight.w900,
                    color: isDarg ? spec.textPrimaryColor : cs.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: isDarg ? spec.textMutedColor : cs.onSurfaceVariant,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle != null && subtitle.isNotEmpty)
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: accent,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveStatsSection(
    BuildContext context,
    UiTemplateSpec spec,
    bool isDarg,
  ) {
    final stats = _computeLiveStats();
    final cs = Theme.of(context).colorScheme;
    final hasGenderNotice = stats.mixedCheckCount > 0;
    final teamSubtitle = widget.mode.isTeamMode
        ? '${stats.femaleTeamCount} Kız • ${stats.maleTeamCount} Erkek${stats.mixedTeamCount > 0 ? ' • ${stats.mixedTeamCount} Karma' : ''}'
        : 'Takım Modlarında';

    final genderButton = FilledButton.tonalIcon(
      style: FilledButton.styleFrom(
        backgroundColor: hasGenderNotice
            ? Colors.amber.withOpacity(0.22)
            : (isDarg ? spec.softTintBg : cs.primaryContainer.withOpacity(0.65)),
        foregroundColor: hasGenderNotice
            ? Colors.amber.shade900
            : (isDarg ? spec.secondaryButtonFg : cs.primary),
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      onPressed: _openGenderManagerDialog,
      icon: hasGenderNotice
          ? const Icon(Icons.warning_amber_rounded, size: 17)
          : const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.face_3_rounded, size: 16, color: Color(0xFFDB2777)),
                Icon(Icons.face_rounded, size: 16, color: Color(0xFF2563EB)),
              ],
            ),
      label: Text(
        hasGenderNotice
            ? 'Cinsiyet Belirle (${stats.mixedCheckCount})'
            : 'Cinsiyet Kontrolü',
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
      ),
    );

    final statsBody = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!isDarg) ...[
          Row(
            children: [
              Icon(Icons.analytics_rounded, size: 20, color: cs.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Anlık Müsabaka İstatistikleri',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'Tüm kategoriler ve kura havuzlarından tekrarsız canlı sayım (${widget.mode.chipLabel})',
                      style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              genderButton,
            ],
          ),
          const SizedBox(height: 12),
        ],
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _buildStatMetricTile(
              context: context,
              spec: spec,
              isDarg: isDarg,
              icon: Icons.people_alt_rounded,
              label: 'Toplam Sporcu',
              value: stats.totalAthletes,
              accent: isDarg ? spec.primaryButtonBg : const Color(0xFF0D9488),
              subtitle: '${stats.femaleAthletes} Kız • ${stats.maleAthletes} Erkek',
            ),
            _buildStatMetricTile(
              context: context,
              spec: spec,
              isDarg: isDarg,
              icon: Icons.face_3_rounded,
              label: 'Kız Sporcu',
              value: stats.femaleAthletes,
              accent: const Color(0xFFDB2777),
              subtitle: stats.totalAthletes > 0
                  ? '%${((stats.femaleAthletes * 100) / stats.totalAthletes).round()} Oran'
                  : null,
            ),
            _buildStatMetricTile(
              context: context,
              spec: spec,
              isDarg: isDarg,
              icon: Icons.face_rounded,
              label: 'Erkek Sporcu',
              value: stats.maleAthletes,
              accent: const Color(0xFF2563EB),
              subtitle: stats.totalAthletes > 0
                  ? '%${((stats.maleAthletes * 100) / stats.totalAthletes).round()} Oran'
                  : null,
            ),
            _buildStatMetricTile(
              context: context,
              spec: spec,
              isDarg: isDarg,
              icon: Icons.shield_rounded,
              label: widget.mode.isTeamMode ? 'Okul / Kurum' : 'Kulüp Sayısı',
              value: stats.clubCount,
              accent: const Color(0xFFD97706),
              subtitle: widget.mode.isTeamMode ? 'Aktif Okul' : 'Ferdi Hariç',
            ),
            if (widget.mode.isTeamMode)
              _buildStatMetricTile(
                context: context,
                spec: spec,
                isDarg: isDarg,
                icon: Icons.groups_rounded,
                label: 'Takım Sayısı',
                value: stats.teamCount,
                accent: const Color(0xFF0891B2),
                subtitle: teamSubtitle,
              ),
            _buildStatMetricTile(
              context: context,
              spec: spec,
              isDarg: isDarg,
              icon: Icons.sports_rounded,
              label: 'Antrenör Sayısı',
              value: stats.coachCount,
              accent: const Color(0xFF7C3AED),
              subtitle: 'Tekrarsız Toplam',
            ),
          ],
        ),
        if (hasGenderNotice) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.amber.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.amber.shade700.withOpacity(0.45)),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, size: 17, color: Colors.amber.shade800),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Sadece Karışık Çiftler / Karma kategoride oynayan ${stats.mixedCheckCount} sporcu tespit edildi. Kız/Erkek sayımını doğrulamak için "Cinsiyet Belirle" butonunu kullanabilirsiniz.',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isDarg && spec.forceDark
                          ? Colors.amber.shade200
                          : Colors.amber.shade900,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );

    if (isDarg) {
      return _buildDargCard(
        spec: spec,
        header: _buildDargSectionBanner(
          spec: spec,
          icon: Icons.analytics_rounded,
          iconBg: spec.softTintBg,
          iconFg: spec.primaryButtonBg,
          borderColor: spec.softTintBorder,
          title: 'Anlık Müsabaka İstatistikleri',
          subtitle: 'Tüm kategoriler ve havuzlardan canlı sporcu (Kız/Erkek), kulüp, takım ve antrenör sayıları',
          trailing: genderButton,
        ),
        body: statsBody,
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: statsBody,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tournament;
    final spec = AppUiTemplates.active;
    final isDarg = spec.id != 'classic';

    final kunyeBody = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!isDarg) ...[
          Text(
            'Turnuva Künyesi',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
        ],
        TextField(
          autocorrect: false,
          enableSuggestions: false,
          enableIMEPersonalizedLearning: false,
          spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
          textCapitalization: TextCapitalization.none,
          inputFormatters: [TrUpperCaseFormatter()],
          controller: _kapsamCtrl,
          onChanged: (_) => _syncToModelLive(),
          decoration: const InputDecoration(
            labelText: 'Federasyon / Kapsam',
            prefixIcon: Icon(Icons.account_balance_rounded, size: 19),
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
          controller: _adCtrl,
          onChanged: (_) => _syncToModelLive(),
          decoration: const InputDecoration(
            labelText: 'Turnuva Adı',
            prefixIcon: Icon(Icons.emoji_events_rounded, size: 19),
          ),
        ),
        const SizedBox(height: 10),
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
                controller: _tarihCtrl,
                readOnly: true,
                onTap: _openMultiDateCalendarDialog,
                decoration: InputDecoration(
                  labelText: 'Tarih (Birden Fazla Gün Seç)',
                  hintText: 'Takvimi açmak için tıklayın',
                  prefixIcon: const Icon(Icons.calendar_month_rounded),
                  suffixIcon: IconButton(
                    tooltip: 'Tarihleri Temizle',
                    icon: const Icon(Icons.clear_rounded, size: 18),
                    onPressed: () {
                      setState(() => _tarihCtrl.clear());
                      _saveInfo(showFeedback: false);
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                autocorrect: false,
                enableSuggestions: false,
                enableIMEPersonalizedLearning: false,
                spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                textCapitalization: TextCapitalization.none,
                inputFormatters: [TrUpperCaseFormatter()],
                controller: _bashakemCtrl,
                onChanged: (_) => _syncToModelLive(),
                decoration: const InputDecoration(
                  labelText: 'Başhakem',
                  prefixIcon: Icon(Icons.gavel_rounded, size: 19),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          autocorrect: false,
          enableSuggestions: false,
          enableIMEPersonalizedLearning: false,
          spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
          textCapitalization: TextCapitalization.none,
          inputFormatters: [TrUpperCaseFormatter()],
          controller: _yerCtrl,
          onChanged: (_) => _syncToModelLive(),
          decoration: const InputDecoration(
            labelText: 'Spor Salonu / Yer',
            prefixIcon: Icon(Icons.location_on_rounded, size: 19),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          children: [
            if (widget.allTournaments != null || widget.onOpenAllResults != null)
              FilledButton.icon(
                style: isDarg
                    ? FilledButton.styleFrom(
                        backgroundColor: spec.primaryColor,
                        foregroundColor: Colors.white,
                      )
                    : null,
                onPressed: widget.allTournaments != null
                    ? _openEditableResultsDialog
                    : widget.onOpenAllResults,
                icon: const Icon(Icons.emoji_events_outlined),
                label: const Text('Müsabaka Sonuç Listesi'),
              ),
            FilledButton.icon(
              style: isDarg
                  ? FilledButton.styleFrom(
                      backgroundColor: spec.primaryButtonBg,
                      foregroundColor: spec.primaryButtonFg,
                    )
                  : null,
              onPressed: _saveInfo,
              icon: const Icon(Icons.save),
              label: const Text('Bilgileri Kaydet'),
            ),
          ],
        ),
      ],
    );

    final structureBody = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!isDarg) ...[
          Text(
            'Grup ve Eleme Yapısı (${t.category})',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
        ],
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isDarg ? spec.softTintBg : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: isDarg
                ? Border.all(color: spec.softTintBorder)
                : null,
          ),
          child: Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 18,
                color: isDarg ? spec.secondaryButtonFg : Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  t.structureText(),
                  style: TextStyle(
                    fontWeight: isDarg ? FontWeight.w700 : FontWeight.w500,
                    color: isDarg ? spec.secondaryButtonFg : null,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 16,
          runSpacing: 12,
          children: [
            Builder(
              builder: (ctx) {
                final bool isSchool = widget.mode.isTeamMode;
                final unitText = isSchool ? 'Takım' : (t.isDoubles ? 'Çift' : 'Sporcu');
                final currentStructureVal = t.isDirectKnockout
                    ? 'KO_${t.directKnockoutStage}'
                    : 'G_${t.nGroups.clamp(kMinGroups, Group16Support.maxGroups)}';

                return SizedBox(
                  width: 315,
                  child: DropdownButtonFormField<String>(
                    value: currentStructureVal,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Turnuva / Grup veya Direkt Eleme'),
                    items: [
                      for (int g = kMinGroups; g <= Group16Support.maxGroups; g++)
                        DropdownMenuItem(
                          value: 'G_$g',
                          child: Text(
                            Group16Support.rangeLabel(g),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      DropdownMenuItem(
                        value: 'KO_R16',
                        child: Text(
                          'Direkt Son 16 (16 $unitText • Eleme)',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      DropdownMenuItem(
                        value: 'KO_QF',
                        child: Text(
                          'Direkt Çeyrek Final (8 $unitText • Eleme)',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      DropdownMenuItem(
                        value: 'KO_SF',
                        child: Text(
                          'Direkt Yarı Final (4 $unitText • Eleme)',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      DropdownMenuItem(
                        value: 'KO_F',
                        child: Text(
                          'Direkt Final (2 $unitText • Eleme)',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      if (v.startsWith('KO_')) {
                        _changeDirectKnockout(v.substring(3));
                      } else if (v.startsWith('G_')) {
                        final gCount = int.tryParse(v.substring(2));
                        if (gCount != null) _changeConfig(gCount, t.groupSize);
                      }
                    },
                  ),
                );
              },
            ),
            Builder(
              builder: (ctx) {
                final bool isSchool = widget.mode.isTeamMode;
                if (t.isDirectKnockout) {
                  final unitText = isSchool
                      ? 'Takım'
                      : (t.isDoubles ? 'Çift Sporcu' : 'Sporcu');
                  return SizedBox(
                    width: 230,
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Eleme Kapasitesi',
                        prefixIcon: Icon(Icons.account_tree_rounded, size: 18),
                      ),
                      child: Text(
                        '${t.directKnockoutSlotCount} $unitText (${t.directKnockoutStageName})',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                      ),
                    ),
                  );
                }
                final int minVal = isSchool ? 1 : kMinSize;
                final int maxVal = isSchool ? 8 : kMaxSize;
                final int safeVal = t.groupSize.clamp(minVal, maxVal);
                return SizedBox(
                  width: 210,
                  child: DropdownButtonFormField<int>(
                    value: safeVal,
                    decoration: InputDecoration(
                      labelText: isSchool
                          ? 'Grup Başı Takım'
                          : (t.isDoubles ? 'Grup Başı Çift Sporcu' : 'Grup Başı Sporcu'),
                    ),
                    items: [
                      for (int s = minVal; s <= maxVal; s++)
                        DropdownMenuItem(
                          value: s,
                          child: Text(
                            isSchool
                                ? '$s Takım'
                                : (t.isDoubles ? '$s Çift Sporcu' : '$s Sporcu'),
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) _changeConfig(t.nGroups, v);
                    },
                  ),
                );
              },
            ),
          ],
        ),
        const SizedBox(height: 14),
        const Divider(),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeColor: isDarg ? spec.primaryButtonBg : null,
          value: t.sharedThirds,
          title: Text(
            '3./4.lük Maçı Yerine İki Üçüncülük (3. / 3.) Belirle',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: isDarg ? spec.textPrimaryColor : null,
            ),
          ),
          subtitle: Text(
            t.isLeague
                ? (widget.mode.isTeamMode
                    ? 'Açıkken lig sıralamasındaki 3. ve 4. okul takımı ortak 3. kabul edilir ve ikisi de 3. bronz madalya alır.'
                    : 'Açıkken lig sıralamasındaki 3. ve 4. sporcu ortak 3. kabul edilir ve ikisi de 3. bronz madalya alır.')
                : (widget.mode.isTeamMode
                    ? 'Açıkken yarı finalde elenen iki okul takımı da ortak 3. kabul edilir ve ikisi de 3. bronz madalya alır.'
                    : 'Açıkken yarı finalde elenen iki sporcu da ortak 3. kabul edilir ve ikisi de 3. bronz madalya alır.'),
            style: TextStyle(color: isDarg ? spec.textMutedColor : null),
          ),
          onChanged: (v) {
            final rosterSnapshot = [
              for (final p in t.players)
                PlayerEntry(
                  kura: p.kura,
                  ad: p.ad,
                  kulup: p.kulup,
                  antrenor: p.antrenor,
                ),
            ];
            t.setConfig(
              t.nGroups,
              t.groupSize,
              newSharedThirds: v,
              clearMatches: false,
              preserveDirectKnockout: t.isDirectKnockout,
            );
            final byCode = {for (final p in rosterSnapshot) p.kura: p};
            for (final slot in t.players) {
              final prev = byCode[slot.kura];
              if (prev != null) {
                slot.ad = prev.ad;
                slot.kulup = prev.kulup;
                slot.antrenor = prev.antrenor;
              }
            }
            widget.onChanged();
            setState(() {});
          },
        ),
      ],
    );

    final backupBody = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!isDarg) ...[
          Text(
            'Yedekleme (Save) ve Sıfırlama',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
        ],
        Text(
          'Tüm kategoriler, sporcu havuzları, maç skorları ve hakem bilgilerini tek bir yedek dosyasına kaydedebilir, geri yükleyebilir veya yeni turnuva için sıfırlayabilirsiniz.',
          style: TextStyle(
            fontSize: 12.5,
            color: isDarg ? spec.textMutedColor : Theme.of(context).textTheme.bodySmall?.color,
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            if (widget.onExportBackup != null)
              FilledButton.icon(
                style: isDarg
                    ? FilledButton.styleFrom(
                        backgroundColor: spec.primaryButtonBg,
                        foregroundColor: spec.primaryButtonFg,
                      )
                    : null,
                onPressed: widget.onExportBackup,
                icon: const Icon(Icons.save_alt),
                label: const Text('Tüm Ayarları Kaydet (Save)'),
              ),
            if (widget.onImportBackup != null)
              OutlinedButton.icon(
                style: isDarg
                    ? OutlinedButton.styleFrom(
                        foregroundColor: spec.secondaryButtonFg,
                        side: BorderSide(color: spec.softTintBorder, width: 1.3),
                        backgroundColor: spec.softTintBg,
                      )
                    : null,
                onPressed: widget.onImportBackup,
                icon: const Icon(Icons.file_open_outlined),
                label: const Text('Yedek Dosyası Yükle'),
              ),
            if (widget.onOpenBackupVault != null)
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0284C7),
                  foregroundColor: Colors.white,
                ),
                onPressed: widget.onOpenBackupVault,
                icon: const Icon(Icons.backup_rounded),
                label: const Text('Bulut & Yerel Yedek Kasası'),
              ),
            if (widget.onResetAll != null)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red.shade700,
                  side: BorderSide(color: Colors.red.shade400),
                ),
                onPressed: widget.onResetAll,
                icon: const Icon(Icons.delete_forever_outlined),
                label: const Text('Tüm Bilgileri Sıfırla'),
              ),
          ],
        ),
      ],
    );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (isDarg)
          UiThemePageBanner(
            spec: spec,
            icon: Icons.emoji_events_rounded,
            title: 'Turnuva Merkezi • ${t.category}',
            subtitle: '${widget.mode.chipLabel} • Künye, canlı istatistikler, yapı ve kurallar',
          ),
        if (isDarg)
          _buildDargCard(
            spec: spec,
            header: _buildDargSectionBanner(
              spec: spec,
              icon: Icons.assignment_turned_in_rounded,
              iconBg: spec.softTintBg,
              iconFg: spec.primaryButtonBg,
              borderColor: spec.softTintBorder,
              title: 'Turnuva Künyesi',
              subtitle: 'Federasyon, turnuva adı, tarih, başhakem ve salon bilgileri',
            ),
            body: kunyeBody,
          )
        else
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: kunyeBody,
            ),
          ),
        const SizedBox(height: 14),
        _buildLiveStatsSection(context, spec, isDarg),
        const SizedBox(height: 14),
        if (isDarg)
          _buildDargCard(
            spec: spec,
            header: _buildDargSectionBanner(
              spec: spec,
              icon: Icons.account_tree_rounded,
              iconBg: spec.softTintBg,
              iconFg: spec.primaryButtonBg,
              borderColor: spec.softTintBorder,
              title: 'Grup ve Eleme Yapısı (${t.category})',
              subtitle: 'Grup sayısı, sporcu/takım kapasitesi ve üçüncülük kuralı',
            ),
            body: structureBody,
          )
        else
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: structureBody,
            ),
          ),
        if (!widget.mode.isTeamMode) ...[
          const SizedBox(height: 14),
          Builder(
            builder: (ctx) {
              final bool is21 =
                  (t.info['okul_set_sayisi'] ?? widget.mode.defaultSetPoints)
                          .trim() !=
                      '15';

              void applyToAllIlCategories(void Function(Tournament item) updater) {
                final targetMap = widget.allTournaments;
                if (targetMap != null && targetMap.isNotEmpty) {
                  for (final item in targetMap.values) {
                    updater(item);
                  }
                } else {
                  updater(t);
                }
                widget.onChanged();
                setState(() {});
              }

              final ilScoreRuleBody = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!isDarg) ...[
                    Text(
                      'Müsabaka Skor Kuralı (21 / 15 Sayı)',
                      style: Theme.of(ctx)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                  ],
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeColor: isDarg ? spec.primaryButtonBg : null,
                    value: is21,
                    title: Text(
                      is21
                          ? 'Set Galibiyet Sayısı: 21 Sayı (BAY / Hükmen: 21-0, 21-0)'
                          : 'Set Galibiyet Sayısı: 15 Sayı (BAY / Hükmen: 15-0, 15-0)',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      is21
                          ? 'İl Birinciliği maç setleri, BAY ve hükmen skorları 21 sayı üzerinden (2 sayı fark, maks. 30) değerlendirilir. 15 sayı için anahtarı kapatın.'
                          : 'İl Birinciliği maç setleri, BAY ve hükmen skorları 15 sayı üzerinden (2 sayı fark, maks. 21) değerlendirilir. 21 sayı için anahtarı açın.',
                    ),
                    onChanged: (v) {
                      final nextVal = v ? '21' : '15';
                      applyToAllIlCategories((item) {
                        item.info['okul_set_sayisi'] = nextVal;
                        item.applyAutoByes();
                      });
                    },
                  ),
                ],
              );

              if (isDarg) {
                return _buildDargCard(
                  spec: spec,
                  header: _buildDargSectionBanner(
                    spec: spec,
                    icon: Icons.scoreboard_outlined,
                    iconBg: spec.softTintBg,
                    iconFg: spec.primaryButtonBg,
                    borderColor: spec.softTintBorder,
                    title: 'Müsabaka Skor Kuralı (21 / 15 Sayı)',
                    subtitle: 'İl Birinciliği tüm kategoriler için 21/15 sayı ve BAY/Hükmen kuralı',
                  ),
                  body: ilScoreRuleBody,
                );
              }
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: ilScoreRuleBody,
                ),
              );
            },
          ),
        ],
        if (widget.mode.isTeamMode) ...[
          const SizedBox(height: 14),
          Builder(
            builder: (ctx) {
              final bool is21 =
                  (t.info['okul_set_sayisi'] ?? widget.mode.defaultSetPoints).trim() == '21';
              final bool groupAllFive = t.teamGroupRequiresAllFive;
              final bool koAllFive = t.teamKnockoutRequiresAllFive;
              final modeLabel = widget.mode == TournamentMode.anadoluYildizlarLigi
                  ? 'Anadolu Yıldızlar Ligi'
                  : 'Okul Sporları';

              void applyToAllTeamCategories(void Function(Tournament item) updater) {
                final targetMap = widget.allTournaments;
                if (targetMap != null && targetMap.isNotEmpty) {
                  for (final item in targetMap.values) {
                    updater(item);
                  }
                } else {
                  updater(t);
                }
                widget.onChanged();
                setState(() {});
              }

              final rulesBody = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!isDarg) ...[
                    Text(
                      'Takım Müsabaka ve Skor Kuralları',
                      style: Theme.of(ctx)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                  ],
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeColor: isDarg ? spec.primaryButtonBg : null,
                    value: is21,
                    title: Text(
                      is21
                          ? 'Set Galibiyet Sayısı: 21 Sayı (BAY: 21-0, 21-0)'
                          : 'Set Galibiyet Sayısı: 15 Sayı (BAY: 15-0, 15-0)',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      is21
                          ? '$modeLabel alt maç setleri ve BAY skorları 21 sayı üzerinden (2 sayı fark, maks. 30) değerlendirilir. 15 sayı için anahtarı kapatın.'
                          : '$modeLabel alt maç setleri ve BAY skorları 15 sayı üzerinden (2 sayı fark, maks. 21) değerlendirilir. 21 sayı için anahtarı açın.',
                    ),
                    onChanged: (v) {
                      final nextVal = v ? '21' : '15';
                      applyToAllTeamCategories((item) {
                        item.info['okul_set_sayisi'] = nextVal;
                        item.applyAutoByes();
                      });
                    },
                  ),
                  const Divider(),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeColor: isDarg ? spec.primaryButtonBg : null,
                    value: groupAllFive,
                    title: Text(
                      groupAllFive
                          ? 'Grup Maçları: 5 Maçın Tamamı Oynanır'
                          : 'Grup Maçları: 5 Maçtan 3\'ünü Alan Kazanır',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      groupAllFive
                          ? 'Açıkken grup maçlarında 5 alt maçın (3 Tek + 2 Çift) tamamı bittiğinde daha fazla alt maç alan takım galip ilan edilir.'
                          : 'Kapalıyken grup maçlarında 5 alt maçtan 3 galibiyete ilk ulaşan takım maçı doğrudan kazanır.',
                    ),
                    onChanged: (v) {
                      final nextVal = v ? 'all5' : 'first3';
                      applyToAllTeamCategories((item) {
                        item.info['okul_grup_mac_kurali'] = nextVal;
                      });
                    },
                  ),
                  const Divider(),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeColor: isDarg ? spec.primaryButtonBg : null,
                    value: koAllFive,
                    title: Text(
                      koAllFive
                          ? 'Eleme Maçları (ÇF / YF / Final): 5 Maçın Tamamı Oynanır'
                          : 'Eleme Maçları (ÇF / YF / Final): 5 Maçtan 3\'ünü Alan Kazanır',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      koAllFive
                          ? 'Açıkken çeyrek final, yarı final, 3./4.lük ve final maçlarında da 5 alt maçın tamamı oynanır.'
                          : 'Kapalıyken (varsayılan) çeyrek final, yarı final, 3./4.lük ve final maçlarında 3 alt maçı kazanan takım doğrudan turu geçer.',
                    ),
                    onChanged: (v) {
                      final nextVal = v ? 'all5' : 'first3';
                      applyToAllTeamCategories((item) {
                        item.info['okul_eleme_mac_kurali'] = nextVal;
                      });
                    },
                  ),
                ],
              );

              if (isDarg) {
                return _buildDargCard(
                  spec: spec,
                  header: _buildDargSectionBanner(
                    spec: spec,
                    icon: Icons.rule_rounded,
                    iconBg: spec.softTintBg,
                    iconFg: spec.primaryButtonBg,
                    borderColor: spec.softTintBorder,
                    title: 'Takım Müsabaka ve Skor Kuralları',
                    subtitle: '15/21 sayı set kuralı, BAY puanı ile grup ve eleme 5/3 maç kuralları',
                  ),
                  body: rulesBody,
                );
              }
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: rulesBody,
                ),
              );
            },
          ),
        ],
        const SizedBox(height: 14),
        if (isDarg)
          _buildDargCard(
            spec: spec,
            header: _buildDargSectionBanner(
              spec: spec,
              icon: Icons.backup_rounded,
              iconBg: spec.softTintBg,
              iconFg: spec.primaryButtonBg,
              borderColor: spec.softTintBorder,
              title: 'Yedekleme (Save) ve Sıfırlama',
              subtitle: 'Tam yedek alma, yedek geri yükleme ve turnuva sıfırlama',
            ),
            body: backupBody,
          )
        else
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: backupBody,
            ),
          ),
      ],
    );
  }
}
