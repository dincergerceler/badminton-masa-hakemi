import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/embedded_logos.dart';
import 'ui_template_shell.dart';

/// Il Birinciligi ve Okul Sporlari kategorileri icin modern, gradyanli ve animasyonlu ikonlar.
class AnimatedCategoryIcon extends StatefulWidget {
  final String category;
  final double size;
  final bool animate;

  const AnimatedCategoryIcon({
    super.key,
    required this.category,
    this.size = 24,
    this.animate = true,
  });

  @override
  State<AnimatedCategoryIcon> createState() => _AnimatedCategoryIconState();
}

class _AnimatedCategoryIconState extends State<AnimatedCategoryIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    if (widget.animate) {
      _ctrl.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant AnimatedCategoryIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (!widget.animate && _ctrl.isAnimating) {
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          return CustomPaint(
            painter: _CategoryBadgePainter(
              category: widget.category,
              phase: widget.animate ? _ctrl.value : 0.0,
              isDark: isDark,
              templateId: AppUiTemplates.activeId,
            ),
          );
        },
      ),
    );
  }
}

class _CategoryBadgePainter extends CustomPainter {
  final String category;
  final double phase;
  final bool isDark;
  final String? templateId;

  _CategoryBadgePainter({
    required this.category,
    required this.phase,
    required this.isDark,
    this.templateId = 'classic',
  });

  Path _badgeOutlinePath(double w, double h, Offset center, double radius) {
    final activeTpl = templateId ?? 'classic';
    switch (activeTpl) {
      case 'solar_rally':
        final r = Rect.fromCircle(center: center, radius: radius);
        return Path()
          ..addRRect(
            RRect.fromRectAndCorners(
              r,
              topLeft: Radius.circular(radius * 0.85),
              bottomRight: Radius.circular(radius * 0.85),
              topRight: Radius.circular(radius * 0.24),
              bottomLeft: Radius.circular(radius * 0.24),
            ),
          );

      case 'emerald_court':
        final p = Path();
        for (int i = 0; i < 6; i++) {
          final a = -math.pi / 2 + i * (math.pi / 3);
          final pt = Offset(center.dx + radius * math.cos(a), center.dy + radius * math.sin(a));
          if (i == 0) {
            p.moveTo(pt.dx, pt.dy);
          } else {
            p.lineTo(pt.dx, pt.dy);
          }
        }
        return p..close();

      case 'crimson_smash':
        return Path()
          ..moveTo(center.dx, center.dy - radius)
          ..lineTo(center.dx + radius * 0.92, center.dy - radius * 0.65)
          ..lineTo(center.dx + radius * 0.84, center.dy + radius * 0.28)
          ..quadraticBezierTo(
            center.dx + radius * 0.55,
            center.dy + radius * 0.85,
            center.dx,
            center.dy + radius * 1.02,
          )
          ..quadraticBezierTo(
            center.dx - radius * 0.55,
            center.dy + radius * 0.85,
            center.dx - radius * 0.84,
            center.dy + radius * 0.28,
          )
          ..lineTo(center.dx - radius * 0.92, center.dy - radius * 0.65)
          ..close();

      case 'violet_ace':
        final p = Path();
        for (int i = 0; i < 8; i++) {
          final a = math.pi / 8 + i * (math.pi / 4);
          final pt = Offset(center.dx + radius * math.cos(a), center.dy + radius * math.sin(a));
          if (i == 0) {
            p.moveTo(pt.dx, pt.dy);
          } else {
            p.lineTo(pt.dx, pt.dy);
          }
        }
        return p..close();

      case 'gold_podium':
        final p = Path();
        for (int i = 0; i < 12; i++) {
          final a = -math.pi / 2 + i * (math.pi / 6);
          final rr = i.isEven ? radius : radius * 0.84;
          final pt = Offset(center.dx + rr * math.cos(a), center.dy + rr * math.sin(a));
          if (i == 0) {
            p.moveTo(pt.dx, pt.dy);
          } else {
            p.lineTo(pt.dx, pt.dy);
          }
        }
        return p..close();

      case 'mint_drop':
        final r = Rect.fromCircle(center: center, radius: radius);
        return Path()
          ..addRRect(
            RRect.fromRectAndCorners(
              r,
              topLeft: Radius.circular(radius),
              topRight: Radius.circular(radius),
              bottomLeft: Radius.circular(radius * 0.28),
              bottomRight: Radius.circular(radius * 0.28),
            ),
          );

      case 'indigo_tempo':
        final r = Rect.fromCircle(center: center, radius: radius * 0.95);
        return Path()
          ..addRRect(RRect.fromRectAndRadius(r, Radius.circular(radius * 0.52)));

      case 'coral_net':
        final r = Rect.fromCircle(center: center, radius: radius);
        return Path()
          ..addRRect(
            RRect.fromRectAndCorners(
              r,
              topLeft: Radius.circular(radius * 0.9),
              topRight: Radius.circular(radius * 0.9),
              bottomRight: Radius.circular(radius * 0.9),
              bottomLeft: Radius.circular(radius * 0.20),
            ),
          );

      case 'alpine_ice':
        final d = radius * 0.96;
        final cut = radius * 0.36;
        return Path()
          ..moveTo(center.dx - d + cut, center.dy - d)
          ..lineTo(center.dx + d - cut, center.dy - d)
          ..lineTo(center.dx + d, center.dy - d + cut)
          ..lineTo(center.dx + d, center.dy + d - cut)
          ..lineTo(center.dx + d - cut, center.dy + d)
          ..lineTo(center.dx - d + cut, center.dy + d)
          ..lineTo(center.dx - d, center.dy + d - cut)
          ..lineTo(center.dx - d, center.dy - d + cut)
          ..close();

      case 'azure_feather':
      case 'classic':
      default:
        return Path()..addOval(Rect.fromCircle(center: center, radius: radius));
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final u = category.toUpperCase();

    final isTeam = u.contains('TAKIM');
    final isMixed = u.contains('KARIŞIK') || (u.contains('KIZ') && u.contains('ERKEK'));
    final isFemale = !isMixed && (u.contains('KIZ') || u.contains('KADIN'));
    final isDoubles = !isTeam && (u.contains('ÇİFT') || isMixed);

    final wave = math.sin(phase * 2 * math.pi);
    final pulse = 0.5 + 0.5 * wave;

    if (isTeam) {
      _paintModernTeamEmblem(canvas, w, h, isFemale: isFemale, wave: wave, pulse: pulse);
      return;
    }

    // Il Birinciligi dairesel modern rozet
    final List<Color> bgColors;
    if (isMixed) {
      bgColors = const [Color(0xFF1976D2), Color(0xFF8E24AA), Color(0xFFE91E63)];
    } else if (isFemale) {
      bgColors = const [Color(0xFFF06292), Color(0xFFD81B60)];
    } else {
      bgColors = const [Color(0xFF42A5F5), Color(0xFF1565C0)];
    }

    final center = Offset(w / 2, h / 2);
    final radius = w * 0.46;
    final activeTpl = templateId ?? 'classic';
    final badgePath = _badgeOutlinePath(w, h, center, radius);

    // Yumusak dis parilti
    canvas.drawPath(
      _badgeOutlinePath(w, h, center, radius + 1.2 * pulse),
      Paint()
        ..color = (activeTpl == 'gold_podium'
                ? const Color(0xFFF59E0B)
                : bgColors.first)
            .withOpacity(0.20 + 0.14 * pulse)
        ..style = PaintingStyle.fill,
    );

    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawPath(
      badgePath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: bgColors,
        ).createShader(rect),
    );

    // Kayan isik yansimasi (shimmer)
    canvas.save();
    canvas.clipPath(badgePath);
    final sx = -w * 0.3 + w * 1.6 * phase;
    canvas.drawLine(
      Offset(sx, 0),
      Offset(sx - w * 0.25, h),
      Paint()
        ..color = Colors.white.withOpacity(0.24)
        ..strokeWidth = w * 0.14,
    );
    canvas.restore();

    // Ince parlak dis cerceve (temaya gore sekillenmis)
    canvas.drawPath(
      badgePath,
      Paint()
        ..color = activeTpl == 'gold_podium'
            ? const Color(0xFFFEF08A).withOpacity(0.90)
            : (activeTpl == 'azure_feather'
                ? const Color(0xFFF472B6).withOpacity(0.85)
                : (activeTpl == 'emerald_court'
                    ? const Color(0xFFBEF264).withOpacity(0.85)
                    : Colors.white.withOpacity(0.65)))
        ..style = PaintingStyle.stroke
        ..strokeWidth = activeTpl == 'classic' ? 0.9 : 1.35,
    );

    if (isMixed) {
      final dy = 0.75 * wave;
      _drawMiniFigure(
        canvas,
        Offset(w * 0.35, h * 0.54 + dy * 0.5),
        w * 0.135,
        isFemale: false,
        color: Colors.white,
      );
      _drawMiniFigure(
        canvas,
        Offset(w * 0.65, h * 0.54 - dy * 0.5),
        w * 0.135,
        isFemale: true,
        color: Colors.white,
      );
      _drawSparkle(
        canvas,
        Offset(w * 0.50, h * 0.23),
        w * (0.055 + 0.025 * pulse),
        const Color(0xFFFFF59D),
      );
    } else if (isDoubles) {
      final dy = 0.75 * wave;
      _drawMiniFigure(
        canvas,
        Offset(w * 0.35, h * 0.55 - dy * 0.5),
        w * 0.135,
        isFemale: isFemale,
        color: Colors.white.withOpacity(0.92),
      );
      _drawMiniFigure(
        canvas,
        Offset(w * 0.65, h * 0.55 + dy * 0.5),
        w * 0.135,
        isFemale: isFemale,
        color: Colors.white,
      );
    } else {
      // Tek Erkekler / Tek Kizlar
      final floatY = -0.9 * pulse;
      _drawMiniFigure(
        canvas,
        Offset(w * 0.50, h * 0.53 + floatY),
        w * 0.165,
        isFemale: isFemale,
        color: Colors.white,
      );
    }
  }

  /// Okul Sporlari Erkek Takimi & Kiz Takimi icin modern, net ve animasyonlu takim formasi (jersey) rozeti
  void _paintModernTeamEmblem(
    Canvas canvas,
    double w,
    double h, {
    required bool isFemale,
    required double wave,
    required double pulse,
  }) {
    final center = Offset(w / 2, h / 2);
    final bgColors = isFemale
        ? const [Color(0xFFFF5C93), Color(0xFFD81B60)]
        : const [Color(0xFF29B6F6), Color(0xFF1565C0)];
    final ringColor = isFemale ? const Color(0xFFFF80AB) : const Color(0xFF4FC3F7);

    // 1. Dis donen zarif isik halkasi
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(phase * 2 * math.pi);
    final arcRect = Rect.fromCircle(center: Offset.zero, radius: w * 0.47);
    canvas.drawArc(
      arcRect,
      0,
      math.pi * 1.25,
      false,
      Paint()
        ..shader = SweepGradient(
          colors: [ringColor.withOpacity(0.0), ringColor.withOpacity(0.9)],
        ).createShader(arcRect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    // 2. Modern rozet zemini (temaya gore sekillenir)
    final radius = w * 0.42;
    final bgRect = Rect.fromCircle(center: center, radius: radius);
    final teamBadgePath = _badgeOutlinePath(w, h, center, radius);
    canvas.drawPath(
      teamBadgePath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: bgColors,
        ).createShader(bgRect),
    );

    // Kayan isik yansimasi (shimmer)
    canvas.save();
    canvas.clipPath(teamBadgePath);
    final sx = -w * 0.25 + w * 1.5 * phase;
    canvas.drawLine(
      Offset(sx, 0),
      Offset(sx - w * 0.24, h),
      Paint()
        ..color = Colors.white.withOpacity(0.28)
        ..strokeWidth = w * 0.13,
    );
    canvas.restore();

    // 3. Merkezde hafifce suzulen modern spor takimi formasi (Jersey)
    final floatY = -0.8 * wave;
    canvas.save();
    canvas.translate(center.dx, center.dy + floatY);

    final jersey = Path()
      ..moveTo(-w * 0.11, -h * 0.21)
      ..quadraticBezierTo(0, -h * 0.13, w * 0.11, -h * 0.21) // yaka
      ..lineTo(w * 0.24, -h * 0.13) // sag omuz
      ..lineTo(w * 0.29, -h * 0.01) // sag kol ucu
      ..lineTo(w * 0.18, h * 0.04)  // sag koltuk alti
      ..lineTo(w * 0.16, h * 0.22)  // sag etek
      ..lineTo(-w * 0.16, h * 0.22) // alt kenar
      ..lineTo(-w * 0.18, h * 0.04) // sol koltuk alti
      ..lineTo(-w * 0.29, -h * 0.01) // sol kol ucu
      ..lineTo(-w * 0.24, -h * 0.13) // sol omuz
      ..close();

    canvas.drawPath(jersey, Paint()..color = Colors.white);

    // Forma ortasinda zarif dinamik serit
    canvas.drawLine(
      Offset(-w * 0.14, h * 0.06),
      Offset(w * 0.14, h * 0.06),
      Paint()
        ..color = bgColors.last.withOpacity(0.35)
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round,
    );

    // Forma gogsunde parlayan altin yildiz
    _drawSparkle(
      canvas,
      Offset(0, -h * 0.03),
      w * (0.065 + 0.025 * pulse),
      const Color(0xFFFFB300),
    );

    canvas.restore();
  }

  void _drawMiniFigure(
    Canvas canvas,
    Offset baseCenter,
    double headR, {
    required bool isFemale,
    required Color color,
  }) {
    final p = Paint()..color = color;
    final headCenter = Offset(baseCenter.dx, baseCenter.dy - headR * 1.15);

    // Kadin figuru icin zarif sac / at kuyrugu detayi
    if (isFemale) {
      canvas.drawCircle(
        Offset(headCenter.dx + headR * 0.78, headCenter.dy - headR * 0.25),
        headR * 0.44,
        Paint()..color = color.withOpacity(0.9),
      );
      final hairArc = Rect.fromCircle(center: headCenter, radius: headR * 1.10);
      canvas.drawArc(
        hairArc,
        math.pi * 0.95,
        math.pi * 1.1,
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = headR * 0.28
          ..strokeCap = StrokeCap.round,
      );
    }

    // Bas
    canvas.drawCircle(headCenter, headR, p);

    // Omuz / govde
    final bodyW = headR * (isFemale ? 2.15 : 2.35);
    final bodyH = headR * 1.55;
    final bodyRect = Rect.fromCenter(
      center: Offset(baseCenter.dx, baseCenter.dy + headR * 0.85),
      width: bodyW,
      height: bodyH,
    );
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        bodyRect,
        topLeft: Radius.circular(headR * 1.1),
        topRight: Radius.circular(headR * 1.1),
        bottomLeft: Radius.circular(headR * 0.45),
        bottomRight: Radius.circular(headR * 0.45),
      ),
      p,
    );
  }

  void _drawSparkle(Canvas canvas, Offset center, double r, Color color) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(center.dx - r, center.dy), Offset(center.dx + r, center.dy), p);
    canvas.drawLine(Offset(center.dx, center.dy - r), Offset(center.dx, center.dy + r), p);
  }

  @override
  bool shouldRepaint(covariant _CategoryBadgePainter old) {
    return old.category != category ||
        old.phase != phase ||
        old.isDark != isDark ||
        (old.templateId ?? 'classic') != (templateId ?? 'classic');
  }
}

/// Ust bardaki Il Birinciligi / Okul Sporlari mod butonu icin ozel cizimli, sik ve modern hareketli animasyon.
class AnimatedModeBadgeIcon extends StatefulWidget {
  final bool isSchool;
  final double size;
  final Color color;

  const AnimatedModeBadgeIcon({
    super.key,
    required this.isSchool,
    required this.color,
    this.size = 22,
  });

  @override
  State<AnimatedModeBadgeIcon> createState() => _AnimatedModeBadgeIconState();
}

class _AnimatedModeBadgeIconState extends State<AnimatedModeBadgeIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          return CustomPaint(
            painter: _ModernModeBadgePainter(
              isSchool: widget.isSchool,
              phase: _ctrl.value,
              accent: widget.color,
            ),
          );
        },
      ),
    );
  }
}

class _ModernModeBadgePainter extends CustomPainter {
  final bool isSchool;
  final double phase;
  final Color accent;

  _ModernModeBadgePainter({
    required this.isSchool,
    required this.phase,
    required this.accent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);
    final wave = math.sin(phase * 2 * math.pi);
    final pulse = 0.5 + 0.5 * wave;

    // Etrafinda donen zarif isik halkasi
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(phase * 2 * math.pi);
    final ringRect = Rect.fromCircle(center: Offset.zero, radius: w * 0.47);
    canvas.drawArc(
      ringRect,
      0,
      math.pi * 1.25,
      false,
      Paint()
        ..shader = SweepGradient(
          colors: [accent.withOpacity(0.0), accent.withOpacity(0.85)],
        ).createShader(ringRect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    if (isSchool) {
      // Takim Modlari: Gradyanli daire icinde hareketli kep + sallanan puskul + parilti
      final bgRect = Rect.fromCircle(center: center, radius: w * 0.40);
      final lightAccent = Color.lerp(accent, Colors.white, 0.22) ?? accent;
      canvas.drawCircle(
        center,
        w * 0.40,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [lightAccent, accent],
          ).createShader(bgRect),
      );

      canvas.save();
      canvas.translate(center.dx, center.dy - 0.7 * wave);
      canvas.rotate(0.06 * wave);

      // Kep ust elmas tablası
      final capTop = Path()
        ..moveTo(0, -h * 0.20)
        ..lineTo(w * 0.27, -h * 0.06)
        ..lineTo(0, h * 0.08)
        ..lineTo(-w * 0.27, -h * 0.06)
        ..close();
      canvas.drawPath(capTop, Paint()..color = Colors.white);

      // Kep alt kismi
      final capBase = Path()
        ..moveTo(-w * 0.16, h * 0.02)
        ..lineTo(-w * 0.16, h * 0.15)
        ..quadraticBezierTo(0, h * 0.23, w * 0.16, h * 0.15)
        ..lineTo(w * 0.16, h * 0.02)
        ..close();
      canvas.drawPath(capBase, Paint()..color = Colors.white.withOpacity(0.88));

      // Sallanan altin puskul
      final tasselSwing = w * 0.05 * wave;
      canvas.drawLine(
        Offset(w * 0.22, -h * 0.04),
        Offset(w * 0.23 + tasselSwing, h * 0.15),
        Paint()
          ..color = const Color(0xFFFFD54F)
          ..strokeWidth = 1.25
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(
        Offset(w * 0.23 + tasselSwing, h * 0.16),
        w * 0.045,
        Paint()..color = const Color(0xFFFFD54F),
      );

      canvas.restore();
    } else {
      // Il Birinciligi Modu: Gradyanli altin-zumrut rozet icinde parlayan sampiyonluk kupasi
      final bgRect = Rect.fromCircle(center: center, radius: w * 0.40);
      canvas.drawCircle(
        center,
        w * 0.40,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [accent.withOpacity(0.85), accent],
          ).createShader(bgRect),
      );

      canvas.save();
      canvas.translate(center.dx, center.dy - 0.8 * pulse);

      // Kupa kulplari
      final handlePaint = Paint()
        ..color = const Color(0xFFFFE082)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      canvas.drawArc(
        Rect.fromCenter(center: Offset(-w * 0.16, -h * 0.06), width: w * 0.14, height: h * 0.18),
        math.pi * 0.5,
        math.pi,
        false,
        handlePaint,
      );
      canvas.drawArc(
        Rect.fromCenter(center: Offset(w * 0.16, -h * 0.06), width: w * 0.14, height: h * 0.18),
        -math.pi * 0.5,
        math.pi,
        false,
        handlePaint,
      );

      // Kupa haznesi
      final cupRect = Rect.fromCenter(center: Offset(0, -h * 0.05), width: w * 0.30, height: h * 0.26);
      final cupRRect = RRect.fromRectAndCorners(
        cupRect,
        topLeft: const Radius.circular(2),
        topRight: const Radius.circular(2),
        bottomLeft: const Radius.circular(6),
        bottomRight: const Radius.circular(6),
      );
      canvas.drawRRect(
        cupRRect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFF9C4), Color(0xFFFFCA28), Color(0xFFFF8F00)],
          ).createShader(cupRect),
      );

      // Kayan parlama
      canvas.save();
      canvas.clipRRect(cupRRect);
      final sx = -w * 0.22 + w * 0.44 * phase;
      canvas.drawLine(
        Offset(sx, -h * 0.20),
        Offset(sx - 3, h * 0.12),
        Paint()
          ..color = Colors.white.withOpacity(0.65)
          ..strokeWidth = 2.0,
      );
      canvas.restore();

      // Sap ve kaide
      canvas.drawRect(
        Rect.fromCenter(center: Offset(0, h * 0.12), width: w * 0.08, height: h * 0.10),
        Paint()..color = const Color(0xFFFFCA28),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(0, h * 0.19), width: w * 0.26, height: h * 0.07),
          const Radius.circular(1.5),
        ),
        Paint()..color = const Color(0xFFFFE082),
      );

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ModernModeBadgePainter old) {
    return old.isSchool != isSchool || old.phase != phase || old.accent != accent;
  }
}


/// Mod secici buton ve acilir menude her modun kendi gercek logosunu
/// etrafinda donen zarif isik halkasi ve hafif nefes alma animasyonuyla gosterir.
class AnimatedModeLogoBadge extends StatefulWidget {
  final String modeKey; // 'il', 'school', 'analig'
  final double size;
  final Color ringColor;

  const AnimatedModeLogoBadge({
    super.key,
    required this.modeKey,
    required this.ringColor,
    this.size = 26,
  });

  @override
  State<AnimatedModeLogoBadge> createState() => _AnimatedModeLogoBadgeState();
}

class _AnimatedModeLogoBadgeState extends State<AnimatedModeLogoBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Widget _buildLogoImage(double imgSize) {
    switch (widget.modeKey) {
      case 'school':
        return Image.memory(
          kOkulSporlariLogoBytes,
          width: imgSize,
          height: imgSize,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
        );
      case 'analig':
        return Image.memory(
          kAnaligLogoBytes,
          width: imgSize,
          height: imgSize,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
        );
      default:
        return Image.asset(
          'assets/images/tbf_logo.png',
          width: imgSize,
          height: imgSize,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          errorBuilder: (_, __, ___) => Icon(
            Icons.emoji_events_rounded,
            size: imgSize * 0.85,
            color: widget.ringColor,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final innerSize = s * 0.88;
    final spec = AppUiTemplates.active;
    final isClassic = spec.id == 'classic';
    return SizedBox(
      width: s,
      height: s,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, child) {
          final wave = math.sin(_ctrl.value * 2 * math.pi);
          final scale = 1.0 + 0.035 * wave;
          return CustomPaint(
            painter: _ModeLogoRingPainter(
              phase: _ctrl.value,
              accent: widget.ringColor,
            ),
            child: Center(
              child: Transform.scale(
                scale: scale,
                child: child,
              ),
            ),
          );
        },
        child: isClassic
            ? Container(
                width: innerSize,
                height: innerSize,
                padding: EdgeInsets.all(s * 0.025),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: widget.ringColor.withOpacity(0.24),
                      blurRadius: 4,
                    ),
                  ],
                ),
                child: ClipOval(
                  child: Center(
                    child: _buildLogoImage(innerSize * 0.96),
                  ),
                ),
              )
            : Container(
                width: innerSize,
                height: innerSize,
                padding: EdgeInsets.all(s * 0.04),
                decoration: AppUiTemplates.iconPodDecorationFor(
                  spec,
                  bg: Colors.white,
                  border: widget.ringColor.withOpacity(0.85),
                  borderWidth: 1.2,
                ),
                clipBehavior: Clip.antiAlias,
                child: Center(
                  child: _buildLogoImage(innerSize * 0.88),
                ),
              ),
      ),
    );
  }
}

class _ModeLogoRingPainter extends CustomPainter {
  final double phase;
  final Color accent;

  _ModeLogoRingPainter({
    required this.phase,
    required this.accent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.47;

    // Hafif sabit alt halka
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = accent.withOpacity(0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Donen parlak isik halkasi
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(phase * 2 * math.pi);
    final ringRect = Rect.fromCircle(center: Offset.zero, radius: radius);
    canvas.drawArc(
      ringRect,
      0,
      math.pi * 1.25,
      false,
      Paint()
        ..shader = SweepGradient(
          colors: [accent.withOpacity(0.0), accent.withOpacity(0.92)],
        ).createShader(ringRect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ModeLogoRingPainter old) =>
      old.phase != phase || old.accent != accent;
}


/// "Kura Çek" butonu icin animasyonlu, hafifce sallanan ve parlayan modern kura zari ikonu.
class AnimatedDrawIcon extends StatefulWidget {
  final double size;
  final Color color;

  const AnimatedDrawIcon({
    super.key,
    this.size = 20,
    this.color = Colors.white,
  });

  @override
  State<AnimatedDrawIcon> createState() => _AnimatedDrawIconState();
}

class _AnimatedDrawIconState extends State<AnimatedDrawIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          return CustomPaint(
            painter: _AnimatedDrawDicePainter(
              phase: _ctrl.value,
              color: widget.color,
            ),
          );
        },
      ),
    );
  }
}

class _AnimatedDrawDicePainter extends CustomPainter {
  final double phase;
  final Color color;

  _AnimatedDrawDicePainter({
    required this.phase,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);
    final wave = math.sin(phase * 2 * math.pi);
    final pulse = 0.5 + 0.5 * wave;

    // Hafifce sallanan ve ziplayan zar hareketi
    final tilt = 0.22 * wave;
    final bounceY = -1.1 * wave.abs();

    canvas.save();
    canvas.translate(center.dx, center.dy + bounceY);
    canvas.rotate(tilt);

    final diceSize = w * 0.68;
    final rect = Rect.fromCenter(center: Offset.zero, width: diceSize, height: diceSize);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(diceSize * 0.24));

    // Zar govdesi (hafif saydam dolgu + net cerceve)
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = color.withOpacity(0.18)
        ..style = PaintingStyle.fill,
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.65,
    );

    // 5'li zar noktalari (parlayan)
    final dotR = diceSize * 0.095;
    final off = diceSize * 0.24;
    final dotPaint = Paint()..color = color;
    canvas.drawCircle(Offset.zero, dotR * (1.0 + 0.15 * pulse), dotPaint);
    canvas.drawCircle(Offset(-off, -off), dotR, dotPaint);
    canvas.drawCircle(Offset(off, -off), dotR, dotPaint);
    canvas.drawCircle(Offset(-off, off), dotR, dotPaint);
    canvas.drawCircle(Offset(off, off), dotR, dotPaint);

    canvas.restore();

    // Sag ustte parlayan altin kura yildizi (sparkle)
    final starCenter = Offset(w * 0.84, h * 0.16);
    final starR = w * (0.09 + 0.05 * pulse);
    final starPaint = Paint()
      ..color = const Color(0xFFFFD54F).withOpacity(0.65 + 0.35 * pulse)
      ..strokeWidth = 1.35
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(starCenter.dx - starR, starCenter.dy),
      Offset(starCenter.dx + starR, starCenter.dy),
      starPaint,
    );
    canvas.drawLine(
      Offset(starCenter.dx, starCenter.dy - starR),
      Offset(starCenter.dx, starCenter.dy + starR),
      starPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _AnimatedDrawDicePainter old) =>
      old.phase != phase || old.color != color;
}
