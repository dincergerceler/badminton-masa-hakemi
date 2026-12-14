import 'dart:convert' show latin1;
import 'dart:io' show Platform;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter, rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'badminton_core.dart';
import 'embedded_logos.dart';
import 'team_match_model.dart';
import 'group_16_support.dart';
import 'knockout_club_separator.dart';

class PdfPreviewPage extends StatefulWidget {
  final String title;
  final String fileName;
  final PdfPageFormat initialPageFormat;
  final Future<Uint8List> Function(PdfPageFormat format) buildPdf;

  const PdfPreviewPage({
    super.key,
    required this.title,
    required this.fileName,
    required this.initialPageFormat,
    required this.buildPdf,
  });

  /// PDF baytlarindan sayfa sayisini hizlica hesaplar.
  static int countPdfPages(Uint8List bytes) {
    if (bytes.isEmpty) return 0;
    try {
      final text = latin1.decode(bytes, allowInvalid: true);
      final matches = RegExp(r'/Type\s*/Page(?![a-zA-Z])').allMatches(text).length;
      return matches > 0 ? matches : 1;
    } catch (_) {
      return 1;
    }
  }

  @override
  State<PdfPreviewPage> createState() => _PdfPreviewPageState();
}

class _PdfPreviewPageState extends State<PdfPreviewPage> {
  final TextEditingController _copiesCtrl = TextEditingController(text: '1');
  int _copies = 1;
  int? _pageCount;
  Uint8List? _cachedBytes;
  List<Printer> _printers = const [];
  Printer? _selectedPrinter;
  bool _loadingPrinters = false;
  bool _isPrinting = false;
  String _printingStatus = '';

  @override
  void initState() {
    super.initState();
    _loadPrinters();
  }

  @override
  void dispose() {
    _copiesCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPrinters() async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    if (mounted) setState(() => _loadingPrinters = true);
    try {
      final list = await Printing.listPrinters();
      final available = list.where((p) => p.isAvailable).toList();
      final effective = available.isNotEmpty ? available : list;
      Printer? def;
      for (final p in effective) {
        if (p.isDefault) {
          def = p;
          break;
        }
      }
      def ??= effective.isNotEmpty ? effective.first : null;
      if (mounted) {
        setState(() {
          _printers = effective;
          if (_selectedPrinter != null &&
              effective.any((p) => p.url == _selectedPrinter!.url)) {
            _selectedPrinter =
                effective.firstWhere((p) => p.url == _selectedPrinter!.url);
          } else {
            _selectedPrinter = def;
          }
          _loadingPrinters = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _printers = const [];
          _selectedPrinter = null;
          _loadingPrinters = false;
        });
      }
    }
  }

  Future<Uint8List> _buildAndCachePdf(PdfPageFormat format) async {
    final bytes = await widget.buildPdf(format);
    final pages = PdfPreviewPage.countPdfPages(bytes);
    _cachedBytes = bytes;
    if (mounted && _pageCount != pages) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _pageCount = pages);
      });
    }
    return bytes;
  }

  void _setCopies(int next) {
    final clamped = next.clamp(1, 99);
    setState(() {
      _copies = clamped;
      final txt = '$clamped';
      if (_copiesCtrl.text != txt) {
        _copiesCtrl.text = txt;
        _copiesCtrl.selection = TextSelection.collapsed(offset: txt.length);
      }
    });
  }

  Future<Uint8List> _ensureBytes() async {
    if (_cachedBytes != null && _cachedBytes!.isNotEmpty) {
      return _cachedBytes!;
    }
    return _buildAndCachePdf(widget.initialPageFormat);
  }

  Future<void> _printWithCopies() async {
    if (_isPrinting) return;
    setState(() {
      _isPrinting = true;
      _printingStatus = 'Hazırlanıyor...';
    });
    try {
      final bytes = await _ensureBytes();
      final totalCopies = _copies.clamp(1, 99);
      final printer = _selectedPrinter;

      if (printer != null) {
        int sentCount = 0;
        for (int i = 0; i < totalCopies; i++) {
          if (mounted) {
            setState(() {
              _printingStatus = totalCopies > 1
                  ? 'Yazdırılıyor (${i + 1}/$totalCopies)...'
                  : 'Yazdırılıyor...';
            });
          }
          final ok = await Printing.directPrintPdf(
            printer: printer,
            name: totalCopies > 1
                ? '${widget.fileName} (${i + 1}/$totalCopies)'
                : widget.fileName,
            format: widget.initialPageFormat,
            onLayout: (_) async => bytes,
          );
          if (ok) sentCount++;
        }
        if (mounted) {
          final pages = _pageCount ?? PdfPreviewPage.countPdfPages(bytes);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                sentCount > 0
                    ? '$sentCount kopya (toplam ${pages * sentCount} sayfa) "${printer.name}" yazıcısına gönderildi.'
                    : 'Yazdırma işlemi iptal edildi.',
              ),
            ),
          );
        }
      } else {
        await Printing.layoutPdf(
          name: widget.fileName,
          format: widget.initialPageFormat,
          onLayout: (_) async => bytes,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Yazdırma hatası: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isPrinting = false;
          _printingStatus = '';
        });
      }
    }
  }

  Future<void> _openSystemPrintDialog() async {
    if (_isPrinting) return;
    setState(() {
      _isPrinting = true;
      _printingStatus = 'Yazıcı ayarları açılıyor...';
    });
    try {
      final bytes = await _ensureBytes();
      await Printing.layoutPdf(
        name: widget.fileName,
        format: widget.initialPageFormat,
        onLayout: (_) async => bytes,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Yazıcı ayarları açılamadı: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isPrinting = false;
          _printingStatus = '';
        });
      }
    }
  }

  Future<void> _sharePdf() async {
    try {
      final bytes = await _ensureBytes();
      await Printing.sharePdf(bytes: bytes, filename: widget.fileName);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF paylaşılamadı: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const darkInk = Color(0xFF0F172A);
    const mutedInk = Color(0xFF475569);
    const accentGreen = Color(0xFF059669);
    final pages = _pageCount;
    final totalPagesToPrint = pages != null ? pages * _copies : null;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: darkInk,
        surfaceTintColor: Colors.transparent,
        elevation: 1,
        iconTheme: const IconThemeData(color: darkInk),
        titleTextStyle: const TextStyle(
          color: darkInk,
          fontSize: 16.5,
          fontWeight: FontWeight.w800,
        ),
        title: Text(
          widget.title,
          style: const TextStyle(
            color: darkInk,
            fontWeight: FontWeight.w800,
          ),
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (pages != null)
            Center(
              child: Container(
                margin: const EdgeInsets.only(right: 12),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFCBD5E1)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.description_outlined, size: 15, color: darkInk),
                    const SizedBox(width: 5),
                    Text(
                      _copies > 1
                          ? '$pages Sayfa × $_copies Kopya = $totalPagesToPrint Sayfa'
                          : '$pages Sayfa',
                      style: const TextStyle(
                        color: darkInk,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          // Yazici Secimi ve Kopya Sayisi Kontrol Cubugu (Tum Belgeler Icin)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: const BoxDecoration(
              color: Color(0xFFF8FAFC),
              border: Border(
                bottom: BorderSide(color: Color(0xFFE2E8F0), width: 1.2),
              ),
            ),
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                // Yazici Secici
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.print_outlined, size: 18, color: mutedInk),
                    const SizedBox(width: 6),
                    const Text(
                      'Yazıcı:',
                      style: TextStyle(
                        color: darkInk,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      constraints: const BoxConstraints(minWidth: 210, maxWidth: 310),
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFCBD5E1)),
                      ),
                      child: _loadingPrinters
                          ? const Center(
                              child: SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            )
                          : _printers.isEmpty
                              ? const Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    'Sistem Yazıcısı (Pencere)',
                                    style: TextStyle(color: mutedInk, fontSize: 12.5),
                                  ),
                                )
                              : DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: _selectedPrinter?.url,
                                    isExpanded: true,
                                    style: const TextStyle(
                                      color: darkInk,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                    items: [
                                      for (final p in _printers)
                                        DropdownMenuItem<String>(
                                          value: p.url,
                                          child: Text(
                                            p.isDefault ? '${p.name} (Varsayılan)' : p.name,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                    ],
                                    onChanged: (url) {
                                      if (url == null) return;
                                      final found = _printers.cast<Printer?>().firstWhere(
                                            (p) => p?.url == url,
                                            orElse: () => null,
                                          );
                                      if (found != null) {
                                        setState(() => _selectedPrinter = found);
                                      }
                                    },
                                  ),
                                ),
                    ),
                    IconButton(
                      tooltip: 'Yazıcı Listesini Yenile',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.refresh_rounded, size: 18, color: mutedInk),
                      onPressed: _loadingPrinters ? null : _loadPrinters,
                    ),
                  ],
                ),
                // Kopya Sayisi (Adet) Secici
                Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(left: 4, right: 6),
                        child: Text(
                          'Kopya Sayısı:',
                          style: TextStyle(
                            color: darkInk,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: _copies > 1 ? () => _setCopies(_copies - 1) : null,
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.remove_circle_outline_rounded,
                            size: 20,
                            color: _copies > 1 ? darkInk : const Color(0xFFCBD5E1),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 42,
                        child: TextField(
                          controller: _copiesCtrl,
                          textAlign: TextAlign.center,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          style: const TextStyle(
                            color: darkInk,
                            fontWeight: FontWeight.w900,
                            fontSize: 13.5,
                          ),
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(vertical: 6),
                          ),
                          onChanged: (v) {
                            final parsed = int.tryParse(v);
                            if (parsed != null && parsed >= 1) {
                              setState(() => _copies = parsed.clamp(1, 99));
                            }
                          },
                          onEditingComplete: () {
                            final parsed = int.tryParse(_copiesCtrl.text) ?? 1;
                            _setCopies(parsed);
                            FocusScope.of(context).unfocus();
                          },
                        ),
                      ),
                      InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: _copies < 99 ? () => _setCopies(_copies + 1) : null,
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.add_circle_outline_rounded,
                            size: 20,
                            color: _copies < 99 ? darkInk : const Color(0xFFCBD5E1),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Yazdir Butonu
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: accentGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  ),
                  onPressed: _isPrinting ? null : _printWithCopies,
                  icon: _isPrinting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.print_rounded, size: 18),
                  label: Text(
                    _isPrinting
                        ? _printingStatus
                        : (_copies > 1 ? 'Yazdır ($_copies Kopya)' : 'Yazdır'),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                // Sistem Yazici Ayarlari
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: darkInk,
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    backgroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  onPressed: _isPrinting ? null : _openSystemPrintDialog,
                  icon: const Icon(Icons.tune_rounded, size: 17),
                  label: const Text(
                    'Yazıcı Ayarları',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                // PDF Kaydet / Paylas
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: darkInk,
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    backgroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  onPressed: _isPrinting ? null : _sharePdf,
                  icon: const Icon(Icons.share_rounded, size: 17),
                  label: const Text(
                    'PDF Kaydet / Paylaş',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: PdfPreview(
              build: _buildAndCachePdf,
              pdfFileName: widget.fileName,
              initialPageFormat: widget.initialPageFormat,
              useActions: false,
              allowPrinting: false,
              allowSharing: false,
              canChangeOrientation: false,
              canChangePageFormat: false,
              canDebug: false,
              loadingWidget: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 12),
                    Text('Baskı önizleme hazırlanıyor...'),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PdfService {
  static pw.Font? _cachedRegular;
  static pw.Font? _cachedBold;

  static Future<pw.Font> _fontRegular() async {
    if (_cachedRegular != null) return _cachedRegular!;
    try {
      final data = await rootBundle.load('assets/fonts/NotoSans-Regular.ttf');
      _cachedRegular = pw.Font.ttf(data);
      return _cachedRegular!;
    } catch (_) {
      try {
        _cachedRegular = await PdfGoogleFonts.notoSansRegular();
        return _cachedRegular!;
      } catch (_) {
        return pw.Font.helvetica();
      }
    }
  }

  static Future<pw.Font> _fontBold() async {
    if (_cachedBold != null) return _cachedBold!;
    try {
      final data = await rootBundle.load('assets/fonts/NotoSans-Bold.ttf');
      _cachedBold = pw.Font.ttf(data);
      return _cachedBold!;
    } catch (_) {
      try {
        _cachedBold = await PdfGoogleFonts.notoSansBold();
        return _cachedBold!;
      } catch (_) {
        return pw.Font.helveticaBold();
      }
    }
  }

  static Future<pw.MemoryImage?> _loadLogo() async {
    try {
      final data = await rootBundle.load('assets/images/tbf_logo.png');
      return pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {
      return null;
    }
  }

  static Future<pw.MemoryImage?> _loadGsbLogo() async {
    try {
      final data = await rootBundle.load('assets/images/gsb_logo.png');
      return pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {
      return null;
    }
  }

  /// Tek bir mac (veya matchNo == 0 ise Bos Mac Kagidi) icin uygulama ici Baski Onizleme acar.
  static Future<void> previewMatchSheet(BuildContext context, Tournament t, int matchNo) async {
    await previewMatchSheets(context, t, [matchNo]);
  }

  /// Birden fazla mac kagidi icin uygulama ici Baski Onizleme acar.
  static Future<void> previewMatchSheets(BuildContext context, Tournament t, List<int> matchNos) async {
    if (matchNos.isEmpty) return;
    final title = matchNos.length == 1
        ? (matchNos.first == 0 ? 'Baskı Önizleme — Boş Maç Kağıdı' : 'Baskı Önizleme — Maç #${matchNos.first}')
        : 'Baskı Önizleme — ${matchNos.length} Maç Kağıdı';
    final fileName = matchNos.length == 1
        ? (matchNos.first == 0
            ? 'Bos_Mac_Kagidi_${catSlug(t.category)}.pdf'
            : 'Mac_${matchNos.first}_${catSlug(t.category)}.pdf')
        : 'Mac_Kagitlari_${catSlug(t.category)}.pdf';

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PdfPreviewPage(
          title: title,
          fileName: fileName,
          initialPageFormat: PdfPageFormat.a4.landscape,
          buildPdf: (_) => _buildMatchSheetsBytes(t, matchNos),
        ),
      ),
    );
  }

  static Future<Uint8List> _buildMatchSheetsBytes(Tournament t, List<int> matchNos) async {
    final regular = await _fontRegular();
    final bold = await _fontBold();
    final logo = await _loadLogo();

    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
    );

    for (final no in matchNos) {
      doc.addPage(_buildMatchSheetPage(t, no, logo));
    }
    return doc.save();
  }

  /// Resmi mac kagidi sol ust basligini uretir:
  /// Ornekler:
  /// - "A GRUBU • 1.MAÇ" / "A GRUBU • 1.MAÇ 1.TEK MAÇI"
  /// - "SON 16 • 1.MAÇ" / "SON 16 • 1.MAÇ 1.TEK MAÇI"
  /// - "ÇEYREK FİNAL • 1.MAÇ" / "YARI FİNAL • 1.MAÇ" / "3.-4. MAÇI" / "FİNAL MAÇI"
  static String buildMatchSheetHeaderLabel(
    Tournament t,
    MatchDef? m, {
    int? fallbackMatchNo,
    String? fallbackGroupLabel,
    String? subSlot,
  }) {
    String cleanSub = '';
    if (subSlot != null && subSlot.trim().isNotEmpty) {
      cleanSub = trUpper(subSlot.trim()).replaceAll(RegExp(r'\.\s+'), '.');
      if (!cleanSub.endsWith('MAÇI')) {
        cleanSub = '$cleanSub MAÇI';
      }
    }

    if (m == null) {
      if (cleanSub.isEmpty) return '';
      final g = (fallbackGroupLabel ?? '').trim();
      final no = fallbackMatchNo ?? 1;
      if (g.isNotEmpty) {
        return '${trUpper(g)} GRUBU • $no.MAÇ $cleanSub';
      }
      return '$no.MAÇ $cleanSub';
    }

    int localNo = 1;
    if (m.stage == 'G') {
      final sameGroup = t.fixture
          .where((item) => item.stage == 'G' && item.grup == m.grup)
          .toList();
      final idx = sameGroup.indexWhere((item) => item.no == m.no);
      localNo = idx >= 0 ? idx + 1 : m.no;
    } else {
      final sameStage = t.fixture.where((item) => item.stage == m.stage).toList();
      final idx = sameStage.indexWhere((item) => item.no == m.no);
      localNo = idx >= 0 ? idx + 1 : m.no;
    }

    String base;
    switch (m.stage) {
      case 'G':
        base = t.isLeague
            ? 'LİG USULÜ • $localNo.MAÇ'
            : '${trUpper(m.grup)} GRUBU • $localNo.MAÇ';
        break;
      case 'R32':
        base = 'SON 32 • $localNo.MAÇ';
        break;
      case 'R16':
        base = 'SON 16 • $localNo.MAÇ';
        break;
      case 'QF':
        base = 'ÇEYREK FİNAL • $localNo.MAÇ';
        break;
      case 'SF':
        base = 'YARI FİNAL • $localNo.MAÇ';
        break;
      case 'B34':
        base = '3.-4. MAÇI';
        break;
      case 'F':
        base = cleanSub.isNotEmpty ? 'FİNAL' : 'FİNAL MAÇI';
        break;
      default:
        base = '${trUpper(kStageNames[m.stage] ?? m.stage)} • $localNo.MAÇ';
        break;
    }

    if (cleanSub.isEmpty) return base;
    if (m.stage == 'F' || m.stage == 'B34') {
      return '$base • $cleanSub';
    }
    return '$base $cleanSub';
  }

  static pw.Page _buildOfficialScoreSheetPage({
    required String headerLabel,
    required String federationTitle,
    required String tournamentName,
    required String categoryLabel,
    required String courtNo,
    required String dateText,
    required String umpireName,
    required String startTime,
    required String endTime,
    required String chiefRefereeName,
    required String clubA,
    required String clubB,
    required List<String> linesA,
    required List<String> linesB,
    required bool isDoubles,
    required List<List<int>> sets,
    required pw.MemoryImage? logo,
  }) {
    final topA1 = linesA.isNotEmpty ? linesA[0] : '';
    final topA2 = (isDoubles && linesA.length > 1) ? linesA[1] : '';
    final topB1 = linesB.isNotEmpty ? linesB[0] : '';
    final topB2 = (isDoubles && linesB.length > 1) ? linesB[1] : '';

    String sc(int setIdx, int side) {
      if (setIdx >= sets.length || sets[setIdx].length <= side) return '';
      return '${sets[setIdx][side]}';
    }

    pw.Widget infoRow(
      String label,
      String value, {
      double labelWidth = 62,
      int maxLines = 1,
      bool underline = true,
    }) {
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2.2),
        child: pw.Row(
          crossAxisAlignment:
              maxLines > 1 ? pw.CrossAxisAlignment.start : pw.CrossAxisAlignment.end,
          children: [
            pw.SizedBox(
              width: labelWidth,
              child: pw.Text(
                label,
                maxLines: 1,
                style: const pw.TextStyle(fontSize: 7.4),
              ),
            ),
            pw.Text(': ', style: const pw.TextStyle(fontSize: 7.4)),
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                mainAxisSize: pw.MainAxisSize.min,
                children: [
                  pw.SizedBox(
                    height: maxLines > 1 ? null : 10,
                    child: pw.Align(
                      alignment: pw.Alignment.bottomLeft,
                      child: pw.Text(
                        value,
                        maxLines: maxLines,
                        style: pw.TextStyle(
                          fontSize: maxLines > 1 ? 7.1 : 7.4,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  if (underline) pw.Container(height: 0.65, color: PdfColors.grey800),
                ],
              ),
            ),
          ],
        ),
      );
    }

    pw.Widget playerBox(String p1, String p2, int side, String titleAbove) {
      final smallCornerBox = pw.Container(
        width: 15,
        height: 16,
        decoration: pw.BoxDecoration(
          border: pw.Border(
            top: const pw.BorderSide(color: PdfColors.black, width: 1.3),
            bottom: const pw.BorderSide(color: PdfColors.black, width: 1.3),
            left: side == 0
                ? const pw.BorderSide(color: PdfColors.black, width: 1.3)
                : pw.BorderSide.none,
            right: side == 1
                ? const pw.BorderSide(color: PdfColors.black, width: 1.3)
                : pw.BorderSide.none,
          ),
        ),
      );

      final nameColumn = pw.Expanded(
        flex: 4,
        child: pw.Column(
          children: [
            pw.Expanded(
              child: pw.Container(
                alignment: pw.Alignment.center,
                padding: const pw.EdgeInsets.symmetric(horizontal: 4),
                decoration: const pw.BoxDecoration(
                  border: pw.Border(
                    bottom: pw.BorderSide(color: PdfColors.black, width: 1.2),
                  ),
                ),
                child: pw.Text(
                  p1,
                  textAlign: pw.TextAlign.center,
                  maxLines: 2,
                  style: pw.TextStyle(
                    fontSize: isDoubles ? 8.3 : 9.2,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            ),
            pw.Expanded(
              child: pw.Container(
                alignment: pw.Alignment.center,
                padding: const pw.EdgeInsets.symmetric(horizontal: 4),
                child: pw.Text(
                  p2,
                  textAlign: pw.TextAlign.center,
                  maxLines: 2,
                  style: pw.TextStyle(
                    fontSize: 8.3,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      );

      final scoreColumn = pw.Container(
        width: 34,
        decoration: pw.BoxDecoration(
          border: side == 0
              ? const pw.Border(left: pw.BorderSide(color: PdfColors.black, width: 1.2))
              : const pw.Border(right: pw.BorderSide(color: PdfColors.black, width: 1.2)),
        ),
        child: pw.Column(
          children: [
            for (int i = 0; i < 3; i++)
              pw.Expanded(
                child: pw.Container(
                  alignment: pw.Alignment.center,
                  decoration: i < 2
                      ? const pw.BoxDecoration(
                          border: pw.Border(
                            bottom: pw.BorderSide(color: PdfColors.black, width: 1.0),
                          ),
                        )
                      : null,
                  child: pw.Text(
                    sc(i, side),
                    style: pw.TextStyle(fontSize: 9.8, fontWeight: pw.FontWeight.bold),
                  ),
                ),
              ),
          ],
        ),
      );

      final mainBox = pw.Expanded(
        child: pw.Container(
          height: 68,
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.black, width: 1.3),
          ),
          child: pw.Row(
            children: side == 0 ? [nameColumn, scoreColumn] : [scoreColumn, nameColumn],
          ),
        ),
      );

      return pw.Expanded(
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          mainAxisSize: pw.MainAxisSize.min,
          children: [
            pw.Padding(
              padding: side == 0
                  ? const pw.EdgeInsets.only(left: 15, right: 34)
                  : const pw.EdgeInsets.only(left: 34, right: 15),
              child: pw.Container(
                height: 12,
                alignment: pw.Alignment.center,
                padding: const pw.EdgeInsets.symmetric(horizontal: 4),
                child: pw.Text(
                  titleAbove,
                  maxLines: 1,
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(fontSize: 7.8, fontWeight: pw.FontWeight.bold),
                ),
              ),
            ),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: side == 0 ? [smallCornerBox, mainBox] : [mainBox, smallCornerBox],
            ),
          ],
        ),
      );
    }

    const int rallyCols = 38;
    final colWidths = <int, pw.TableColumnWidth>{
      0: const pw.FlexColumnWidth(7.6),
      for (int c = 0; c < rallyCols; c++) c + 1: const pw.FlexColumnWidth(0.76),
    };

    pw.Widget scoreStrip() {
      pw.TableRow buildRow(String name, {bool thickTop = false}) {
        return pw.TableRow(
          decoration: thickTop
              ? const pw.BoxDecoration(
                  border: pw.Border(
                    top: pw.BorderSide(color: PdfColors.black, width: 1.35),
                  ),
                )
              : null,
          children: [
            pw.Container(
              height: 14.0,
              alignment: pw.Alignment.centerLeft,
              padding: const pw.EdgeInsets.symmetric(horizontal: 4),
              child: pw.Text(
                name,
                maxLines: 1,
                style: pw.TextStyle(fontSize: 7.2, fontWeight: pw.FontWeight.bold),
              ),
            ),
            for (int c = 0; c < rallyCols; c++) pw.Container(height: 14.0),
          ],
        );
      }

      return pw.Table(
        columnWidths: colWidths,
        border: pw.TableBorder.all(color: PdfColors.black, width: 0.65),
        children: [
          buildRow(topA1),
          buildRow(topA2),
          buildRow(topB1, thickTop: true),
          buildRow(topB2),
        ],
      );
    }

    pw.Widget greySeparatorBand() {
      return pw.Container(
        height: 6.0,
        decoration: const pw.BoxDecoration(
          color: PdfColor.fromInt(0xFFBDBDBD),
          border: pw.Border(
            left: pw.BorderSide(color: PdfColors.black, width: 0.65),
            right: pw.BorderSide(color: PdfColors.black, width: 0.65),
          ),
        ),
      );
    }

    return pw.Page(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.fromLTRB(18, 14, 18, 12),
      build: (ctx) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          // Ust Baslik Bandi: Sol (Tur/Grup/Mac) | Orta (TBF) | Sag (Cerceveli Logo)
          pw.SizedBox(
            height: 44,
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.SizedBox(
                  width: 222,
                  child: pw.Align(
                    alignment: pw.Alignment.bottomLeft,
                    child: pw.Text(
                      headerLabel,
                      maxLines: 2,
                      style: pw.TextStyle(
                        fontSize: 9.2,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                pw.Expanded(
                  child: pw.Center(
                    child: pw.Text(
                      federationTitle,
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        fontSize: 15.5,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                pw.SizedBox(
                  width: 222,
                  child: logo != null
                      ? pw.Align(
                          alignment: pw.Alignment.centerRight,
                          child: pw.Container(
                            width: 92,
                            height: 42,
                            padding: const pw.EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 3,
                            ),
                            decoration: pw.BoxDecoration(
                              borderRadius: pw.BorderRadius.circular(5),
                              border: pw.Border.all(
                                color: PdfColors.grey700,
                                width: 0.75,
                              ),
                            ),
                            child: pw.Image(logo, fit: pw.BoxFit.contain),
                          ),
                        )
                      : pw.SizedBox(),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 5),

          // Orta Bilgi Bandi: Sol Bilgiler | Sporcu/Skor Kutulari | Sag Hakem Bilgileri
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.SizedBox(
                width: 214,
                child: pw.Column(
                  children: [
                    infoRow('Turnuva', tournamentName, labelWidth: 58, maxLines: 2, underline: false),
                    infoRow('Müsabaka', categoryLabel, labelWidth: 58),
                    infoRow('Kort Numarası', courtNo, labelWidth: 58),
                    infoRow('Tarih', dateText, labelWidth: 58),
                  ],
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Expanded(
                child: pw.Row(
                  children: [
                    playerBox(topA1, topA2, 0, clubA),
                    pw.SizedBox(width: 10),
                    playerBox(topB1, topB2, 1, clubB),
                  ],
                ),
              ),
              pw.SizedBox(width: 10),
              pw.SizedBox(
                width: 214,
                child: pw.Column(
                  children: [
                    infoRow('Başhakem', umpireName, labelWidth: 66),
                    infoRow('Servis Hakemi', '', labelWidth: 66),
                    infoRow('Başlama Saati', startTime, labelWidth: 66),
                    infoRow('Bitiş Saati', endTime, labelWidth: 66),
                    infoRow('Toplam Maç Süresi', '', labelWidth: 66),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 6),

          // 6 Skor Seridi + Gri Ayirici Bantlar
          for (int g = 0; g < 6; g++) ...[
            if (g > 0) greySeparatorBand(),
            scoreStrip(),
          ],

          pw.Spacer(),

          // Alt Imza Alani
          pw.Padding(
            padding: const pw.EdgeInsets.only(left: 175, right: 24, bottom: 2),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('Başhakem', style: const pw.TextStyle(fontSize: 9.5)),
                pw.Column(
                  children: [
                    pw.Text(
                      chiefRefereeName,
                      style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold),
                    ),
                    pw.Text('Turnuva Başhakemi', style: const pw.TextStyle(fontSize: 9)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static pw.Page _buildMatchSheetPage(Tournament t, int no, pw.MemoryImage? logo) {
    final blank = no == 0;
    final m = blank
        ? null
        : t.fixture
            .cast<MatchDef?>()
            .firstWhere((item) => item?.no == no, orElse: () => null);
    final rec = blank ? MatchRecord() : t.matchRecord(no);
    final res = blank ? null : t.resultOf(no);

    final headerLabel = blank ? '' : buildMatchSheetHeaderLabel(t, m);

    List<String> linesA;
    List<String> linesB;
    String clubA = '';
    String clubB = '';
    if (blank || m == null) {
      linesA = t.isDoubles ? ['', ''] : [''];
      linesB = t.isDoubles ? ['', ''] : [''];
    } else {
      final ka = t.resolve(m.a);
      final kb = t.resolve(m.b);
      final nameA = ka != null ? t.nameOf(ka) : m.a.label();
      final nameB = kb != null ? t.nameOf(kb) : m.b.label();
      clubA = ka != null ? t.clubOf(ka).trim() : '';
      clubB = kb != null ? t.clubOf(kb).trim() : '';
      linesA = t.isDoubles ? splitPair(nameA) : [nameA];
      linesB = t.isDoubles ? splitPair(nameB) : [nameB];
    }

    final sets = (res != null && !res.bye) ? res.sets : <List<int>>[];
    final fedTitle = (t.info['kapsam'] ?? '').trim().isNotEmpty
        ? t.info['kapsam']!.trim()
        : 'TÜRKİYE BADMİNTON FEDERASYONU';

    return _buildOfficialScoreSheetPage(
      headerLabel: headerLabel,
      federationTitle: fedTitle,
      tournamentName: t.info['ad'] ?? '',
      categoryLabel: blank ? '' : t.category,
      courtNo: rec.kort,
      dateText: t.info['tarih'] ?? '',
      umpireName: rec.hakem,
      startTime: rec.baslangic,
      endTime: rec.bitis,
      chiefRefereeName: t.info['bashakem'] ?? '',
      clubA: clubA,
      clubB: clubB,
      linesA: linesA,
      linesB: linesB,
      isDoubles: t.isDoubles,
      sets: sets,
      logo: logo,
    );
  }

  /// Tum grup puan durumlarini uygulama ici Baski Onizleme ile acar.
  static Future<void> previewStandings(BuildContext context, Tournament t) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PdfPreviewPage(
          title: 'Baskı Önizleme — ${t.category} Puan Durumu',
          fileName: 'PuanDurumu_${catSlug(t.category)}.pdf',
          initialPageFormat: PdfPageFormat.a4,
          buildPdf: (_) => _buildStandingsBytes(t),
        ),
      ),
    );
  }

  static Future<Uint8List> _buildStandingsBytes(Tournament t) async {
    final regular = await _fontRegular();
    final bold = await _fontBold();
    final logo = await _loadLogo();
    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
    );

    final isTeam = t.category.toUpperCase().contains('TAKIM');
    final koMatches = t.isLeague ? <MatchDef>[] : t.fixture.where((m) => m.stage != 'G').toList();
    final ranking = t.finalRanking();
    final hasRanking = ranking.any((e) => e != null);

    String rankLabelFor(int i) {
      if (t.sharedThirds && (i == 2 || i == 3)) {
        return '3. DERECE';
      }
      return '${i + 1}. DERECE';
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (ctx) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      t.info['kapsam'] ?? 'TÜRKİYE BADMİNTON FEDERASYONU',
                      style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.teal900),
                    ),
                    pw.Text(
                      t.info['ad'] ?? 'TURNUVA',
                      style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      t.isDirectKnockout
                          ? '${t.category} — ${trUpper(t.directKnockoutStageName)} ELEME DURUMU'
                          : '${t.category} PUAN DURUMU',
                      style: pw.TextStyle(fontSize: 12.5, fontWeight: pw.FontWeight.bold),
                    ),
                  ],
                ),
              ),
              if (logo != null) pw.Image(logo, height: 36, fit: pw.BoxFit.contain),
            ],
          ),
          pw.SizedBox(height: 12),
          if (!t.isDirectKnockout)
            for (final g in t.groups) ...[
            pw.Text(
              t.isLeague ? 'LİG USULÜ SIRALAMA' : '$g GRUBU',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.teal800),
            ),
            pw.SizedBox(height: 4),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.black, width: 0.9),
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    _cell('#', bold: true, center: true),
                    _cell('Kura', bold: true, center: true),
                    _cell(isTeam ? 'Takım' : 'Sporcu', bold: true),
                    _cell('O', bold: true, center: true),
                    _cell('G', bold: true, center: true),
                    _cell('M', bold: true, center: true),
                    _cell('Set Av.', bold: true, center: true),
                    _cell('Sayı Av.', bold: true, center: true),
                    _cell('Puan', bold: true, center: true),
                  ],
                ),
                ...t.groupTable(g).rows.asMap().entries.map((e) {
                  final idx = e.key + 1;
                  final r = e.value;
                  return pw.TableRow(children: [
                    _cell('$idx', center: true),
                    _cell(r.kura, center: true),
                    _cell(r.ad),
                    _cell('${r.o}', center: true),
                    _cell('${r.g}', center: true),
                    _cell('${r.m}', center: true),
                    _cell('${r.av}', center: true),
                    _cell('${r.pa}', center: true),
                    _cell('${r.puan}', bold: true, center: true),
                  ]);
                }),
              ],
            ),
            pw.SizedBox(height: 12),
          ],
          if (koMatches.isNotEmpty) ...[
            pw.SizedBox(height: 6),
            pw.Text(
              'ELEMELER',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.teal800),
            ),
            pw.SizedBox(height: 4),
            pw.Table(
              columnWidths: const {
                0: pw.FixedColumnWidth(36),
                1: pw.FlexColumnWidth(1.4),
                2: pw.FlexColumnWidth(3.2),
                3: pw.FlexColumnWidth(1.8),
              },
              border: pw.TableBorder.all(color: PdfColors.black, width: 0.9),
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    _cell('Maç', bold: true, center: true),
                    _cell('Tur', bold: true),
                    _cell('Karşılaşma', bold: true),
                    _cell('Sonuç', bold: true, center: true),
                  ],
                ),
                for (final m in koMatches)
                  pw.TableRow(children: [
                    _cell('#${m.no}', center: true),
                    _cell(kStageNames[m.stage] ?? m.stage),
                    _cell('${t.displaySide(m.a)}  vs  ${t.displaySide(m.b)}', bold: true),
                    _cell(t.resultOf(m.no)?.scoreText(setPoints: t.effectiveSetPoints) ?? 'Bekliyor', center: true),
                  ]),
              ],
            ),
            pw.SizedBox(height: 14),
          ],
          if (hasRanking) ...[
            pw.SizedBox(height: 6),
            pw.Text(
              'SONUÇ / DERECELER',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.teal800),
            ),
            pw.SizedBox(height: 4),
            pw.Table(
              columnWidths: const {
                0: pw.FlexColumnWidth(1.3),
                1: pw.FixedColumnWidth(46),
                2: pw.FlexColumnWidth(2.6),
                3: pw.FlexColumnWidth(2.2),
              },
              border: pw.TableBorder.all(color: PdfColors.black, width: 0.9),
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    _cell('Derece', bold: true),
                    _cell('Kura', bold: true, center: true),
                    _cell(isTeam ? 'Takım' : 'Sporcu', bold: true),
                    _cell('Kulüp', bold: true),
                  ],
                ),
                for (int i = 0; i < 4; i++)
                  if (ranking[i] != null)
                    pw.TableRow(children: [
                      _cell(rankLabelFor(i), bold: true),
                      _cell(ranking[i]!, center: true),
                      _cell(t.nameOf(ranking[i]), bold: i == 0),
                      _cell(t.clubOf(ranking[i])),
                    ]),
              ],
            ),
            pw.SizedBox(height: 12),
          ],
        ],
      ),
    );

    return doc.save();
  }

  static List<String> resultCategoryOrderFor(Map<String, Tournament> allTournaments) {
    final isSchool = allTournaments.keys.any((k) => k == 'ERKEK TAKIMI' || k == 'KIZ TAKIMI') &&
        !allTournaments.keys.any((k) => k == 'TEK ERKEKLER');
    if (isSchool) {
      return const <String>[
        'ERKEK TAKIMI',
        'KIZ TAKIMI',
      ];
    }
    return const <String>[
      'TEK KIZLAR',
      'TEK ERKEKLER',
      'ÇİFT KIZLAR',
      'ÇİFT ERKEKLER',
      'KARIŞIK ÇİFTLER',
    ];
  }

  static Future<void> previewAllResults(
    BuildContext context,
    Map<String, Tournament> allTournaments, {
    Map<String, List<List<String>>>? manualOverrides,
    Map<String, String>? headerOverride,
  }) async {
    final ordered = resultCategoryOrderFor(allTournaments);
    final first = allTournaments[ordered.first] ?? allTournaments.values.first;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PdfPreviewPage(
          title: 'Baskı Önizleme — Müsabaka Sonuç Listesi',
          fileName: 'Musabaka_Sonuc_Listesi.pdf',
          initialPageFormat: PdfPageFormat.a4,
          buildPdf: (_) => _buildAllResultsBytes(
            allTournaments,
            first,
            manualOverrides: manualOverrides,
            headerOverride: headerOverride,
          ),
        ),
      ),
    );
  }

  static String _displayCategoryLabel(String internalCategory) {
    switch (internalCategory.trim().toUpperCase()) {
      case 'TEK KIZLAR':
        return 'TEK KADINLAR';
      case 'ÇİFT KIZLAR':
        return 'ÇİFT KADINLAR';
      case 'KARIŞIK ÇİFTLER':
        return 'KARIŞIK ÇİFTLER';
      default:
        return internalCategory.trim().toUpperCase();
    }
  }

  static String buildOfficialIntroSentence(Map<String, String> info) {
    final tarih = (info['tarih'] ?? '').trim();
    final yer = (info['yer'] ?? '').trim();
    final ad = (info['ad'] ?? '').trim();

    final yerMetni = yer.isNotEmpty ? '$yer ' : '';
    final turnuvaMetni = ad.isNotEmpty
        ? '$ad müsabakalarında'
        : 'Badminton müsabakalarında';

    if (tarih.isNotEmpty && yer.isNotEmpty) {
      return '$tarih tarihinde ${yerMetni}yapılan $turnuvaMetni dereceye giren sporcular aşağıda belirtilmiştir.';
    }
    if (tarih.isNotEmpty) {
      return '$tarih tarihinde yapılan $turnuvaMetni dereceye giren sporcular aşağıda belirtilmiştir.';
    }
    if (yer.isNotEmpty) {
      return '${yerMetni}yapılan $turnuvaMetni dereceye giren sporcular aşağıda belirtilmiştir.';
    }
    return 'Yapılan $turnuvaMetni dereceye giren sporcular aşağıda belirtilmiştir.';
  }

  static List<List<String>> autoRowsForCategory(Tournament t) {
    final ranking = t.finalRanking();
    final bool useSharedThird = t.sharedThirds;
    final out = <List<String>>[];

    for (int i = 0; i < 4; i++) {
      final kura = ranking[i];
      if (kura == null) continue;
      final siraNo = (useSharedThird && (i == 2 || i == 3)) ? '3' : '${i + 1}';
      final ad = t.nameOf(kura).trim();
      final kulup = t.clubOf(kura).trim();
      out.add([siraNo, ad, kulup]);
    }

    if (out.isEmpty) {
      final emptyRanks = useSharedThird ? ['1', '2', '3', '3'] : ['1', '2', '3', '4'];
      for (final rNo in emptyRanks) {
        out.add([rNo, '', '']);
      }
    }
    return out;
  }

  static String _lookupClubForPlayerName(Tournament t, String rawName) {
    final target = trUpper(rawName.trim()).replaceAll(RegExp(r'\s+'), ' ');
    if (target.isEmpty) return '';
    for (final p in t.players) {
      final pName = trUpper(p.ad.trim()).replaceAll(RegExp(r'\s+'), ' ');
      if (pName == target && p.kulup.trim().isNotEmpty) {
        return p.kulup.trim();
      }
    }
    return '';
  }

  static Future<Uint8List> buildAllResultsBytes(
    Map<String, Tournament> allTournaments, {
    Map<String, List<List<String>>>? manualOverrides,
    Map<String, String>? headerOverride,
  }) async {
    final ordered = resultCategoryOrderFor(allTournaments);
    final first = allTournaments[ordered.first] ?? allTournaments.values.first;
    return _buildAllResultsBytes(
      allTournaments,
      first,
      manualOverrides: manualOverrides,
      headerOverride: headerOverride,
    );
  }

  static Future<Uint8List> _buildAllResultsBytes(
    Map<String, Tournament> allTournaments,
    Tournament sample, {
    Map<String, List<List<String>>>? manualOverrides,
    Map<String, String>? headerOverride,
  }) async {
    final regular = await _fontRegular();
    final bold = await _fontBold();
    final logo = await _loadLogo();
    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
    );

    final info = sample.info;
    const defaultKurum = 'BURSA GENÇLİK VE SPOR İL MÜDÜRLÜĞÜNE';
    final defaultIntro = buildOfficialIntroSentence(info);
    final defaultBashakem = (info['bashakem'] ?? '').trim();

    final kurumBasligi = (headerOverride?['kapsam'] ?? '').trim().isNotEmpty
        ? headerOverride!['kapsam']!.trim()
        : defaultKurum;
    final introSentence = (headerOverride?['giris'] ?? '').trim().isNotEmpty
        ? headerOverride!['giris']!.trim()
        : defaultIntro;
    final bashakem = (headerOverride?['bashakem'] ?? '').trim().isNotEmpty
        ? headerOverride!['bashakem']!.trim()
        : defaultBashakem;

    final orderedKeys = resultCategoryOrderFor(allTournaments);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(32, 26, 32, 26),
        build: (ctx) => [
          pw.Center(
            child: pw.Text(
              kurumBasligi,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                fontSize: 12.5,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
          pw.SizedBox(height: 10),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              if (logo != null) ...[
                pw.Image(logo, height: 38, fit: pw.BoxFit.contain),
                pw.SizedBox(width: 12),
              ],
              pw.Expanded(
                child: pw.Text(
                  introSentence,
                  style: const pw.TextStyle(fontSize: 9.5),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 12),
          for (final catKey in orderedKeys) ...[
            _buildOfficialCategoryTable(
              _displayCategoryLabel(catKey),
              allTournaments[catKey] ?? Tournament(category: catKey),
              customRows: manualOverrides?[catKey],
            ),
            pw.SizedBox(height: 10),
          ],
          pw.SizedBox(height: 18),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.end,
            children: [
              pw.SizedBox(
                width: 220,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text(
                      bashakem.isNotEmpty ? bashakem : 'BAŞHAKEM',
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Turnuva Başhakemi',
                      textAlign: pw.TextAlign.center,
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _buildOfficialCategoryTable(
    String categoryLabel,
    Tournament t, {
    List<List<String>>? customRows,
  }) {
    final sourceRows = customRows ?? autoRowsForCategory(t);
    final bool isTeamCat = categoryLabel.contains('TAKIM');
    final rows = <pw.TableRow>[
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: PdfColors.grey200),
        children: [
          _officialCell('SIRA NO', bold: true, center: true),
          _officialCell(
            isTeamCat ? 'OKUL / TAKIM ADI' : 'SPORCULAR VE KULÜPLERİ',
            bold: true,
          ),
          _officialCell('KATEGORİ', bold: true, center: true),
        ],
      ),
    ];

    for (int i = 0; i < sourceRows.length; i++) {
      final pair = sourceRows[i];
      final siraNo = pair.isNotEmpty ? pair[0] : '${i + 1}';
      final sporcuAd = pair.length > 1 ? pair[1].trim() : '';
      String kulup = pair.length > 2 ? pair[2].trim() : '';
      if (!isTeamCat &&
          kulup.isEmpty &&
          sporcuAd.isNotEmpty &&
          !sporcuAd.contains('(') &&
          !sporcuAd.contains('—')) {
        kulup = _lookupClubForPlayerName(t, sporcuAd);
      }
      rows.add(
        pw.TableRow(
          children: [
            _officialCell(siraNo, bold: true, center: true),
            _officialPlayerAndClubCell(
              sporcuAd,
              isTeamCat ? '' : kulup,
              bold: siraNo == '1',
            ),
            _officialCell(categoryLabel, center: true),
          ],
        ),
      );
    }

    return pw.Table(
      columnWidths: const {
        0: pw.FixedColumnWidth(62),
        1: pw.FlexColumnWidth(1.0),
        2: pw.FixedColumnWidth(125),
      },
      border: pw.TableBorder.all(color: PdfColors.black, width: 0.9),
      children: rows,
    );
  }

  static pw.Widget _officialPlayerAndClubCell(
    String playerName,
    String clubName, {
    bool bold = false,
  }) {
    final cleanPlayer = playerName.trim();
    final cleanClub = clubName.trim();
    if (cleanPlayer.isEmpty && cleanClub.isEmpty) {
      return _officialCell('', bold: bold);
    }
    if (cleanClub.isEmpty) {
      return _officialCell(cleanPlayer, bold: bold);
    }
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      child: pw.RichText(
        text: pw.TextSpan(
          children: [
            pw.TextSpan(
              text: cleanPlayer,
              style: pw.TextStyle(
                fontSize: 9,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                color: PdfColors.black,
              ),
            ),
            pw.TextSpan(
              text: '  —  $cleanClub',
              style: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.normal,
                color: PdfColors.grey800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static pw.Widget _officialCell(String text, {bool bold = false, bool center = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      child: pw.Text(
        text,
        textAlign: center ? pw.TextAlign.center : pw.TextAlign.left,
        style: pw.TextStyle(
          fontSize: 9,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }

  static pw.Widget _cell(String text, {bool bold = false, bool center = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(6),
      child: pw.Text(
        text,
        textAlign: center ? pw.TextAlign.center : pw.TextAlign.left,
        style: pw.TextStyle(
          fontSize: 9.5,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }

  /// Secili (gorevli) hakemlerin bilgilerini tum musabaka bilgileri (tarih dahil) ile
  /// ve tum hakemleri tek sayfaya sigdiracak sekilde A4 yatay PDF olarak acar.
  static Future<void> previewReferees(
    BuildContext context,
    Tournament t,
    List<RefereeEntry> selected,
  ) async {
    if (selected.isEmpty) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PdfPreviewPage(
          title: 'Baskı Önizleme — Görevli Hakem Listesi (${selected.length})',
          fileName: 'Gorevli_Hakemler_${catSlug(t.category)}.pdf',
          initialPageFormat: PdfPageFormat.a4.landscape,
          buildPdf: (_) => _buildRefereesBytes(t, selected),
        ),
      ),
    );
  }

  static Future<Uint8List> _buildRefereesBytes(
    Tournament t,
    List<RefereeEntry> selected,
  ) async {
    final regular = await _fontRegular();
    final bold = await _fontBold();
    final logo = await _loadLogo();

    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
    );

    final count = selected.length;
    const double pageMarginV = 11.0;
    const double pageMarginH = 16.0;

    final kapsamRaw = (t.info['kapsam'] ?? '').trim();
    final kapsam = kapsamRaw.isNotEmpty ? kapsamRaw : 'TÜRKİYE BADMİNTON FEDERASYONU';
    final turnuvaAdi = (t.info['ad'] ?? '').trim();
    final tarih = (t.info['tarih'] ?? '').trim();
    final yer = (t.info['yer'] ?? '').trim();
    final bashakem = (t.info['bashakem'] ?? '').trim();

    final kunyeSatir1 = <String>[
      if (turnuvaAdi.isNotEmpty) 'Turnuva Adı: $turnuvaAdi',
      if (tarih.isNotEmpty) 'Tarih: $tarih',
      if (yer.isNotEmpty) 'Spor Salonu / Yer: $yer',
    ].join('   •   ');

    final int extraInfoLines = kunyeSatir1.isNotEmpty ? 2 : 0;

    final double usablePageH = PdfPageFormat.a4.landscape.height - (pageMarginV * 2);
    final double headerBlockH = 38.0 + (extraInfoLines * 10.5);
    const double footerBlockH = 22.0;
    const double gapsH = 10.0;
    final double targetTableH =
        (usablePageH - headerBlockH - footerBlockH - gapsH).clamp(210.0, 505.0);
    final int totalRows = count + 1;
    final double rowHeight = (targetTableH / totalRows).clamp(11.0, 24.0);
    final double cellFontSize = (rowHeight * 0.54).clamp(6.1, 9.2);
    final double cellPadH = count >= 26 ? 3.5 : 5.0;

    final colWidths = <int, pw.TableColumnWidth>{
      0: const pw.FixedColumnWidth(24),  // #
      1: const pw.FlexColumnWidth(2.15), // Ad Soyad
      2: const pw.FlexColumnWidth(1.25), // Tur
      3: const pw.FlexColumnWidth(1.35), // TC
      4: const pw.FlexColumnWidth(2.60), // IBAN
      5: const pw.FlexColumnWidth(1.30), // Telefon
      6: const pw.FlexColumnWidth(1.15), // Yol Ucreti
      7: const pw.FixedColumnWidth(40),  // Seans
      8: const pw.FixedColumnWidth(42),  // GSB (HAYIR tam sigsin)
    };

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.symmetric(horizontal: pageMarginH, vertical: pageMarginV),
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        kapsam,
                        style: pw.TextStyle(
                          fontSize: 10.5,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.teal900,
                        ),
                      ),
                      pw.SizedBox(height: 1.0),
                      pw.Text(
                        'GÖREVLİ HAKEM LİSTESİ ($count HAKEM)',
                        style: pw.TextStyle(
                          fontSize: 12.0,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      if (kunyeSatir1.isNotEmpty)
                        pw.Padding(
                          padding: const pw.EdgeInsets.only(top: 1.5),
                          child: pw.Text(
                            kunyeSatir1,
                            maxLines: 2,
                            style: pw.TextStyle(
                              fontSize: 7.8,
                              fontWeight: pw.FontWeight.bold,
                              color: PdfColors.grey900,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                pw.SizedBox(width: 10),
                if (logo != null)
                  pw.Image(
                    logo,
                    height: 32,
                    fit: pw.BoxFit.contain,
                  ),
              ],
            ),
            pw.SizedBox(height: 5),
            pw.Expanded(
              child: pw.Table(
                columnWidths: colWidths,
                border: pw.TableBorder.all(color: PdfColors.black, width: 0.85),
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                    children: [
                      _refCell('#', bold: true, center: true, fontSize: cellFontSize, rowHeight: rowHeight, padH: cellPadH),
                      _refCell('AD SOYAD', bold: true, fontSize: cellFontSize, rowHeight: rowHeight, padH: cellPadH),
                      _refCell('HAKEMLİK TÜRÜ', bold: true, fontSize: cellFontSize, rowHeight: rowHeight, padH: cellPadH),
                      _refCell('T.C. KİMLİK NO', bold: true, center: true, fontSize: cellFontSize, rowHeight: rowHeight, padH: cellPadH),
                      _refCell('IBAN', bold: true, fontSize: cellFontSize, rowHeight: rowHeight, padH: cellPadH),
                      _refCell('TELEFON', bold: true, center: true, fontSize: cellFontSize, rowHeight: rowHeight, padH: cellPadH),
                      _refCell('YOL ÜCRETİ', bold: true, center: true, fontSize: cellFontSize, rowHeight: rowHeight, padH: cellPadH),
                      _refCell('SEANS', bold: true, center: true, fontSize: cellFontSize, rowHeight: rowHeight, padH: 2.0),
                      _refCell('GSB', bold: true, center: true, fontSize: cellFontSize, rowHeight: rowHeight, padH: 2.0),
                    ],
                  ),
                  ...selected.asMap().entries.map((e) {
                    final idx = e.key + 1;
                    final h = e.value;
                    return pw.TableRow(
                      decoration: idx.isEven
                          ? const pw.BoxDecoration(color: PdfColors.grey100)
                          : null,
                      children: [
                        _refCell('$idx', center: true, fontSize: cellFontSize, rowHeight: rowHeight, padH: cellPadH),
                        _refCell(h.ad, bold: true, fontSize: cellFontSize, rowHeight: rowHeight, padH: cellPadH),
                        _refCell(trUpper(h.tur), fontSize: cellFontSize, rowHeight: rowHeight, padH: cellPadH),
                        _refCell(h.tc, center: true, fontSize: cellFontSize, rowHeight: rowHeight, padH: cellPadH),
                        _refCell(h.iban, fontSize: cellFontSize, rowHeight: rowHeight, padH: cellPadH),
                        _refCell(h.tel, center: true, fontSize: cellFontSize, rowHeight: rowHeight, padH: cellPadH),
                        _refCell(h.yol, center: true, fontSize: cellFontSize, rowHeight: rowHeight, padH: cellPadH),
                        _refCell(h.seans, center: true, fontSize: cellFontSize, rowHeight: rowHeight, padH: 2.0),
                        _refCell(h.gsb ? 'EVET' : 'HAYIR', center: true, fontSize: cellFontSize, rowHeight: rowHeight, padH: 2.0),
                      ],
                    );
                  }),
                ],
              ),
            ),
            pw.SizedBox(height: 5),
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Padding(
                padding: const pw.EdgeInsets.only(right: 24),
                child: pw.Column(
                  mainAxisSize: pw.MainAxisSize.min,
                  children: [
                    if (bashakem.isNotEmpty)
                      pw.Text(
                        bashakem,
                        style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
                      ),
                    pw.SizedBox(height: 1.5),
                    pw.Text('Turnuva Başhakemi', style: const pw.TextStyle(fontSize: 8.0)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return doc.save();
  }

  static pw.Widget _refCell(
    String text, {
    bool bold = false,
    bool center = false,
    double fontSize = 8.0,
    double rowHeight = 15.0,
    double padH = 4.5,
  }) {
    return pw.Container(
      height: rowHeight,
      alignment: center ? pw.Alignment.center : pw.Alignment.centerLeft,
      padding: pw.EdgeInsets.symmetric(horizontal: padH),
      child: pw.Text(
        text,
        maxLines: 1,
        textAlign: center ? pw.TextAlign.center : pw.TextAlign.left,
        style: pw.TextStyle(
          fontSize: fontSize,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }

  static Future<void> previewKnockoutBracket(BuildContext context, Tournament t) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PdfPreviewPage(
          title: 'Baskı Önizleme — ${t.category} Eleme Çizelgesi',
          fileName: 'Eleme_Cizelgesi_${catSlug(t.category)}.pdf',
          initialPageFormat: PdfPageFormat.a4.landscape,
          buildPdf: (_) => _buildKnockoutBracketBytes(t),
        ),
      ),
    );
  }

  static Future<Uint8List> _buildKnockoutBracketBytes(Tournament t) async {
    final regular = await _fontRegular();
    final bold = await _fontBold();
    final logo = await _loadLogo();
    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
    );

    final koMatches = t.fixture.where((m) => m.stage != 'G').toList();
    final r32 = koMatches.where((m) => m.stage == 'R32').toList();
    final r16 = koMatches.where((m) => m.stage == 'R16').toList();
    final qf = koMatches.where((m) => m.stage == 'QF').toList();
    final sf = koMatches.where((m) => m.stage == 'SF').toList();
    final fin = koMatches.where((m) => m.stage == 'F').toList();
    final b34 = koMatches.where((m) => m.stage == 'B34').toList();

    final stages = <({String title, List<MatchDef> matches})>[
      if (r32.isNotEmpty) (title: 'SON 32', matches: r32),
      if (r16.isNotEmpty) (title: 'SON 16', matches: r16),
      if (qf.isNotEmpty) (title: 'ÇEYREK FİNAL', matches: qf),
      if (sf.isNotEmpty) (title: 'YARI FİNAL', matches: sf),
      if (fin.isNotEmpty) (title: 'FİNAL', matches: fin),
    ];

    final ranking = t.finalRanking();
    final bool compact = r32.isNotEmpty || r16.isNotEmpty;
    final double fontSize = r32.isNotEmpty ? 5.8 : (r16.isNotEmpty ? 6.8 : 8.0);
    final double scoreBoxW = r32.isNotEmpty ? 12.0 : (r16.isNotEmpty ? 14.0 : 18.0);
    final double rowH = r32.isNotEmpty ? 11.5 : (r16.isNotEmpty ? 16.5 : 24.0);

    String sideLabel(MatchSlotRef ref) {
      final resolved = t.resolve(ref);
      if (resolved == null) return ref.label();
      if (resolved.startsWith('W#') || resolved.startsWith('L#')) {
        return resolved.substring(2);
      }
      final nm = t.nameOf(resolved).trim();
      if (nm.isEmpty || nm == resolved) return resolved;
      return '$resolved - $nm';
    }

    String setScore(MatchDef m, int setIdx, int side) {
      final res = t.resultOf(m.no);
      if (res == null || res.bye || setIdx >= res.sets.length) return '';
      return '${res.sets[setIdx][side]}';
    }

    pw.Widget slotRow(String text, List<String> scores, {bool topBorder = true}) {
      return pw.Container(
        height: rowH,
        decoration: pw.BoxDecoration(
          border: pw.Border(
            top: topBorder ? const pw.BorderSide(color: PdfColors.black, width: 0.8) : pw.BorderSide.none,
            bottom: const pw.BorderSide(color: PdfColors.black, width: 0.8),
            left: const pw.BorderSide(color: PdfColors.black, width: 0.8),
            right: const pw.BorderSide(color: PdfColors.black, width: 0.8),
          ),
        ),
        child: pw.Row(
          children: [
            pw.Expanded(
              child: pw.Padding(
                padding: const pw.EdgeInsets.symmetric(horizontal: 3),
                child: pw.Align(
                  alignment: pw.Alignment.centerLeft,
                  child: pw.Text(
                    text,
                    maxLines: 1,
                    style: pw.TextStyle(fontSize: fontSize, fontWeight: pw.FontWeight.bold),
                  ),
                ),
              ),
            ),
            for (int i = 0; i < 3; i++)
              pw.Container(
                width: scoreBoxW,
                height: rowH,
                alignment: pw.Alignment.center,
                decoration: const pw.BoxDecoration(
                  border: pw.Border(left: pw.BorderSide(color: PdfColors.black, width: 0.7)),
                ),
                child: pw.Text(
                  i < scores.length ? scores[i] : '',
                  style: pw.TextStyle(fontSize: fontSize, fontWeight: pw.FontWeight.bold),
                ),
              ),
          ],
        ),
      );
    }

    pw.Widget matchBox(MatchDef m, {bool showMatchNo = false}) {
      final sA = [setScore(m, 0, 0), setScore(m, 1, 0), setScore(m, 2, 0)];
      final sB = [setScore(m, 0, 1), setScore(m, 1, 1), setScore(m, 2, 1)];
      return pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          if (showMatchNo)
            pw.Container(
              width: r32.isNotEmpty ? 20 : 26,
              height: rowH * 2,
              alignment: pw.Alignment.center,
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.black, width: 0.8),
              ),
              child: pw.Text(
                '${m.no}',
                style: pw.TextStyle(fontSize: fontSize, fontWeight: pw.FontWeight.bold),
              ),
            ),
          pw.Expanded(
            child: pw.Column(
              mainAxisSize: pw.MainAxisSize.min,
              children: [
                slotRow(sideLabel(m.a), sA, topBorder: true),
                slotRow(sideLabel(m.b), sB, topBorder: false),
              ],
            ),
          ),
        ],
      );
    }

    pw.TableRow metaRow(String label, String value) {
      return pw.TableRow(
        children: [
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 2.5),
            child: pw.Text(label, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2.5),
            child: pw.Text(':', style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 2.5),
            child: pw.Text(value, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
          ),
        ],
      );
    }

    String rankName(int i) {
      final k = i < ranking.length ? ranking[i] : null;
      if (k == null) return '';
      final nm = t.nameOf(k).trim();
      final cl = t.clubOf(k).trim();
      return cl.isNotEmpty ? '$nm ($cl)' : nm;
    }

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.fromLTRB(18, 14, 18, 14),
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Center(
              child: pw.Text(
                t.info['kapsam']?.trim().isNotEmpty == true
                    ? t.info['kapsam']!.trim()
                    : 'TÜRKİYE BADMİNTON FEDERASYONU',
                style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
              ),
            ),
            pw.SizedBox(height: 6),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Container(
                  width: 145,
                  height: 52,
                  padding: const pw.EdgeInsets.all(4),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.black, width: 0.8),
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: logo != null
                      ? pw.Image(logo, fit: pw.BoxFit.contain)
                      : pw.Center(
                          child: pw.Text(
                            'TÜRKİYE BADMİNTON\nFEDERASYONU',
                            textAlign: pw.TextAlign.center,
                            style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold),
                          ),
                        ),
                ),
                pw.SizedBox(width: 14),
                pw.Expanded(
                  child: pw.Table(
                    border: pw.TableBorder.all(color: PdfColors.black, width: 0.8),
                    columnWidths: const {
                      0: pw.FixedColumnWidth(115),
                      1: pw.FixedColumnWidth(14),
                      2: pw.FlexColumnWidth(1),
                    },
                    children: [
                      metaRow('MÜSABAKA ADI', t.info['ad'] ?? ''),
                      metaRow('YERİ', t.info['yer'] ?? ''),
                      metaRow('TARİHİ', t.info['tarih'] ?? ''),
                      metaRow('KATEGORİ', t.category),
                    ],
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 8),
            if (stages.isEmpty)
              pw.Expanded(
                child: pw.Center(
                  child: pw.Text(
                    'Bu kategoride eleme turu bulunmamaktadır (Lig Usulü).',
                    style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
                  ),
                ),
              )
            else ...[
              pw.Row(
                children: [
                  for (int sIdx = 0; sIdx < stages.length; sIdx++) ...[
                    if (sIdx > 0) pw.SizedBox(width: compact ? 4 : 8),
                    pw.Expanded(
                      flex: sIdx == 0 ? 11 : 10,
                      child: pw.Row(
                        children: [
                          if (sIdx == 0)
                            pw.SizedBox(
                              width: r32.isNotEmpty ? 20 : 26,
                              child: pw.Text(
                                'MAÇ\nNU.',
                                textAlign: pw.TextAlign.center,
                                style: pw.TextStyle(fontSize: 6.5, fontWeight: pw.FontWeight.bold),
                              ),
                            ),
                          pw.Expanded(
                            child: pw.Text(
                              stages[sIdx].title,
                              textAlign: pw.TextAlign.center,
                              style: pw.TextStyle(fontSize: compact ? 7.5 : 8.5, fontWeight: pw.FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
              pw.SizedBox(height: 4),
              pw.Expanded(
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    for (int sIdx = 0; sIdx < stages.length; sIdx++) ...[
                      if (sIdx > 0) pw.SizedBox(width: compact ? 4 : 8),
                      pw.Expanded(
                        flex: sIdx == 0 ? 11 : 10,
                        child: pw.Column(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                          children: [
                            for (final m in stages[sIdx].matches)
                              matchBox(m, showMatchNo: sIdx == 0),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            pw.SizedBox(height: 8),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.SizedBox(
                  width: 240,
                  child: b34.isNotEmpty
                      ? pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          mainAxisSize: pw.MainAxisSize.min,
                          children: [
                            pw.Text(
                              "3.'lük - 4.'lük MAÇI",
                              style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
                            ),
                            pw.SizedBox(height: 3),
                            matchBox(b34.first, showMatchNo: true),
                          ],
                        )
                      : pw.SizedBox(),
                ),
                pw.Spacer(),
                pw.SizedBox(
                  width: 270,
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                    mainAxisSize: pw.MainAxisSize.min,
                    children: [
                      pw.Center(
                        child: pw.Text(
                          'SONUÇ SIRALAMASI',
                          style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Table(
                        border: pw.TableBorder.all(color: PdfColors.black, width: 0.8),
                        columnWidths: const {
                          0: pw.FixedColumnWidth(28),
                          1: pw.FlexColumnWidth(1),
                        },
                        children: [
                          for (int i = 0; i < 4; i++)
                            pw.TableRow(
                              children: [
                                pw.Padding(
                                  padding: const pw.EdgeInsets.symmetric(vertical: 3),
                                  child: pw.Center(
                                    child: pw.Text(
                                      (t.sharedThirds && (i == 2 || i == 3))
                                          ? '3.'
                                          : '${i + 1}.',
                                      style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
                                    ),
                                  ),
                                ),
                                pw.Padding(
                                  padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                                  child: pw.Text(
                                    rankName(i),
                                    style: pw.TextStyle(
                                      fontSize: 8,
                                      fontWeight: i == 0 ? pw.FontWeight.bold : pw.FontWeight.normal,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                      pw.SizedBox(height: 10),
                      pw.Center(
                        child: pw.Column(
                          children: [
                            pw.Text(
                              (t.info['bashakem'] ?? '').trim().isNotEmpty
                                  ? t.info['bashakem']!.trim()
                                  : '....................................',
                              style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
                            ),
                            pw.Text(
                              'Turnuva Başhakemi',
                              style: const pw.TextStyle(fontSize: 8),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    return doc.save();
  }

  static Future<void> previewSchoolTeamFixtureSheet(
    BuildContext context,
    Tournament t,
    TeamMatchSheet sheet,
  ) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PdfPreviewPage(
          title: 'Takım Maç Fikstürü — Maç #${sheet.matchNo.toString().padLeft(2, '0')}',
          fileName: 'Takim_Mac_Fiksturu_${sheet.matchNo.toString().padLeft(2, '0')}.pdf',
          initialPageFormat: PdfPageFormat.a4,
          buildPdf: (_) => _buildSchoolTeamSheetBytes(t, sheet),
        ),
      ),
    );
  }

  static Future<Uint8List> _buildSchoolTeamSheetBytes(
    Tournament t,
    TeamMatchSheet sheet,
  ) async {
    final regular = await _fontRegular();
    final bold = await _fontBold();
    final logo = await _loadLogo();
    final schoolLogo = pw.MemoryImage(kOkulSporlariLogoBytes);
    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
    );

    final ad = (t.info['ad'] ?? 'OKUL SPORLARI TAKIM MÜSABAKALARI').trim();
    final yerTarih = [
      if ((t.info['yer'] ?? '').trim().isNotEmpty) t.info['yer']!.trim(),
      if ((t.info['tarih'] ?? '').trim().isNotEmpty) t.info['tarih']!.trim(),
    ].join(' / ');
    final groupTitle = sheet.groupLabel.isNotEmpty ? '${sheet.groupLabel} GRUBU' : t.category;
    final cleanUpperTitle = trUpper(groupTitle.trim());
    final String teamListHeading;
    if (cleanUpperTitle.endsWith('TAKIMI')) {
      teamListHeading = '${cleanUpperTitle.substring(0, cleanUpperTitle.length - 1)} LİSTESİ';
    } else if (cleanUpperTitle.endsWith('TAKIM')) {
      teamListHeading = '$cleanUpperTitle LİSTESİ';
    } else {
      teamListHeading = '$cleanUpperTitle TAKIM LİSTESİ';
    }
    final matchLabel = '${sheet.matchNo}. Maç';

    pw.Page buildTeamPage({
      required String ownTeam,
      required String oppTeam,
      required List<String> roster,
      required bool isSideA,
    }) {
      const boxFill = PdfColors.grey100;
      const boxBorder = PdfColors.grey800;

      final rows = <pw.TableRow>[
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.grey200),
          children: [
            _teamHdrCell('SR.NU.', center: true),
            _teamHdrCell('SPORCUNUN ADI SOYADI'),
            _teamHdrCell('1.TEK', center: true),
            _teamHdrCell('2.TEK', center: true),
            _teamHdrCell('3.TEK', center: true),
            _teamHdrCell('1.ÇİFT', center: true),
            _teamHdrCell('2.ÇİFT', center: true),
          ],
        ),
      ];

      bool isAssigned(String playerName, String slotName) {
        final pUp = trUpper(playerName.trim());
        if (pUp.isEmpty) return false;
        final sm = sheet.subMatches.cast<TeamSubMatchEntry?>().firstWhere(
              (e) => e?.slot == slotName,
              orElse: () => null,
            );
        if (sm == null) return false;
        final list = isSideA ? sm.playersA : sm.playersB;
        return list.any((x) => trUpper(x.trim()) == pUp);
      }

      for (int r = 0; r < 10; r++) {
        final name = r < roster.length ? roster[r].trim() : '';
        rows.add(
          pw.TableRow(
            children: [
              _teamBodyCell('${r + 1}', center: true),
              _teamBodyCell(name, bold: name.isNotEmpty),
              for (final sl in kTeamSubMatchSlots)
                _teamBodyCell(isAssigned(name, sl) ? 'X' : '', bold: true, center: true),
            ],
          ),
        );
      }

      return pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(22, 16, 22, 16),
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                if (logo != null)
                  pw.Image(logo, width: 138, height: 138, fit: pw.BoxFit.contain)
                else
                  pw.SizedBox(width: 138, height: 138),
                pw.SizedBox(width: 10),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.Text(
                        'TÜRKİYE BADMİNTON FEDERASYONU',
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        ad,
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        teamListHeading,
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(width: 10),
                pw.SizedBox(
                  width: 138,
                  height: 138,
                  child: pw.Center(
                    child: pw.Image(schoolLogo, width: 108, height: 108, fit: pw.BoxFit.contain),
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 8),
            pw.Container(
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                color: boxFill,
                border: pw.Border.all(color: boxBorder, width: 1.2),
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Column(
                children: [
                  pw.Row(
                    children: [
                      pw.Expanded(
                        child: pw.Text(
                          'MÜSABAKA YERİ ve TARİHİ: $yerTarih',
                          style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
                        ),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 5),
                  pw.Row(
                    children: [
                      pw.Expanded(
                        child: pw.Text(
                          'TAKIM: $ownTeam',
                          style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
                        ),
                      ),
                      pw.Expanded(
                        child: pw.Text(
                          'RAKİP TAKIM: $oppTeam',
                          style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
                        ),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 4),
                  pw.Row(
                    children: [
                      pw.Expanded(
                        child: pw.Text(
                          'LİSTE VERDİĞİ MAÇ: $matchLabel',
                          style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 8),
            pw.Expanded(
              child: pw.Table(
                columnWidths: const {
                  0: pw.FixedColumnWidth(46),
                  1: pw.FlexColumnWidth(3.4),
                  2: pw.FixedColumnWidth(48),
                  3: pw.FixedColumnWidth(48),
                  4: pw.FixedColumnWidth(48),
                  5: pw.FixedColumnWidth(48),
                  6: pw.FixedColumnWidth(48),
                },
                border: pw.TableBorder.all(color: PdfColors.black, width: 0.9),
                children: rows,
              ),
            ),
            pw.SizedBox(height: 22),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('İMZA: ______________________', style: const pw.TextStyle(fontSize: 9, color: PdfColors.black)),
                    pw.SizedBox(height: 5),
                    pw.Text('ADI SOYADI: ________________', style: const pw.TextStyle(fontSize: 9, color: PdfColors.black)),
                    pw.SizedBox(height: 5),
                    pw.Text('GÖREVİ: İdareci / Antrenör', style: const pw.TextStyle(fontSize: 9, color: PdfColors.black)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text(
                      (t.info['bashakem'] ?? '').trim(),
                      style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text('Turnuva Başhakemi', style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.black)),
                  ],
                ),
              ],
            ),
          ],
        ),
      );
    }

    doc.addPage(
      buildTeamPage(
        ownTeam: sheet.teamA,
        oppTeam: sheet.teamB,
        roster: sheet.rosterA,
        isSideA: true,
      ),
    );
    doc.addPage(
      buildTeamPage(
        ownTeam: sheet.teamB,
        oppTeam: sheet.teamA,
        roster: sheet.rosterB,
        isSideA: false,
      ),
    );

    return doc.save();
  }

  static pw.Widget _teamHdrCell(String text, {bool center = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      child: pw.Text(
        text,
        textAlign: center ? pw.TextAlign.center : pw.TextAlign.left,
        style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold),
      ),
    );
  }

  static pw.Widget _teamBodyCell(String text, {bool bold = false, bool center = false}) {
    return pw.Container(
      alignment: center ? pw.Alignment.center : pw.Alignment.centerLeft,
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      child: pw.Text(
        text,
        textAlign: center ? pw.TextAlign.center : pw.TextAlign.left,
        style: pw.TextStyle(
          fontSize: 10,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }

  static Future<void> previewSchoolFiveMatchSheets(
    BuildContext context,
    Tournament t,
    TeamMatchSheet sheet, {
    MatchDef? match,
  }) async {
    final regular = await _fontRegular();
    final bold = await _fontBold();
    final logo = await _loadLogo();

    final MatchDef? resolvedMatch = match ??
        t.fixture.cast<MatchDef?>().firstWhere(
              (item) =>
                  item != null &&
                  item.no == sheet.matchNo &&
                  (sheet.groupLabel.isEmpty || item.grup == sheet.groupLabel),
              orElse: () => null,
            );

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PdfPreviewPage(
          title: '5 Maç Hazır Maç Kağıdı — ${buildMatchSheetHeaderLabel(t, resolvedMatch, fallbackMatchNo: sheet.matchNo, fallbackGroupLabel: sheet.groupLabel)}',
          fileName: 'Takim_5_Mac_Kagidi_${sheet.matchNo.toString().padLeft(2, '0')}.pdf',
          initialPageFormat: PdfPageFormat.a4.landscape,
          buildPdf: (_) async {
            final doc = pw.Document(
              theme: pw.ThemeData.withFont(base: regular, bold: bold),
            );
            final fedTitle = (t.info['kapsam'] ?? '').trim().isNotEmpty
                ? t.info['kapsam']!.trim()
                : 'TÜRKİYE BADMİNTON FEDERASYONU';
            final tourName = (t.info['ad'] ?? 'OKUL SPORLARI').trim();

            for (int idx = 0; idx < sheet.subMatches.length; idx++) {
              final sm = sheet.subMatches[idx];
              final linesA = sm.playersA.isNotEmpty
                  ? sm.playersA
                  : (sm.isDoubles ? const ['', ''] : const ['']);
              final linesB = sm.playersB.isNotEmpty
                  ? sm.playersB
                  : (sm.isDoubles ? const ['', ''] : const ['']);

              final headerLabel = buildMatchSheetHeaderLabel(
                t,
                resolvedMatch,
                fallbackMatchNo: sheet.matchNo,
                fallbackGroupLabel: sheet.groupLabel,
                subSlot: sm.slot,
              );

              doc.addPage(
                _buildOfficialScoreSheetPage(
                  headerLabel: headerLabel,
                  federationTitle: fedTitle,
                  tournamentName: tourName,
                  categoryLabel: t.category,
                  courtNo: '',
                  dateText: t.info['tarih'] ?? '',
                  umpireName: '',
                  startTime: '',
                  endTime: '',
                  chiefRefereeName: t.info['bashakem'] ?? '',
                  clubA: sheet.teamA,
                  clubB: sheet.teamB,
                  linesA: linesA,
                  linesB: linesB,
                  isDoubles: sm.isDoubles,
                  sets: sm.sets,
                  logo: logo,
                ),
              );
            }
            return doc.save();
          },
        ),
      ),
    );
  }

  /// Maclar ekranindaki "Listeyi Onizle / Yazdir" butonu icin gruplardaki mac eslesmelerini
  /// grup grup (A Grubu, B Grubu ... ve varsa Eleme turlari) duzenli A4 PDF olarak uretir.
  static Future<void> previewGroupedMatchFixtureList(
    BuildContext context,
    Tournament t, {
    List<MatchDef>? matches,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PdfPreviewPage(
          title: 'Baskı Önizleme — ${t.category} Maç Eşleşme Listesi',
          fileName: 'Mac_Eslesme_Listesi_${catSlug(t.category)}.pdf',
          initialPageFormat: PdfPageFormat.a4,
          buildPdf: (_) => buildGroupedMatchFixtureListBytes(t, matches: matches),
        ),
      ),
    );
  }

  static Future<Uint8List> buildGroupedMatchFixtureListBytes(
    Tournament t, {
    List<MatchDef>? matches,
  }) async {
    final regular = await _fontRegular();
    final bold = await _fontBold();
    final logo = await _loadLogo();
    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
    );

    final source = matches ?? t.fixture;
    final isTeam = t.category.toUpperCase().contains('TAKIM');
    final fedTitle = (t.info['kapsam'] ?? '').trim().isNotEmpty
        ? t.info['kapsam']!.trim()
        : 'TÜRKİYE BADMİNTON FEDERASYONU';
    final tourName = (t.info['ad'] ?? 'TURNUVA').trim();
    final tarih = (t.info['tarih'] ?? '').trim();
    final yer = (t.info['yer'] ?? '').trim();
    final bashakem = (t.info['bashakem'] ?? '').trim();

    final sections = <({String title, bool isGroup, List<MatchDef> items})>[];
    for (final g in t.groups) {
      final gItems = source.where((m) => m.stage == 'G' && m.grup == g).toList();
      if (gItems.isEmpty) continue;
      sections.add((
        title: t.isLeague
            ? 'LİG USULÜ MAÇ EŞLEŞMELERİ (${gItems.length} MAÇ)'
            : '$g GRUBU MAÇ EŞLEŞMELERİ (${gItems.length} MAÇ)',
        isGroup: true,
        items: gItems,
      ));
    }

    const koOrder = <String>['R32', 'R16', 'QF', 'SF', 'B34', 'F'];
    for (final st in koOrder) {
      final stItems = source.where((m) => m.stage == st).toList();
      if (stItems.isEmpty) continue;
      final stName = trUpper(kStageNames[st] ?? st);
      sections.add((
        title: '$stName EŞLEŞMELERİ (${stItems.length} MAÇ)',
        isGroup: false,
        items: stItems,
      ));
    }

    String formatMatchStatus(MatchDef m) {
      final res = t.resultOf(m.no);
      if (res == null) return '';
      if (res.bye) {
        return 'BAY (${t.effectiveSetPoints}-0)';
      }
      if (isTeam &&
          res.sets.length == 1 &&
          res.sets.first.length >= 2 &&
          (res.sets.first[0] > 0 || res.sets.first[1] > 0)) {
        return '${res.sets.first[0]} - ${res.sets.first[1]}';
      }
      return res.scoreText(setPoints: t.effectiveSetPoints);
    }

    pw.Widget hdrCell(String text, {bool center = false}) {
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4.5),
        child: pw.Text(
          text,
          textAlign: center ? pw.TextAlign.center : pw.TextAlign.left,
          style: pw.TextStyle(
            fontSize: 8.2,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.black,
          ),
        ),
      );
    }

    pw.Widget dataCell(
      String text, {
      bool center = false,
      bool bold = false,
      PdfColor? color,
    }) {
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4.2),
        child: pw.Text(
          text,
          textAlign: center ? pw.TextAlign.center : pw.TextAlign.left,
          style: pw.TextStyle(
            fontSize: 8.3,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: color ?? PdfColors.black,
          ),
        ),
      );
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(22, 20, 22, 20),
        header: (ctx) => pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 10),
          padding: const pw.EdgeInsets.only(bottom: 7),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              bottom: pw.BorderSide(color: PdfColor.fromInt(0xFF0F2937), width: 1.5),
            ),
          ),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      fedTitle,
                      style: pw.TextStyle(
                        fontSize: 10.5,
                        fontWeight: pw.FontWeight.bold,
                        color: const PdfColor.fromInt(0xFF0F2937),
                      ),
                    ),
                    if (tourName.isNotEmpty)
                      pw.Text(
                        tourName,
                        style: pw.TextStyle(
                          fontSize: 11.5,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      '${t.category} — MAÇ EŞLEŞME LİSTESİ',
                      style: pw.TextStyle(
                        fontSize: 10.5,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.teal800,
                      ),
                    ),
                    if (tarih.isNotEmpty || yer.isNotEmpty)
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(top: 2),
                        child: pw.Text(
                          [
                            if (tarih.isNotEmpty) 'Tarih: $tarih',
                            if (yer.isNotEmpty) 'Yer: $yer',
                          ].join('   •   '),
                          style: const pw.TextStyle(fontSize: 8.2, color: PdfColors.grey800),
                        ),
                      ),
                  ],
                ),
              ),
              if (logo != null)
                pw.Container(
                  width: 72,
                  height: 36,
                  padding: const pw.EdgeInsets.all(3),
                  decoration: pw.BoxDecoration(
                    borderRadius: pw.BorderRadius.circular(4),
                    border: pw.Border.all(color: PdfColors.grey600, width: 0.7),
                  ),
                  child: pw.Image(logo, fit: pw.BoxFit.contain),
                ),
            ],
          ),
        ),
        footer: (ctx) => pw.Container(
          margin: const pw.EdgeInsets.only(top: 8),
          padding: const pw.EdgeInsets.only(top: 6),
          decoration: const pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: PdfColors.grey400, width: 0.6)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                bashakem.isNotEmpty
                    ? 'Turnuva Başhakemi: $bashakem'
                    : 'Turnuva Başhakemi',
                style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
              ),
              pw.Text(
                'Sayfa ${ctx.pageNumber} / ${ctx.pagesCount}',
                style: const pw.TextStyle(fontSize: 8.2, color: PdfColors.grey700),
              ),
            ],
          ),
        ),
        build: (ctx) {
          if (sections.isEmpty) {
            return [
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 24),
                child: pw.Center(
                  child: pw.Text(
                    'Gösterilecek maç eşleşmesi bulunmuyor.',
                    style: const pw.TextStyle(fontSize: 11),
                  ),
                ),
              ),
            ];
          }

          return [
            for (final sec in sections) ...[
              pw.Container(
                margin: const pw.EdgeInsets.only(bottom: 12),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                      decoration: pw.BoxDecoration(
                        color: sec.isGroup
                            ? const PdfColor.fromInt(0xFF0F2937)
                            : const PdfColor.fromInt(0xFF9A3412),
                        borderRadius: const pw.BorderRadius.vertical(
                          top: pw.Radius.circular(4),
                        ),
                      ),
                      child: pw.Text(
                        sec.title,
                        style: pw.TextStyle(
                          fontSize: 9.2,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.white,
                        ),
                      ),
                    ),
                    pw.Table(
                      border: pw.TableBorder.all(color: PdfColors.grey600, width: 0.65),
                      columnWidths: const {
                        0: pw.FixedColumnWidth(40),
                        1: pw.FlexColumnWidth(3.5),
                        2: pw.FixedColumnWidth(24),
                        3: pw.FlexColumnWidth(3.5),
                        4: pw.FlexColumnWidth(1.8),
                      },
                      children: [
                        pw.TableRow(
                          decoration: const pw.BoxDecoration(
                            color: PdfColor.fromInt(0xFFEFF3F8),
                          ),
                          children: [
                            hdrCell('MAÇ', center: true),
                            hdrCell(isTeam ? '1. TAKIM' : '1. SPORCU'),
                            hdrCell('VS', center: true),
                            hdrCell(isTeam ? '2. TAKIM' : '2. SPORCU'),
                            hdrCell('SKOR', center: true),
                          ],
                        ),
                        for (int i = 0; i < sec.items.length; i++)
                          pw.TableRow(
                            decoration: pw.BoxDecoration(
                              color: i.isOdd
                                  ? const PdfColor.fromInt(0xFFF8FAFC)
                                  : PdfColors.white,
                            ),
                            children: [
                              dataCell(
                                '#${i + 1}',
                                center: true,
                                bold: true,
                                color: PdfColors.teal900,
                              ),
                              dataCell(
                                t.displaySide(sec.items[i].a),
                                bold: t.resultOf(sec.items[i].no)?.winner == 'A',
                              ),
                              dataCell(
                                'vs',
                                center: true,
                                color: PdfColors.grey700,
                              ),
                              dataCell(
                                t.displaySide(sec.items[i].b),
                                bold: t.resultOf(sec.items[i].no)?.winner == 'B',
                              ),
                              dataCell(
                                formatMatchStatus(sec.items[i]),
                                center: true,
                                bold: true,
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ];
        },
      ),
    );

    return doc.save();
  }
}
