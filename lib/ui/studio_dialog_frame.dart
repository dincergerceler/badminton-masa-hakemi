import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import '../core/ui_sound_service.dart';
import '../core/windows_voice_typing.dart';
import 'theme_cinematic_kit.dart';
import 'ui_template_shell.dart';

/// Uygulamanin tum acilir pencerelerinde ve modlarinda kullanilan
/// ortak "Broadcast Studio" koyu arduvaz-zumrut baslikli modern pencere cercevesi.
class StudioPalette {
  static const List<Color> heroGradient = <Color>[
    Color(0xFF0A1628),
    Color(0xFF102A3A),
    Color(0xFF0A1D2B),
  ];
  static const Color heroBorderAccent = Color(0xFF00ACC1);
  static const Color emeraldAction = Color(0xFF059669);
  static const Color emeraldGlow = Color(0xFF10B981);
  static const Color emeraldLight = Color(0xFF34D399);
  static const Color lightCanvas = Color(0xFFF3F6FA);
  static const Color darkCanvas = Color(0xFF0D131F);
  static const Color lightBorder = Color(0xFFDCE4EE);
  static const Color darkBorder = Color(0xFF253248);
  static const Color darkSurface = Color(0xFF151E2E);
  static const Color darkFooter = Color(0xFF0B111C);
}

class StudioDialogFrame extends StatefulWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? headerTrailing;
  final Widget body;
  final List<Widget>? actions;
  final Widget? footerLeading;
  final double maxWidth;
  final double? maxHeight;
  final bool fullViewport;
  final Color? accentColor;
  final EdgeInsetsGeometry bodyPadding;

  const StudioDialogFrame({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.headerTrailing,
    required this.body,
    this.actions,
    this.footerLeading,
    this.maxWidth = 640,
    this.maxHeight,
    this.fullViewport = false,
    this.accentColor,
    this.bodyPadding = const EdgeInsets.all(18),
  });

  @override
  State<StudioDialogFrame> createState() => _StudioDialogFrameState();
}

class _StudioDialogFrameState extends State<StudioDialogFrame> {
  @override
  void initState() {
    super.initState();
    UiSoundService.play(UiSoundEvent.dialogOpen);
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.of(context).size;
    final style = UiThemeDialogStyle.of(
      context,
      accentOverride: widget.accentColor,
    );

    final double resolvedMaxW = widget.fullViewport
        ? (screen.width - 28).clamp(840.0, 1440.0)
        : widget.maxWidth.clamp(320.0, (screen.width - 32).clamp(320.0, 1440.0));
    final double? resolvedMaxH = widget.fullViewport
        ? (screen.height - 24).clamp(560.0, 960.0)
        : (widget.maxHeight != null
            ? widget.maxHeight!.clamp(240.0, (screen.height - 36).clamp(240.0, 960.0))
            : (screen.height - 40).clamp(300.0, 920.0));

    return UiThemeDialogEntrance(
      templateId: style.templateId,
      child: Dialog(
        insetPadding: widget.fullViewport
            ? const EdgeInsets.symmetric(horizontal: 14, vertical: 12)
            : const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        backgroundColor: style.canvasColor,
        shape: style.dialogShape,
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: resolvedMaxW,
            maxHeight: resolvedMaxH ?? double.infinity,
          ),
          child: Column(
            mainAxisSize: widget.fullViewport ? MainAxisSize.max : MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Tema kimligine gore sekillenen ust baslik seridi
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: style.headerGradient,
                  ),
                  border: Border(
                    bottom: BorderSide(
                      color: style.accentColor.withOpacity(0.85),
                      width: style.borderWidth,
                    ),
                  ),
                ),
                child: Stack(
                  children: [
                    if (style.templateId != 'classic')
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: UiThemeHeaderPatternPainter(
                              templateId: style.templateId,
                              accent: style.accentColor,
                            ),
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 13, 12, 13),
                      child: Builder(
                        builder: (ctx) {
                          final activeSpec = AppUiTemplates.byId(style.templateId);
                          final isLightHdr = style.templateId == 'classic' || activeSpec.lightHeaderText;
                          final titleColor = isLightHdr
                              ? (style.templateId == 'solar_rally'
                                  ? const Color(0xFFFDF8E7)
                                  : Colors.white)
                              : activeSpec.textPrimaryColor;
                          final podBg = isLightHdr
                              ? Colors.white.withOpacity(0.14)
                              : activeSpec.primaryColor.withOpacity(0.10);
                          return Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: AppUiTemplates.iconPodDecorationFor(
                                  activeSpec,
                                  bg: podBg,
                                  border: style.accentColor.withOpacity(0.75),
                                ),
                                child: Icon(
                                  widget.icon,
                                  color: isLightHdr ? titleColor : activeSpec.primaryColor,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      widget.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: titleColor,
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: (style.templateId == 'solar_rally' || style.templateId == 'gold_podium') ? 0.55 : 0.2,
                                      ),
                                    ),
                                    if (widget.subtitle != null &&
                                        widget.subtitle!.trim().isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        widget.subtitle!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: style.subtitleColor,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              if (widget.headerTrailing != null) ...[
                                const SizedBox(width: 10),
                                widget.headerTrailing!,
                              ],
                              if (Platform.isWindows) ...[
                                const SizedBox(width: 4),
                                Focus(
                                  canRequestFocus: false,
                                  descendantsAreFocusable: false,
                                  child: IconButton(
                                    tooltip: 'Mikrofonla Sesli Yaz (Win + H)',
                                    onPressed: () => WindowsVoiceTyping.trigger(),
                                    icon: Icon(
                                      Icons.mic_rounded,
                                      color: isLightHdr
                                          ? titleColor.withOpacity(0.90)
                                          : activeSpec.primaryColor,
                                      size: 19,
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(width: 4),
                              IconButton(
                                tooltip: 'Kapat',
                                onPressed: () {
                                  UiSoundService.play(UiSoundEvent.buttonTap);
                                  Navigator.of(context).pop();
                                },
                                icon: Icon(
                                  Icons.close_rounded,
                                  color: isLightHdr
                                      ? titleColor.withOpacity(0.82)
                                      : activeSpec.textMutedColor,
                                  size: 20,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),

              // Govde
              if (widget.fullViewport)
                Expanded(
                  child: Padding(
                    padding: widget.bodyPadding,
                    child: widget.body,
                  ),
                )
              else
                Flexible(
                  child: Padding(
                    padding: widget.bodyPadding,
                    child: widget.body,
                  ),
                ),

              // Alt aksiyon dock'u
              if (widget.actions != null && widget.actions!.isNotEmpty)
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
                  decoration: BoxDecoration(
                    color: style.footerColor,
                    border: Border(
                      top: BorderSide(color: style.borderColor),
                    ),
                  ),
                  child: widget.footerLeading != null
                      ? Row(
                          children: [
                            Expanded(child: widget.footerLeading!),
                            const SizedBox(width: 12),
                            Flexible(
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                alignment: WrapAlignment.end,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: widget.actions!,
                              ),
                            ),
                          ],
                        )
                      : Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.end,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: widget.actions!,
                        ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Standart Broadcast Studio onay penceresi.
Future<bool> showStudioConfirmDialog({
  required BuildContext context,
  required IconData icon,
  required String title,
  required String message,
  String? subtitle,
  String cancelLabel = 'Vazgeç',
  String confirmLabel = 'Evet, Onayla',
  Color confirmColor = StudioPalette.emeraldAction,
  Color accentColor = StudioPalette.heroBorderAccent,
}) async {
  final res = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StudioDialogFrame(
      icon: icon,
      title: title,
      subtitle: subtitle,
      accentColor: accentColor,
      maxWidth: 480,
      body: Text(
        message,
        style: const TextStyle(fontSize: 13.5, height: 1.45),
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(cancelLabel),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: confirmColor,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.of(ctx).pop(true),
          icon: const Icon(Icons.check_rounded, size: 18),
          label: Text(
            confirmLabel,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    ),
  );
  return res == true;
}
