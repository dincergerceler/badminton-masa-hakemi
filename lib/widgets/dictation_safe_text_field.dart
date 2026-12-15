import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/tr_upper_formatter.dart';
import '../core/windows_voice_typing.dart';

/// iOS klavye ve Windows Sesle Yazma (Win+H) ile uzun cümlelerde dikte
/// kesilmesini önleyen güvenli metin kutusu yardımcısı.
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
      if (widget.upperCase) TrUpperCaseFormatter(),
    ];

    final baseDecoration = widget.decoration ??
        InputDecoration(
          labelText: widget.labelText,
          hintText: widget.hintText,
          border: const OutlineInputBorder(),
        );
    final effectiveDecoration = Platform.isWindows && baseDecoration.suffixIcon == null
        ? baseDecoration.copyWith(
            suffixIcon: WindowsVoiceMicButton(focusNode: _focusNode),
          )
        : baseDecoration;

    return TextField(
      controller: widget.controller,
      focusNode: _focusNode,
      maxLines: widget.maxLines,
      style: widget.style,
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
      textCapitalization: TextCapitalization.none,
      decoration: effectiveDecoration,
      inputFormatters: formatters,
      onChanged: widget.onChanged,
    );
  }
}
