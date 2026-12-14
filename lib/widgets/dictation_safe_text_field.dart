import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// iOS klavye ile sesli dikte yaparken kelimenin ilk hecesinde
/// kesilmesini önleyen güvenli metin kutusu yardımcısı.
///
/// Kullanım örneği:
/// DictationSafeTextField(
///   controller: _sehirController,
///   labelText: 'Şehir / Turnuva Adı',
///   upperCase: true,
/// )
class DictationSafeTextField extends StatefulWidget {
  final TextEditingController controller;
  final String? labelText;
  final String? hintText;
  final int maxLines;
  final bool upperCase;
  final ValueChanged<String>? onChanged;
  final InputDecoration? decoration;
  final TextStyle? style;

  const DictationSafeTextField({
    super.key,
    required this.controller,
    this.labelText,
    this.hintText,
    this.maxLines = 1,
    this.upperCase = false,
    this.onChanged,
    this.decoration,
    this.style,
  });

  @override
  State<DictationSafeTextField> createState() => _DictationSafeTextFieldState();
}

class _DictationSafeTextFieldState extends State<DictationSafeTextField> {
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode();
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final formatters = <TextInputFormatter>[
      if (widget.upperCase) _UpperCasePreservingSelectionFormatter(),
    ];

    final effectiveDecoration = widget.decoration ??
        InputDecoration(
          labelText: widget.labelText,
          hintText: widget.hintText,
          border: const OutlineInputBorder(),
        );

    return TextField(
      controller: widget.controller,
      focusNode: _focusNode,
      maxLines: widget.maxLines,
      style: widget.style,
      decoration: effectiveDecoration,
      inputFormatters: formatters,
      onChanged: widget.onChanged,
    );
  }
}

class _UpperCasePreservingSelectionFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final upperText = newValue.text.toUpperCase();
    return TextEditingValue(
      text: upperText,
      selection: newValue.selection,
      composing: newValue.composing,
    );
  }
}
