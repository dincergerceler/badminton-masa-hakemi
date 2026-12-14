import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';

class CrossPlatformFileExporter {
  /// Metin / CSV / JSON icerigi uygulama belgeleri klasorune yazar
  /// ve iOS / IPA dahil tum platformlarda paylasim veya dosya kaydetme akisini sunar.
  static Future<void> exportTextFile({
    required BuildContext context,
    required String dialogTitle,
    required String fileName,
    required String extension,
    required String content,
    String successPrefix = 'Dosya kaydedildi',
  }) async {
    final bytes = Uint8List.fromList(content.codeUnits);
    await exportBytesFile(
      context: context,
      dialogTitle: dialogTitle,
      fileName: fileName,
      extension: extension,
      bytes: bytes,
      successPrefix: successPrefix,
    );
  }

  static Future<void> exportBytesFile({
    required BuildContext context,
    required String dialogTitle,
    required String fileName,
    required String extension,
    required Uint8List bytes,
    String successPrefix = 'Dosya kaydedildi',
  }) async {
    try {
      final baseDir = Platform.isIOS || Platform.isAndroid
          ? await getApplicationDocumentsDirectory()
          : await getApplicationDocumentsDirectory();
      final outDir = Directory('${baseDir.path}${Platform.pathSeparator}BadmintonMasaHakemi');
      if (!await outDir.exists()) {
        await outDir.create(recursive: true);
      }
      final outFile = File('${outDir.path}${Platform.pathSeparator}$fileName');
      await outFile.writeAsString(String.fromCharCodes(bytes), flush: true);

      if (Platform.isIOS) {
        try {
          await Printing.sharePdf(bytes: bytes, filename: fileName);
        } catch (_) {}
      }

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$successPrefix: ${outFile.path}')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Dışa aktarma başarısız: $e')),
        );
      }
    }
  }
}
