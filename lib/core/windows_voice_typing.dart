import 'dart:ffi' as ffi;
import 'dart:io';
import 'package:flutter/material.dart';

typedef _KeybdEventNative = ffi.Void Function(
  ffi.Uint8 bVk,
  ffi.Uint8 bScan,
  ffi.Uint32 dwFlags,
  ffi.IntPtr dwExtraInfo,
);
typedef _KeybdEventDart = void Function(
  int bVk,
  int bScan,
  int dwFlags,
  int dwExtraInfo,
);

/// Windows 10/11 yerleşik Türkçe Sesle Yazma (Win + H) aracını
/// masaüstü uygulamasındaki metin kutularından tek tıkla başlatır.
/// iOS/Android/macOS platformlarında güvenle devre dışıdır.
class WindowsVoiceTyping {
  static const int _vkLWin = 0x5B;
  static const int _vkH = 0x48;
  static const int _keyEventKeyUp = 0x0002;

  static bool get isSupported => Platform.isWindows;

  /// Windows Sesle Yazma (Win + H) kısayolunu tetikler.
  static bool trigger() {
    if (!Platform.isWindows) return false;
    try {
      final user32 = ffi.DynamicLibrary.open('user32.dll');
      final keybdEvent = user32.lookupFunction<_KeybdEventNative, _KeybdEventDart>(
        'keybd_event',
      );
      keybdEvent(_vkLWin, 0, 0, 0);
      keybdEvent(_vkH, 0, 0, 0);
      keybdEvent(_vkH, 0, _keyEventKeyUp, 0);
      keybdEvent(_vkLWin, 0, _keyEventKeyUp, 0);
      return true;
    } catch (_) {
      return false;
    }
  }
}

/// Windows masaüstü metin kutuları için kompakt mikrofonla sesli yazma butonu.
/// Tıklandığında ilgili metin kutusuna odaklanır ve Windows Sesle Yazma (Win + H)
/// mikrofonunu açarak sporcu, takım, okul, kulüp ve antrenör adlarını sesle yazdırır.
class WindowsVoiceMicButton extends StatelessWidget {
  final FocusNode? focusNode;
  final VoidCallback? onBeforeTrigger;
  final double iconSize;

  const WindowsVoiceMicButton({
    super.key,
    this.focusNode,
    this.onBeforeTrigger,
    this.iconSize = 18,
  });

  static Widget? suffixFor({
    FocusNode? focusNode,
    VoidCallback? onBeforeTrigger,
    double iconSize = 18,
  }) {
    if (!WindowsVoiceTyping.isSupported) return null;
    return WindowsVoiceMicButton(
      focusNode: focusNode,
      onBeforeTrigger: onBeforeTrigger,
      iconSize: iconSize,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!WindowsVoiceTyping.isSupported) {
      return const SizedBox.shrink();
    }
    return Tooltip(
      message: 'Mikrofonla Sesli Yaz (Windows Win + H)',
      child: IconButton(
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
        padding: const EdgeInsets.all(4),
        icon: Icon(
          Icons.mic_rounded,
          size: iconSize,
          color: Theme.of(context).colorScheme.primary,
        ),
        onPressed: () async {
          onBeforeTrigger?.call();
          focusNode?.requestFocus();
          await Future<void>.delayed(const Duration(milliseconds: 75));
          final ok = WindowsVoiceTyping.trigger();
          if (!ok && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Sesle yazmayı başlatmak için metin kutusundayken Win + H tuşlarına basabilirsiniz.',
                ),
              ),
            );
          }
        },
      ),
    );
  }
}
