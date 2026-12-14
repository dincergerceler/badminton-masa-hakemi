import 'dart:io';
import 'dart:ffi' as ffi;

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

int _uncheckedInt(int v) => v.toSigned(64);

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
    final int wsPopup = _uncheckedInt(0x80000000);

    final currentStyle = getWindowLongPtrW(hwnd, gwlStyle);
    final nextStyle = (currentStyle & ~wsPopup) | wsOverlappedWindow;
    setWindowLongPtrW(hwnd, gwlStyle, nextStyle);

    const int swpFlags = 0x0020 | 0x0004 | 0x0200 | 0x0010 | 0x0002 | 0x0001;
    setWindowPos(hwnd, 0, 0, 0, 0, 0, swpFlags);
  } catch (_) {}
}

void applyTrueFullscreenOnLaunchPlatform() {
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

    final int screenWidth = getSystemMetrics(0);
    final int screenHeight = getSystemMetrics(1);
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

    _ensureNativeTitlebar(hwnd, user32);
    showWindow(hwnd, 1);

    final int winW = (screenWidth * 0.92).round().clamp(1120, screenWidth);
    final int winH = (screenHeight * 0.88).round().clamp(680, screenHeight);
    final int posX = ((screenWidth - winW) / 2).round().clamp(0, screenWidth);
    final int posY = ((screenHeight - winH) / 2).round().clamp(0, screenHeight);

    const int swpNoZOrder = 0x0004;
    const int swpNoActivate = 0x0010;
    setWindowPos(hwnd, 0, posX, posY, winW, winH, swpNoZOrder | swpNoActivate);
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

bool toggleAppFullscreenModePlatform() {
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
    final int wsPopup = _uncheckedInt(0x80000000);

    const int swpNoZOrder = 0x0004;
    const int swpNoActivate = 0x0010;
    const int swpFrameChanged = 0x0020;

    final nextFullscreen = !_isCustomFullscreen;
    if (nextFullscreen) {
      _captureCurrentWindowRect(hwnd, user32);
      showWindow(hwnd, 1);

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
      showWindow(hwnd, 1);
    }

    _isCustomFullscreen = nextFullscreen;
    return _isCustomFullscreen;
  } catch (_) {
    return _isCustomFullscreen;
  }
}
