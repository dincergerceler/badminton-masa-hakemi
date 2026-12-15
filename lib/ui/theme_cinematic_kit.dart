import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;
import 'package:flutter/material.dart';
import '../core/embedded_logos.dart';
import '../core/school_sports_mode.dart';
import '../core/ui_sound_service.dart';
import '../core/windows_voice_typing.dart';
import 'animated_category_icons.dart';
import 'live_broadcast_studio_dialog.dart';
import 'studio_dialog_frame.dart';
import 'theme.dart';
import 'theme_nav_icons.dart';
import 'ui_template_shell.dart';

/// Acilir pencerelerin sekil, baslik seridi, renk ve aksan karakterini belirler.
class UiThemeDialogStyle {
  final ShapeBorder dialogShape;
  final ShapeBorder buttonShape;
  final List<Color> headerGradient;
  final Color accentColor;
  final Color canvasColor;
  final Color footerColor;
  final Color borderColor;
  final Color primaryButtonBg;
  final Color primaryButtonFg;
  final Color subtitleColor;
  final double borderWidth;
  final String templateId;

  const UiThemeDialogStyle({
    required this.dialogShape,
    required this.buttonShape,
    required this.headerGradient,
    required this.accentColor,
    required this.canvasColor,
    required this.footerColor,
    required this.borderColor,
    required this.primaryButtonBg,
    required this.primaryButtonFg,
    required this.subtitleColor,
    required this.borderWidth,
    required this.templateId,
  });

  static UiThemeDialogStyle of(BuildContext context, {Color? accentOverride}) {
    final spec = AppUiTemplates.active;
    final id = spec.id;

    if (id == 'classic') {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      final accent = accentOverride ?? StudioPalette.heroBorderAccent;
      return UiThemeDialogStyle(
        templateId: 'classic',
        dialogShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: accent.withOpacity(0.5), width: 1.25),
        ),
        buttonShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        headerGradient: StudioPalette.heroGradient,
        accentColor: accent,
        canvasColor: isDark ? StudioPalette.darkSurface : StudioPalette.lightCanvas,
        footerColor: isDark ? StudioPalette.darkFooter : Colors.white,
        borderColor: isDark ? StudioPalette.darkBorder : StudioPalette.lightBorder,
        primaryButtonBg: StudioPalette.emeraldAction,
        primaryButtonFg: Colors.white,
        subtitleColor: const Color(0xFF93E2D8),
        borderWidth: 1.8,
      );
    }

    final accent = accentOverride ?? spec.accentColor;
    final ShapeBorder dShape;
    final Color subtitleCol;
    final double bWidth;

    switch (id) {
      case 'solar_rally': // 1) BWF World Tour Pro
        dShape = RoundedRectangleBorder(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(22),
            topRight: Radius.circular(6),
            bottomLeft: Radius.circular(6),
            bottomRight: Radius.circular(22),
          ),
          side: BorderSide(color: accent.withOpacity(0.85), width: 1.8),
        );
        subtitleCol = const Color(0xFFFDE68A);
        bWidth = 2.2;
        break;
      case 'emerald_court': // 3) Shuttlecock Carbon & Emerald
        dShape = BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: accent.withOpacity(0.85), width: 1.6),
        );
        subtitleCol = const Color(0xFF6EE7B7);
        bWidth = 2.0;
        break;
      case 'crimson_smash': // 5) Grand Slam Crimson & Gold
        dShape = RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: accent.withOpacity(0.85), width: 1.8),
        );
        subtitleCol = const Color(0xFFFDE68A);
        bWidth = 2.2;
        break;
      case 'azure_feather': // 2) Olympic Court Arena (Daylight)
        dShape = RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: spec.primaryColor.withOpacity(0.45), width: 1.6),
        );
        subtitleCol = const Color(0xFF475569);
        bWidth = 2.4;
        break;
      case 'violet_ace': // 10) Pro Arena Titanium & Amber
        dShape = RoundedRectangleBorder(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(6),
            topRight: Radius.circular(20),
            bottomLeft: Radius.circular(20),
            bottomRight: Radius.circular(6),
          ),
          side: BorderSide(color: accent.withOpacity(0.85), width: 1.6),
        );
        subtitleCol = const Color(0xFFFDE68A);
        bWidth = 2.0;
        break;
      case 'gold_podium': // 7) Classic All-England Heritage
        dShape = RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: spec.headerBorderColor.withOpacity(0.85), width: 1.8),
        );
        subtitleCol = const Color(0xFFE9D5FF);
        bWidth = 2.2;
        break;
      case 'mint_drop': // 6) Aero Court Cyan & Slate
        dShape = RoundedRectangleBorder(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
            bottomLeft: Radius.circular(8),
            bottomRight: Radius.circular(8),
          ),
          side: BorderSide(color: accent.withOpacity(0.75), width: 1.6),
        );
        subtitleCol = const Color(0xFFA5F3FC);
        bWidth = 2.0;
        break;
      case 'indigo_tempo': // 9) Midnight Shuttle Indigo
        dShape = ContinuousRectangleBorder(
          borderRadius: BorderRadius.circular(30),
          side: BorderSide(color: accent.withOpacity(0.75), width: 1.6),
        );
        subtitleCol = const Color(0xFFC7D2FE);
        bWidth = 2.0;
        break;
      case 'coral_net': // 6) Raket & File Atölyesi (Ahşap/Toprak Başlık)
        dShape = RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
          side: BorderSide(color: spec.headerBorderColor.withOpacity(0.85), width: 1.6),
        );
        subtitleCol = const Color(0xFFFEF3C7);
        bWidth = 2.0;
        break;
      case 'alpine_ice': // 8) Gündüz Şampiyonası (Beyaz/Mavi Gündüz Başlık)
      default:
        dShape = RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: spec.primaryColor.withOpacity(0.50), width: 1.6),
        );
        subtitleCol = const Color(0xFF475569);
        bWidth = 2.4;
        break;
    }

    return UiThemeDialogStyle(
      templateId: id,
      dialogShape: dShape,
      buttonShape: AppUiTemplates.buttonShapeFor(spec),
      headerGradient: spec.headerGradient,
      accentColor: accent,
      canvasColor: spec.subPanelColor,
      footerColor: spec.canvasBg,
      borderColor: spec.borderColor,
      primaryButtonBg: spec.primaryButtonBg,
      primaryButtonFg: spec.primaryButtonFg,
      subtitleColor: subtitleCol,
      borderWidth: bWidth,
    );
  }
}

/// Acilir pencere giris animasyonu — her 10 temada tamamen farkli acilis hareketi.
class UiThemeDialogEntrance extends StatefulWidget {
  final String templateId;
  final Widget child;

  const UiThemeDialogEntrance({
    super.key,
    required this.templateId,
    required this.child,
  });

  @override
  State<UiThemeDialogEntrance> createState() => _UiThemeDialogEntranceState();
}

class _UiThemeDialogEntranceState extends State<UiThemeDialogEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: Duration(
        milliseconds: widget.templateId == 'classic' ? 180 : 285,
      ),
    )..forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      child: widget.child,
      builder: (ctx, child) {
        final v = _ctrl.value;
        switch (widget.templateId) {
          case 'solar_rally':
            final t = Curves.easeOutQuart.transform(v);
            return Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(lerpDouble(28, 0, t)!, lerpDouble(-18, 0, t)!),
                child: Transform.scale(scale: lerpDouble(0.93, 1.0, t)!, child: child),
              ),
            );
          case 'emerald_court':
            final t = Curves.easeOutExpo.transform(v);
            return Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform.scale(
                scaleX: lerpDouble(0.84, 1.0, t)!,
                scaleY: lerpDouble(0.95, 1.0, t)!,
                child: child,
              ),
            );
          case 'crimson_smash':
            final t = Curves.easeOutBack.transform(v);
            return Opacity(
              opacity: v.clamp(0.0, 1.0),
              child: Transform.scale(scale: lerpDouble(0.87, 1.0, t)!, child: child),
            );
          case 'azure_feather':
            final t = Curves.easeOutCubic.transform(v);
            return Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, lerpDouble(28, 0, t)!),
                child: child,
              ),
            );
          case 'violet_ace':
            final t = Curves.easeOutQuart.transform(v);
            final yaw = (1.0 - t) * -0.18;
            return Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0012)
                  ..rotateY(yaw)
                  ..scale(lerpDouble(0.92, 1.0, t)!),
                child: child,
              ),
            );
          case 'gold_podium':
            final t = Curves.easeOutQuart.transform(v);
            final tilt = (1.0 - t) * 0.16;
            return Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0012)
                  ..rotateX(tilt)
                  ..scale(lerpDouble(0.93, 1.0, t)!),
                child: child,
              ),
            );
          case 'mint_drop':
            final t = Curves.easeOutBack.transform(v);
            return Opacity(
              opacity: v.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, lerpDouble(-24, 0, t)!),
                child: child,
              ),
            );
          case 'indigo_tempo':
            final t = Curves.easeOutExpo.transform(v);
            return Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(lerpDouble(-34, 0, t)!, 0),
                child: child,
              ),
            );
          case 'coral_net':
            final t = Curves.easeOutCubic.transform(v);
            final arcY = -math.sin(t * math.pi) * 12;
            return Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(lerpDouble(-18, 0, t)!, arcY + lerpDouble(18, 0, t)!),
                child: Transform.scale(scale: lerpDouble(0.94, 1.0, t)!, child: child),
              ),
            );
          case 'alpine_ice':
            final t = Curves.easeOutQuart.transform(v);
            return Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform.rotate(
                angle: (1.0 - t) * -0.025,
                child: Transform.scale(scale: lerpDouble(0.90, 1.0, t)!, child: child),
              ),
            );
          case 'classic':
          default:
            final t = Curves.easeOutCubic.transform(v);
            return Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform.scale(scale: lerpDouble(0.96, 1.0, t)!, child: child),
            );
        }
      },
    );
  }
}

/// Ust banner, sayfa basliklari ve acilir pencere basliklari icin
/// 10 temada tamamen farkli badmintona ozgu arka plan deseni.
class UiThemeHeaderPatternPainter extends CustomPainter {
  final String templateId;
  final Color accent;

  UiThemeHeaderPatternPainter({
    required this.templateId,
    required this.accent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    switch (templateId) {
      case 'solar_rally':
        final wave1 = Path()
          ..moveTo(0, h * 0.72)
          ..quadraticBezierTo(w * 0.38, -h * 0.15, w * 0.82, h * 0.78);
        canvas.drawPath(
          wave1,
          Paint()
            ..color = Colors.white.withOpacity(0.18)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );
        _drawMiniShuttle(canvas, Offset(w * 0.83, h * 0.46), h * 0.38, 0.42, Colors.white.withOpacity(0.24));
        break;

      case 'emerald_court':
        final lineP = Paint()
          ..color = accent.withOpacity(0.22)
          ..strokeWidth = 1.1;
        for (double x = 0; x < w; x += 52) {
          canvas.drawLine(Offset(x, 0), Offset(x - 18, h), lineP);
        }
        canvas.drawLine(Offset(0, h * 0.50), Offset(w, h * 0.50), lineP);
        _drawMiniShuttle(canvas, Offset(w * 0.88, h * 0.50), h * 0.38, -0.35, accent.withOpacity(0.30));
        break;

      case 'crimson_smash':
        final beam = Path()
          ..moveTo(w * 0.58, 0)
          ..lineTo(w * 0.88, 0)
          ..lineTo(w * 0.70, h)
          ..lineTo(w * 0.40, h)
          ..close();
        canvas.drawPath(beam, Paint()..color = accent.withOpacity(0.14));
        canvas.drawArc(
          Rect.fromLTWH(w * 0.44, -h * 0.28, w * 0.48, h * 1.6),
          0.1,
          math.pi * 0.55,
          false,
          Paint()
            ..color = Colors.white.withOpacity(0.16)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );
        _drawMiniShuttle(canvas, Offset(w * 0.90, h * 0.45), h * 0.36, 0.38, accent.withOpacity(0.28));
        break;

      case 'azure_feather':
        for (int i = 0; i < 3; i++) {
          final p = Path()
            ..moveTo(0, h * (0.28 + i * 0.22))
            ..cubicTo(w * 0.30, h * (0.05 + i * 0.16), w * 0.65, h * (0.85 - i * 0.14), w, h * (0.35 + i * 0.15));
          canvas.drawPath(
            p,
            Paint()
              ..color = Colors.white.withOpacity(0.14 - i * 0.03)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.6,
          );
        }
        _drawMiniShuttle(canvas, Offset(w * 0.78, h * 0.46), h * 0.36, -0.52, Colors.white.withOpacity(0.22));
        break;

      case 'violet_ace': // Pro Arena Titanium & Amber: teknik hakem masasi cizgileri + skor tikleri
        final tickP = Paint()
          ..color = accent.withOpacity(0.24)
          ..strokeWidth = 1.3;
        for (double x = w * 0.56; x < w - 16; x += 14) {
          canvas.drawLine(Offset(x, h * 0.14), Offset(x, h * 0.30), tickP);
        }
        canvas.drawLine(
          Offset(w * 0.52, h * 0.84),
          Offset(w - 14, h * 0.84),
          Paint()
            ..color = accent.withOpacity(0.28)
            ..strokeWidth = 1.5,
        );
        _drawMiniShuttle(canvas, Offset(w * 0.88, h * 0.52), h * 0.34, 0.25, Colors.white.withOpacity(0.22));
        break;

      case 'gold_podium': // Classic All-England Heritage: ince kort file orgusu + miras cizgisi
        final mesh = Paint()
          ..color = const Color(0xFFE9D5FF).withOpacity(0.14)
          ..strokeWidth = 0.85;
        for (double x = -h; x < w + h; x += 26) {
          canvas.drawLine(Offset(x, 0), Offset(x + h, h), mesh);
          canvas.drawLine(Offset(x + h, 0), Offset(x, h), mesh);
        }
        canvas.drawLine(
          Offset(0, h - 4),
          Offset(w, h - 4),
          Paint()
            ..color = const Color(0xFFD8B4FE).withOpacity(0.36)
            ..strokeWidth = 1.2,
        );
        break;

      case 'mint_drop': // Aero Court Cyan & Slate: egimli kort cizgisi + aerodinamik file dalgasi
        final slant = Path()
          ..moveTo(w * 0.58, 0)
          ..lineTo(w, 0)
          ..lineTo(w, h)
          ..lineTo(w * 0.46, h)
          ..close();
        canvas.drawPath(slant, Paint()..color = accent.withOpacity(0.10));
        final net = Path();
        for (double x = 0; x <= w; x += 14) {
          final y = h * 0.58 + math.sin(x / 30) * (h * 0.12);
          if (x == 0) {
            net.moveTo(x, y);
          } else {
            net.lineTo(x, y);
          }
        }
        canvas.drawPath(
          net,
          Paint()
            ..color = Colors.white.withOpacity(0.20)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );
        _drawMiniShuttle(canvas, Offset(w * 0.86, h * 0.46), h * 0.32, 0.45, Colors.white.withOpacity(0.24));
        break;

      case 'indigo_tempo': // Midnight Shuttle Indigo: gece salonu kort servis cizgileri
        final sp = Paint()
          ..color = accent.withOpacity(0.20)
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round;
        for (int i = 0; i < 4; i++) {
          final y = h * (0.20 + i * 0.20);
          canvas.drawLine(Offset(w * 0.56, y), Offset(w * 0.94, y), sp);
        }
        _drawMiniShuttle(canvas, Offset(w * 0.88, h * 0.48), h * 0.36, 0.95, Colors.white.withOpacity(0.22));
        break;

      case 'coral_net': // Daylight Tournament Crisp: acik zemin kobalt kort cizgileri + turuncu lob
        final courtLine = Paint()
          ..color = const Color(0xFF1D4ED8).withOpacity(0.10)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4;
        canvas.drawRect(Rect.fromLTWH(w * 0.64, h * 0.14, w * 0.32, h * 0.72), courtLine);
        canvas.drawLine(Offset(w * 0.80, h * 0.14), Offset(w * 0.80, h * 0.86), courtLine);
        final arc = Path()
          ..moveTo(w * 0.40, h * 0.88)
          ..quadraticBezierTo(w * 0.68, h * 0.04, w * 0.94, h * 0.82);
        canvas.drawPath(
          arc,
          Paint()
            ..color = accent.withOpacity(0.22)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8,
        );
        _drawMiniShuttle(canvas, Offset(w * 0.76, h * 0.38), h * 0.34, 0.35, accent.withOpacity(0.28));
        break;

      case 'alpine_ice': // Nordic Badminton Minimal: temiz Iskandinav mimari kort cizgileri
        final minP = Paint()
          ..color = Colors.white.withOpacity(0.16)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.05;
        canvas.drawRect(Rect.fromLTWH(w * 0.62, h * 0.16, w * 0.34, h * 0.68), minP);
        canvas.drawLine(Offset(w * 0.62, h * 0.50), Offset(w * 0.96, h * 0.50), minP);
        canvas.drawLine(Offset(w * 0.79, h * 0.16), Offset(w * 0.79, h * 0.84), minP);
        _drawMiniShuttle(canvas, Offset(w * 0.89, h * 0.48), h * 0.34, -0.25, accent.withOpacity(0.32));
        break;
    }
  }

  @override
  bool shouldRepaint(covariant UiThemeHeaderPatternPainter oldDelegate) =>
      oldDelegate.templateId != templateId || oldDelegate.accent != accent;
}

void _drawMiniShuttle(
  Canvas canvas,
  Offset center,
  double radius,
  double angle,
  Color color,
) {
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.rotate(angle);
  final p = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.35
    ..strokeCap = StrokeCap.round;

  canvas.drawArc(
    Rect.fromCenter(center: Offset(0, radius * 0.45), width: radius * 0.56, height: radius * 0.44),
    0,
    math.pi,
    false,
    p,
  );
  final skirt = Path()
    ..moveTo(-radius * 0.28, radius * 0.42)
    ..lineTo(-radius * 0.54, -radius * 0.55)
    ..lineTo(radius * 0.54, -radius * 0.55)
    ..lineTo(radius * 0.28, radius * 0.42)
    ..close();
  canvas.drawPath(skirt, p);
  canvas.drawLine(Offset(0, -radius * 0.55), Offset(0, radius * 0.42), p);
  canvas.drawLine(Offset(-radius * 0.40, 0), Offset(radius * 0.40, 0), p);
  canvas.restore();
}

void _drawStylizedRacket(
  Canvas canvas,
  Offset center,
  double size,
  double angle,
  Color color,
) {
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.rotate(angle);
  final p = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.0;
  canvas.drawOval(
    Rect.fromCenter(center: Offset(0, -size * 0.25), width: size * 0.65, height: size * 0.82),
    p,
  );
  canvas.drawLine(Offset(0, size * 0.16), Offset(0, size * 0.68), p);
  canvas.restore();
}

/// Her 10 ozel temada sekmelerin arkasinda suzulen, hafif ve akici badminton atmosferik arka plani.
class UiThemeAtmosphericCanvas extends StatefulWidget {
  final UiTemplateSpec spec;
  final Widget child;

  const UiThemeAtmosphericCanvas({
    super.key,
    required this.spec,
    required this.child,
  });

  @override
  State<UiThemeAtmosphericCanvas> createState() => _UiThemeAtmosphericCanvasState();
}

class _UiThemeAtmosphericCanvasState extends State<UiThemeAtmosphericCanvas>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  bool get _shouldAnimate {
    if (widget.spec.id == 'classic') return false;
    try {
      if (Platform.environment.containsKey('FLUTTER_TEST')) return false;
    } catch (_) {}
    return true;
  }

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    );
    if (_shouldAnimate) {
      _ctrl.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant UiThemeAtmosphericCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_shouldAnimate && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (!_shouldAnimate && _ctrl.isAnimating) {
      _ctrl.stop();
      _ctrl.value = 0.25;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.spec.id == 'classic') return widget.child;
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _ctrl,
                builder: (_, __) => CustomPaint(
                  painter: _AtmosphericBadmintonPainter(
                    templateId: widget.spec.id,
                    primary: widget.spec.primaryColor,
                    accent: widget.spec.accentColor,
                    phase: _ctrl.value,
                  ),
                ),
              ),
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _AtmosphericBadmintonPainter extends CustomPainter {
  final String templateId;
  final Color primary;
  final Color accent;
  final double phase;

  _AtmosphericBadmintonPainter({
    required this.templateId,
    required this.primary,
    required this.accent,
    required this.phase,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final drift = math.sin(phase * 2 * math.pi);
    final shuttleProgress = (phase + 0.15) % 1.0;

    switch (templateId) {
      case 'solar_rally':
        // 1) Kort Çizgisi Klasik: Saha yesili badminton kort cizgileri + suzulen tuytop
        final courtP = Paint()
          ..color = primary.withOpacity(0.085)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5;
        final courtR = Rect.fromLTWH(w * 0.54, h * 0.44, w * 0.40, h * 0.46);
        canvas.drawRect(courtR, courtP);
        canvas.drawLine(Offset(courtR.left, courtR.center.dy), Offset(courtR.right, courtR.center.dy), courtP);
        canvas.drawLine(Offset(courtR.center.dx, courtR.top), Offset(courtR.center.dx, courtR.bottom), courtP);
        final rallyArc = Path()
          ..moveTo(w * 0.06, h * 0.80)
          ..quadraticBezierTo(w * 0.48, h * (0.18 + drift * 0.04), w * 0.94, h * 0.74);
        canvas.drawPath(
          rallyArc,
          Paint()
            ..color = accent.withOpacity(0.11)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8,
        );
        final ping = phase < 0.5 ? phase * 2 : (1.0 - phase) * 2;
        final sx = lerpDouble(w * 0.08, w * 0.92, ping)!;
        final sy = lerpDouble(h * 0.78, h * 0.72, ping)! - math.sin(ping * math.pi) * (h * 0.34);
        _drawMiniShuttle(canvas, Offset(sx, sy), 21, phase < 0.5 ? 0.42 : -0.42, primary.withOpacity(0.16));
        break;

      case 'azure_feather':
        // 2) Tüytop Uçuşu: Agir cekim suzulerek inen 6 zarif tuytop tanesi
        for (int i = 0; i < 6; i++) {
          final p = (phase + i * 0.165) % 1.0;
          final fx = w * (0.10 + i * 0.16) + math.sin(p * 2 * math.pi + i) * 22;
          final fy = h * (0.06 + p * 0.88);
          _drawMiniShuttle(
            canvas,
            Offset(fx, fy),
            16.0 + (i % 3) * 3.5,
            0.22 + math.cos(p * 2 * math.pi) * 0.18,
            (i.isEven ? primary : accent).withOpacity(0.13),
          );
        }
        break;

      case 'emerald_court':
        // 3) Hakem Masası Pro: Hafif dalgalanan kort file orgusu + file ustu tuytop
        final netBandY = h * 0.72;
        final netP = Paint()
          ..color = primary.withOpacity(0.11)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1;
        for (int row = 0; row < 4; row++) {
          final path = Path();
          for (double x = 0; x <= w; x += 24) {
            final y = netBandY + row * 18 + math.sin((x / 110) + phase * 2 * math.pi + row * 0.4) * 5;
            if (x == 0) {
              path.moveTo(x, y);
            } else {
              path.lineTo(x, y);
            }
          }
          canvas.drawPath(path, netP);
        }
        for (double x = 20; x < w; x += 48) {
          canvas.drawLine(Offset(x, netBandY - 4), Offset(x, netBandY + 62), netP);
        }
        final sx = lerpDouble(w * 0.10, w * 0.90, shuttleProgress)!;
        final sy = netBandY - 34 - math.sin(shuttleProgress * math.pi) * 42;
        _drawMiniShuttle(canvas, Offset(sx, sy), 21, -0.35 + shuttleProgress * 0.7, accent.withOpacity(0.18));
        break;

      case 'gold_podium':
        // 4) Turnuva Kürsüsü: Kort ufuk cizgileri + yumusak altin isik gecisi + tuytop
        final sweepX = lerpDouble(-w * 0.2, w * 1.2, phase)!;
        canvas.drawCircle(
          Offset(sweepX, h * 0.22),
          180,
          Paint()
            ..shader = RadialGradient(
              colors: [accent.withOpacity(0.11), Colors.transparent],
            ).createShader(Rect.fromCircle(center: Offset(sweepX, h * 0.22), radius: 180)),
        );
        final lineP = Paint()
          ..color = primary.withOpacity(0.065)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3;
        canvas.drawLine(Offset(w * 0.08, h * 0.84), Offset(w * 0.92, h * 0.84), lineP);
        canvas.drawLine(Offset(w * 0.16, h * 0.78), Offset(w * 0.84, h * 0.78), lineP);
        _drawMiniShuttle(canvas, Offset(w * 0.86, h * 0.24 + drift * 12), 21, -0.25, accent.withOpacity(0.18));
        break;

      case 'mint_drop':
        // 5) Kort Kenarı Hızlı: Kort cizgisi su dalgasi/isik gecisi + hizli alcak tuytop
        final wave = Path();
        for (double x = 0; x <= w; x += 18) {
          final y = h * 0.82 + math.sin((x / 85) + phase * 2 * math.pi) * 11;
          if (x == 0) {
            wave.moveTo(x, y);
          } else {
            wave.lineTo(x, y);
          }
        }
        canvas.drawPath(
          wave,
          Paint()
            ..color = primary.withOpacity(0.12)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );
        final sheenX = lerpDouble(0, w, phase)!;
        canvas.drawLine(
          Offset(sheenX - 90, h * 0.22),
          Offset(sheenX + 90, h * 0.22),
          Paint()
            ..color = primary.withOpacity(0.09)
            ..strokeWidth = 2.2
            ..strokeCap = StrokeCap.round,
        );
        final sx = lerpDouble(w * 0.08, w * 0.92, shuttleProgress)!;
        _drawMiniShuttle(canvas, Offset(sx, h * 0.76 - math.sin(shuttleProgress * math.pi) * 28), 20, 1.15, primary.withOpacity(0.15));
        break;

      case 'coral_net':
        // 6) Raket & File Atölyesi: Capraz raket siluetleri + dokuma file orgusu
        final meshP = Paint()
          ..color = primary.withOpacity(0.06)
          ..strokeWidth = 0.95;
        for (double x = -h; x < w + h; x += 64) {
          canvas.drawLine(Offset(x, h * 0.55), Offset(x + h * 0.45, h), meshP);
          canvas.drawLine(Offset(x + h * 0.45, h * 0.55), Offset(x, h), meshP);
        }
        _drawStylizedRacket(canvas, Offset(w * 0.86, h * 0.76 + drift * 7), 56, -0.52 + drift * 0.06, primary.withOpacity(0.10));
        _drawStylizedRacket(canvas, Offset(w * 0.78, h * 0.78 - drift * 7), 50, 0.45 - drift * 0.06, accent.withOpacity(0.10));
        _drawMiniShuttle(canvas, Offset(w * 0.82, h * 0.60 + drift * 10), 19, 0.15, primary.withOpacity(0.15));
        break;

      case 'indigo_tempo':
        // 7) Gece Salonu Sessiz: Yumusak hareketli gece isik huzmesi + sakin tuytop izi
        canvas.drawCircle(
          Offset(w * 0.82 + drift * 22, h * 0.18),
          170,
          Paint()
            ..shader = RadialGradient(
              colors: [primary.withOpacity(0.11), Colors.transparent],
            ).createShader(Rect.fromCircle(center: Offset(w * 0.82, h * 0.18), radius: 170)),
        );
        final arc = Path()
          ..moveTo(w * 0.08, h * 0.76)
          ..quadraticBezierTo(w * 0.50, h * (0.28 + drift * 0.04), w * 0.92, h * 0.72);
        canvas.drawPath(
          arc,
          Paint()
            ..color = accent.withOpacity(0.10)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );
        final sx = lerpDouble(w * 0.08, w * 0.92, shuttleProgress)!;
        final sy = h * 0.74 - math.sin(shuttleProgress * math.pi) * (h * 0.28);
        _drawMiniShuttle(canvas, Offset(sx, sy), 20, -0.35 + shuttleProgress * 0.7, accent.withOpacity(0.16));
        break;

      case 'alpine_ice':
        // 8) Gündüz Şampiyonası: Temiz gunduz kort servis kutulari + mavi tuytop yayi
        final cPaint = Paint()
          ..color = primary.withOpacity(0.065)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3;
        final box = Rect.fromLTWH(w * 0.58, h * 0.52, w * 0.36, h * 0.38);
        canvas.drawRect(box, cPaint);
        canvas.drawLine(Offset(box.center.dx, box.top), Offset(box.center.dx, box.bottom), cPaint);
        canvas.drawLine(Offset(box.left, box.top + box.height * 0.30), Offset(box.right, box.top + box.height * 0.30), cPaint);
        final sx = lerpDouble(w * 0.14, w * 0.88, shuttleProgress)!;
        final sy = h * 0.30 - math.sin(shuttleProgress * math.pi) * (h * 0.12);
        _drawMiniShuttle(canvas, Offset(sx, sy), 20, -0.3 + shuttleProgress * 0.6, accent.withOpacity(0.14));
        break;

      case 'violet_ace':
        // 9) Kulüp & Antrenör: Antrenman kortu taktik servis bolgeleri + suzulen tuytop
        final tacP = Paint()
          ..color = primary.withOpacity(0.075)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3;
        final tacR = Rect.fromLTWH(w * 0.08, h * 0.56, w * 0.34, h * 0.34);
        canvas.drawRect(tacR, tacP);
        canvas.drawLine(Offset(tacR.left, tacR.center.dy), Offset(tacR.right, tacR.center.dy), tacP);
        canvas.drawLine(Offset(tacR.center.dx, tacR.top), Offset(tacR.center.dx, tacR.bottom), tacP);
        canvas.drawCircle(
          Offset(tacR.center.dx, tacR.center.dy),
          14 + drift * 4,
          Paint()
            ..color = primary.withOpacity(0.11)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4,
        );
        _drawMiniShuttle(canvas, Offset(w * 0.84, h * 0.24 + drift * 12), 20, 0.35, primary.withOpacity(0.13));
        break;

      case 'crimson_smash':
        // 10) Final Kortu: Final salonu yumusak projektor + capraz raket + tuytop
        canvas.drawCircle(
          Offset(w * 0.88 + drift * 16, h * 0.14),
          math.min(w, h) * 0.28,
          Paint()
            ..shader = RadialGradient(colors: [accent.withOpacity(0.10), Colors.transparent]).createShader(
              Rect.fromCircle(center: Offset(w * 0.88, h * 0.14), radius: math.min(w, h) * 0.30),
            ),
        );
        _drawStylizedRacket(canvas, Offset(w * 0.88, h * 0.80 + drift * 8), 54, -0.45, primary.withOpacity(0.09));
        _drawMiniShuttle(canvas, Offset(w * 0.78, h * 0.72 - drift * 10), 22, -0.35, accent.withOpacity(0.15));
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _AtmosphericBadmintonPainter oldDelegate) =>
      oldDelegate.templateId != templateId ||
      oldDelegate.phase != phase ||
      oldDelegate.primary != primary;
}

/// Her 10 ozel temaya ozgu farkli sekme gecis animasyonu.
class UiThemeTabTransition extends StatelessWidget {
  final UiTemplateSpec spec;
  final int navIndex;
  final Widget child;

  const UiThemeTabTransition({
    super.key,
    required this.spec,
    required this.navIndex,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (spec.id == 'classic') return child;
    return AnimatedSwitcher(
      duration: Duration(
        milliseconds: (spec.id == 'azure_feather' || spec.id == 'gold_podium') ? 290 : 225,
      ),
      switchInCurve: (spec.id == 'crimson_smash' || spec.id == 'mint_drop')
          ? Curves.easeOutBack
          : Curves.easeOutCubic,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (childWidget, anim) {
        switch (spec.id) {
          case 'solar_rally':
            return FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween<Offset>(begin: const Offset(-0.025, 0.02), end: Offset.zero).animate(anim),
                child: childWidget,
              ),
            );
          case 'emerald_court':
            return FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween<Offset>(begin: const Offset(0.03, 0), end: Offset.zero).animate(anim),
                child: childWidget,
              ),
            );
          case 'crimson_smash':
            return FadeTransition(
              opacity: anim,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.96, end: 1.0).animate(anim),
                child: childWidget,
              ),
            );
          case 'azure_feather':
            return FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween<Offset>(begin: const Offset(0, 0.04), end: Offset.zero).animate(anim),
                child: childWidget,
              ),
            );
          case 'violet_ace':
            return FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween<Offset>(begin: const Offset(0.025, -0.02), end: Offset.zero).animate(anim),
                child: childWidget,
              ),
            );
          case 'gold_podium':
            return FadeTransition(
              opacity: anim,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.985, end: 1.0).animate(anim),
                child: childWidget,
              ),
            );
          case 'mint_drop':
            return FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween<Offset>(begin: const Offset(0, -0.035), end: Offset.zero).animate(anim),
                child: childWidget,
              ),
            );
          case 'indigo_tempo':
            return FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween<Offset>(begin: const Offset(-0.035, 0), end: Offset.zero).animate(anim),
                child: childWidget,
              ),
            );
          case 'coral_net':
            return FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween<Offset>(begin: const Offset(0.02, 0.03), end: Offset.zero).animate(anim),
                child: childWidget,
              ),
            );
          case 'alpine_ice':
            return FadeTransition(
              opacity: anim,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.97, end: 1.0).animate(anim),
                child: childWidget,
              ),
            );
          default:
            return childWidget;
        }
      },
      child: KeyedSubtree(
        key: ValueKey('tab_${spec.id}_$navIndex'),
        child: child,
      ),
    );
  }
}

/// Her sayfanin (Turnuva, Sporcular, Maclar, Puan/Eleme, Hakemler) ust kisminda
/// gorunen, 10 temada sekli, kenar vurgusu ve ikonu tamamen degisen badminton kahraman seridi.
/// Tema/arayuz ismi yazmaz.
class UiThemePageBanner extends StatelessWidget {
  final UiTemplateSpec spec;
  final IconData icon;
  final String title;
  final String subtitle;
  final List<Widget> trailing;

  const UiThemePageBanner({
    super.key,
    required this.spec,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing = const [],
  });

  @override
  Widget build(BuildContext context) {
    if (spec.id == 'classic') return const SizedBox.shrink();

    final bool leftBar = spec.id == 'crimson_smash' || spec.id == 'indigo_tempo';
    final bool topBar = spec.id == 'emerald_court' || spec.id == 'gold_podium';
    final bool rightBar = spec.id == 'violet_ace' || spec.id == 'alpine_ice';
    final bool bottomBar = spec.id == 'mint_drop' || spec.id == 'coral_net';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: ShapeDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [spec.surfaceColor, spec.softTintBg.withOpacity(0.55)],
        ),
        shape: AppUiTemplates.cardShapeFor(
          spec,
          borderOverride: spec.primaryColor.withOpacity(0.35),
          widthOverride: 1.3,
        ),
        shadows: [
          BoxShadow(
            color: spec.primaryColor.withOpacity(0.08),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: UiThemeHeaderPatternPainter(
                  templateId: spec.id,
                  accent: spec.primaryColor,
                ),
              ),
            ),
          ),
          if (leftBar)
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 5,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [spec.primaryColor, spec.accentColor],
                  ),
                ),
              ),
            ),
          if (rightBar)
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              width: 5,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [spec.accentColor, spec.primaryColor],
                  ),
                ),
              ),
            ),
          if (topBar)
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 4,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [spec.primaryColor, spec.accentColor]),
                ),
              ),
            ),
          if (bottomBar)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 4,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [spec.accentColor, spec.primaryColor]),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: AppUiTemplates.iconPodDecorationFor(
                    spec,
                    bg: spec.primaryColor.withOpacity(0.14),
                    border: spec.primaryColor.withOpacity(0.55),
                  ),
                  child: Icon(icon, size: 21, color: spec.primaryColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.2,
                          color: spec.textPrimaryColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: spec.textMutedColor,
                        ),
                      ),
                    ],
                  ),
                ),
                if (trailing.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: trailing,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 10 ozel temada kartlarin dis cerceve & ic yuzeyini sekillendiren yardimci kap.
class UiThemeSurfaceCard extends StatelessWidget {
  final UiTemplateSpec spec;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color? borderColorOverride;

  const UiThemeSurfaceCard({
    super.key,
    required this.spec,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.margin = EdgeInsets.zero,
    this.borderColorOverride,
  });

  @override
  Widget build(BuildContext context) {
    if (spec.id == 'classic') {
      return Card(
        margin: margin,
        child: Padding(padding: padding, child: child),
      );
    }
    return Container(
      margin: margin,
      child: Material(
        color: spec.surfaceColor,
        shape: AppUiTemplates.cardShapeFor(
          spec,
          borderOverride: borderColorOverride ?? spec.borderColor,
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// 10 ozel arayuzun birbirinden tamamen farkli ust banner + logolar + mod + kategori cubugu.
/// Uygulama uzerinde hicbir tema/arayuz ismi yazmaz.
class UiThemeTopHeaderBar extends StatelessWidget implements PreferredSizeWidget {
  final UiTemplateSpec spec;
  final TournamentMode mode;
  final ValueChanged<TournamentMode> onModeChanged;
  final String currentCategory;
  final String subtitleText;
  final List<String> activeCategories;
  final ValueChanged<String> onSelectCategory;
  final String currentUiTemplateId;
  final String currentThemeId;
  final ValueChanged<String> onSelectUiTemplate;
  final ValueChanged<String> onSelectTheme;
  final bool isFullscreen;
  final VoidCallback onToggleFullscreen;
  final VoidCallback onRequestExit;
  final VoidCallback? onOpenLiveBroadcast;
  final double height;

  const UiThemeTopHeaderBar({
    super.key,
    required this.spec,
    required this.mode,
    required this.onModeChanged,
    required this.currentCategory,
    required this.subtitleText,
    required this.activeCategories,
    required this.onSelectCategory,
    required this.currentUiTemplateId,
    required this.currentThemeId,
    required this.onSelectUiTemplate,
    required this.onSelectTheme,
    required this.isFullscreen,
    required this.onToggleFullscreen,
    required this.onRequestExit,
    this.onOpenLiveBroadcast,
    this.height = 68,
  });

  @override
  Size get preferredSize => Size.fromHeight(height);

  Color get _headerFg => spec.lightHeaderText
      ? (spec.id == 'solar_rally' ? const Color(0xFFFDF8E7) : Colors.white)
      : spec.textPrimaryColor;

  Color get _headerSubFg => spec.lightHeaderText
      ? Colors.white.withOpacity(0.84)
      : spec.textMutedColor;

  Color get _headerPillBg => spec.lightHeaderText
      ? Colors.white.withOpacity(0.14)
      : spec.primaryColor.withOpacity(0.08);

  Color get _headerPillBorder => spec.lightHeaderText
      ? Colors.white.withOpacity(0.42)
      : spec.primaryColor.withOpacity(0.32);

  bool get _isFloatingBar =>
      spec.id == 'alpine_ice' || spec.id == 'indigo_tempo';

  bool get _isScoreboardSegmented =>
      spec.id == 'crimson_smash' ||
      spec.id == 'gold_podium' ||
      spec.id == 'violet_ace';

  Widget _scoreboardDivider() {
    if (!_isScoreboardSegmented) return const SizedBox(width: 8);
    return Container(
      width: 1.2,
      height: 30,
      margin: const EdgeInsets.symmetric(horizontal: 9),
      color: spec.headerBorderColor.withOpacity(0.42),
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final veryCompact = w < 700;
    final compact = w < 1040;
    final double logoH = veryCompact ? 26 : (compact ? 32 : 38);

    final innerBar = Container(
      height: _isFloatingBar ? height - 8 : height,
      margin: _isFloatingBar
          ? const EdgeInsets.fromLTRB(10, 5, 10, 3)
          : EdgeInsets.zero,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: spec.headerGradient,
        ),
        borderRadius: _isFloatingBar ? BorderRadius.circular(16) : null,
        border: _isFloatingBar
            ? Border.all(
                color: spec.headerBorderColor.withOpacity(0.65),
                width: 1.4,
              )
            : Border(
                bottom: BorderSide(
                  color: spec.headerBorderColor.withOpacity(0.92),
                  width: !spec.lightHeaderText ? 3.0 : (spec.id == 'solar_rally' ? 2.4 : 1.8),
                ),
              ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(spec.lightHeaderText ? 0.22 : 0.08),
            blurRadius: _isFloatingBar ? 16 : 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: _isFloatingBar ? Clip.antiAlias : Clip.none,
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: UiThemeHeaderPatternPainter(
                  templateId: spec.id,
                  accent: spec.accentColor,
                ),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: veryCompact ? 8 : 14),
              child: Row(
                children: [
                  // 1) Sol Bolum: Temaya Ozgu Logo Kartelasi + Resmi Baslik (Tema ismi yok)
                  if (!veryCompact) _buildThemedLogoPod(logoH),
                  if (!veryCompact) _scoreboardDivider(),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (spec.id == 'solar_rally' && !veryCompact)
                              Container(
                                width: 7,
                                height: 7,
                                margin: const EdgeInsets.only(right: 7),
                                decoration: const BoxDecoration(
                                  color: Color(0xFF10B981),
                                  shape: BoxShape.circle,
                                ),
                              ),
                            Flexible(
                              child: Text(
                                'Badminton Masa Hakemi',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: veryCompact ? 13.5 : (compact ? 15 : 16.5),
                                  letterSpacing: (spec.id == 'solar_rally' || spec.id == 'gold_podium') ? 0.6 : 0.15,
                                  color: _headerFg,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          subtitleText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: veryCompact ? 10 : 11.2,
                            fontWeight: FontWeight.w600,
                            color: _headerSubFg,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _scoreboardDivider(),

                  // 2) Resmi Mod Logosu + Mod Degistirici (Il / Okul / ANALIG)
                  if (mode == TournamentMode.okulSporlari && !veryCompact)
                    _buildSecondaryOfficialLogo(kOkulSporlariLogoBytes, logoH),
                  if (mode == TournamentMode.anadoluYildizlarLigi && !veryCompact)
                    _buildSecondaryOfficialLogo(kAnaligLogoBytes, logoH),
                  _buildModeSelector(context, veryCompact: veryCompact),
                  SizedBox(width: veryCompact ? 4 : 7),

                  // 3) Kategori Degistirici (Tekler / Ciftler / Karisik / Takim)
                  _buildCategorySelector(context, veryCompact: veryCompact),
                  _isScoreboardSegmented && !veryCompact
                      ? _scoreboardDivider()
                      : SizedBox(width: veryCompact ? 4 : 7),

                  // 4) Canli Yayin, Tema Studyosu, Hizli Tema Sec, Ses, Tam Ekran, Cikis
                  _buildActionButtons(context, veryCompact: veryCompact, compact: compact),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    return Material(
      color: _isFloatingBar ? spec.canvasBg : Colors.transparent,
      child: innerBar,
    );
  }

  Widget _buildThemedLogoPod(double logoH) {
    final shape = _logoPodShape();
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: (spec.id == 'azure_feather' || spec.id == 'mint_drop') ? 11 : 8,
        vertical: 4,
      ),
      decoration: ShapeDecoration(
        color: spec.id == 'gold_podium' ? const Color(0xFFFFFDF7) : Colors.white,
        shape: shape,
        shadows: [
          BoxShadow(
            color: spec.headerBorderColor.withOpacity(0.28),
            blurRadius: 8,
          ),
        ],
      ),
      child: _officialLogosRow(
        (spec.id == 'azure_feather' || spec.id == 'mint_drop') ? logoH * 0.92 : logoH,
      ),
    );
  }

  ShapeBorder _logoPodShape() {
    switch (spec.id) {
      case 'solar_rally':
        return RoundedRectangleBorder(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(14),
            topRight: Radius.circular(4),
            bottomLeft: Radius.circular(4),
            bottomRight: Radius.circular(14),
          ),
          side: BorderSide(color: spec.accentColor, width: 1.5),
        );
      case 'emerald_court':
        return BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: spec.accentColor, width: 1.5),
        );
      case 'crimson_smash':
        return RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: spec.accentColor, width: 1.5),
        );
      case 'azure_feather':
        return StadiumBorder(side: BorderSide(color: spec.accentColor, width: 1.5));
      case 'violet_ace':
        return RoundedRectangleBorder(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(4),
            topRight: Radius.circular(14),
            bottomLeft: Radius.circular(14),
            bottomRight: Radius.circular(4),
          ),
          side: BorderSide(color: spec.accentColor, width: 1.5),
        );
      case 'gold_podium':
        return RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
          side: const BorderSide(color: Color(0xFFF59E0B), width: 1.8),
        );
      case 'mint_drop':
        return RoundedRectangleBorder(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
            bottomLeft: Radius.circular(5),
            bottomRight: Radius.circular(5),
          ),
          side: BorderSide(color: spec.accentColor, width: 1.5),
        );
      case 'indigo_tempo':
        return ContinuousRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: spec.accentColor, width: 1.5),
        );
      case 'coral_net':
        return RoundedRectangleBorder(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(14),
            topRight: Radius.circular(14),
            bottomRight: Radius.circular(14),
            bottomLeft: Radius.circular(4),
          ),
          side: BorderSide(color: spec.headerBorderColor, width: 1.5),
        );
      case 'alpine_ice':
      default:
        return BeveledRectangleBorder(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(4),
            topRight: Radius.circular(10),
            bottomLeft: Radius.circular(10),
            bottomRight: Radius.circular(4),
          ),
          side: BorderSide(color: spec.headerBorderColor, width: 1.5),
        );
    }
  }

  Widget _officialLogosRow(double logoH) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.memory(
          kGsbLogoBytes,
          height: logoH * 0.88,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
        ),
        const SizedBox(width: 6),
        Image.asset(
          'assets/images/tbf_logo.png',
          height: logoH,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => const Icon(
            Icons.emoji_events,
            color: Color(0xFF00796B),
            size: 24,
          ),
        ),
      ],
    );
  }

  Widget _buildSecondaryOfficialLogo(dynamic bytes, double logoH) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: ShapeDecoration(
          color: Colors.white,
          shape: _pillShape(borderColor: spec.headerBorderColor.withOpacity(0.8)),
        ),
        child: Image.memory(
          bytes,
          height: logoH * 0.82,
          fit: BoxFit.contain,
        ),
      ),
    );
  }

  ShapeBorder _pillShape({Color? borderColor}) {
    final bc = borderColor ?? _headerPillBorder;
    switch (spec.id) {
      case 'solar_rally':
        return RoundedRectangleBorder(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(4),
            bottomLeft: Radius.circular(4),
            bottomRight: Radius.circular(16),
          ),
          side: BorderSide(color: bc, width: 1.2),
        );
      case 'emerald_court':
        return BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(9),
          side: BorderSide(color: spec.accentColor.withOpacity(0.75), width: 1.25),
        );
      case 'crimson_smash':
        return RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: spec.accentColor.withOpacity(0.75), width: 1.25),
        );
      case 'azure_feather':
      case 'mint_drop':
        return StadiumBorder(side: BorderSide(color: bc, width: 1.25));
      case 'violet_ace':
        return RoundedRectangleBorder(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(4),
            topRight: Radius.circular(16),
            bottomLeft: Radius.circular(16),
            bottomRight: Radius.circular(4),
          ),
          side: BorderSide(color: spec.accentColor.withOpacity(0.75), width: 1.25),
        );
      case 'gold_podium':
        return RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
          side: const BorderSide(color: Color(0xFFFBBF24), width: 1.3),
        );
      case 'indigo_tempo':
        return ContinuousRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: spec.accentColor.withOpacity(0.70), width: 1.25),
        );
      case 'coral_net':
        return RoundedRectangleBorder(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
            bottomRight: Radius.circular(16),
            bottomLeft: Radius.circular(4),
          ),
          side: BorderSide(color: bc, width: 1.2),
        );
      case 'alpine_ice':
        return BeveledRectangleBorder(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(4),
            topRight: Radius.circular(10),
            bottomLeft: Radius.circular(10),
            bottomRight: Radius.circular(4),
          ),
          side: BorderSide(color: bc, width: 1.25),
        );
      default:
        return RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: bc, width: 1.2),
        );
    }
  }

  Widget _buildModeSelector(BuildContext context, {required bool veryCompact}) {
    final shape = _pillShape();
    final modeKey = mode == TournamentMode.anadoluYildizlarLigi
        ? 'analig'
        : (mode == TournamentMode.okulSporlari ? 'school' : 'il');
    return PopupMenuButton<TournamentMode>(
      tooltip: 'Turnuva Modunu Değiştir',
      initialValue: mode,
      onSelected: (next) {
        UiSoundService.play(UiSoundEvent.modeSwitch);
        onModeChanged(next);
      },
      itemBuilder: (_) => [
        for (final m in TournamentMode.values)
          PopupMenuItem<TournamentMode>(
            value: m,
            child: Row(
              children: [
                if (m == TournamentMode.ilBirinciligi)
                  Image.asset('assets/images/tbf_logo.png', height: 22, fit: BoxFit.contain)
                else
                  Image.memory(
                    m == TournamentMode.anadoluYildizlarLigi
                        ? kAnaligLogoBytes
                        : kOkulSporlariLogoBytes,
                    height: 22,
                    fit: BoxFit.contain,
                  ),
                const SizedBox(width: 10),
                Text(
                  m.chipLabel,
                  style: TextStyle(
                    fontWeight: m == mode ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
                if (m == mode) ...[
                  const Spacer(),
                  Icon(Icons.check_circle_rounded, size: 17, color: spec.primaryColor),
                ],
              ],
            ),
          ),
      ],
      child: Material(
        color: _headerPillBg,
        shape: shape,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: veryCompact ? 8 : 11, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedModeLogoBadge(
                modeKey: modeKey,
                ringColor: spec.headerBorderColor,
                size: 23,
              ),
              if (!veryCompact) ...[
                const SizedBox(width: 7),
                Text(
                  mode.chipLabel,
                  style: TextStyle(
                    color: _headerFg,
                    fontWeight: FontWeight.w800,
                    fontSize: 11.5,
                  ),
                ),
              ],
              const SizedBox(width: 2),
              Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: _headerSubFg),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategorySelector(BuildContext context, {required bool veryCompact}) {
    final shape = _pillShape();
    return PopupMenuButton<String>(
      tooltip: 'Kategori Değiştir',
      initialValue: currentCategory,
      onSelected: (v) {
        UiSoundService.play(UiSoundEvent.buttonTap);
        onSelectCategory(v);
      },
      itemBuilder: (_) => [
        for (final c in activeCategories)
          PopupMenuItem<String>(
            value: c,
            child: Row(
              children: [
                AnimatedCategoryIcon(category: c, size: 22),
                const SizedBox(width: 10),
                Text(
                  c,
                  style: TextStyle(
                    fontWeight: c == currentCategory ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
                if (c == currentCategory) ...[
                  const Spacer(),
                  Icon(Icons.check_circle_rounded, size: 17, color: spec.primaryColor),
                ],
              ],
            ),
          ),
      ],
      child: Material(
        color: _headerPillBg,
        shape: shape,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: veryCompact ? 8 : 11, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedCategoryIcon(category: currentCategory, size: 22),
              if (!veryCompact) ...[
                const SizedBox(width: 7),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 160),
                  child: Text(
                    currentCategory,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _headerFg,
                      fontWeight: FontWeight.w800,
                      fontSize: 11.5,
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 2),
              Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: _headerSubFg),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionButtons(
    BuildContext context, {
    required bool veryCompact,
    required bool compact,
  }) {
    Widget iconPill({
      required String tooltip,
      required IconData icon,
      required VoidCallback onTap,
      Color? tint,
      Color? bgOverride,
    }) {
      return Tooltip(
        message: tooltip,
        child: Material(
          color: bgOverride ?? _headerPillBg,
          shape: _pillShape(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              width: 34,
              height: 34,
              child: Icon(icon, size: 18, color: tint ?? _headerFg),
            ),
          ),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onOpenLiveBroadcast != null) ...[
          LiveBroadcastStatusChip(
            onTap: onOpenLiveBroadcast!,
            lightHeader: spec.lightHeaderText,
            compact: compact || veryCompact,
            shapeOverride: _pillShape(),
          ),
          const SizedBox(width: 5),
        ],
        if (Platform.isWindows && !veryCompact) ...[
          Focus(
            canRequestFocus: false,
            descendantsAreFocusable: false,
            child: iconPill(
              tooltip: 'Mikrofonla Sesli Yaz (Win + H) — Aktif kutuya sesle yazın',
              icon: Icons.mic_rounded,
              onTap: () => WindowsVoiceTyping.trigger(),
            ),
          ),
          const SizedBox(width: 5),
        ],
        Tooltip(
          message: 'Tema ve Görünüm Ayarları',
          child: PopupMenuButton<String>(
            initialValue: currentThemeId,
            onSelected: (value) async {
              if (value == '__open_studio__') {
                showUiTemplatePickerDialog(
                  context,
                  currentTemplateId: currentUiTemplateId,
                  onSelect: onSelectUiTemplate,
                );
                return;
              }
              if (value == '__toggle_sound__') {
                await UiSoundService.toggleMuted();
                return;
              }
              onSelectTheme(value);
            },
            itemBuilder: (ctx) => [
              PopupMenuItem<String>(
                value: '__open_studio__',
                child: Row(
                  children: [
                    Icon(
                      Icons.view_quilt_rounded,
                      size: 20,
                      color: Theme.of(ctx).colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Tema Galerisi & Görünüm Ayarları',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            '10 badminton arayüzünü önizleyerek seçin',
                            style: TextStyle(fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: '__toggle_sound__',
                child: Row(
                  children: [
                    Icon(
                      UiSoundService.isMuted
                          ? Icons.volume_off_rounded
                          : Icons.volume_up_rounded,
                      size: 20,
                      color: UiSoundService.isMuted
                          ? const Color(0xFFDC2626)
                          : Theme.of(ctx).colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      UiSoundService.isMuted
                          ? 'Tema Ses Efektleri: Kapalı (Aç)'
                          : 'Tema Ses Efektleri: Açık (Kapat)',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              for (final p in AppTheme.presets)
                PopupMenuItem<String>(
                  value: p.id,
                  child: Row(
                    children: [
                      ThemeNavIcon(
                        index: 2,
                        selected: true,
                        pack: AppUiTemplates.byId(p.templateId).iconPack,
                        primaryColor: p.previewColor,
                        accentColor: p.accentColor,
                        size: 24,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              p.name,
                              style: TextStyle(
                                fontWeight: p.id == currentThemeId ? FontWeight.w800 : FontWeight.w600,
                              ),
                            ),
                            Text(p.subtitle, style: Theme.of(ctx).textTheme.bodySmall),
                          ],
                        ),
                      ),
                      if (p.id == currentThemeId)
                        Icon(Icons.check_circle_rounded, size: 17, color: p.previewColor),
                    ],
                  ),
                ),
            ],
            child: Material(
              color: _headerPillBg,
              shape: _pillShape(),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: veryCompact ? 8 : 10, vertical: 7),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.palette_outlined, size: 17, color: _headerFg),
                    if (!veryCompact) ...[
                      const SizedBox(width: 5),
                      Text(
                        'Tema',
                        style: TextStyle(
                          color: _headerFg,
                          fontWeight: FontWeight.w800,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 5),
        ValueListenableBuilder<bool>(
          valueListenable: UiSoundService.mutedNotifier,
          builder: (_, muted, __) => iconPill(
            tooltip: muted ? 'Tema Ses Efektlerini Aç' : 'Tema Ses Efektlerini Kapat (Sessiz)',
            icon: muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
            tint: muted ? const Color(0xFFDC2626) : _headerFg,
            onTap: () => UiSoundService.toggleMuted(),
          ),
        ),
        if (!veryCompact) ...[
          const SizedBox(width: 5),
          iconPill(
            tooltip: isFullscreen ? 'Pencere Moduna Geç' : 'Tam Ekran Yap',
            icon: isFullscreen ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded,
            onTap: onToggleFullscreen,
          ),
          const SizedBox(width: 5),
          iconPill(
            tooltip: 'Uygulamayı Kapat',
            icon: Icons.close_rounded,
            tint: spec.lightHeaderText ? const Color(0xFFFF8A80) : const Color(0xFFDC2626),
            bgOverride: Colors.redAccent.withOpacity(spec.lightHeaderText ? 0.22 : 0.12),
            onTap: onRequestExit,
          ),
        ],
      ],
    );
  }
}

/// 10 ozel temada hem uygulama acilisinda hem mod/tema degisiminde oynayan
/// resmi logolu ve yazili, badmintona ozgu tam ekran animasyonlu intro.
/// Hicbir yerde tema / arayuz ismi gostermez.
class ThemeCinematicIntroOverlay extends StatefulWidget {
  final UiTemplateSpec spec;
  final String? modeTitle;
  final bool showSchoolLogo;
  final bool showAnaligMode;
  final Duration duration;
  final VoidCallback onFinished;

  const ThemeCinematicIntroOverlay({
    super.key,
    required this.spec,
    this.modeTitle,
    this.showSchoolLogo = false,
    this.showAnaligMode = false,
    this.duration = const Duration(milliseconds: 1650),
    required this.onFinished,
  });

  @override
  State<ThemeCinematicIntroOverlay> createState() =>
      _ThemeCinematicIntroOverlayState();
}

class _ThemeCinematicIntroOverlayState extends State<ThemeCinematicIntroOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: widget.duration)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && !_completed) {
          _completed = true;
          widget.onFinished();
        }
      })
      ..forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _skip() {
    if (_completed) return;
    _completed = true;
    widget.onFinished();
  }

  String _subtitleText() {
    if (widget.showAnaligMode) {
      return 'Anadolu Yıldızlar Ligi Modu  •  Turnuva Yönetim ve Hakemlik Sistemi';
    }
    if (widget.showSchoolLogo) {
      return 'Okul Sporları Modu  •  Turnuva Yönetim ve Hakemlik Sistemi';
    }
    if (widget.modeTitle != null && widget.modeTitle!.trim().isNotEmpty) {
      return '${widget.modeTitle!}  •  Turnuva Yönetim ve Hakemlik Sistemi';
    }
    return 'Turnuva Yönetim ve Hakemlik Sistemi  •  Sürüm 2.0';
  }

  ShapeBorder _introLogoFrameShape(UiTemplateSpec s) {
    return AppUiTemplates.cardShapeFor(
      s,
      borderOverride: s.headerBorderColor,
      widthOverride: 2.2,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.spec;
    return GestureDetector(
      onTap: _skip,
      child: Material(
        color: Colors.transparent,
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (ctx, _) {
            final t = _ctrl.value;
            final fadeOut = t > 0.85 ? (1.0 - (t - 0.85) / 0.15) : 1.0;
            final entryScale = lerpDouble(0.86, 1.0, Curves.easeOutBack.transform(math.min(1.0, t * 2.2)))!;
            final titleSlide = lerpDouble(18.0, 0.0, Curves.easeOutCubic.transform(math.min(1.0, t * 2.0)))!;

            return Opacity(
              opacity: fadeOut.clamp(0.0, 1.0),
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: s.headerGradient,
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // 10 temada tamamen farkli badmintona uygun tam ekran animasyonlu arka plan
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _BadmintonIntroBackdropPainter(
                          templateId: s.id,
                          accent: s.primaryColor,
                          secondary: s.accentColor,
                          progress: t,
                        ),
                      ),
                    ),
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 660),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Resmi GSB + TBF (+ Okul Sporlari / ANALIG) Logolari (Temaya ozgu cerceve sekli)
                              Transform.scale(
                                scale: entryScale,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                                  decoration: ShapeDecoration(
                                    color: Colors.white.withOpacity(0.97),
                                    shape: _introLogoFrameShape(s),
                                    shadows: [
                                      BoxShadow(
                                        color: s.headerBorderColor.withOpacity(0.42),
                                        blurRadius: 30,
                                        spreadRadius: 2,
                                      ),
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.28),
                                        blurRadius: 20,
                                        offset: const Offset(0, 8),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Image.memory(
                                        kGsbLogoBytes,
                                        height: 60,
                                        fit: BoxFit.contain,
                                        filterQuality: FilterQuality.medium,
                                      ),
                                      Container(
                                        width: 1.5,
                                        height: 44,
                                        margin: const EdgeInsets.symmetric(horizontal: 16),
                                        color: Colors.black12,
                                      ),
                                      Image.asset(
                                        'assets/images/tbf_logo.png',
                                        height: 62,
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, __, ___) => Icon(
                                          Icons.emoji_events_rounded,
                                          size: 52,
                                          color: s.primaryColor,
                                        ),
                                      ),
                                      if (widget.showSchoolLogo || widget.showAnaligMode) ...[
                                        Container(
                                          width: 1.5,
                                          height: 44,
                                          margin: const EdgeInsets.symmetric(horizontal: 16),
                                          color: Colors.black12,
                                        ),
                                        Image.memory(
                                          widget.showAnaligMode
                                              ? kAnaligLogoBytes
                                              : kOkulSporlariLogoBytes,
                                          height: 60,
                                          fit: BoxFit.contain,
                                          filterQuality: FilterQuality.medium,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 24),

                              // Resmi Baslik + Alt Baslik (Tema ismi yok)
                              Transform.translate(
                                offset: Offset(0, titleSlide),
                                child: Column(
                                  children: [
                                    Text(
                                      'BADMİNTON MASA HAKEMİ',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: s.lightHeaderText
                                            ? (s.id == 'solar_rally'
                                                ? const Color(0xFFFDF8E7)
                                                : Colors.white)
                                            : s.textPrimaryColor,
                                        fontSize: 27,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 1.9,
                                        shadows: s.lightHeaderText
                                            ? [
                                                Shadow(
                                                  color: Colors.black.withOpacity(0.35),
                                                  blurRadius: 16,
                                                ),
                                              ]
                                            : null,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      _subtitleText(),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: s.lightHeaderText
                                            ? Colors.white.withOpacity(0.88)
                                            : s.textMutedColor,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 0.45,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 24),

                              // Ilerleme Cubugu + Gelistirici Imzasi
                              SizedBox(
                                width: 280,
                                child: Column(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: Container(
                                        height: 5,
                                        color: s.lightHeaderText
                                            ? Colors.white.withOpacity(0.18)
                                            : s.primaryColor.withOpacity(0.14),
                                        alignment: Alignment.centerLeft,
                                        child: FractionallySizedBox(
                                          widthFactor: (t * 1.15).clamp(0.0, 1.0),
                                          child: Container(
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                colors: [
                                                  s.lightHeaderText ? Colors.white : s.primaryColor,
                                                  s.headerBorderColor,
                                                ],
                                              ),
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 9),
                                    Text(
                                      'Geliştirici: Dinçer GERÇELER',
                                      style: TextStyle(
                                        color: s.lightHeaderText
                                            ? Colors.white.withOpacity(0.76)
                                            : s.textMutedColor,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 0.6,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Sag ustte hizli atlama dugmesi
                    Positioned(
                      top: 20,
                      right: 22,
                      child: SafeArea(
                        child: TextButton.icon(
                          onPressed: _skip,
                          style: TextButton.styleFrom(
                            foregroundColor: s.lightHeaderText
                                ? Colors.white.withOpacity(0.85)
                                : s.textPrimaryColor,
                            backgroundColor: s.lightHeaderText
                                ? Colors.white.withOpacity(0.12)
                                : s.primaryColor.withOpacity(0.08),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            shape: StadiumBorder(
                              side: BorderSide(
                                color: s.headerBorderColor.withOpacity(0.45),
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.skip_next_rounded, size: 17),
                          label: const Text(
                            'Geç',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _BadmintonIntroBackdropPainter extends CustomPainter {
  final String templateId;
  final Color accent;
  final Color secondary;
  final double progress;

  _BadmintonIntroBackdropPainter({
    required this.templateId,
    required this.accent,
    required this.secondary,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);
    final sweep = Curves.easeInOutCubic.transform(progress);

    switch (templateId) {
      case 'solar_rally':
        // 1) BWF World Tour Pro: Sampanya altin kort cizgilerinin cizilmesi + ortaya dusen tuytop + zumrut halka
        final drawLen = Curves.easeOutCubic.transform(math.min(1.0, progress * 1.45));
        final cRect = Rect.fromCenter(center: center, width: w * 0.72, height: h * 0.66);
        final goldLine = Paint()
          ..color = secondary.withOpacity(0.32)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8;
        canvas.drawLine(cRect.topLeft, Offset(lerpDouble(cRect.left, cRect.right, drawLen)!, cRect.top), goldLine);
        canvas.drawLine(cRect.bottomRight, Offset(lerpDouble(cRect.right, cRect.left, drawLen)!, cRect.bottom), goldLine);
        canvas.drawLine(cRect.topLeft, Offset(cRect.left, lerpDouble(cRect.top, cRect.bottom, drawLen)!), goldLine);
        canvas.drawLine(cRect.topRight, Offset(cRect.right, lerpDouble(cRect.top, cRect.bottom, drawLen)!), goldLine);
        canvas.drawLine(
          Offset(cRect.left, center.dy),
          Offset(lerpDouble(cRect.left, cRect.right, drawLen)!, center.dy),
          Paint()..color = const Color(0xFF10B981).withOpacity(0.35)..strokeWidth = 2.0,
        );
        final dropY = lerpDouble(h * 0.08, h * 0.24, sweep)!;
        _drawMiniShuttle(canvas, Offset(center.dx, dropY), 28, 0.0, secondary);
        break;

      case 'azure_feather':
        // 2) Olympic Court Arena: Saf beyaz kort + carpisip logoyu ortaya cikaran mavi/kirmizi raketler
        final baseLine = Paint()
          ..color = secondary.withOpacity(0.28)
          ..strokeWidth = 2.4;
        canvas.drawLine(Offset(w * 0.08, h * 0.84), Offset(lerpDouble(w * 0.08, w * 0.92, sweep)!, h * 0.84), baseLine);
        canvas.drawLine(Offset(w * 0.08, h * 0.16), Offset(lerpDouble(w * 0.08, w * 0.92, sweep)!, h * 0.16), Paint()..color = accent.withOpacity(0.20)..strokeWidth = 1.8);
        _drawStylizedRacket(canvas, Offset(lerpDouble(w * 0.12, w * 0.26, sweep)!, h * 0.50), 76, -0.55 + sweep * 0.22, accent.withOpacity(0.28));
        _drawStylizedRacket(canvas, Offset(lerpDouble(w * 0.88, w * 0.74, sweep)!, h * 0.50), 76, 3.70 - sweep * 0.22, secondary.withOpacity(0.28));
        _drawMiniShuttle(canvas, Offset(center.dx, h * 0.16 + math.sin(sweep * math.pi) * 26), 25, 0.0, accent.withOpacity(0.75));
        break;

      case 'emerald_court':
        // 2) 3D Perspektif Yesil Grand Slam Kortu + Smac Sok Dalgasi
        final courtPaint = Paint()
          ..color = secondary.withOpacity(0.32)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.7;
        final vp = Offset(w * 0.50, h * 0.14);
        for (int i = -4; i <= 4; i++) {
          canvas.drawLine(
            Offset(vp.dx + i * 24, vp.dy),
            Offset(w * 0.50 + i * (w * 0.14), h),
            Paint()..color = Colors.white.withOpacity(0.14),
          );
        }
        for (final yFrac in [0.35, 0.55, 0.78, 0.94]) {
          canvas.drawLine(
            Offset(w * (0.5 - yFrac * 0.45), h * yFrac),
            Offset(w * (0.5 + yFrac * 0.45), h * yFrac),
            courtPaint,
          );
        }
        final sx = lerpDouble(w * 0.10, w * 0.90, sweep)!;
        final sy = h * 0.24 - math.sin(sweep * math.pi) * 90;
        _drawMiniShuttle(canvas, Offset(sx, sy), 28, -0.5 + sweep, secondary);
        canvas.drawCircle(
          center,
          math.min(w, h) * (0.20 + 0.36 * sweep),
          Paint()
            ..color = secondary.withOpacity((1.0 - progress) * 0.32)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2,
        );
        break;

      case 'crimson_smash':
        // 3) Stadyum Projektor Isinlari + Capraz Raketler + Altin Smac Topu
        for (int i = 0; i < 4; i++) {
          final sway = math.sin(progress * math.pi + i) * 60;
          final origin = Offset(w * (0.15 + i * 0.23), 0);
          final beam = Path()
            ..moveTo(origin.dx - 14, 0)
            ..lineTo(origin.dx + 14, 0)
            ..lineTo(origin.dx + sway + 140, h)
            ..lineTo(origin.dx + sway - 140, h)
            ..close();
          canvas.drawPath(beam, Paint()..color = (i.isEven ? secondary : Colors.white).withOpacity(0.09));
        }
        _drawStylizedRacket(canvas, Offset(w * 0.18, h * 0.32), 72, -0.55 + sweep * 0.14, secondary.withOpacity(0.28));
        _drawStylizedRacket(canvas, Offset(w * 0.82, h * 0.68), 72, 2.6 - sweep * 0.14, Colors.white.withOpacity(0.24));
        final sx = lerpDouble(w * 0.16, w * 0.86, sweep)!;
        final sy = h * 0.22 - math.sin(sweep * math.pi) * 85;
        _drawMiniShuttle(canvas, Offset(sx, sy), 26, -0.4 + sweep * 0.9, secondary);
        break;

      case 'violet_ace':
        // 10) Pro Arena Titanium & Amber: Titanyum skor tabelasi acilis cizgileri + kehribar kort kalibrasyonu
        final open = Curves.easeOutCubic.transform(sweep);
        final railP = Paint()
          ..color = secondary.withOpacity(0.32)
          ..strokeWidth = 2.0;
        canvas.drawLine(Offset(0, h * (0.48 - 0.34 * open)), Offset(w, h * (0.48 - 0.34 * open)), railP);
        canvas.drawLine(Offset(0, h * (0.52 + 0.34 * open)), Offset(w, h * (0.52 + 0.34 * open)), railP);
        for (int i = 0; i < 16; i++) {
          final x = w * (0.10 + i * 0.053);
          canvas.drawLine(Offset(x, h * 0.12), Offset(x, h * 0.15), Paint()..color = Colors.white.withOpacity(0.20)..strokeWidth = 1.4);
          canvas.drawLine(Offset(x, h * 0.85), Offset(x, h * 0.88), Paint()..color = Colors.white.withOpacity(0.20)..strokeWidth = 1.4);
        }
        _drawMiniShuttle(canvas, Offset(lerpDouble(w * 0.14, w * 0.86, sweep)!, h * 0.22), 26, 1.25, secondary);
        break;

      case 'gold_podium':
        // 6) Altin Elmas Orulu File + Yukselen Podyum Basamaklari + Zafer Isinlari
        final netPaint = Paint()
          ..color = const Color(0xFFFDE68A).withOpacity(0.18 * math.min(1.0, progress * 1.8))
          ..strokeWidth = 1.1;
        for (double x = -h; x < w + h; x += 40) {
          canvas.drawLine(Offset(x, h * 0.18), Offset(x + h * 0.6, h * 0.88), netPaint);
          canvas.drawLine(Offset(x + h * 0.6, h * 0.18), Offset(x, h * 0.88), netPaint);
        }
        final rise = Curves.easeOutCubic.transform(math.min(1.0, progress * 1.4));
        final podPaint = Paint()..color = const Color(0xFFFDE68A).withOpacity(0.14);
        canvas.drawRect(Rect.fromLTWH(w * 0.39, h - h * 0.22 * rise, w * 0.22, h * 0.22 * rise), podPaint);
        canvas.drawRect(Rect.fromLTWH(w * 0.17, h - h * 0.15 * rise, w * 0.20, h * 0.15 * rise), podPaint);
        canvas.drawRect(Rect.fromLTWH(w * 0.63, h - h * 0.11 * rise, w * 0.20, h * 0.11 * rise), podPaint);
        _drawMiniShuttle(canvas, Offset(w * 0.50, h * 0.11 + math.sin(progress * math.pi) * 14), 25, 0.0, const Color(0xFFFEF08A));
        break;

      case 'mint_drop':
        // 7) Dalgalanan Badminton Filesi + Fileyi Teget Gecen Drop Shot Tuy Topu
        final net = Path();
        for (double x = 0; x <= w; x += 14) {
          final y = h * 0.68 + math.sin((x / 40) + progress * 6) * 12;
          if (x == 0) {
            net.moveTo(x, y);
          } else {
            net.lineTo(x, y);
          }
        }
        canvas.drawPath(
          net,
          Paint()
            ..color = Colors.white.withOpacity(0.28)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4,
        );
        final dx = lerpDouble(w * 0.15, w * 0.72, sweep)!;
        final dy = sweep < 0.62
            ? lerpDouble(h * 0.24, h * 0.14, sweep / 0.62)!
            : lerpDouble(h * 0.14, h * 0.76, (sweep - 0.62) / 0.38)!;
        _drawMiniShuttle(canvas, Offset(dx, dy), 26, sweep < 0.62 ? 0.35 : 0.95, secondary);
        if (sweep > 0.65) {
          final rip = (sweep - 0.65) / 0.35;
          canvas.drawOval(
            Rect.fromCenter(center: Offset(w * 0.72, h * 0.78), width: 140 * rip, height: 34 * rip),
            Paint()
              ..color = Colors.white.withOpacity((1.0 - rip) * 0.45)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.0,
          );
        }
        break;

      case 'indigo_tempo':
        // 9) Midnight Shuttle Indigo: Gece salonu kort cizgileri + yumusak lila-mavi ralli yayi
        final nightCourt = Paint()
          ..color = secondary.withOpacity(0.22)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6;
        canvas.drawRect(Rect.fromCenter(center: center, width: w * 0.76, height: h * 0.68), nightCourt);
        canvas.drawLine(Offset(w * 0.12, center.dy), Offset(w * 0.88, center.dy), nightCourt);
        final rally = Path()
          ..moveTo(w * 0.10, h * 0.74)
          ..quadraticBezierTo(w * 0.50, h * 0.10, w * 0.90, h * 0.74);
        canvas.drawPath(rally, Paint()..color = secondary.withOpacity(0.32)..style = PaintingStyle.stroke..strokeWidth = 2.0);
        final ix = lerpDouble(w * 0.10, w * 0.90, sweep)!;
        final iy = h * 0.74 - math.sin(sweep * math.pi) * (h * 0.46);
        _drawMiniShuttle(canvas, Offset(ix, iy), 26, -0.5 + sweep, Colors.white);
        break;

      case 'coral_net':
        // 8) Daylight Tournament Crisp: Parlak beyaz salon kortu + kobalt servis kutulari + turuncu tuytop sekmesi
        final cPaint = Paint()
          ..color = accent.withOpacity(0.18)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8;
        final cBox = Rect.fromCenter(center: center, width: w * 0.74, height: h * 0.66);
        canvas.drawRect(cBox, cPaint);
        canvas.drawLine(Offset(cBox.center.dx, cBox.top), Offset(cBox.center.dx, cBox.bottom), cPaint);
        final lob = Path()
          ..moveTo(w * 0.10, h * 0.80)
          ..quadraticBezierTo(w * 0.50, h * 0.08, w * 0.90, h * 0.78);
        canvas.drawPath(
          lob,
          Paint()
            ..color = secondary.withOpacity(0.34)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4,
        );
        final sx = lerpDouble(w * 0.10, w * 0.90, sweep)!;
        final sy = h * 0.79 - math.sin(sweep * math.pi) * (h * 0.54);
        _drawMiniShuttle(canvas, Offset(sx, sy), 27, -0.6 + sweep * 1.2, secondary);
        break;

      case 'alpine_ice':
      default:
        // 4) Nordic Badminton Minimal: Iskandinav mimari kort plani + buz mavisi tuytop yayi
        final arch = Paint()
          ..color = Colors.white.withOpacity(0.20)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3;
        final r = Rect.fromCenter(center: center, width: w * 0.68 * (0.7 + 0.3 * sweep), height: h * 0.60 * (0.7 + 0.3 * sweep));
        canvas.drawRect(r, arch);
        canvas.drawLine(Offset(r.left, center.dy), Offset(r.right, center.dy), arch);
        canvas.drawLine(Offset(center.dx, r.top), Offset(center.dx, r.bottom), arch);
        final lx = lerpDouble(w * 0.14, w * 0.86, sweep)!;
        final ly = h * 0.76 - math.sin(sweep * math.pi) * (h * 0.42);
        _drawMiniShuttle(canvas, Offset(lx, ly), 25, -0.45 + sweep * 0.9, const Color(0xFF38BDF8));
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _BadmintonIntroBackdropPainter oldDelegate) =>
      oldDelegate.templateId != templateId || oldDelegate.progress != progress;
}
