import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'badminton_core.dart';

/// Tüm platformlarda (Windows, iOS, Android, macOS) Türkçe TAM BÜYÜK HARF kuralını uygular.
String formatTextForPlatform(String text) {
  return trUpper(text);
}

/// Türkçe sesle söylenen sayıları ("bir", "iki yüz elli dört", "ikiyüzellidört",
/// "sıfır beş yüz otuz iki..." vb.) saf rakamlara ("1", "254", "0532...") çevirir.
/// TC Kimlik No, Telefon, IBAN ve Seans gibi sayı kutularında sesli yazma için kullanılır.
class TurkishSpokenNumberConverter {
  static const Map<String, int> _units = <String, int>{
    'sıfır': 0,
    'sifir': 0,
    'bir': 1,
    'iki': 2,
    'üç': 3,
    'uc': 3,
    'dört': 4,
    'dort': 4,
    'beş': 5,
    'bes': 5,
    'altı': 6,
    'alti': 6,
    'yedi': 7,
    'sekiz': 8,
    'dokuz': 9,
  };

  static const Map<String, int> _tens = <String, int>{
    'on': 10,
    'yirmi': 20,
    'otuz': 30,
    'kırk': 40,
    'kirk': 40,
    'elli': 50,
    'altmış': 60,
    'altmis': 60,
    'yetmiş': 70,
    'yetmis': 70,
    'seksen': 80,
    'doksan': 90,
  };

  static const List<String> _knownWordsDesc = <String>[
    'altmış',
    'altmis',
    'yetmiş',
    'yetmis',
    'doksan',
    'seksen',
    'yirmi',
    'sekiz',
    'dokuz',
    'sıfır',
    'sifir',
    'otuz',
    'kırk',
    'kirk',
    'elli',
    'dört',
    'dort',
    'altı',
    'alti',
    'yedi',
    'bir',
    'iki',
    'beş',
    'bes',
    'yüz',
    'yuz',
    'bin',
    'üç',
    'uc',
    'on',
  ];

  static String _trLower(String s) {
    return s
        .replaceAll('İ', 'i')
        .replaceAll('I', 'ı')
        .replaceAll('Ğ', 'ğ')
        .replaceAll('Ü', 'ü')
        .replaceAll('Ş', 'ş')
        .replaceAll('Ö', 'ö')
        .replaceAll('Ç', 'ç')
        .toLowerCase();
  }

  /// Bitişik yazılmış Türkçe sayı kelimelerini ("ikiyüzellidört", "onbeş") parçalara ayırır.
  static List<String> _splitJoinedNumberWord(String word) {
    final result = <String>[];
    int pos = 0;
    while (pos < word.length) {
      String? matched;
      for (final kw in _knownWordsDesc) {
        if (word.startsWith(kw, pos)) {
          matched = kw;
          break;
        }
      }
      if (matched == null) {
        return const <String>[];
      }
      result.add(matched);
      pos += matched.length;
    }
    return result;
  }

  /// Verilen metindeki söylenen Türkçe sayıları ve mevcut rakamları saf sayıya dönüştürür.
  ///
  /// - [allowIbanPrefix]: `true` ise baştaki `"TR"` önekini korur (`TR...`).
  /// - [maxDigits]: belirtilirse rakam sayısını sınırlar (örn. TC için 11, IBAN için 24).
  static String toDigits(
    String input, {
    bool allowIbanPrefix = false,
    int? maxDigits,
  }) {
    if (input.trim().isEmpty) return '';

    final lowered = _trLower(input).trim();
    bool hasTrPrefix = false;
    String body = lowered;

    if (allowIbanPrefix) {
      final compactStart = body.replaceAll(RegExp(r'\s+'), '');
      if (compactStart.startsWith('tr')) {
        hasTrPrefix = true;
        body = body.replaceFirst(RegExp(r'^\s*t\s*r\b[\s\-]*'), '');
      }
    }

    // Rakam dizileri ile kelime token'larını ayır
    final rawTokens = RegExp(r'\d+|[a-zçğıöşü]+')
        .allMatches(body)
        .map((m) => m.group(0)!)
        .toList();

    final tokens = <String>[];
    for (final tk in rawTokens) {
      if (RegExp(r'^\d+$').hasMatch(tk)) {
        tokens.add(tk);
        continue;
      }
      if (_units.containsKey(tk) ||
          _tens.containsKey(tk) ||
          tk == 'yüz' ||
          tk == 'yuz' ||
          tk == 'bin') {
        tokens.add(tk);
      } else {
        final parts = _splitJoinedNumberWord(tk);
        if (parts.isNotEmpty) {
          tokens.addAll(parts);
        }
      }
    }

    final out = StringBuffer();
    int? acc; // Biriken bileşik sayı (örn. 200 + 50 + 4 = 254)
    bool hasUnit = false;
    bool hasTen = false;
    bool hasHundred = false;
    bool hasThousand = false;

    void flushAcc() {
      if (acc != null) {
        out.write(acc);
        acc = null;
        hasUnit = false;
        hasTen = false;
        hasHundred = false;
        hasThousand = false;
      }
    }

    for (final tk in tokens) {
      if (RegExp(r'^\d+$').hasMatch(tk)) {
        flushAcc();
        out.write(tk);
        continue;
      }

      if (tk == 'sıfır' || tk == 'sifir') {
        flushAcc();
        out.write('0');
        continue;
      }

      if (_units.containsKey(tk)) {
        final u = _units[tk]!;
        if (acc == null) {
          acc = u;
          hasUnit = true;
        } else if (hasUnit) {
          // İki tek basamak art arda gelirse ("bir iki" -> "12")
          flushAcc();
          acc = u;
          hasUnit = true;
        } else {
          // Onluk / yüzlük / binlik üzerine birlik ekle ("elli dört" -> 54)
          acc = acc! + u;
          hasUnit = true;
        }
        continue;
      }

      if (_tens.containsKey(tk)) {
        final t = _tens[tk]!;
        if (acc == null) {
          acc = t;
          hasTen = true;
        } else if (hasTen || hasUnit) {
          // Yeni onluk grubu ("yirmi üç kırk beş" -> "2345")
          flushAcc();
          acc = t;
          hasTen = true;
        } else {
          // Yüzlük / binlik üzerine onluk ekle ("iki yüz elli" -> 250)
          acc = acc! + t;
          hasTen = true;
        }
        continue;
      }

      if (tk == 'yüz' || tk == 'yuz') {
        if (acc == null) {
          acc = 100;
          hasHundred = true;
        } else if (hasUnit && !hasTen && !hasHundred && !hasThousand) {
          // "iki yüz" -> 200
          acc = acc! * 100;
          hasUnit = false;
          hasHundred = true;
        } else if (hasThousand && hasUnit && !hasHundred && !hasTen) {
          // "bin dokuz yüz" -> 1000 + 900 = 1900
          final remUnit = acc! % 10;
          acc = (acc! - remUnit) + remUnit * 100;
          hasUnit = false;
          hasHundred = true;
        } else {
          flushAcc();
          acc = 100;
          hasHundred = true;
        }
        continue;
      }

      if (tk == 'bin') {
        if (acc == null) {
          acc = 1000;
          hasThousand = true;
        } else if (!hasThousand && acc! < 1000) {
          acc = acc! * 1000;
          hasUnit = false;
          hasTen = false;
          hasHundred = false;
          hasThousand = true;
        } else {
          flushAcc();
          acc = 1000;
          hasThousand = true;
        }
        continue;
      }
    }

    flushAcc();

    var digits = out.toString();
    if (maxDigits != null && digits.length > maxDigits) {
      digits = digits.substring(0, maxDigits);
    }

    if (allowIbanPrefix) {
      if (hasTrPrefix || digits.isNotEmpty) {
        return 'TR$digits';
      }
      return '';
    }
    return digits;
  }
}

/// iOS'ta sesli dikte (mikrofon) sırasında uzun cümlelerin kesilmesini ve
/// metnin iki kez üst üste yazılmasını önlemek için odak (focus) kutudayken
/// `controller.value` üzerine KESİNLİKLE müdahale etmez.
///
/// Kullanıcı başka kutuya geçtiğinde veya klavyeyi kapattığında (unfocus)
/// metni anında Türkçe TAM BÜYÜK HARFE (veya sayı kutularında saf rakama) çevirir.
class IosDictationUppercaseGuard {
  static bool _listeningFocus = false;
  static FocusNode? _trackedNode;
  static TextEditingController? _trackedController;
  static String Function(String)? _trackedTransform;

  /// Aktif kutuyu izlemeye alır; odak kutudan çıkınca (unfocus) [transform] uygular.
  /// Dikte devam ederken hiçbir zamanlayıcı ile metne müdahale etmez (çift yazmayı önler).
  static void notifyFieldEdited({
    String Function(String)? transform,
    bool forceForTest = false,
  }) {
    if (!forceForTest && !Platform.isIOS) return;
    _ensureFocusListener();

    final focus = FocusManager.instance.primaryFocus;
    final ctrl = _findControllerForFocus(focus);
    if (ctrl != null) {
      _trackedNode = focus;
      _trackedController = ctrl;
      _trackedTransform = transform ?? trUpper;
    }
  }

  static void notifyUppercaseFieldEdited({
    bool forceForTest = false,
  }) {
    notifyFieldEdited(
      transform: trUpper,
      forceForTest: forceForTest,
    );
  }

  static void _ensureFocusListener() {
    if (_listeningFocus) return;
    _listeningFocus = true;
    FocusManager.instance.addListener(_onGlobalFocusChanged);
  }

  static void _onGlobalFocusChanged() {
    final current = FocusManager.instance.primaryFocus;
    if (_trackedNode != null && current != _trackedNode) {
      _applyTransformToTracked();
      _trackedNode = null;
      _trackedController = null;
      _trackedTransform = null;
    }
  }

  static void _applyTransformToTracked() {
    final ctrl = _trackedController;
    final transform = _trackedTransform ?? trUpper;
    if (ctrl == null) return;
    try {
      final val = ctrl.value;
      final transformed = transform(val.text);
      if (transformed == val.text) return;
      final clampedSelection = TextSelection(
        baseOffset: val.selection.baseOffset.clamp(0, transformed.length),
        extentOffset: val.selection.extentOffset.clamp(0, transformed.length),
      );
      ctrl.value = TextEditingValue(
        text: transformed,
        selection: val.selection.isValid
            ? clampedSelection
            : TextSelection.collapsed(offset: transformed.length),
        composing: TextRange.empty,
      );
    } catch (_) {
      _trackedController = null;
      _trackedNode = null;
      _trackedTransform = null;
    }
  }

  static TextEditingController? _findControllerForFocus(FocusNode? node) {
    final ctx = node?.context;
    if (ctx == null) return null;

    if (ctx is StatefulElement && ctx.state is EditableTextState) {
      return (ctx.state as EditableTextState).widget.controller;
    }
    final ancestor = ctx.findAncestorStateOfType<EditableTextState>();
    if (ancestor != null) {
      return ancestor.widget.controller;
    }
    TextEditingController? found;
    void visitor(Element el) {
      if (found != null) return;
      if (el is StatefulElement && el.state is EditableTextState) {
        found = (el.state as EditableTextState).widget.controller;
        return;
      }
      el.visitChildren(visitor);
    }

    ctx.visitChildElements(visitor);
    return found;
  }

  @visibleForTesting
  static void resetForTest() {
    _trackedNode = null;
    _trackedController = null;
    _trackedTransform = null;
  }
}

/// Tüm platformlarda Türkçe TAM BÜYÜK HARF kuralını uygular.
///
/// - **iOS:**
///   * Klavyeden tek harf yazılırken (composing yok, delta == 1) anında Türkçe
///     BÜYÜK HARFE çevirir (`i` → `İ`, `ı` → `I`, `ş` → `Ş`, `ç` → `Ç` vb.).
///   * Sesli dikte sırasında (çoklu karakter / composing) metne müdahale etmez
///     (çift yazmayı ve kesilmeyi önler); odak çıkınca [IosDictationUppercaseGuard]
///     anında Türkçe TAM BÜYÜK HARFE çevirir.
/// - **Windows / Android / macOS:** IME/sesli yazma (`composing`) aktif değilken
///   anında Türkçe TAM BÜYÜK HARFE çevirir.
class TrUpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (Platform.isIOS) {
      IosDictationUppercaseGuard.notifyUppercaseFieldEdited();
      final isComposing =
          newValue.composing.isValid && !newValue.composing.isCollapsed;
      final delta = newValue.text.length - oldValue.text.length;
      final isSingleNfdChar = delta == 2 &&
          newValue.selection.isCollapsed &&
          newValue.selection.baseOffset >= 2 &&
          RegExp(r'[\u0300-\u036f]').hasMatch(
            newValue.text.substring(
              newValue.selection.baseOffset - 2,
              newValue.selection.baseOffset,
            ),
          );
      final isSingleKeyTap = !isComposing &&
          (delta == 1 || isSingleNfdChar) &&
          newValue.selection.isCollapsed;
      if (!isSingleKeyTap) {
        return newValue;
      }
      final upper = trUpper(newValue.text);
      if (upper == newValue.text) return newValue;
      final clampedOffset =
          newValue.selection.baseOffset.clamp(0, upper.length);
      return TextEditingValue(
        text: upper,
        selection: TextSelection.collapsed(offset: clampedOffset),
        composing: TextRange.empty,
      );
    }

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

/// TC Kimlik No, Telefon, IBAN ve Seans gibi sayısal kutular için sesli yazma
/// uyumlu rakam formatlayıcı. Söylenen Türkçe sayıları ("bir", "ikiyüz elli dört")
/// otomatik olarak rakama ("1", "254") dönüştürür.
class TrNumericDictationFormatter extends TextInputFormatter {
  final bool allowIbanPrefix;
  final int? maxDigits;

  const TrNumericDictationFormatter({
    this.allowIbanPrefix = false,
    this.maxDigits,
  });

  String _convert(String raw) => TurkishSpokenNumberConverter.toDigits(
        raw,
        allowIbanPrefix: allowIbanPrefix,
        maxDigits: maxDigits,
      );

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (Platform.isIOS) {
      IosDictationUppercaseGuard.notifyFieldEdited(
        transform: _convert,
      );
      return newValue;
    }

    if (newValue.composing.isValid && !newValue.composing.isCollapsed) {
      return newValue;
    }

    // Windows / Android'de yalnızca sayı kelimesi tamamlandıysa veya saf rakam girildiyse dönüştür
    final hasLetters = RegExp(r'[A-Za-zÇĞİÖŞÜçğıöşü]').hasMatch(newValue.text);
    if (hasLetters) {
      // Kullanıcı henüz kelimeyi yazıyor olabilir; yalnızca boşlukla biterse veya
      // bilinen tam bir Türkçe sayı kelimesiyse çevir
      final converted = _convert(newValue.text);
      if (converted.isEmpty) {
        return newValue;
      }
      return TextEditingValue(
        text: converted,
        selection: TextSelection.collapsed(offset: converted.length),
        composing: TextRange.empty,
      );
    }

    final converted = _convert(newValue.text);
    if (converted == newValue.text) return newValue;
    return TextEditingValue(
      text: converted,
      selection: TextSelection.collapsed(offset: converted.length),
      composing: TextRange.empty,
    );
  }
}

/// Yeni oluşturulacak sayfa ve formlarda otomatik biçimlendirme için yardımcı liste.
List<TextInputFormatter> kTrUpperFormatters = <TextInputFormatter>[
  TrUpperCaseFormatter(),
];
