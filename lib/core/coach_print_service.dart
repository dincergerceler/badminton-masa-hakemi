import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'badminton_core.dart';
import 'pdf_service.dart';

class CoachPrintService {
  static pw.Font? _cachedRegular;
  static pw.Font? _cachedBold;

  static Future<(pw.Font, pw.Font)> _loadTurkishFonts() async {
    if (_cachedRegular != null && _cachedBold != null) {
      return (_cachedRegular!, _cachedBold!);
    }
    try {
      final regData = await rootBundle.load('assets/fonts/NotoSans-Regular.ttf');
      final boldData = await rootBundle.load('assets/fonts/NotoSans-Bold.ttf');
      _cachedRegular = pw.Font.ttf(regData);
      _cachedBold = pw.Font.ttf(boldData);
      return (_cachedRegular!, _cachedBold!);
    } catch (_) {
      try {
        final reg = await PdfGoogleFonts.notoSansRegular();
        final bold = await PdfGoogleFonts.notoSansBold();
        _cachedRegular = reg;
        _cachedBold = bold;
        return (reg, bold);
      } catch (_) {
        return (pw.Font.helvetica(), pw.Font.helveticaBold());
      }
    }
  }

  static Future<pw.MemoryImage?> _loadTbfLogo() async {
    try {
      final data = await rootBundle.load('assets/images/tbf_logo.png');
      return pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {
      return null;
    }
  }

  static Future<Uint8List> buildGroupPlayersPdf(Tournament t) async {
    final (fontRegular, fontBold) = await _loadTurkishFonts();
    final tbfLogo = await _loadTbfLogo();

    final doc = pw.Document(
      theme: pw.ThemeData.withFont(
        base: fontRegular,
        bold: fontBold,
      ),
    );

    final kapsam = (t.info['kapsam'] ?? '').trim();
    final ad = (t.info['ad'] ?? '').trim();
    final tarih = (t.info['tarih'] ?? '').trim();
    final yer = (t.info['yer'] ?? '').trim();
    final bashakem = (t.info['bashakem'] ?? '').trim();

    final infoLines = <String>[
      if (kapsam.isNotEmpty) kapsam,
      if (ad.isNotEmpty) ad,
      if (tarih.isNotEmpty) 'Tarih: $tarih',
      if (yer.isNotEmpty) 'Yer: $yer',
      if (bashakem.isNotEmpty) 'Başhakem: $bashakem',
    ];

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        header: (ctx) => pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 12),
          padding: const pw.EdgeInsets.only(bottom: 8),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              bottom: pw.BorderSide(color: PdfColors.teal700, width: 1.5),
            ),
          ),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              if (tbfLogo != null) ...[
                pw.Image(tbfLogo, width: 84, height: 84, fit: pw.BoxFit.contain),
                pw.SizedBox(width: 14),
              ],
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      t.category,
                      style: pw.TextStyle(
                        fontSize: 12.5,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.teal800,
                      ),
                    ),
                    for (final line in infoLines) ...[
                      pw.SizedBox(height: 2),
                      pw.Text(
                        line,
                        style: const pw.TextStyle(
                          fontSize: 9.5,
                          color: PdfColors.black,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        build: (ctx) {
          final widgets = <pw.Widget>[];

          for (final g in t.groups) {
            final slots = t.players.where((p) => p.kura.startsWith(g)).toList();

            widgets.add(
              pw.Container(
                margin: const pw.EdgeInsets.only(bottom: 10),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      color: PdfColors.teal700,
                      child: pw.Text(
                        t.isDirectKnockout
                            ? '${t.directKnockoutStageName.toUpperCase()} (DİREKT ELEME)'
                            : (t.isLeague ? '$g GRUBU (LİG USULÜ)' : '$g GRUBU'),
                        style: pw.TextStyle(
                          fontSize: 9.5,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.white,
                        ),
                      ),
                    ),
                    pw.Table(
                      border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.6),
                      columnWidths: const {
                        0: pw.FixedColumnWidth(42),
                        1: pw.FlexColumnWidth(3.2),
                        2: pw.FlexColumnWidth(2.4),
                        3: pw.FlexColumnWidth(2.0),
                      },
                      children: [
                        pw.TableRow(
                          decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                          children: [
                            _cell('Kura', bold: true, align: pw.TextAlign.center),
                            _cell('Sporcu Adı Soyadı', bold: true),
                            _cell('Kulüp / İl', bold: true),
                            _cell('Antrenör', bold: true),
                          ],
                        ),
                        for (final p in slots)
                          pw.TableRow(
                            children: [
                              _cell(p.kura, bold: true, align: pw.TextAlign.center),
                              _cell(
                                p.ad.trim().isEmpty ? '— (BOŞ / BAY) —' : p.ad.trim(),
                                muted: p.ad.trim().isEmpty,
                              ),
                              _cell(p.kulup.trim()),
                              _cell(p.antrenor.trim()),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }

          return widgets;
        },
      ),
    );

    return doc.save();
  }

  static pw.Widget _cell(
    String text, {
    bool bold = false,
    bool muted = false,
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: 8.5,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: muted ? PdfColors.grey600 : PdfColors.black,
        ),
      ),
    );
  }

  static Future<void> previewGroupPlayers(BuildContext context, Tournament t) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PdfPreviewPage(
          title: 'Tüm Gruplar Sporcu Listesi — ${t.category}',
          fileName: '${catSlug(t.category)}_tum_gruplar_sporcular.pdf',
          initialPageFormat: PdfPageFormat.a4,
          buildPdf: (_) => buildGroupPlayersPdf(t),
        ),
      ),
    );
  }
}
