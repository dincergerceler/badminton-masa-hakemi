import 'dart:convert';
import 'dart:io';
import 'dart:ui' show lerpDouble;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../core/badminton_core.dart';
import '../../core/pdf_service.dart';
import '../../core/tr_upper_formatter.dart';
import '../../core/ios_export_helper.dart';
import '../studio_dialog_frame.dart';
import '../theme_cinematic_kit.dart';
import '../ui_template_shell.dart';

class RefereesTab extends StatefulWidget {
  final Tournament tournament;
  final VoidCallback onChanged;

  const RefereesTab({
    super.key,
    required this.tournament,
    required this.onChanged,
  });

  @override
  State<RefereesTab> createState() => _RefereesTabState();
}

class _RefereesTabState extends State<RefereesTab> {
  String _search = '';
  bool _onlySelected = false;

  String _csvEscape(String val, {bool forceText = false}) {
    final v = val.trim();
    if (forceText && v.isNotEmpty) {
      return '="' + v.replaceAll('"', '""') + '"';
    }
    if (v.contains(';') || v.contains('"') || v.contains('\n') || v.contains('\r')) {
      return '"' + v.replaceAll('"', '""') + '"';
    }
    return v;
  }

  String _cleanCell(String raw) {
    var s = raw.trim();
    if (s.startsWith('="') && s.endsWith('"') && s.length >= 3) {
      s = s.substring(2, s.length - 1);
    } else if (s.startsWith('"') && s.endsWith('"') && s.length >= 2) {
      s = s.substring(1, s.length - 1);
    }
    return s.replaceAll('""', '"').trim();
  }

  String _decodeTurkishBytes(List<int> bytes) {
    try {
      return utf8.decode(bytes, allowMalformed: false);
    } on FormatException {
      const cp1254Extra = <int, int>{
        0x80: 0x20AC,
        0x82: 0x201A,
        0x83: 0x0192,
        0x84: 0x201E,
        0x85: 0x2026,
        0x86: 0x2020,
        0x87: 0x2021,
        0x88: 0x02C6,
        0x89: 0x2030,
        0x8A: 0x0160,
        0x8B: 0x2039,
        0x8C: 0x0152,
        0x91: 0x2018,
        0x92: 0x2019,
        0x93: 0x201C,
        0x94: 0x201D,
        0x95: 0x2022,
        0x96: 0x2013,
        0x97: 0x2014,
        0x98: 0x02DC,
        0x99: 0x2122,
        0x9A: 0x0161,
        0x9B: 0x203A,
        0x9C: 0x0153,
        0x9F: 0x0178,
        0xD0: 0x011E,
        0xDD: 0x0130,
        0xDE: 0x015E,
        0xF0: 0x011F,
        0xFD: 0x0131,
        0xFE: 0x015F,
      };
      final sb = StringBuffer();
      for (final b in bytes) {
        sb.writeCharCode(cp1254Extra[b] ?? b);
      }
      return sb.toString();
    }
  }

  Future<void> _exportRefereesExcel() async {
    final allValid = widget.tournament.hakemler.where((h) => h.ad.trim().isNotEmpty).toList();
    if (allValid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Dışa aktarılacak kayıtlı hakem bulunamadı.")),
      );
      return;
    }

    try {
      final now = DateTime.now();
      final stamp =
          '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';

      final buf = StringBuffer();
      buf.write('\uFEFF');
      buf.writeln("AD SOYAD;HAKEMLİK TÜRÜ;T.C. KİMLİK NO;IBAN;TELEFON;YOL ÜCRETİ;SEANS;GSB");

      for (final h in allValid) {
        final row = [
          _csvEscape(h.ad),
          _csvEscape(trUpper(h.tur)),
          _csvEscape(h.tc, forceText: true),
          _csvEscape(h.iban),
          _csvEscape(h.tel, forceText: true),
          _csvEscape(h.yol),
          _csvEscape(h.seans),
          _csvEscape(h.gsb ? 'EVET' : 'HAYIR'),
        ].join(';');
        buf.writeln(row);
      }

      if (!mounted) return;
      await CrossPlatformFileExporter.exportTextFile(
        context: context,
        dialogTitle: "Tüm Hakemleri Excel Dosyası Olarak Kaydet",
        fileName: 'Hakem_Listesi_$stamp.csv',
        extension: 'csv',
        content: buf.toString(),
        successPrefix: '${allValid.length} hakem aktarıldı',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Excel çıktısı oluşturulamadı: $e')),
        );
      }
    }
  }

  Map<String, int> _parseAndMergeReferees(String rawText) {
    final cleaned = rawText.replaceFirst('\uFEFF', '');
    final lines = const LineSplitter().convert(cleaned);
    int added = 0;
    int updated = 0;

    for (final line in lines) {
      if (line.trim().isEmpty) continue;
      final delimiter = line.contains('\t') ? '\t' : ';';
      final cols = line.split(delimiter).map(_cleanCell).toList();
      if (cols.isEmpty) continue;

      final ad = trUpper(cols[0]);
      if (ad.isEmpty || ad == 'AD SOYAD' || ad == 'ADI SOYADI' || ad == 'HAKEM ADI') {
        continue;
      }

      String colAt(int idx) => idx < cols.length ? cols[idx] : '';

      final rawTur = colAt(1);
      String matchedTur = '';
      if (rawTur.isNotEmpty) {
        final upTur = trUpper(rawTur);
        for (final t in kHakemTurleri) {
          if (t.isNotEmpty && trUpper(t) == upTur) {
            matchedTur = t;
            break;
          }
        }
        if (matchedTur.isEmpty) matchedTur = upTur;
      }

      final tc = colAt(2).replaceAll(RegExp(r'\D+'), '');
      final rawIban = colAt(3);
      final iban = rawIban.isEmpty ? '' : fmtIban(rawIban);
      final tel = colAt(4).trim();
      final yol = trUpper(colAt(5));
      final seans = colAt(6).trim();
      final gsbRaw = trUpper(colAt(7));
      final gsb = gsbRaw == 'EVET' || gsbRaw == '1' || gsbRaw == 'VAR' || gsbRaw == 'TRUE';

      // Oncelikle ad-soyad eslesmesine bak; ayni TC baska isimle gelirse uzerine yazma
      int existingIdx = -1;
      for (int i = 0; i < widget.tournament.hakemler.length; i++) {
        final h = widget.tournament.hakemler[i];
        if (trUpper(h.ad.trim()) == ad) {
          existingIdx = i;
          break;
        }
      }

      if (existingIdx >= 0) {
        final h = widget.tournament.hakemler[existingIdx];
        h.ad = ad;
        if (matchedTur.isNotEmpty) h.tur = matchedTur;
        if (tc.isNotEmpty) h.tc = tc;
        if (iban.isNotEmpty) h.iban = iban;
        if (tel.isNotEmpty) h.tel = tel;
        if (yol.isNotEmpty) h.yol = yol;
        if (seans.isNotEmpty) h.seans = seans;
        if (colAt(7).isNotEmpty) h.gsb = gsb;
        updated++;
      } else {
        widget.tournament.hakemler.add(
          RefereeEntry(
            ad: ad,
            tur: matchedTur,
            tc: tc,
            iban: iban,
            tel: tel,
            yol: yol,
            seans: seans,
            gsb: gsb,
            sec: false,
          ),
        );
        added++;
      }
    }

    return {'added': added, 'updated': updated};
  }

  Future<void> _importRefereesExcelDialog() async {
    final result = await showDialog<Map<String, int>>(
      context: context,
      builder: (_) => _ImportRefereesDialog(
        decodeTurkishBytes: _decodeTurkishBytes,
        onImportText: _parseAndMergeReferees,
      ),
    );

    if (result != null && mounted) {
      final addedCount = result['added'] ?? 0;
      final updatedCount = result['updated'] ?? 0;
      if (addedCount > 0 || updatedCount > 0) {
        widget.onChanged();
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "Aktarım tamamlandı: $addedCount yeni hakem eklendi, $updatedCount mevcut hakem güncellendi.",
          ),
        ),
      );
    }
  }

  Future<void> _bulkAssignSeansDialog(List<RefereeEntry> selectedList) async {
    final val = await showDialog<String>(
      context: context,
      builder: (_) => _BulkSeansDialog(count: selectedList.length),
    );
    if (val != null) {
      for (final h in selectedList) {
        h.seans = val;
      }
      if (mounted) {
        widget.onChanged();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              val.isEmpty
                  ? '${selectedList.length} görevli hakemin seans bilgisi temizlendi.'
                  : '${selectedList.length} görevli hakeme "$val" seans atandı.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _confirmResetAssignedReferees(int assignedCount) async {
    final confirmed = await showStudioConfirmDialog(
      context: context,
      icon: Icons.person_remove_alt_1_outlined,
      title: 'Görevli Hakemleri Sıfırla',
      subtitle: 'Hakem Yönetimi',
      message: 'Seçili (görevli) olarak işaretlenmiş $assignedCount hakemin görevli seçimi kaldırılacaktır.\n\n'
          'Kayıtlı hakem listesi silinmez; yalnızca görevli seçimleri sıfırlanır. Devam etmek istiyor musunuz?',
      cancelLabel: 'Vazgeç',
      confirmLabel: 'Evet, Görevlileri Sıfırla',
      confirmColor: Colors.deepPurple.shade700,
      accentColor: Colors.deepPurple,
    );

    if (confirmed) {
      for (final h in widget.tournament.hakemler) {
        h.sec = false;
      }
      if (mounted) {
        widget.onChanged();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Tüm görevli hakem seçimleri sıfırlandı.")),
        );
      }
    }
  }

  Future<void> _confirmResetSessions(int count) async {
    final sessionsFilled =
        widget.tournament.hakemler.where((h) => h.seans.trim().isNotEmpty).length;
    final confirmed = await showStudioConfirmDialog(
      context: context,
      icon: Icons.restart_alt_rounded,
      title: 'Seansları Sıfırla',
      subtitle: 'Hakem Yönetimi',
      message: 'Kayıtlı hakemlere girilmiş seans bilgileri ($sessionsFilled hakemde kayıtlı, toplam $count hakem) temizlenecektir.\n\n'
          'Hakem kayıtları silinmez; yalnızca seans değerleri sıfırlanır. Devam etmek istiyor musunuz?',
      cancelLabel: 'Vazgeç',
      confirmLabel: 'Evet, Seansları Sıfırla',
      confirmColor: Colors.orange.shade700,
      accentColor: Colors.orange,
    );

    if (confirmed) {
      for (final h in widget.tournament.hakemler) {
        h.seans = '';
      }
      if (mounted) {
        widget.onChanged();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Tüm hakemlerin seans bilgileri sıfırlandı.")),
        );
      }
    }
  }

  Future<void> _confirmResetReferees(int count) async {
    final confirmed = await showStudioConfirmDialog(
      context: context,
      icon: Icons.warning_amber_rounded,
      title: 'Hakem Bilgilerini Sıfırla',
      subtitle: 'Hakem Yönetimi',
      message: 'Kayıtlı tüm hakem bilgileri ($count hakem) kalıcı olarak silinecektir.\n\n'
          'Bu işlem geri alınamaz. Silmek istediğinizden emin misiniz?',
      cancelLabel: 'Vazgeç',
      confirmLabel: 'Evet, Hakemleri Sıfırla',
      confirmColor: const Color(0xFFDC2626),
      accentColor: const Color(0xFFEF4444),
    );

    if (confirmed) {
      widget.tournament.hakemler.clear();
      if (mounted) {
        widget.onChanged();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Tüm hakem bilgileri sıfırlandı.")),
        );
      }
    }
  }

  Future<void> _editReferee({RefereeEntry? existing, int? index}) async {
    final entry = await showDialog<RefereeEntry>(
      context: context,
      builder: (_) => _EditRefereeDialog(existing: existing),
    );
    if (entry != null && mounted) {
      if (index == null) {
        widget.tournament.hakemler.add(entry);
      } else {
        widget.tournament.hakemler[index] = entry;
      }
      widget.onChanged();
    }
  }

  Widget _buildRefereeCard({
    required BuildContext ctx,
    required RefereeEntry h,
    required int idx,
    required int realIdx,
    required bool isMobile,
    bool isDragging = false,
  }) {
    final isDark = Theme.of(ctx).brightness == Brightness.dark;
    final cs = Theme.of(ctx).colorScheme;
    final seansWidget = isDragging
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.remove_circle_outline, size: 21, color: cs.primary),
              const SizedBox(width: 4),
              Container(
                width: 72,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isDark ? StudioPalette.darkCanvas : Colors.white,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: cs.outline),
                ),
                child: Text(
                  h.seans.trim().isEmpty ? 'Seans' : h.seans.trim(),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: h.seans.trim().isEmpty ? cs.onSurfaceVariant : cs.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.add_circle_outline, size: 21, color: cs.primary),
            ],
          )
        : _InlineSeansField(
            value: h.seans,
            onChanged: (val) {
              h.seans = val;
              widget.onChanged();
            },
          );

    final spec = AppUiTemplates.active;
    final bool isCustomTheme = spec.id != 'classic';

    return Material(
      color: isCustomTheme
          ? spec.surfaceColor
          : (isDark ? StudioPalette.darkSurface : Colors.white),
      shape: isCustomTheme
          ? AppUiTemplates.cardShapeFor(
              spec,
              borderOverride: isDragging ? spec.primaryColor : spec.borderColor,
              widthOverride: isDragging ? 1.9 : 1.15,
            )
          : RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: isDragging
                    ? StudioPalette.emeraldAction
                    : (isDark ? StudioPalette.darkBorder : StudioPalette.lightBorder),
                width: isDragging ? 1.8 : 1.1,
              ),
            ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ReorderableDragStartListener(
                  index: idx,
                  child: MouseRegion(
                    cursor: isDragging
                        ? SystemMouseCursors.grabbing
                        : SystemMouseCursors.grab,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                      child: Icon(
                        Icons.drag_indicator_rounded,
                        color: isDragging
                            ? StudioPalette.emeraldAction
                            : cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                Checkbox(
                  visualDensity: VisualDensity.compact,
                  value: h.sec,
                  onChanged: isDragging
                      ? null
                      : (v) {
                          setState(() => h.sec = v ?? false);
                          widget.onChanged();
                        },
                ),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: isDragging
                        ? null
                        : () {
                            setState(() => h.sec = !h.sec);
                            widget.onChanged();
                          },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  h.ad,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              if (h.sec)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: StudioPalette.emeraldAction.withOpacity(0.14),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Text(
                                    "Görevli",
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: StudioPalette.emeraldAction,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            [
                              if (h.tur.isNotEmpty) trUpper(h.tur),
                              if (h.tc.isNotEmpty) 'TC: ${h.tc}',
                              if (h.yol.isNotEmpty) 'Yol: ${h.yol}',
                              if (!isMobile && h.iban.isNotEmpty) h.iban,
                            ].join(' • '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(ctx).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (!isMobile) ...[
                  seansWidget,
                  IconButton(
                    tooltip: "Düzenle",
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: isDragging
                        ? null
                        : () => _editReferee(existing: h, index: realIdx),
                  ),
                  IconButton(
                    tooltip: "Sil",
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    onPressed: isDragging
                        ? null
                        : () {
                            setState(() => widget.tournament.hakemler.removeAt(realIdx));
                            widget.onChanged();
                          },
                  ),
                ],
              ],
            ),
            if (isMobile) ...[
              const Divider(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  seansWidget,
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: "Düzenle",
                        icon: const Icon(Icons.edit_outlined, size: 20),
                        onPressed: isDragging
                            ? null
                            : () => _editReferee(existing: h, index: realIdx),
                      ),
                      IconButton(
                        tooltip: "Sil",
                        icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                        onPressed: isDragging
                            ? null
                            : () {
                                setState(() => widget.tournament.hakemler.removeAt(realIdx));
                                widget.onChanged();
                              },
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allValid = widget.tournament.hakemler.where((h) => h.ad.trim().isNotEmpty).toList();
    final indexByRef = <RefereeEntry, int>{
      for (int i = 0; i < widget.tournament.hakemler.length; i++)
        widget.tournament.hakemler[i]: i,
    };
    final selectedList = allValid.where((h) => h.sec).toList();
    final isMobile = MediaQuery.of(context).size.width < 680;

    final visible = allValid.where((h) {
      if (_onlySelected && !h.sec) return false;
      if (_search.isEmpty) return true;
      return trUpper(h.ad).contains(_search) ||
          trUpper(h.tur).contains(_search) ||
          h.tc.contains(_search) ||
          h.tel.contains(_search) ||
          trUpper(h.yol).contains(_search);
    }).toList();

    final spec = AppUiTemplates.active;
    final bool isCustomTheme = spec.id != 'classic';

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editReferee(),
        icon: const Icon(Icons.person_add),
        label: const Text("Hakem Ekle"),
      ),
      body: Column(
        children: [
          if (isCustomTheme)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: UiThemePageBanner(
                spec: spec,
                icon: Icons.badge_rounded,
                title: 'Hakem Görevlendirme & Seans Masası',
                subtitle: 'Kayıtlı: ${allValid.length} • Görevli: ${selectedList.length} • Sıralamak için tutup sürükleyin',
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Kayıtlı: ${allValid.length}  •  Görevli: ${selectedList.length}',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    OutlinedButton.icon(
                      onPressed: allValid.isEmpty ? null : _exportRefereesExcel,
                      icon: const Icon(Icons.table_view_outlined, size: 17),
                      label: const Text("Excel'e Aktar"),
                    ),
                    OutlinedButton.icon(
                      onPressed: _importRefereesExcelDialog,
                      icon: const Icon(Icons.upload_file_outlined, size: 17),
                      label: const Text("Excel'den Ekle"),
                    ),
                    OutlinedButton.icon(
                      onPressed: selectedList.isEmpty
                          ? null
                          : () => _bulkAssignSeansDialog(selectedList),
                      icon: const Icon(Icons.bolt, size: 17),
                      label: const Text("Toplu Seans"),
                    ),
                    FilledButton.icon(
                      onPressed: selectedList.isEmpty
                          ? null
                          : () => PdfService.previewReferees(context, widget.tournament, selectedList),
                      icon: const Icon(Icons.print_outlined, size: 17),
                      label: Text('Yazdır (${selectedList.length})'),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Sıfırlama Seçenekleri',
                      icon: const Icon(Icons.restart_alt_rounded),
                      onSelected: (v) {
                        if (v == 'reset_all' && allValid.isNotEmpty) {
                          _confirmResetReferees(allValid.length);
                        } else if (v == 'reset_sessions' &&
                            allValid.any((h) => h.seans.trim().isNotEmpty)) {
                          _confirmResetSessions(allValid.length);
                        } else if (v == 'reset_assigned' && selectedList.isNotEmpty) {
                          _confirmResetAssignedReferees(selectedList.length);
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'reset_assigned',
                          enabled: selectedList.isNotEmpty,
                          child: const Text('Görevli Seçimlerini Sıfırla'),
                        ),
                        PopupMenuItem(
                          value: 'reset_sessions',
                          enabled: allValid.any((h) => h.seans.trim().isNotEmpty),
                          child: const Text('Seansları Sıfırla'),
                        ),
                        PopupMenuItem(
                          value: 'reset_all',
                          enabled: allValid.isNotEmpty,
                          child: const Text('Tüm Hakemleri Sıfırla'),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (allValid.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    autocorrect: false,
                    enableSuggestions: false,
                    enableIMEPersonalizedLearning: false,
                    spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
                    textCapitalization: TextCapitalization.none,
                    inputFormatters: [TrUpperCaseFormatter()],
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search, size: 18),
                      hintText: "Hakem adı, türü, T.C. veya telefon ara...",
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _search = trUpper(v.trim())),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      FilterChip(
                        label: Text('Sadece Görevliler (${selectedList.length})'),
                        selected: _onlySelected,
                        onSelected: (v) => setState(() => _onlySelected = v),
                      ),
                      TextButton(
                        onPressed: () {
                          for (final h in visible) {
                            h.sec = true;
                          }
                          widget.onChanged();
                        },
                        child: const Text("Tümünü Seç"),
                      ),
                      TextButton(
                        onPressed: selectedList.isEmpty
                            ? null
                            : () {
                                for (final h in allValid) {
                                  h.sec = false;
                                }
                                widget.onChanged();
                              },
                        child: const Text("Seçimi Temizle"),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          Expanded(
            child: visible.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        allValid.isEmpty
                            ? 'Henüz hakem eklenmedi. Sağ alttan tek tek veya üstten "Excel\'den Ekle" ile toplu ekleyebilirsiniz.'
                            : "Aramanıza veya filtrenize uyan hakem bulunamadı.",
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : ReorderableListView.builder(
                    buildDefaultDragHandles: false,
                    cacheExtent: 600,
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 84),
                    itemCount: visible.length,
                    proxyDecorator: (child, index, animation) {
                      final h = visible[index];
                      final realIdx = indexByRef[h] ?? index;
                      final isDark = Theme.of(context).brightness == Brightness.dark;
                      return AnimatedBuilder(
                        animation: animation,
                        builder: (animCtx, _) {
                          final t = Curves.easeOutCubic.transform(animation.value);
                          final scale = lerpDouble(1.0, 1.012, t) ?? 1.0;
                          final blur = lerpDouble(2.0, 18.0, t) ?? 12.0;
                          final yOffset = lerpDouble(0.0, 6.0, t) ?? 4.0;
                          return Transform.scale(
                            scale: scale,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [
                                    BoxShadow(
                                      color: StudioPalette.emeraldAction.withOpacity(
                                        (isDark ? 0.30 : 0.20) * t,
                                      ),
                                      blurRadius: blur,
                                      offset: Offset(0, yOffset),
                                    ),
                                    BoxShadow(
                                      color: Colors.black.withOpacity(
                                        (isDark ? 0.36 : 0.12) * t,
                                      ),
                                      blurRadius: blur * 0.65,
                                      offset: Offset(0, yOffset * 0.5),
                                    ),
                                  ],
                                ),
                                child: _buildRefereeCard(
                                  ctx: animCtx,
                                  h: h,
                                  idx: index,
                                  realIdx: realIdx,
                                  isMobile: isMobile,
                                  isDragging: true,
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                    onReorder: (oldIndex, newIndex) {
                      if (newIndex > oldIndex) newIndex -= 1;
                      if (oldIndex < 0 ||
                          oldIndex >= visible.length ||
                          newIndex < 0 ||
                          newIndex >= visible.length ||
                          oldIndex == newIndex) {
                        return;
                      }
                      final movedItem = visible[oldIndex];
                      final targetItem = visible[newIndex];
                      final allList = widget.tournament.hakemler;
                      final fromAllIdx = allList.indexOf(movedItem);
                      final toAllIdx = allList.indexOf(targetItem);
                      if (fromAllIdx < 0 || toAllIdx < 0 || fromAllIdx == toAllIdx) {
                        return;
                      }
                      setState(() {
                        final item = allList.removeAt(fromAllIdx);
                        allList.insert(toAllIdx, item);
                      });
                      widget.onChanged();
                    },
                    itemBuilder: (ctx, idx) {
                      final h = visible[idx];
                      final realIdx = indexByRef[h] ?? idx;
                      return RepaintBoundary(
                        key: ObjectKey(h),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _buildRefereeCard(
                            ctx: ctx,
                            h: h,
                            idx: idx,
                            realIdx: realIdx,
                            isMobile: isMobile,
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _InlineSeansField extends StatefulWidget {
  final String value;
  final ValueChanged<String> onChanged;

  const _InlineSeansField({
    required this.value,
    required this.onChanged,
  });

  @override
  State<_InlineSeansField> createState() => _InlineSeansFieldState();
}

class _InlineSeansFieldState extends State<_InlineSeansField> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.value);
  }

  @override
  void didUpdateWidget(covariant _InlineSeansField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != _ctrl.text) {
      _ctrl.text = widget.value;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _step(int delta) {
    final cur = int.tryParse(_ctrl.text.trim()) ?? 0;
    final next = cur + delta;
    final nextText = next <= 0 ? '' : '$next';
    _ctrl.text = nextText;
    widget.onChanged(nextText);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final capsuleRadius = BorderRadius.circular(999);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: "Seans Azalt",
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
          padding: EdgeInsets.zero,
          icon: const Icon(Icons.remove_circle_outline, size: 21),
          onPressed: () => _step(-1),
        ),
        const SizedBox(width: 2),
        SizedBox(
          width: 72,
          child: TextField(
            controller: _ctrl,
            textAlign: TextAlign.center,
            keyboardType: TextInputType.number,
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
            textCapitalization: TextCapitalization.none,
            inputFormatters: [TrUpperCaseFormatter()],
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            decoration: InputDecoration(
              labelText: "Seans",
              hintText: "0",
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
              border: OutlineInputBorder(borderRadius: capsuleRadius),
              enabledBorder: OutlineInputBorder(
                borderRadius: capsuleRadius,
                borderSide: BorderSide(color: cs.outline),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: capsuleRadius,
                borderSide: BorderSide(color: cs.primary, width: 1.8),
              ),
            ),
            onChanged: (v) => widget.onChanged(v.trim()),
          ),
        ),
        const SizedBox(width: 2),
        IconButton(
          tooltip: "Seans Artır",
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
          padding: EdgeInsets.zero,
          icon: const Icon(Icons.add_circle_outline, size: 21),
          onPressed: () => _step(1),
        ),
      ],
    );
  }
}


class _ImportRefereesDialog extends StatefulWidget {
  final String Function(List<int> bytes) decodeTurkishBytes;
  final Map<String, int> Function(String rawText) onImportText;

  const _ImportRefereesDialog({
    required this.decodeTurkishBytes,
    required this.onImportText,
  });

  @override
  State<_ImportRefereesDialog> createState() => _ImportRefereesDialogState();
}

class _ImportRefereesDialogState extends State<_ImportRefereesDialog> {
  late final TextEditingController _pasteCtrl;

  @override
  void initState() {
    super.initState();
    _pasteCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _pasteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StudioDialogFrame(
      icon: Icons.upload_file_rounded,
      title: "Excel'den Hakem Listesi Ekle",
      subtitle: 'CSV / TXT dosyası seçin veya Excel satırlarını yapıştırın',
      maxWidth: 580,
      body: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "İki kolay yöntemden birini kullanabilirsiniz:\n"
              '1) Daha önce dışa aktardığınız veya Excel\'de "CSV UTF-8" olarak kaydettiğiniz dosyayı seçin.\n'
              "2) Excel/Notlar satırlarını kopyalayıp doğrudan aşağıdaki kutuya yapıştırın.",
              style: TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.45),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                "Sütun Sırası:\nAD SOYAD  |  HAKEMLİK TÜRÜ  |  T.C. KİMLİK NO  |  IBAN  |  TELEFON  |  YOL ÜCRETİ  |  SEANS  |  GSB",
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: () async {
                  final res = await FilePicker.platform.pickFiles(
                    dialogTitle: "Excel / CSV Hakem Dosyası Seç",
                    type: FileType.any,
                    withData: true,
                  );
                  if (res == null || res.files.isEmpty) return;
                  try {
                    final picked = res.files.single;
                    final List<int> bytes;
                    if (picked.path != null && picked.path!.isNotEmpty) {
                      bytes = await File(picked.path!).readAsBytes();
                    } else if (picked.bytes != null) {
                      bytes = picked.bytes!;
                    } else {
                      return;
                    }
                    final text = widget.decodeTurkishBytes(bytes);
                    final result = widget.onImportText(text);
                    if (mounted) Navigator.pop(context, result);
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Dosya okunamadı: $e')),
                      );
                    }
                  }
                },
                icon: const Icon(Icons.folder_open),
                label: const Text("Cihazdan CSV / TXT Dosyası Seç"),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _pasteCtrl,
              maxLines: 6,
              decoration: const InputDecoration(
                labelText: "Veya Kopyaladığınız Satırları Buraya Yapıştırın",
                hintText: "DİNÇER GERÇELER;İl Hakemi;11111111111;TR...;05...;MUDANYA;2;EVET",
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
      actions: [
        OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text("Kapat")),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: StudioPalette.emeraldAction,
            foregroundColor: Colors.white,
          ),
          onPressed: () {
            if (_pasteCtrl.text.trim().isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("Lütfen önce satır yapıştırın veya yukarıdan dosya seçin.")),
              );
              return;
            }
            final result = widget.onImportText(_pasteCtrl.text);
            Navigator.pop(context, result);
          },
          icon: const Icon(Icons.playlist_add_check),
          label: const Text("Yapıştırılanları Ekle"),
        ),
      ],
    );
  }
}

class _BulkSeansDialog extends StatefulWidget {
  final int count;

  const _BulkSeansDialog({required this.count});

  @override
  State<_BulkSeansDialog> createState() => _BulkSeansDialogState();
}

class _BulkSeansDialogState extends State<_BulkSeansDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StudioDialogFrame(
      icon: Icons.bolt_rounded,
      title: 'Toplu Seans Ata',
      subtitle: '${widget.count} görevli hakem için geçerli',
      maxWidth: 420,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Seçili (görevli) tüm hakemlere aynı seans sayısını tek seferde atayabilirsiniz.",
            style: TextStyle(fontSize: 12.5),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ctrl,
            autofocus: true,
            keyboardType: Platform.isIOS
                ? TextInputType.text
                : TextInputType.number,
            inputFormatters: const [TrNumericDictationFormatter(maxDigits: 4)],
            decoration: const InputDecoration(
              labelText: "Seans Sayısı (Boş = Temizle)",
            ),
          ),
        ],
      ),
      actions: [
        OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text("İptal")),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: StudioPalette.emeraldAction,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.pop(
            context,
            TurkishSpokenNumberConverter.toDigits(_ctrl.text, maxDigits: 4),
          ),
          icon: const Icon(Icons.check_rounded, size: 18),
          label: const Text("Uygula"),
        ),
      ],
    );
  }
}

class _EditRefereeDialog extends StatefulWidget {
  final RefereeEntry? existing;

  const _EditRefereeDialog({this.existing});

  @override
  State<_EditRefereeDialog> createState() => _EditRefereeDialogState();
}

class _EditRefereeDialogState extends State<_EditRefereeDialog> {
  late final TextEditingController _adCtrl;
  late final TextEditingController _tcCtrl;
  late final TextEditingController _ibanCtrl;
  late final TextEditingController _telCtrl;
  late final TextEditingController _seansCtrl;
  late final TextEditingController _yolCtrl;
  late String _tur;
  late bool _gsb;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _adCtrl = TextEditingController(text: e?.ad ?? '');
    _tcCtrl = TextEditingController(text: e?.tc ?? '');
    _ibanCtrl = TextEditingController(text: e?.iban ?? '');
    _telCtrl = TextEditingController(text: e?.tel ?? '');
    _seansCtrl = TextEditingController(text: e?.seans ?? '');
    _yolCtrl = TextEditingController(text: e?.yol ?? '');
    _tur = trUpper(e?.tur ?? '').trim();
    _gsb = e?.gsb ?? false;
  }

  @override
  void dispose() {
    _adCtrl.dispose();
    _tcCtrl.dispose();
    _ibanCtrl.dispose();
    _telCtrl.dispose();
    _seansCtrl.dispose();
    _yolCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spec = AppUiTemplates.active;
    final isDarg = spec.id != 'classic';
    final baseTypes = kHakemTurleri
        .map((e) => trUpper(e).trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
    if (_tur.isNotEmpty && !baseTypes.contains(_tur)) {
      baseTypes.add(_tur);
    }

    return StudioDialogFrame(
      icon: widget.existing == null ? Icons.person_add_alt_1_rounded : Icons.edit_rounded,
      title: widget.existing == null ? "Yeni Hakem Ekle" : "Hakem Düzenle",
      subtitle: 'T.C. Kimlik, IBAN ve görev bilgileri',
      maxWidth: 500,
      body: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              autocorrect: false,
              enableSuggestions: false,
              enableIMEPersonalizedLearning: false,
              spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
              textCapitalization: TextCapitalization.none,
              inputFormatters: [TrUpperCaseFormatter()],
              controller: _adCtrl,
              decoration: const InputDecoration(
                labelText: "Ad Soyad",
                prefixIcon: Icon(Icons.person_outline_rounded, size: 19),
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String?>(
              value: _tur.isEmpty ? null : _tur,
              dropdownColor: isDarg ? spec.surfaceColor : null,
              borderRadius: BorderRadius.circular(14),
              hint: const Text("Hakemlik Türü Seçiniz"),
              decoration: const InputDecoration(
                labelText: "Hakemlik Türü",
                prefixIcon: Icon(Icons.verified_user_outlined, size: 19),
              ),
              items: baseTypes
                  .map((e) => DropdownMenuItem<String?>(
                        value: e,
                        child: Text(
                          e,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: isDarg ? spec.textPrimaryColor : null,
                          ),
                        ),
                      ))
                  .toList(),
              onChanged: (v) => setState(() => _tur = (v ?? '').trim()),
            ),
            const SizedBox(height: 10),
            TextField(
              inputFormatters: const [TrNumericDictationFormatter(maxDigits: 11)],
              controller: _tcCtrl,
              keyboardType: Platform.isIOS
                  ? TextInputType.text
                  : TextInputType.number,
              decoration: const InputDecoration(
                labelText: "T.C. Kimlik No",
                prefixIcon: Icon(Icons.badge_outlined, size: 19),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              inputFormatters: const [
                TrNumericDictationFormatter(allowIbanPrefix: true, maxDigits: 24),
              ],
              controller: _ibanCtrl,
              keyboardType: Platform.isIOS
                  ? TextInputType.text
                  : TextInputType.text,
              decoration: const InputDecoration(
                labelText: "IBAN (TR...)",
                prefixIcon: Icon(Icons.account_balance_wallet_outlined, size: 19),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    inputFormatters: const [TrNumericDictationFormatter(maxDigits: 13)],
                    controller: _telCtrl,
                    keyboardType: Platform.isIOS
                        ? TextInputType.text
                        : TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: "Telefon",
                      prefixIcon: Icon(Icons.phone_outlined, size: 18),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    inputFormatters: const [TrNumericDictationFormatter(maxDigits: 4)],
                    controller: _seansCtrl,
                    keyboardType: Platform.isIOS
                        ? TextInputType.text
                        : TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: "Seans Sayısı",
                      prefixIcon: Icon(Icons.confirmation_number_outlined, size: 18),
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
              controller: _yolCtrl,
              decoration: const InputDecoration(
                labelText: "Yol Ücreti (Örn: MUDANYA, İNEGÖL)",
                prefixIcon: Icon(Icons.directions_bus_outlined, size: 19),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: isDarg ? spec.subPanelColor : Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isDarg ? spec.borderColor : StudioPalette.lightBorder,
                ),
              ),
              child: CheckboxListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                activeColor: StudioPalette.emeraldAction,
                value: _gsb,
                onChanged: (v) => setState(() => _gsb = v ?? false),
                title: Text(
                  "GSB Personeli",
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: isDarg ? spec.textPrimaryColor : null,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("İptal"),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: StudioPalette.emeraldAction,
            foregroundColor: Colors.white,
          ),
          onPressed: () {
            final cleanTc = TurkishSpokenNumberConverter.toDigits(_tcCtrl.text, maxDigits: 11);
            final cleanIban = TurkishSpokenNumberConverter.toDigits(
              _ibanCtrl.text,
              allowIbanPrefix: true,
              maxDigits: 24,
            );
            final cleanTel = TurkishSpokenNumberConverter.toDigits(_telCtrl.text, maxDigits: 13);
            final cleanSeans = TurkishSpokenNumberConverter.toDigits(_seansCtrl.text, maxDigits: 4);

            if (!tcOk(cleanTc)) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("T.C. Kimlik numarası geçersiz!")),
              );
              return;
            }
            if (!ibanOk(cleanIban)) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("IBAN formatı geçersiz (TR + 24 rakam olmalı)!")),
              );
              return;
            }
            Navigator.pop(
              context,
              RefereeEntry(
                ad: trUpper(_adCtrl.text.trim()),
                tur: trUpper(_tur),
                tc: cleanTc,
                iban: fmtIban(cleanIban),
                tel: cleanTel,
                seans: cleanSeans,
                yol: trUpper(_yolCtrl.text.trim()),
                gsb: _gsb,
                sec: widget.existing?.sec ?? false,
              ),
            );
          },
          icon: const Icon(Icons.check_circle_rounded, size: 18),
          label: const Text("Kaydet", style: TextStyle(fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }
}
