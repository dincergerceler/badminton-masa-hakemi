import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'badminton_core.dart';

/// Tüm platformlarda (Windows, iOS, Android, macOS) Türkçe TAM BÜYÜK HARF kuralını uygular.
String formatTextForPlatform(String text) {
  return trUpper(text);
}

/// iOS'ta sesli dikte (mikrofon) sırasında uzun cümlelerin kesilmesini önlerken,
/// konuşma durduğunda (1.8 sn sessizlik) veya başka kutuya geçildiğinde (unfocus)
/// metni otomatik olarak Türkçe TAM BÜYÜK HARFE (trUpper) dönüştüren koruyucu.
///
/// Yalnızca [TrUpperCaseFormatter] kullanan alanları (Turnuva, Sporcu, Takım, Okul,
/// Kulüp, Antrenör, Hakem vb.) etkiler; Supabase URL / API Key / Gizli Anahtar
/// kutularına kesinlikle dokunmaz.
class IosDictationUppercaseGuard {
  static bool _listeningFocus = false;
  static FocusNode? _trackedNode;
  static TextEditingController? _trackedController;
  static Timer? _silenceTimer;

  /// Aktif kutuyu izlemeye alır ve 1.8 sn sessizlikte ya da odak değiştiğinde
  /// metni Türkçe TAM BÜYÜK HARFE çevirir.
  static void notifyUppercaseFieldEdited({
    bool forceForTest = false,
    Duration silenceDelay = const Duration(milliseconds: 1800),
  }) {
    if (!forceForTest && !Platform.isIOS) return;
    _ensureFocusListener();

    final focus = FocusManager.instance.primaryFocus;
    final ctrl = _findControllerForFocus(focus);
    if (ctrl != null) {
      _trackedNode = focus;
      _trackedController = ctrl;
    }

    _silenceTimer?.cancel();
    _silenceTimer = Timer(silenceDelay, () {
      _applyUppercaseToTracked(requireCollapsedComposing: true);
    });
  }

  static void _ensureFocusListener() {
    if (_listeningFocus) return;
    _listeningFocus = true;
    FocusManager.instance.addListener(_onGlobalFocusChanged);
  }

  static void _onGlobalFocusChanged() {
    final current = FocusManager.instance.primaryFocus;
    if (_trackedNode != null && current != _trackedNode) {
      _silenceTimer?.cancel();
      _applyUppercaseToTracked(requireCollapsedComposing: false);
      _trackedNode = null;
      _trackedController = null;
    }
  }

  static void _applyUppercaseToTracked({required bool requireCollapsedComposing}) {
    final ctrl = _trackedController;
    if (ctrl == null) return;
    try {
      final val = ctrl.value;
      if (requireCollapsedComposing &&
          val.composing.isValid &&
          !val.composing.isCollapsed) {
        return;
      }
      final upper = trUpper(val.text);
      if (upper == val.text) return;
      final clampedSelection = TextSelection(
        baseOffset: val.selection.baseOffset.clamp(0, upper.length),
        extentOffset: val.selection.extentOffset.clamp(0, upper.length),
      );
      ctrl.value = TextEditingValue(
        text: upper,
        selection: val.selection.isValid
            ? clampedSelection
            : TextSelection.collapsed(offset: upper.length),
        composing: TextRange.empty,
      );
    } catch (_) {
      _trackedController = null;
      _trackedNode = null;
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
    _silenceTimer?.cancel();
    _silenceTimer = null;
    _trackedNode = null;
    _trackedController = null;
  }
}

/// Tüm platformlarda Türkçe TAM BÜYÜK HARF kuralını uygular.
///
/// - **iOS:** Sesli dikte sırasında Flutter'dan `UITextInput`'a anlık metin geri
///   yazmak uzun cümlelerde mikrofonu kestiği için yazarken metne müdahale etmez;
///   [IosDictationUppercaseGuard] ile konuşma durduğunda (1.8 sn) veya kutudan
///   çıkıldığında otomatik olarak TAM BÜYÜK HARFE çevirir.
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
      return newValue;
    }

    // Windows (Win+H) veya Android sesli yazma / IME birleştirme aktifken metne dokunma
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

/// Yeni oluşturulacak sayfa ve formlarda otomatik biçimlendirme için yardımcı liste.
List<TextInputFormatter> kTrUpperFormatters = <TextInputFormatter>[
  TrUpperCaseFormatter(),
];
