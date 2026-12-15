import 'dart:io';
import 'package:flutter/services.dart';
import 'badminton_core.dart';

/// iOS'ta kelimelerin ilk harfini buyuk (Title Case - Turkce uyumlu) yapar;
/// Windows/macOS/Android gibi diger platformlarda orijinal TAM BUYUK HARF davranisini korur.
String formatTextForPlatform(String text) {
  if (!Platform.isIOS) {
    return trUpper(text);
  }
  if (text.isEmpty) return text;

  final buffer = StringBuffer();
  bool capitalizeNext = true;

  for (int i = 0; i < text.length; i++) {
    final ch = text[i];
    if (capitalizeNext) {
      if (_isLetter(ch)) {
        buffer.write(_toUpperChar(ch));
        capitalizeNext = false;
      } else {
        buffer.write(ch);
      }
    } else {
      if (_isWordBoundary(ch)) {
        buffer.write(ch);
        capitalizeNext = true;
      } else {
        buffer.write(_toLowerChar(ch));
      }
    }
  }

  return buffer.toString();
}

bool _isLetter(String ch) {
  return RegExp(r'[A-Za-zÇĞİÖŞÜçğıöşü]').hasMatch(ch);
}

bool _isWordBoundary(String ch) {
  return ch == ' ' ||
      ch == '\n' ||
      ch == '\t' ||
      ch == '-' ||
      ch == '/' ||
      ch == '(' ||
      ch == '[' ||
      ch == '.';
}

String _toUpperChar(String ch) {
  switch (ch) {
    case 'i':
    case 'İ':
      return 'İ';
    case 'ı':
    case 'I':
      return 'I';
    case 'ğ':
      return 'Ğ';
    case 'ü':
      return 'Ü';
    case 'ş':
      return 'Ş';
    case 'ö':
      return 'Ö';
    case 'ç':
      return 'Ç';
    default:
      return ch.toUpperCase();
  }
}

String _toLowerChar(String ch) {
  switch (ch) {
    case 'I':
    case 'ı':
      return 'ı';
    case 'İ':
    case 'i':
      return 'i';
    case 'Ğ':
      return 'ğ';
    case 'Ü':
      return 'ü';
    case 'Ş':
      return 'ş';
    case 'Ö':
      return 'ö';
    case 'Ç':
      return 'ç';
    default:
      return ch.toLowerCase();
  }
}

/// iOS'ta sesli dikte sirasinda Flutter'dan UITextInput'a geri metin yazmak
/// uzun cumlelerde dikte mikrofonunu aninda kestigi icin iOS'ta formatlayici
/// metne hic mudahale etmez (kayit aninda normalize edilir).
/// Windows/Android'de ise yalnizca IME composing aktif degilken buyuk harfe cevirir;
/// boylece Windows Sesle Yazma (Win+H) da kesintisiz calisir.
class TrUpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (Platform.isIOS) {
      return newValue;
    }

    // Windows (Win+H) veya Android sesli yazma / IME birlestirme aktifken metne dokunma
    if (newValue.composing.isValid && !newValue.composing.isCollapsed) {
      return newValue;
    }

    final upper = trUpper(newValue.text);
    if (upper == newValue.text) return newValue;
    return newValue.copyWith(
      text: upper,
      selection: newValue.selection,
      composing: TextRange.empty,
    );
  }
}

/// Yeni olusturulacak sayfa ve formlarda otomatik bicimlendirme icin yardimci liste.
List<TextInputFormatter> kTrUpperFormatters = <TextInputFormatter>[
  TrUpperCaseFormatter(),
];
