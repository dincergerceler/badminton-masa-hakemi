import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Sol menudeki 5 sekme icin modern, canli ve animasyonlu ikon bileseni.
class RealisticNavIcon extends StatefulWidget {
  final int index;
  final bool selected;
  final double size;

  const RealisticNavIcon({
    super.key,
    required this.index,
    required this.selected,
    this.size = 30,
  });

  @override
  State<RealisticNavIcon> createState() => _RealisticNavIconState();
}

class _RealisticNavIconState extends State<RealisticNavIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    if (widget.selected) {
      _ctrl.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant RealisticNavIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected && !oldWidget.selected) {
      _ctrl.repeat();
    } else if (!widget.selected && oldWidget.selected) {
      _ctrl.stop();
      _ctrl.value = 0.0;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = widget.selected ? scheme.primary : scheme.onSurfaceVariant;
    final accent = widget.selected
        ? (isDark ? const Color(0xFFFFD54F) : const Color(0xFFFFB300))
        : const Color(0xFF26A69A);

    final pillW = widget.size + 26;
    final pillH = widget.size + 6;
    return SizedBox(
      width: pillW,
      height: pillH,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          return CustomPaint(
            painter: widget.selected
                ? _RotatingPillBorderPainter(
                    phase: _ctrl.value,
                    primary: scheme.primary,
                    secondary: scheme.secondary,
                    fillColor: scheme.secondaryContainer.withOpacity(isDark ? 0.42 : 0.72),
                    isDark: isDark,
                  )
                : null,
            child: Center(
              child: AnimatedScale(
                scale: widget.selected ? 1.08 : 1.0,
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutBack,
                child: SizedBox(
                  width: widget.size,
                  height: widget.size,
                  child: CustomPaint(
                    painter: _ModernAnimatedNavIconPainter(
                      index: widget.index,
                      selected: widget.selected,
                      phase: _ctrl.value,
                      primary: primary,
                      accent: accent,
                      isDark: isDark,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ModernAnimatedNavIconPainter extends CustomPainter {
  final int index;
  final bool selected;
  final double phase;
  final Color primary;
  final Color accent;
  final bool isDark;

  _ModernAnimatedNavIconPainter({
    required this.index,
    required this.selected,
    required this.phase,
    required this.primary,
    required this.accent,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final pulse = selected ? (0.5 + 0.5 * math.sin(phase * 2 * math.pi)) : 0.0;

    // Secili sekme icin modern yumusak hale (glow)
    if (selected) {
      final glowRect = Rect.fromLTWH(0, 0, w, h);
      final glowPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            primary.withOpacity(0.22 + 0.12 * pulse),
            primary.withOpacity(0.0),
          ],
        ).createShader(glowRect);
      canvas.drawCircle(Offset(w / 2, h / 2), w * 0.54, glowPaint);
    }

    switch (index) {
      case 0:
        _paintModernTrophy(canvas, w, h, pulse);
        break;
      case 1:
        _paintModernTeam(canvas, w, h, pulse);
        break;
      case 2:
        _paintModernMatch(canvas, w, h, pulse);
        break;
      case 3:
        _paintModernPodium(canvas, w, h, pulse);
        break;
      default:
        _paintModernReferee(canvas, w, h, pulse);
        break;
    }
  }

  /// 0: Turnuva — Parlayan altin kupa + suzulen isik yildizi
  void _paintModernTrophy(Canvas canvas, double w, double h, double pulse) {
    final floatY = selected ? -1.4 * math.sin(phase * 2 * math.pi) : 0.0;
    canvas.save();
    canvas.translate(0, floatY);

    // Kulplar
    final handlePaint = Paint()
      ..color = const Color(0xFFD97706)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromLTWH(w * 0.14, h * 0.24, w * 0.20, h * 0.27),
      math.pi * 0.55,
      math.pi * 0.9,
      false,
      handlePaint,
    );
    canvas.drawArc(
      Rect.fromLTWH(w * 0.66, h * 0.24, w * 0.20, h * 0.27),
      -math.pi * 0.45,
      math.pi * 0.9,
      false,
      handlePaint,
    );

    // Kupa haznesi (modern altin gradyan)
    final cupRect = Rect.fromLTWH(w * 0.27, h * 0.16, w * 0.46, h * 0.42);
    final cupRRect = RRect.fromRectAndCorners(
      cupRect,
      topLeft: const Radius.circular(3),
      topRight: const Radius.circular(3),
      bottomLeft: const Radius.circular(9),
      bottomRight: const Radius.circular(9),
    );
    canvas.drawRRect(
      cupRRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF8C5), Color(0xFFFFCA28), Color(0xFFD97706)],
        ).createShader(cupRect),
    );

    // Kayan isik yansimasi (shimmer)
    if (selected) {
      canvas.save();
      canvas.clipRRect(cupRRect);
      final shineX = -w * 0.2 + (w * 1.4) * phase;
      final shinePaint = Paint()
        ..color = Colors.white.withOpacity(0.55)
        ..strokeWidth = 3.2;
      canvas.drawLine(
        Offset(shineX, cupRect.top - 2),
        Offset(shineX - 5, cupRect.bottom + 2),
        shinePaint,
      );
      canvas.restore();
    }

    // Govde + taban
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.43, h * 0.57, w * 0.14, h * 0.15),
        const Radius.circular(2),
      ),
      Paint()..color = const Color(0xFFEAB308),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.26, h * 0.72, w * 0.48, h * 0.14),
        const Radius.circular(3),
      ),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF78350F), Color(0xFFB45309), Color(0xFF78350F)],
        ).createShader(Rect.fromLTWH(w * 0.26, h * 0.72, w * 0.48, h * 0.14)),
    );

    // Seciliyken sag ustte parlayan yildiz
    if (selected) {
      _drawSparkle(
        canvas,
        Offset(w * 0.78, h * 0.16),
        2.2 + 1.4 * pulse,
        const Color(0xFFFFF59D).withOpacity(0.6 + 0.4 * pulse),
      );
    }

    canvas.restore();
  }

  /// 1: Takimlar / Sporcular — Modern cok katmanli avatar grubu
  void _paintModernTeam(Canvas canvas, double w, double h, double pulse) {
    final sideOffset = selected ? 1.1 * math.sin(phase * 2 * math.pi) : 0.0;
    final sideColor = selected ? const Color(0xFF26C6DA) : accent.withOpacity(0.8);

    // Sol kisi
    canvas.save();
    canvas.translate(-sideOffset * 0.5, sideOffset * 0.4);
    canvas.drawCircle(Offset(w * 0.27, h * 0.36), w * 0.11, Paint()..color = sideColor);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(w * 0.11, h * 0.51, w * 0.31, h * 0.25),
        topLeft: const Radius.circular(7),
        topRight: const Radius.circular(7),
        bottomLeft: const Radius.circular(3),
        bottomRight: const Radius.circular(3),
      ),
      Paint()..color = sideColor.withOpacity(0.85),
    );
    canvas.restore();

    // Sag kisi
    canvas.save();
    canvas.translate(sideOffset * 0.5, -sideOffset * 0.4);
    canvas.drawCircle(Offset(w * 0.73, h * 0.36), w * 0.11, Paint()..color = sideColor);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(w * 0.58, h * 0.51, w * 0.31, h * 0.25),
        topLeft: const Radius.circular(7),
        topRight: const Radius.circular(7),
        bottomLeft: const Radius.circular(3),
        bottomRight: const Radius.circular(3),
      ),
      Paint()..color = sideColor.withOpacity(0.85),
    );
    canvas.restore();

    // Merkez ana sporcu (nefes alan efekt)
    final centerY = selected ? -1.2 * pulse : 0.0;
    canvas.save();
    canvas.translate(0, centerY);

    final headRect = Rect.fromCircle(center: Offset(w * 0.50, h * 0.31), radius: w * 0.145);
    canvas.drawCircle(
      headRect.center,
      w * 0.145,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [primary.withOpacity(0.75), primary],
        ).createShader(headRect),
    );
    canvas.drawCircle(
      headRect.center,
      w * 0.145,
      Paint()
        ..color = Colors.white.withOpacity(0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );

    final bodyRect = Rect.fromLTWH(w * 0.26, h * 0.49, w * 0.48, h * 0.33);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        bodyRect,
        topLeft: const Radius.circular(9),
        topRight: const Radius.circular(9),
        bottomLeft: const Radius.circular(4),
        bottomRight: const Radius.circular(4),
      ),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [primary, primary.withOpacity(0.82)],
        ).createShader(bodyRect),
    );
    canvas.restore();
  }

  /// 2: Maclar — Vurus salinimli raket + ziplayan tuy top (shuttlecock)
  void _paintModernMatch(Canvas canvas, double w, double h, double pulse) {
    final swing = selected ? 0.16 * math.sin(phase * 2 * math.pi) : 0.0;

    // 1. Raket
    canvas.save();
    canvas.translate(w * 0.42, h * 0.46);
    canvas.rotate(-0.62 + swing);

    final headRect = Rect.fromCenter(
      center: Offset(0, -h * 0.12),
      width: w * 0.36,
      height: h * 0.46,
    );
    canvas.drawOval(
      headRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [primary.withOpacity(0.28), primary.withOpacity(0.72)],
        ).createShader(headRect),
    );
    canvas.drawOval(
      headRect,
      Paint()
        ..color = primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7,
    );

    // Kordaj
    final strPaint = Paint()
      ..color = Colors.white.withOpacity(0.85)
      ..strokeWidth = 0.7;
    canvas.drawLine(Offset(-w * 0.10, -h * 0.22), Offset(w * 0.10, -h * 0.22), strPaint);
    canvas.drawLine(Offset(-w * 0.12, -h * 0.08), Offset(w * 0.12, -h * 0.08), strPaint);
    canvas.drawLine(Offset(0, -h * 0.28), Offset(0, h * 0.05), strPaint);

    // Sap
    canvas.drawLine(
      Offset(0, headRect.bottom),
      Offset(0, h * 0.35),
      Paint()
        ..color = const Color(0xFF92400E)
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    // 2. Ziplayan Tuy Top (Shuttlecock)
    final bounceY = selected ? -3.0 * math.sin(phase * 2 * math.pi).abs() : 0.0;
    final bounceX = selected ? 1.2 * math.sin(phase * 2 * math.pi) : 0.0;
    canvas.save();
    canvas.translate(w * 0.73 + bounceX, h * 0.40 + bounceY);

    final featherPaint = Paint()
      ..color = selected ? const Color(0xFF26E2B3) : primary
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(-1.5, -2), const Offset(-5.0, -7.0), featherPaint);
    canvas.drawLine(const Offset(0, -2.5), const Offset(0, -8.0), featherPaint);
    canvas.drawLine(const Offset(1.5, -2), const Offset(5.0, -7.0), featherPaint);

    canvas.drawCircle(Offset.zero, 2.8, Paint()..color = const Color(0xFFFFCA28));
    canvas.drawCircle(
      Offset.zero,
      2.8,
      Paint()
        ..color = const Color(0xFFB45309)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );
    canvas.restore();
  }

  /// 3: Puan / Eleme — Yukselen metalik podyum + 1. sirada parlayan yildiz
  void _paintModernPodium(Canvas canvas, double w, double h, double pulse) {
    final lift1 = selected ? 1.8 * pulse : 0.0;
    final lift2 = selected ? 1.0 * math.sin((phase + 0.33) * 2 * math.pi).abs() : 0.0;
    final lift3 = selected ? 0.9 * math.sin((phase + 0.66) * 2 * math.pi).abs() : 0.0;

    // 2. Basamak (Gumus)
    final p2 = Rect.fromLTWH(w * 0.13, h * 0.49 - lift2, w * 0.24, h * 0.34 + lift2);
    canvas.drawRRect(
      RRect.fromRectAndCorners(p2, topLeft: const Radius.circular(3), topRight: const Radius.circular(3)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF1F5F9), Color(0xFF94A3B8)],
        ).createShader(p2),
    );

    // 1. Basamak (Altin)
    final p1 = Rect.fromLTWH(w * 0.38, h * 0.34 - lift1, w * 0.24, h * 0.49 + lift1);
    canvas.drawRRect(
      RRect.fromRectAndCorners(p1, topLeft: const Radius.circular(3.5), topRight: const Radius.circular(3.5)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFF59D), Color(0xFFFFB300), Color(0xFFD97706)],
        ).createShader(p1),
    );

    // 3. Basamak (Bronz)
    final p3 = Rect.fromLTWH(w * 0.63, h * 0.56 - lift3, w * 0.24, h * 0.27 + lift3);
    canvas.drawRRect(
      RRect.fromRectAndCorners(p3, topLeft: const Radius.circular(3), topRight: const Radius.circular(3)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFDBA74), Color(0xFFB45309)],
        ).createShader(p3),
    );

    // 1. Basamagin ustunde parlayan yildiz
    if (selected) {
      _drawSparkle(
        canvas,
        Offset(w * 0.50, h * 0.19 - lift1 * 0.5),
        2.4 + 1.2 * pulse,
        const Color(0xFFFFCA28),
      );
    }
  }

  /// 4: Hakemler — Hafif sallanan modern yaka karti
  void _paintModernReferee(Canvas canvas, double w, double h, double pulse) {
    final tilt = selected ? 0.10 * math.sin(phase * 2 * math.pi) : 0.0;

    canvas.save();
    canvas.translate(w / 2, h * 0.18);
    canvas.rotate(tilt);
    canvas.translate(-w / 2, -h * 0.18);

    // Ust aski halkasi
    canvas.drawCircle(
      Offset(w / 2, h * 0.18),
      w * 0.085,
      Paint()
        ..color = const Color(0xFFFFB300)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );

    // Kart govdesi
    final cardRect = Rect.fromLTWH(w * 0.16, h * 0.28, w * 0.68, h * 0.54);
    final cardRRect = RRect.fromRectAndRadius(cardRect, const Radius.circular(4));
    canvas.drawRRect(
      cardRRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [const Color(0xFF1E293B), primary.withOpacity(0.32)]
              : [Colors.white, primary.withOpacity(0.18)],
        ).createShader(cardRect),
    );
    canvas.drawRRect(
      cardRRect,
      Paint()
        ..color = primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Profil ikonu
    canvas.drawCircle(Offset(w * 0.36, h * 0.47), w * 0.075, Paint()..color = primary);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(w * 0.25, h * 0.58, w * 0.22, h * 0.15),
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      ),
      Paint()..color = primary,
    );

    // Bilgi satirlari (seciliyken hafif parlar)
    final lineColor = selected ? const Color(0xFF00B4D8) : accent;
    final linePaint = Paint()
      ..color = lineColor.withOpacity(selected ? (0.7 + 0.3 * pulse) : 0.9)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w * 0.54, h * 0.45), Offset(w * 0.74, h * 0.45), linePaint);
    canvas.drawLine(Offset(w * 0.54, h * 0.56), Offset(w * 0.74, h * 0.56), linePaint);
    canvas.drawLine(Offset(w * 0.54, h * 0.67), Offset(w * 0.68, h * 0.67), linePaint);

    canvas.restore();
  }

  void _drawSparkle(Canvas canvas, Offset center, double r, Color color) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(center.dx - r, center.dy), Offset(center.dx + r, center.dy), p);
    canvas.drawLine(Offset(center.dx, center.dy - r), Offset(center.dx, center.dy + r), p);
  }

  @override
  bool shouldRepaint(covariant _ModernAnimatedNavIconPainter old) {
    return old.index != index ||
        old.selected != selected ||
        old.phase != phase ||
        old.primary != primary ||
        old.accent != accent ||
        old.isDark != isDark;
  }
}


/// Secili sekmenin kapsul (yesil/tema) cercevesinin etrafinda donen modern isik animasyonu.
class _RotatingPillBorderPainter extends CustomPainter {
  final double phase;
  final Color primary;
  final Color secondary;
  final Color fillColor;
  final bool isDark;

  _RotatingPillBorderPainter({
    required this.phase,
    required this.primary,
    required this.secondary,
    required this.fillColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(1.5, 1.5, size.width - 3.0, size.height - 3.0);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(rect.height / 2));

    // 1. Kapsul ici yumusak tema dolgusu
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = fillColor
        ..style = PaintingStyle.fill,
    );

    // 2. Hafif sabit temel cerceve
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = primary.withOpacity(isDark ? 0.28 : 0.20)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // 3. Cerceve etrafinda kesintisiz donen parlak isik huzmesi (glow + net hat)
    final rot = GradientRotation(phase * 2 * math.pi);
    final sweepColors = [
      primary.withOpacity(0.0),
      primary.withOpacity(0.0),
      primary.withOpacity(0.65),
      isDark ? const Color(0xFF80FFEA) : Colors.white.withOpacity(0.95),
      primary.withOpacity(0.95),
      primary.withOpacity(0.0),
    ];
    const sweepStops = [0.0, 0.42, 0.68, 0.86, 0.94, 1.0];

    // Dis yumusak parilti (glow)
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = SweepGradient(
          colors: sweepColors,
          stops: sweepStops,
          transform: rot,
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2),
    );

    // Net parlak donen cizgi
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = SweepGradient(
          colors: sweepColors,
          stops: sweepStops,
          transform: rot,
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.85,
    );
  }

  @override
  bool shouldRepaint(covariant _RotatingPillBorderPainter old) {
    return old.phase != phase ||
        old.primary != primary ||
        old.secondary != secondary ||
        old.fillColor != fillColor ||
        old.isDark != isDark;
  }
}
