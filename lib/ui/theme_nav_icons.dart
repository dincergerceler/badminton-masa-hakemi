import 'dart:io' show Platform;
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'realistic_nav_icons.dart';

/// Varsayilan Klasik Zumrut + 10 uluslararasi badminton turnuvasi ikon paketi (toplam 11).
enum NavIconPack {
  classic3d,     // 0) Klasik Zumrut (varsayilan RealisticNavIcon)
  solarRally,    // 1) BWF World Tour Pro: Sampanya altin suzulen tuytop + lacivert yayin armasi
  emeraldCourt,  // 2) Shuttlecock Carbon & Emerald: Karbon kesim + zumrut kort cizgisi parlamasi
  crimsonSmash,  // 3) Grand Slam Crimson & Gold: Bordo sampiyona kalkani + altin smac izi
  azureFeather,  // 4) Olympic Court Arena: Capraz raket salinimi + elektrik mavi/kirmizi halka
  violetAce,     // 5) Pro Arena Titanium & Amber: Titanyum teknik kadran + kehribar skor nabzi
  goldPodium,    // 6) Classic All-England Heritage: Orman yesili-mor miras armasi + defne
  mintDrop,      // 7) Aero Court Cyan & Slate: Aerodinamik tuytop + turkuaz hiz cizgileri
  indigoTempo,   // 8) Midnight Shuttle Indigo: Gece kort radari + lila-mavi ralli dalgasi
  coralNet,      // 9) Daylight Tournament Crisp: Yuksek kontrast kobalt file + turuncu tuytop sekmesi
  alpineIce,     // 10) Nordic Badminton Minimal: Ince 1.25px Iskandinav geometrik kort & tuytop
}

bool get _isNavIconTestEnv {
  try {
    return Platform.environment.containsKey('FLUTTER_TEST');
  } catch (_) {
    return false;
  }
}

/// Secili arayuzun kendine ozgu animasyonlu badminton ikon paketini cizer.
/// index: 0=Turnuva, 1=Sporcular/Takimlar, 2=Maclar, 3=Puan/Eleme, 4=Hakemler
class ThemeNavIcon extends StatefulWidget {
  final int index;
  final bool selected;
  final NavIconPack pack;
  final Color primaryColor;
  final Color accentColor;
  final double size;

  const ThemeNavIcon({
    super.key,
    required this.index,
    required this.selected,
    required this.pack,
    required this.primaryColor,
    required this.accentColor,
    this.size = 28,
  });

  @override
  State<ThemeNavIcon> createState() => _ThemeNavIconState();
}

class _ThemeNavIconState extends State<ThemeNavIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: _durationForPack(widget.pack),
    );
    _syncAnimation();
  }

  Duration _durationForPack(NavIconPack p) {
    switch (p) {
      case NavIconPack.mintDrop:
      case NavIconPack.coralNet:
        return const Duration(milliseconds: 1800);
      case NavIconPack.crimsonSmash:
      case NavIconPack.violetAce:
        return const Duration(milliseconds: 2200);
      case NavIconPack.goldPodium:
      case NavIconPack.alpineIce:
        return const Duration(milliseconds: 2800);
      default:
        return const Duration(milliseconds: 2400);
    }
  }

  void _syncAnimation() {
    if (widget.pack == NavIconPack.classic3d) {
      _ctrl.stop();
      return;
    }
    if (widget.selected && !_isNavIconTestEnv) {
      if (!_ctrl.isAnimating) {
        _ctrl.repeat(reverse: true);
      }
    } else {
      _ctrl.stop();
      _ctrl.value = 0.0;
    }
  }

  @override
  void didUpdateWidget(covariant ThemeNavIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pack != widget.pack) {
      _ctrl.duration = _durationForPack(widget.pack);
    }
    if (oldWidget.selected != widget.selected || oldWidget.pack != widget.pack) {
      _syncAnimation();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.pack == NavIconPack.classic3d) {
      return RealisticNavIcon(
        index: widget.index,
        selected: widget.selected,
        size: widget.size,
      );
    }

    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        final phase = widget.selected ? _ctrl.value : 0.0;
        final wave = math.sin(phase * math.pi);
        double dx = 0;
        double dy = 0;
        double angle = 0;
        double scale = 1.0;

        if (widget.selected && phase > 0) {
          switch (widget.pack) {
            case NavIconPack.solarRally:
              // Suzulen tuytop hafif dikey yukselis
              dy = -1.6 * wave;
              break;
            case NavIconPack.azureFeather:
              // Capraz raket hafif salinim
              angle = 0.08 * math.sin(phase * 2 * math.pi);
              break;
            case NavIconPack.emeraldCourt:
              // Kort cizgisi nabiz olcegi
              scale = 1.0 + 0.045 * wave;
              break;
            case NavIconPack.alpineIce:
              // Minimal Iskandinav sarkac
              angle = 0.045 * math.sin(phase * 2 * math.pi);
              break;
            case NavIconPack.crimsonSmash:
              // Smac enerjisi vurgu sekmesi
              scale = 1.0 + 0.06 * wave;
              dy = -1.2 * wave;
              break;
            case NavIconPack.mintDrop:
              // Aerodinamik yatay kayma
              dx = 1.4 * math.sin(phase * 2 * math.pi);
              break;
            case NavIconPack.goldPodium:
              // Klasik miras dingin nefes
              scale = 1.0 + 0.035 * wave;
              break;
            case NavIconPack.coralNet:
              // File uzerinde tuytop sekmesi
              dy = -2.0 * wave.abs();
              break;
            case NavIconPack.indigoTempo:
              // Ralli tempo ritmi
              scale = 1.0 + 0.04 * wave;
              angle = -0.04 * wave;
              break;
            case NavIconPack.violetAce:
              // Hakem masasi teknik nabiz
              scale = 1.0 + 0.038 * wave;
              break;
            case NavIconPack.classic3d:
              break;
          }
        }

        return Transform.translate(
          offset: Offset(dx, dy),
          child: Transform.rotate(
            angle: angle,
            child: Transform.scale(
              scale: scale,
              child: SizedBox(
                width: widget.size,
                height: widget.size,
                child: CustomPaint(
                  painter: _PackNavIconPainter(
                    index: widget.index,
                    selected: widget.selected,
                    pack: widget.pack,
                    primary: widget.primaryColor,
                    accent: widget.accentColor,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PackNavIconPainter extends CustomPainter {
  final int index;
  final bool selected;
  final NavIconPack pack;
  final Color primary;
  final Color accent;

  _PackNavIconPainter({
    required this.index,
    required this.selected,
    required this.pack,
    required this.primary,
    required this.accent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    switch (pack) {
      case NavIconPack.solarRally:
        _paintSolarRally(canvas, size);
        break;
      case NavIconPack.emeraldCourt:
        _paintEmeraldCourt(canvas, size);
        break;
      case NavIconPack.crimsonSmash:
        _paintCrimsonSmash(canvas, size);
        break;
      case NavIconPack.azureFeather:
        _paintAzureFeather(canvas, size);
        break;
      case NavIconPack.violetAce:
        _paintVioletAce(canvas, size);
        break;
      case NavIconPack.goldPodium:
        _paintGoldPodium(canvas, size);
        break;
      case NavIconPack.mintDrop:
        _paintMintDrop(canvas, size);
        break;
      case NavIconPack.indigoTempo:
        _paintIndigoTempo(canvas, size);
        break;
      case NavIconPack.coralNet:
        _paintCoralNet(canvas, size);
        break;
      case NavIconPack.alpineIce:
        _paintAlpineIce(canvas, size);
        break;
      case NavIconPack.classic3d:
        break;
    }
  }

  // ---------------------------------------------------------------------------
  // 1) SOLAR RALLY PRO — Asimetrik Kesimli Enerjik Spor Kapsulu
  // ---------------------------------------------------------------------------
  void _paintSolarRally(Canvas canvas, Size s) {
    final w = s.width;
    final h = s.height;

    final rr = RRect.fromRectAndCorners(
      Rect.fromLTWH(w * 0.07, h * 0.07, w * 0.86, h * 0.86),
      topLeft: Radius.circular(w * 0.34),
      bottomRight: Radius.circular(w * 0.34),
      topRight: Radius.circular(w * 0.10),
      bottomLeft: Radius.circular(w * 0.10),
    );

    if (selected) {
      canvas.drawRRect(
        rr,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [primary, accent],
          ).createShader(Offset.zero & s),
      );
      canvas.drawLine(
        Offset(w * 0.18, h * 0.24),
        Offset(w * 0.36, h * 0.14),
        Paint()
          ..color = Colors.white.withOpacity(0.55)
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round,
      );
    } else {
      canvas.drawRRect(rr, Paint()..color = primary.withOpacity(0.10));
      canvas.drawRRect(
        rr,
        Paint()
          ..color = primary.withOpacity(0.32)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.25,
      );
    }

    _drawBadmintonGlyph(
      canvas,
      s,
      strokeColor: selected ? Colors.white : primary,
      accentColor: selected ? const Color(0xFFFFEDD5) : accent,
      strokeWidth: 1.8,
      filled: selected,
    );
  }

  // ---------------------------------------------------------------------------
  // 2) EMERALD GRAND COURT — Kesik Kose Kort Karesi + Lazer Servis Cizgisi
  // ---------------------------------------------------------------------------
  void _paintEmeraldCourt(Canvas canvas, Size s) {
    final w = s.width;
    final h = s.height;
    final cut = w * 0.22;

    final frame = Path()
      ..moveTo(cut, h * 0.07)
      ..lineTo(w - cut, h * 0.07)
      ..lineTo(w * 0.93, cut)
      ..lineTo(w * 0.93, h - cut)
      ..lineTo(w - cut, h * 0.93)
      ..lineTo(cut, h * 0.93)
      ..lineTo(w * 0.07, h - cut)
      ..lineTo(w * 0.07, cut)
      ..close();

    if (selected) {
      canvas.drawPath(
        frame,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [primary, const Color(0xFF059669)],
          ).createShader(Offset.zero & s),
      );
      canvas.drawPath(
        frame,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
      canvas.drawCircle(Offset(w * 0.78, h * 0.20), w * 0.06, Paint()..color = accent);
    } else {
      canvas.drawPath(frame, Paint()..color = primary.withOpacity(0.09));
      canvas.drawPath(
        frame,
        Paint()
          ..color = primary.withOpacity(0.40)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.25,
      );
    }

    _drawBadmintonGlyph(
      canvas,
      s,
      strokeColor: selected ? Colors.white : primary,
      accentColor: selected ? const Color(0xFFECFCCB) : accent,
      strokeWidth: 1.75,
      filled: selected,
    );
  }

  // ---------------------------------------------------------------------------
  // 3) CRIMSON SMASH ARENA — Stadyum Kalkan Armasi + Altin Ust Serit
  // ---------------------------------------------------------------------------
  void _paintCrimsonSmash(Canvas canvas, Size s) {
    final w = s.width;
    final h = s.height;

    final shield = Path()
      ..moveTo(w * 0.50, h * 0.05)
      ..lineTo(w * 0.90, h * 0.18)
      ..lineTo(w * 0.86, h * 0.60)
      ..quadraticBezierTo(w * 0.78, h * 0.85, w * 0.50, h * 0.95)
      ..quadraticBezierTo(w * 0.22, h * 0.85, w * 0.14, h * 0.60)
      ..lineTo(w * 0.10, h * 0.18)
      ..close();

    canvas.drawPath(
      shield,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: selected
              ? [primary, const Color(0xFF991B1B)]
              : [const Color(0xFF334155), const Color(0xFF1E293B)],
        ).createShader(Offset.zero & s),
    );

    canvas.save();
    canvas.clipPath(shield);
    canvas.drawRect(
      Rect.fromLTWH(0, h * 0.05, w, h * 0.13),
      Paint()..color = (selected ? accent : Colors.white24).withOpacity(0.9),
    );
    canvas.restore();

    canvas.drawPath(
      shield,
      Paint()
        ..color = selected ? accent : const Color(0xFF64748B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected ? 1.65 : 1.1,
    );

    _drawBadmintonGlyph(
      canvas,
      s,
      strokeColor: Colors.white,
      accentColor: selected ? const Color(0xFFFEF08A) : const Color(0xFFE2E8F0),
      strokeWidth: 1.7,
      filled: true,
    );
  }

  // ---------------------------------------------------------------------------
  // 4) AZURE FEATHER DRIFT — Ruzgar Halkasi + Ucan Tuy Damlasi
  // ---------------------------------------------------------------------------
  void _paintAzureFeather(Canvas canvas, Size s) {
    final w = s.width;
    final h = s.height;
    final c = Offset(w / 2, h / 2);

    canvas.drawCircle(
      c,
      w * 0.44,
      Paint()
        ..shader = selected
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [primary, accent],
              ).createShader(Rect.fromCircle(center: c, radius: w * 0.44))
            : null
        ..color = selected ? primary : primary.withOpacity(0.10),
    );

    final arcRect = Rect.fromCircle(center: c, radius: w * 0.43);
    canvas.drawArc(
      arcRect,
      -math.pi * 0.78,
      math.pi * 1.55,
      false,
      Paint()
        ..color = selected ? Colors.white.withOpacity(0.85) : primary.withOpacity(0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected ? 2.0 : 1.35
        ..strokeCap = StrokeCap.round,
    );

    if (selected) {
      canvas.drawCircle(Offset(w * 0.82, h * 0.22), w * 0.075, Paint()..color = const Color(0xFFFDF2F8));
    }

    _drawBadmintonGlyph(
      canvas,
      s,
      strokeColor: selected ? Colors.white : primary,
      accentColor: selected ? const Color(0xFFFCE7F3) : accent,
      strokeWidth: 1.75,
      filled: selected,
    );
  }

  // ---------------------------------------------------------------------------
  // 5) VIOLET ACE STUDIO — Ters Asimetrik Elmas-Sekizgen + Neon Parilti
  // ---------------------------------------------------------------------------
  void _paintVioletAce(Canvas canvas, Size s) {
    final w = s.width;
    final h = s.height;
    final c = Offset(w / 2, h / 2);
    final r = w * 0.46;

    final oct = Path();
    for (int i = 0; i < 8; i++) {
      final angle = (math.pi / 8) + i * (math.pi / 4);
      final pt = Offset(c.dx + r * math.cos(angle), c.dy + r * math.sin(angle));
      if (i == 0) {
        oct.moveTo(pt.dx, pt.dy);
      } else {
        oct.lineTo(pt.dx, pt.dy);
      }
    }
    oct.close();

    if (selected) {
      canvas.drawPath(
        oct,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [primary, accent],
          ).createShader(Offset.zero & s),
      );
      canvas.drawPath(
        oct,
        Paint()
          ..color = const Color(0xFFCFFAFE)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    } else {
      canvas.drawPath(oct, Paint()..color = primary.withOpacity(0.10));
      canvas.drawPath(
        oct,
        Paint()
          ..color = primary.withOpacity(0.36)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.25,
      );
    }

    _drawBadmintonGlyph(
      canvas,
      s,
      strokeColor: selected ? Colors.white : primary,
      accentColor: selected ? const Color(0xFFCFFAFE) : accent,
      strokeWidth: 1.75,
      filled: selected,
    );
  }

  // ---------------------------------------------------------------------------
  // 6) GOLDEN PODIUM CUP — Madalya Cemberi + Altin Tac Elmas Noktasi
  // ---------------------------------------------------------------------------
  void _paintGoldPodium(Canvas canvas, Size s) {
    final w = s.width;
    final h = s.height;
    final c = Offset(w / 2, h / 2);

    canvas.drawCircle(
      c,
      w * 0.44,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: selected
              ? [const Color(0xFFD97706), const Color(0xFFB45309)]
              : [const Color(0xFFFEF3C7), const Color(0xFFFDE68A).withOpacity(0.55)],
        ).createShader(Rect.fromCircle(center: c, radius: w * 0.44)),
    );

    // Ic altin madalya cemberi
    canvas.drawCircle(
      c,
      w * 0.38,
      Paint()
        ..color = selected ? const Color(0xFFFEF08A).withOpacity(0.75) : primary.withOpacity(0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    if (selected) {
      final diamond = Path()
        ..moveTo(w * 0.50, h * 0.03)
        ..lineTo(w * 0.57, h * 0.11)
        ..lineTo(w * 0.50, h * 0.17)
        ..lineTo(w * 0.43, h * 0.11)
        ..close();
      canvas.drawPath(diamond, Paint()..color = const Color(0xFFFEF9C3));
    }

    _drawBadmintonGlyph(
      canvas,
      s,
      strokeColor: selected ? Colors.white : accent,
      accentColor: selected ? const Color(0xFFFEF08A) : primary,
      strokeWidth: 1.75,
      filled: selected,
    );
  }

  // ---------------------------------------------------------------------------
  // 7) MINT DROP SHOT — Ustten Yayli Yaprak/File Rozeti + Drop Vurgusu
  // ---------------------------------------------------------------------------
  void _paintMintDrop(Canvas canvas, Size s) {
    final w = s.width;
    final h = s.height;

    final rr = RRect.fromRectAndCorners(
      Rect.fromLTWH(w * 0.07, h * 0.08, w * 0.86, h * 0.84),
      topLeft: Radius.circular(w * 0.42),
      topRight: Radius.circular(w * 0.42),
      bottomLeft: Radius.circular(w * 0.12),
      bottomRight: Radius.circular(w * 0.12),
    );

    if (selected) {
      canvas.drawRRect(
        rr,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [primary, const Color(0xFF0F766E)],
          ).createShader(Offset.zero & s),
      );
      canvas.drawLine(
        Offset(w * 0.18, h * 0.82),
        Offset(w * 0.82, h * 0.82),
        Paint()
          ..color = accent
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round,
      );
    } else {
      canvas.drawRRect(rr, Paint()..color = primary.withOpacity(0.10));
      canvas.drawRRect(
        rr,
        Paint()
          ..color = primary.withOpacity(0.36)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.25,
      );
    }

    _drawBadmintonGlyph(
      canvas,
      s,
      strokeColor: selected ? Colors.white : primary,
      accentColor: selected ? const Color(0xFFFFE4E6) : accent,
      strokeWidth: 1.75,
      filled: selected,
    );
  }

  // ---------------------------------------------------------------------------
  // 8) INDIGO TEMPO DRIVE — Squircle Kronometre Kadrani + Tempo Cizgileri
  // ---------------------------------------------------------------------------
  void _paintIndigoTempo(Canvas canvas, Size s) {
    final w = s.width;
    final h = s.height;

    final rect = Rect.fromLTWH(w * 0.08, h * 0.08, w * 0.84, h * 0.84);
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(w * 0.28));

    if (selected) {
      canvas.drawRRect(
        rr,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [primary, const Color(0xFF312E81)],
          ).createShader(rect),
      );
      // Tempo kose isaretleri
      final tickP = Paint()
        ..color = accent
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(w * 0.50, h * 0.04), Offset(w * 0.50, h * 0.12), tickP);
      canvas.drawLine(Offset(w * 0.90, h * 0.50), Offset(w * 0.96, h * 0.50), tickP);
    } else {
      canvas.drawRRect(rr, Paint()..color = primary.withOpacity(0.09));
      canvas.drawRRect(
        rr,
        Paint()
          ..color = primary.withOpacity(0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.25,
      );
    }

    _drawBadmintonGlyph(
      canvas,
      s,
      strokeColor: selected ? Colors.white : primary,
      accentColor: selected ? const Color(0xFFA7F3D0) : accent,
      strokeWidth: 1.75,
      filled: selected,
    );
  }

  // ---------------------------------------------------------------------------
  // 9) CORAL NET BREEZE — Gun Batimi Damla-Yaprak Kose + File Seridi
  // ---------------------------------------------------------------------------
  void _paintCoralNet(Canvas canvas, Size s) {
    final w = s.width;
    final h = s.height;

    final rr = RRect.fromRectAndCorners(
      Rect.fromLTWH(w * 0.07, h * 0.07, w * 0.86, h * 0.86),
      topLeft: Radius.circular(w * 0.34),
      topRight: Radius.circular(w * 0.34),
      bottomRight: Radius.circular(w * 0.34),
      bottomLeft: Radius.circular(w * 0.08),
    );

    if (selected) {
      canvas.drawRRect(
        rr,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [primary, const Color(0xFFF59E0B)],
          ).createShader(Offset.zero & s),
      );
      canvas.drawRRect(
        rr,
        Paint()
          ..color = Colors.white.withOpacity(0.75)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.35,
      );
    } else {
      canvas.drawRRect(rr, Paint()..color = primary.withOpacity(0.11));
      canvas.drawRRect(
        rr,
        Paint()
          ..color = primary.withOpacity(0.38)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.25,
      );
    }

    _drawBadmintonGlyph(
      canvas,
      s,
      strokeColor: selected ? Colors.white : primary,
      accentColor: selected ? const Color(0xFFE0F2FE) : accent,
      strokeWidth: 1.75,
      filled: selected,
    );
  }

  // ---------------------------------------------------------------------------
  // 10) ALPINE ICE PRECISION — Kristal Altigen + Buzul Lazer Kesiti
  // ---------------------------------------------------------------------------
  void _paintAlpineIce(Canvas canvas, Size s) {
    final w = s.width;
    final h = s.height;
    final c = Offset(w / 2, h / 2);
    final r = w * 0.46;

    final hex = Path();
    for (int i = 0; i < 6; i++) {
      final a = -math.pi / 2 + i * (math.pi / 3);
      final pt = Offset(c.dx + r * math.cos(a), c.dy + r * math.sin(a));
      if (i == 0) {
        hex.moveTo(pt.dx, pt.dy);
      } else {
        hex.lineTo(pt.dx, pt.dy);
      }
    }
    hex.close();

    if (selected) {
      canvas.drawPath(
        hex,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [accent, primary],
          ).createShader(Offset.zero & s),
      );
      canvas.drawPath(
        hex,
        Paint()
          ..color = const Color(0xFFE0F2FE)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.75,
      );
    } else {
      canvas.drawPath(hex, Paint()..color = accent.withOpacity(0.09));
      canvas.drawPath(
        hex,
        Paint()
          ..color = primary.withOpacity(0.38)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.25,
      );
    }

    _drawBadmintonGlyph(
      canvas,
      s,
      strokeColor: selected ? Colors.white : primary,
      accentColor: selected ? const Color(0xFFCCFBF1) : accent,
      strokeWidth: 1.75,
      filled: selected,
    );
  }

  /// Her 5 sekme icin badmintona ozgu net vektor ikonlar:
  /// 0: Kupa / Turnuva
  /// 1: Sporcular / Takim (cift sporcu silueti)
  /// 2: Tuy Top (Shuttlecock) (Maclar)
  /// 3: Podyum / Derece (Puan / Eleme)
  /// 4: Hakem Yaka Karti (Hakemler)
  void _drawBadmintonGlyph(
    Canvas canvas,
    Size s, {
    required Color strokeColor,
    required Color accentColor,
    required double strokeWidth,
    required bool filled,
  }) {
    final w = s.width;
    final h = s.height;
    final stroke = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final accentStroke = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fillP = Paint()..color = strokeColor.withOpacity(filled ? 0.22 : 0.12);

    switch (index) {
      case 0: // Turnuva Kupasi
        final cup = Path()
          ..moveTo(w * 0.34, h * 0.29)
          ..lineTo(w * 0.66, h * 0.29)
          ..lineTo(w * 0.61, h * 0.54)
          ..quadraticBezierTo(w * 0.50, h * 0.63, w * 0.39, h * 0.54)
          ..close();
        canvas.drawPath(cup, fillP);
        canvas.drawPath(cup, stroke);
        canvas.drawArc(
          Rect.fromLTWH(w * 0.24, h * 0.31, w * 0.12, h * 0.17),
          math.pi * 0.5,
          math.pi,
          false,
          accentStroke,
        );
        canvas.drawArc(
          Rect.fromLTWH(w * 0.64, h * 0.31, w * 0.12, h * 0.17),
          -math.pi * 0.5,
          math.pi,
          false,
          accentStroke,
        );
        canvas.drawLine(Offset(w * 0.50, h * 0.60), Offset(w * 0.50, h * 0.72), stroke);
        canvas.drawLine(Offset(w * 0.36, h * 0.73), Offset(w * 0.64, h * 0.73), stroke);
        break;

      case 1: // Sporcular / Takimlar
        canvas.drawCircle(Offset(w * 0.42, h * 0.38), w * 0.10, fillP);
        canvas.drawCircle(Offset(w * 0.42, h * 0.38), w * 0.10, stroke);
        canvas.drawCircle(Offset(w * 0.63, h * 0.42), w * 0.08, accentStroke);
        final body1 = Path()
          ..moveTo(w * 0.25, h * 0.71)
          ..quadraticBezierTo(w * 0.42, h * 0.51, w * 0.59, h * 0.71);
        canvas.drawPath(body1, stroke);
        final body2 = Path()
          ..moveTo(w * 0.55, h * 0.69)
          ..quadraticBezierTo(w * 0.66, h * 0.54, w * 0.76, h * 0.69);
        canvas.drawPath(body2, accentStroke);
        break;

      case 2: // Maclar — Badminton Tuy Top (Shuttlecock)
        final cork = Rect.fromCenter(
          center: Offset(w * 0.50, h * 0.67),
          width: w * 0.22,
          height: h * 0.16,
        );
        canvas.drawArc(cork, 0, math.pi, true, Paint()..color = accentColor);
        canvas.drawArc(cork, 0, math.pi, false, stroke);
        final skirt = Path()
          ..moveTo(w * 0.39, h * 0.64)
          ..lineTo(w * 0.28, h * 0.29)
          ..lineTo(w * 0.50, h * 0.34)
          ..lineTo(w * 0.72, h * 0.29)
          ..lineTo(w * 0.61, h * 0.64)
          ..close();
        canvas.drawPath(skirt, fillP);
        canvas.drawPath(skirt, stroke);
        canvas.drawLine(Offset(w * 0.50, h * 0.34), Offset(w * 0.50, h * 0.64), accentStroke);
        canvas.drawLine(Offset(w * 0.35, h * 0.50), Offset(w * 0.65, h * 0.50), accentStroke);
        break;

      case 3: // Puan / Eleme — Podyum & Derece
        final r1 = Rect.fromLTWH(w * 0.41, h * 0.32, w * 0.18, h * 0.41);
        final r2 = Rect.fromLTWH(w * 0.22, h * 0.47, w * 0.18, h * 0.26);
        final r3 = Rect.fromLTWH(w * 0.60, h * 0.54, w * 0.18, h * 0.19);
        canvas.drawRect(r1, fillP);
        canvas.drawRect(r1, accentStroke);
        canvas.drawRect(r2, stroke);
        canvas.drawRect(r3, stroke);
        canvas.drawCircle(Offset(w * 0.50, h * 0.24), w * 0.045, Paint()..color = accentColor);
        break;

      case 4: // Hakemler — Hakem Yaka Karti
      default:
        final card = RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.26, h * 0.32, w * 0.48, h * 0.42),
          const Radius.circular(3.5),
        );
        canvas.drawRRect(card, fillP);
        canvas.drawRRect(card, stroke);
        canvas.drawLine(Offset(w * 0.42, h * 0.23), Offset(w * 0.58, h * 0.23), accentStroke);
        canvas.drawLine(Offset(w * 0.50, h * 0.23), Offset(w * 0.50, h * 0.32), accentStroke);
        canvas.drawCircle(Offset(w * 0.40, h * 0.48), w * 0.06, accentStroke);
        canvas.drawLine(Offset(w * 0.51, h * 0.45), Offset(w * 0.66, h * 0.45), stroke);
        canvas.drawLine(Offset(w * 0.51, h * 0.55), Offset(w * 0.64, h * 0.55), stroke);
        canvas.drawLine(Offset(w * 0.34, h * 0.64), Offset(w * 0.66, h * 0.64), accentStroke);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _PackNavIconPainter oldDelegate) =>
      oldDelegate.index != index ||
      oldDelegate.selected != selected ||
      oldDelegate.pack != pack ||
      oldDelegate.primary != primary ||
      oldDelegate.accent != accent;
}
