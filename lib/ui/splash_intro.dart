import 'dart:io';
import 'dart:ffi' as ffi;
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/embedded_logos.dart';

/// Uygulama ilk acildiginda gorunen modern, hareketli acilis introsu.

bool _screenBoundsAppliedOnce = false;
bool _isCustomFullscreen = false;

int _findAppHwnd(ffi.DynamicLibrary user32) {
  final getForegroundWindow = user32.lookupFunction<
      ffi.IntPtr Function(),
      int Function()>('GetForegroundWindow');
  final getActiveWindow = user32.lookupFunction<
      ffi.IntPtr Function(),
      int Function()>('GetActiveWindow');
  final findWindowW = user32.lookupFunction<
      ffi.IntPtr Function(ffi.Pointer<ffi.Uint16>, ffi.Pointer<ffi.Uint16>),
      int Function(ffi.Pointer<ffi.Uint16>, ffi.Pointer<ffi.Uint16>)>('FindWindowW');

  int hwnd = getForegroundWindow();
  if (hwnd != 0) return hwnd;
  hwnd = getActiveWindow();
  if (hwnd != 0) return hwnd;

  try {
    final kernel32 = ffi.DynamicLibrary.open('kernel32.dll');
    final localAlloc = kernel32.lookupFunction<
        ffi.Pointer<ffi.Uint16> Function(ffi.Uint32, ffi.IntPtr),
        ffi.Pointer<ffi.Uint16> Function(int, int)>('LocalAlloc');
    final localFree = kernel32.lookupFunction<
        ffi.IntPtr Function(ffi.Pointer<ffi.Uint16>),
        int Function(ffi.Pointer<ffi.Uint16>)>('LocalFree');
    const title = 'Badminton Masa Hakemi - Turnuva Yönetim Ve Hakemlik Sistemi';
    final units = title.codeUnits;
    final ptr = localAlloc(0x0040, (units.length + 1) * 2);
    if (ptr.address != 0) {
      for (int i = 0; i < units.length; i++) {
        ptr[i] = units[i];
      }
      ptr[units.length] = 0;
      hwnd = findWindowW(ffi.nullptr, ptr);
      localFree(ptr);
    }
  } catch (_) {}
  return hwnd;
}

void _ensureNativeTitlebar(int hwnd, ffi.DynamicLibrary user32) {
  try {
    final getWindowLongPtrW = user32.lookupFunction<
        ffi.IntPtr Function(ffi.IntPtr, ffi.Int32),
        int Function(int, int)>('GetWindowLongPtrW');
    final setWindowLongPtrW = user32.lookupFunction<
        ffi.IntPtr Function(ffi.IntPtr, ffi.Int32, ffi.IntPtr),
        int Function(int, int, int)>('SetWindowLongPtrW');
    final setWindowPos = user32.lookupFunction<
        ffi.Int32 Function(
          ffi.IntPtr,
          ffi.IntPtr,
          ffi.Int32,
          ffi.Int32,
          ffi.Int32,
          ffi.Int32,
          ffi.Uint32,
        ),
        int Function(int, int, int, int, int, int, int)>('SetWindowPos');

    const int gwlStyle = -16;
    const int wsOverlappedWindow = 0x00CF0000;
    final int wsPopup = uncheckedInt(0x80000000);

    final currentStyle = getWindowLongPtrW(hwnd, gwlStyle);
    final nextStyle = (currentStyle & ~wsPopup) | wsOverlappedWindow;
    setWindowLongPtrW(hwnd, gwlStyle, nextStyle);

    // SWP_FRAMECHANGED | SWP_NOZORDER | SWP_NOOWNERZORDER | SWP_NOACTIVATE | SWP_NOMOVE | SWP_NOSIZE
    const int swpFlags = 0x0020 | 0x0004 | 0x0200 | 0x0010 | 0x0002 | 0x0001;
    setWindowPos(hwnd, 0, 0, 0, 0, 0, swpFlags);
  } catch (_) {}
}

int uncheckedInt(int v) => v.toSigned(64);

void _applyTrueFullscreenOnLaunch() {
  if (!Platform.isWindows || _screenBoundsAppliedOnce) return;
  try {
    final user32 = ffi.DynamicLibrary.open('user32.dll');
    final kernel32 = ffi.DynamicLibrary.open('kernel32.dll');

    final getSystemMetrics = user32.lookupFunction<
        ffi.Int32 Function(ffi.Int32),
        int Function(int)>('GetSystemMetrics');
    final setWindowPos = user32.lookupFunction<
        ffi.Int32 Function(
          ffi.IntPtr,
          ffi.IntPtr,
          ffi.Int32,
          ffi.Int32,
          ffi.Int32,
          ffi.Int32,
          ffi.Uint32,
        ),
        int Function(int, int, int, int, int, int, int)>('SetWindowPos');
    final showWindow = user32.lookupFunction<
        ffi.Int32 Function(ffi.IntPtr, ffi.Int32),
        int Function(int, int)>('ShowWindow');

    final int screenWidth = getSystemMetrics(0); // SM_CXSCREEN
    final int screenHeight = getSystemMetrics(1); // SM_CYSCREEN
    if (screenWidth <= 0 || screenHeight <= 0) return;

    final int hwnd = _findAppHwnd(user32);
    if (hwnd == 0) return;

    try {
      const title = 'Badminton Masa Hakemi - Turnuva Yönetim Ve Hakemlik Sistemi';
      final localAlloc = kernel32.lookupFunction<
          ffi.Pointer<ffi.Uint16> Function(ffi.Uint32, ffi.IntPtr),
          ffi.Pointer<ffi.Uint16> Function(int, int)>('LocalAlloc');
      final localFree = kernel32.lookupFunction<
          ffi.IntPtr Function(ffi.Pointer<ffi.Uint16>),
          int Function(ffi.Pointer<ffi.Uint16>)>('LocalFree');
      final setWindowTextW = user32.lookupFunction<
          ffi.Int32 Function(ffi.IntPtr, ffi.Pointer<ffi.Uint16>),
          int Function(int, ffi.Pointer<ffi.Uint16>)>('SetWindowTextW');

      final units = title.codeUnits;
      final ptr = localAlloc(0x0040, (units.length + 1) * 2);
      if (ptr.address != 0) {
        for (int i = 0; i < units.length; i++) {
          ptr[i] = units[i];
        }
        ptr[units.length] = 0;
        setWindowTextW(hwnd, ptr);
        localFree(ptr);
      }
    } catch (_) {}

    // Windows yerel baslik cubugunu (Title Bar) aktif tut ve pencereyi en uygun pencereli boyutta ac
    _ensureNativeTitlebar(hwnd, user32);
    showWindow(hwnd, 1); // SW_SHOWNORMAL

    final int winW = (screenWidth * 0.92).round().clamp(1120, screenWidth);
    final int winH = (screenHeight * 0.88).round().clamp(680, screenHeight);
    final int posX = ((screenWidth - winW) / 2).round().clamp(0, screenWidth);
    final int posY = ((screenHeight - winH) / 2).round().clamp(0, screenHeight);

    const int swpNoZOrder = 0x0004;
    const int swpNoActivate = 0x0010;
    setWindowPos(
      hwnd,
      0,
      posX,
      posY,
      winW,
      winH,
      swpNoZOrder | swpNoActivate,
    );
    _isCustomFullscreen = false;
    _screenBoundsAppliedOnce = true;
  } catch (_) {}
}

final class _SavedWinRect extends ffi.Struct {
  @ffi.Int32()
  external int left;
  @ffi.Int32()
  external int top;
  @ffi.Int32()
  external int right;
  @ffi.Int32()
  external int bottom;
}

int? _savedWinX;
int? _savedWinY;
int? _savedWinW;
int? _savedWinH;

void _captureCurrentWindowRect(int hwnd, ffi.DynamicLibrary user32) {
  try {
    final calloc = ffi.DynamicLibrary.open('kernel32.dll').lookupFunction<
        ffi.Pointer<ffi.Uint8> Function(ffi.Uint32, ffi.IntPtr),
        ffi.Pointer<ffi.Uint8> Function(int, int)>('LocalAlloc');
    final localFree = ffi.DynamicLibrary.open('kernel32.dll').lookupFunction<
        ffi.IntPtr Function(ffi.Pointer<ffi.Uint8>),
        int Function(ffi.Pointer<ffi.Uint8>)>('LocalFree');
    final getWindowRect = user32.lookupFunction<
        ffi.Int32 Function(ffi.IntPtr, ffi.Pointer<_SavedWinRect>),
        int Function(int, ffi.Pointer<_SavedWinRect>)>('GetWindowRect');

    final mem = calloc(0x0040, ffi.sizeOf<_SavedWinRect>());
    if (mem.address != 0) {
      final rectPtr = mem.cast<_SavedWinRect>();
      if (getWindowRect(hwnd, rectPtr) != 0) {
        final r = rectPtr.ref;
        final w = r.right - r.left;
        final h = r.bottom - r.top;
        if (w >= 400 && h >= 300) {
          _savedWinX = r.left;
          _savedWinY = r.top;
          _savedWinW = w;
          _savedWinH = h;
        }
      }
      localFree(mem);
    }
  } catch (_) {}
}

bool toggleAppFullscreenMode() {
  if (!Platform.isWindows) return _isCustomFullscreen;
  try {
    final user32 = ffi.DynamicLibrary.open('user32.dll');
    final getSystemMetrics = user32.lookupFunction<
        ffi.Int32 Function(ffi.Int32),
        int Function(int)>('GetSystemMetrics');
    final getWindowLongPtrW = user32.lookupFunction<
        ffi.IntPtr Function(ffi.IntPtr, ffi.Int32),
        int Function(int, int)>('GetWindowLongPtrW');
    final setWindowLongPtrW = user32.lookupFunction<
        ffi.IntPtr Function(ffi.IntPtr, ffi.Int32, ffi.IntPtr),
        int Function(int, int, int)>('SetWindowLongPtrW');
    final setWindowPos = user32.lookupFunction<
        ffi.Int32 Function(
          ffi.IntPtr,
          ffi.IntPtr,
          ffi.Int32,
          ffi.Int32,
          ffi.Int32,
          ffi.Int32,
          ffi.Uint32,
        ),
        int Function(int, int, int, int, int, int, int)>('SetWindowPos');
    final showWindow = user32.lookupFunction<
        ffi.Int32 Function(ffi.IntPtr, ffi.Int32),
        int Function(int, int)>('ShowWindow');

    final int hwnd = _findAppHwnd(user32);
    if (hwnd == 0) return _isCustomFullscreen;

    const int gwlStyle = -16;
    const int wsOverlappedWindow = 0x00CF0000;
    const int wsCaption = 0x00C00000;
    const int wsThickFrame = 0x00040000;
    const int wsMinimizeBox = 0x00020000;
    const int wsMaximizeBox = 0x00010000;
    const int wsSysMenu = 0x00080000;
    final int wsPopup = uncheckedInt(0x80000000);

    const int swpNoZOrder = 0x0004;
    const int swpNoActivate = 0x0010;
    const int swpFrameChanged = 0x0020;

    final nextFullscreen = !_isCustomFullscreen;
    if (nextFullscreen) {
      _captureCurrentWindowRect(hwnd, user32);
      showWindow(hwnd, 1); // SW_SHOWNORMAL onceki boyutu sabitlemek icin

      final int screenW = getSystemMetrics(0);
      final int screenH = getSystemMetrics(1);

      final currentStyle = getWindowLongPtrW(hwnd, gwlStyle);
      final borderlessStyle = (currentStyle &
              ~(wsCaption | wsThickFrame | wsMinimizeBox | wsMaximizeBox | wsSysMenu)) |
          wsPopup;
      setWindowLongPtrW(hwnd, gwlStyle, borderlessStyle);

      setWindowPos(
        hwnd,
        0,
        0,
        0,
        screenW > 0 ? screenW : 1920,
        screenH > 0 ? screenH : 1080,
        swpNoZOrder | swpNoActivate | swpFrameChanged,
      );
    } else {
      final currentStyle = getWindowLongPtrW(hwnd, gwlStyle);
      final restoredStyle = (currentStyle & ~wsPopup) | wsOverlappedWindow;
      setWindowLongPtrW(hwnd, gwlStyle, restoredStyle);

      final int screenWidth = getSystemMetrics(0);
      final int screenHeight = getSystemMetrics(1);
      final int fallbackW = screenWidth > 0 ? (screenWidth * 0.92).round().clamp(1120, screenWidth) : 1280;
      final int fallbackH = screenHeight > 0 ? (screenHeight * 0.88).round().clamp(680, screenHeight) : 800;
      final int fallbackX = screenWidth > 0 ? ((screenWidth - fallbackW) / 2).round().clamp(0, screenWidth) : 80;
      final int fallbackY = screenHeight > 0 ? ((screenHeight - fallbackH) / 2).round().clamp(0, screenHeight) : 50;

      final int targetX = _savedWinX ?? fallbackX;
      final int targetY = _savedWinY ?? fallbackY;
      final int targetW = _savedWinW ?? fallbackW;
      final int targetH = _savedWinH ?? fallbackH;

      setWindowPos(
        hwnd,
        0,
        targetX,
        targetY,
        targetW,
        targetH,
        swpNoZOrder | swpNoActivate | swpFrameChanged,
      );
      showWindow(hwnd, 1); // SW_SHOWNORMAL
    }

    _isCustomFullscreen = nextFullscreen;
    return _isCustomFullscreen;
  } catch (_) {
    return _isCustomFullscreen;
  }
}

class SplashIntroScreen extends StatefulWidget {
  final VoidCallback onFinished;
  final bool showSchoolLogo;
  final bool showAnaligMode;
  final Duration duration;

  const SplashIntroScreen({
    super.key,
    required this.onFinished,
    this.showSchoolLogo = false,
    this.showAnaligMode = false,
    this.duration = const Duration(milliseconds: 5000),
  });

  @override
  State<SplashIntroScreen> createState() => _SplashIntroScreenState();
}

class _SplashIntroScreenState extends State<SplashIntroScreen>
    with TickerProviderStateMixin {
  late final AnimationController _mainCtrl;
  late final AnimationController _pulseCtrl;

  late final Animation<double> _logoScale;
  late final Animation<double> _logoOpacity;
  late final Animation<double> _shuttleFlight;
  late final Animation<double> _titleOpacity;
  late final Animation<Offset> _titleSlide;
  late final Animation<double> _subtitleOpacity;
  late final Animation<double> _progressAnim;
  late final Animation<double> _exitFade;

  bool _completed = false;

  @override
  void initState() {
    super.initState();

    _mainCtrl = AnimationController(
      vsync: this,
      duration: widget.duration,
    );

    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);

    _logoScale = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(
        parent: _mainCtrl,
        curve: const Interval(0.0, 0.25, curve: Curves.easeOut),
      ),
    );

    _logoOpacity = Tween<double>(begin: 1.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _mainCtrl,
        curve: const Interval(0.0, 0.15, curve: Curves.easeOut),
      ),
    );

    _shuttleFlight = Tween<double>(begin: 0.15, end: 1.0).animate(
      CurvedAnimation(
        parent: _mainCtrl,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOutCubic),
      ),
    );

    _titleOpacity = Tween<double>(begin: 1.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _mainCtrl,
        curve: const Interval(0.0, 0.20, curve: Curves.easeOut),
      ),
    );

    _titleSlide = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _mainCtrl,
        curve: const Interval(0.0, 0.25, curve: Curves.easeOutCubic),
      ),
    );

    _subtitleOpacity = Tween<double>(begin: 1.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _mainCtrl,
        curve: const Interval(0.0, 0.25, curve: Curves.easeOut),
      ),
    );

    _progressAnim = Tween<double>(begin: 0.12, end: 1.0).animate(
      CurvedAnimation(
        parent: _mainCtrl,
        curve: const Interval(0.0, 0.90, curve: Curves.easeInOutCubic),
      ),
    );

    _exitFade = Tween<double>(begin: 1.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _mainCtrl,
        curve: const Interval(0.0, 1.0, curve: Curves.linear),
      ),
    );

    _mainCtrl.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _finish();
      }
    });

    _mainCtrl.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _applyTrueFullscreenOnLaunch();
    });
  }

  void _finish() {
    if (_completed) return;
    _completed = true;
    widget.onFinished();
  }

  @override
  void dispose() {
    _mainCtrl.dispose();
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final Color bgTop = isDark ? const Color(0xFF070B14) : const Color(0xFF062C30);
    final Color bgMid = isDark ? const Color(0xFF10192D) : const Color(0xFF0A4D52);
    final Color bgBot = isDark ? const Color(0xFF0A0816) : const Color(0xFF041C24);
    final Color accent = isDark ? scheme.primary : const Color(0xFF26E2B3);
    final Color accent2 = isDark ? scheme.secondary : const Color(0xFF00B4D8);

    return Scaffold(
      body: GestureDetector(
        onTap: _finish,
        child: AnimatedBuilder(
          animation: Listenable.merge([_mainCtrl, _pulseCtrl]),
          builder: (context, _) {
            return Opacity(
              opacity: _exitFade.value,
              child: SizedBox.expand(
                child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [bgTop, bgMid, bgBot],
                  ),
                ),
                child: Stack(
                  children: [
                    // Hareketli arka plan saha cizgileri ve isik halkalari
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _IntroBackgroundPainter(
                          progress: _mainCtrl.value,
                          pulse: _pulseCtrl.value,
                          accent: accent,
                          accent2: accent2
                        ),
                      ),
                    ),

                    // Merkez icerik
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 640),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 28),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Ucan tuy top (shuttlecock) animasyonu
                              SizedBox(
                                height: 64,
                                width: 260,
                                child: CustomPaint(
                                  painter: _ShuttleArcPainter(
                                    t: _shuttleFlight.value,
                                    accent: accent,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),

                              // GSB ve TBF Logolari (cam efektli kart icinde)
                              Opacity(
                                opacity: _logoOpacity.value,
                                child: Transform.scale(
                                  scale: _logoScale.value,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 22,
                                      vertical: 14,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.95),
                                      borderRadius: BorderRadius.circular(22),
                                      boxShadow: [
                                        BoxShadow(
                                          color: accent.withOpacity(
                                            0.28 + 0.16 * _pulseCtrl.value,
                                          ),
                                          blurRadius: 28,
                                          spreadRadius: 2,
                                        ),
                                        BoxShadow(
                                          color: Colors.black.withOpacity(0.32),
                                          blurRadius: 18,
                                          offset: const Offset(0, 8),
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Image.memory(
                                          kGsbLogoBytes,
                                          height: 66,
                                          fit: BoxFit.contain,
                                          filterQuality: FilterQuality.medium,
                                        ),
                                        Container(
                                          width: 1.5,
                                          height: 48,
                                          margin: const EdgeInsets.symmetric(
                                            horizontal: 18,
                                          ),
                                          color: Colors.black12,
                                        ),
                                        Image.asset(
                                          'assets/images/tbf_logo.png',
                                          height: 68,
                                          fit: BoxFit.contain,
                                          errorBuilder: (_, __, ___) => Icon(
                                            Icons.emoji_events_rounded,
                                            size: 56,
                                            color: accent,
                                          ),
                                        ),
                                        if (widget.showSchoolLogo || widget.showAnaligMode) ...[
                                          Container(
                                            width: 1.5,
                                            height: 48,
                                            margin: const EdgeInsets.symmetric(
                                              horizontal: 18,
                                            ),
                                            color: Colors.black12,
                                          ),
                                          Image.memory(
                                            widget.showAnaligMode
                                                ? kAnaligLogoBytes
                                                : kOkulSporlariLogoBytes,
                                            height: 66,
                                            fit: BoxFit.contain,
                                            filterQuality: FilterQuality.medium,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),

                              const SizedBox(height: 28),

                              // Baslik (isik suzmesi efektli)
                              SlideTransition(
                                position: _titleSlide,
                                child: Opacity(
                                  opacity: _titleOpacity.value,
                                  child: Text(
                                    'BADMİNTON MASA HAKEMİ',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 30,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 2.0,
                                      shadows: [
                                        Shadow(
                                          color: accent.withOpacity(0.55),
                                          blurRadius: 14,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),

                              const SizedBox(height: 10),

                              // Alt baslik
                              Opacity(
                                opacity: _subtitleOpacity.value,
                                child: Text(
                                  widget.showAnaligMode
                                      ? 'Anadolu Yıldızlar Ligi Modu  •  Turnuva Yönetim ve Hakemlik Sistemi'
                                      : (widget.showSchoolLogo
                                          ? 'Okul Sporları Modu  •  Turnuva Yönetim ve Hakemlik Sistemi'
                                          : 'Turnuva Yönetim ve Hakemlik Sistemi  •  Sürüm 2.0'),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.82),
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ),

                              const SizedBox(height: 30),

                              // Modern yukleme cubugu
                              SizedBox(
                                width: 260,
                                child: Column(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: Container(
                                        height: 5,
                                        color: Colors.white.withOpacity(0.14),
                                        alignment: Alignment.centerLeft,
                                        child: FractionallySizedBox(
                                          widthFactor: _progressAnim.value.clamp(0.0, 1.0),
                                          child: Container(
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                colors: [accent, accent2],
                                              ),
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Opacity(
                                      opacity: _subtitleOpacity.value,
                                      child: Text(
                                        'Geliştirici: Dinçer GERÇELER',
                                        style: TextStyle(
                                          color: Colors.white.withOpacity(0.62),
                                          fontSize: 12,
                                          letterSpacing: 0.6,
                                        ),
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

                    // Sag altta "Gec" ipucu
                    Positioned(
                      right: 20,
                      bottom: 16,
                      child: Opacity(
                        opacity: 0.55,
                        child: TextButton.icon(
                          onPressed: _finish,
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.skip_next_rounded, size: 18),
                          label: const Text(
                            'Geç',
                            style: TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _IntroBackgroundPainter extends CustomPainter {
  final double progress;
  final double pulse;
  final Color accent;
  final Color accent2;

  _IntroBackgroundPainter({
    required this.progress,
    required this.pulse,
    required this.accent,
    required this.accent2,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);

    // 1. Yumusak isik halkalari
    final glow1 = Paint()
      ..shader = RadialGradient(
        colors: [
          accent.withOpacity(0.16 + 0.06 * pulse),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: center, radius: size.shortestSide * 0.65));
    canvas.drawCircle(center, size.shortestSide * 0.65, glow1);

    // 2. Genisleyen ince cemberler
    for (int i = 0; i < 3; i++) {
      final r = (size.shortestSide * (0.24 + i * 0.14)) * (0.85 + 0.25 * progress);
      final ringPaint = Paint()
        ..color = (i.isEven ? accent : accent2).withOpacity((0.14 - i * 0.035).clamp(0.02, 0.2))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      canvas.drawCircle(center, r, ringPaint);
    }

    // 3. Minimalist badminton sahasi cizgileri (perspektif hissi)
    final courtPaint = Paint()
      ..color = Colors.white.withOpacity(0.06)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final marginX = size.width * 0.12;
    final marginY = size.height * 0.12;
    final courtRect = Rect.fromLTRB(
      marginX,
      marginY,
      size.width - marginX,
      size.height - marginY,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(courtRect, const Radius.circular(18)),
      courtPaint,
    );
    // Orta file cizgisi
    canvas.drawLine(
      Offset(marginX, size.height / 2),
      Offset(size.width - marginX, size.height / 2),
      courtPaint,
    );
    // Dikey servis cizgisi
    canvas.drawLine(
      Offset(size.width / 2, marginY),
      Offset(size.width / 2, size.height - marginY),
      courtPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _IntroBackgroundPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.pulse != pulse;
}

class _ShuttleArcPainter extends CustomPainter {
  final double t;
  final Color accent;

  _ShuttleArcPainter({required this.t, required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0.01) return;

    final start = Offset(18, size.height - 10);
    final control = Offset(size.width * 0.5, -14);
    final end = Offset(size.width - 26, size.height - 14);

    Offset eval(double u) {
      final inv = 1 - u;
      return Offset(
        inv * inv * start.dx + 2 * inv * u * control.dx + u * u * end.dx,
        inv * inv * start.dy + 2 * inv * u * control.dy + u * u * end.dy,
      );
    }

    // Isikli ucus izi
    final trailPath = Path();
    const steps = 36;
    final maxStep = (steps * t).round().clamp(1, steps);
    for (int i = 0; i <= maxStep; i++) {
      final p = eval(i / steps);
      if (i == 0) {
        trailPath.moveTo(p.dx, p.dy);
      } else {
        trailPath.lineTo(p.dx, p.dy);
      }
    }

    canvas.drawPath(
      trailPath,
      Paint()
        ..shader = LinearGradient(
          colors: [Colors.transparent, accent.withOpacity(0.85)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );

    // Tuy top (shuttlecock) ikonu
    final pos = eval(t);
    final prev = eval((t - 0.03).clamp(0.0, 1.0));
    final angle = math.atan2(pos.dy - prev.dy, pos.dx - prev.dx);

    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.rotate(angle);

    // Tuy kismi (arkaya dogru)
    final featherPath = Path()
      ..moveTo(-14, -7)
      ..lineTo(-2, -3)
      ..lineTo(-2, 3)
      ..lineTo(-14, 7)
      ..close();
    canvas.drawPath(
      featherPath,
      Paint()..color = Colors.white.withOpacity(0.92),
    );
    // Kirmizi serit
    canvas.drawLine(
      const Offset(-2, -3.2),
      const Offset(-2, 3.2),
      Paint()
        ..color = const Color(0xFFE53935)
        ..strokeWidth = 1.6,
    );
    // Mantar baslik (onde)
    canvas.drawCircle(
      const Offset(2, 0),
      4.2,
      Paint()..color = accent,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ShuttleArcPainter oldDelegate) => oldDelegate.t != t;
}
