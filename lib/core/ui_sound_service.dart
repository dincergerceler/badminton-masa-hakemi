import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

enum UiSoundEvent {
  tabSwitch,
  dialogOpen,
  buttonTap,
  success,
  themeSwitch,
  modeSwitch,
}

/// Tema bazli sentez ses efekti motoru.
/// Harici paket gerektirmez; saf Dart ile bellekte 16-bit PCM WAV uretir
/// ve Windows'ta Win32 winmm.dll PlaySoundW (SND_MEMORY | SND_ASYNC) ile calar.
/// Test ortaminda ve sessiz modda guvenle devre disi kalir.
class UiSoundService {
  static final ValueNotifier<bool> mutedNotifier = ValueNotifier<bool>(false);
  static bool _initialized = false;
  static String _activeThemeId = 'classic';

  // Bellek icinde onceden uretilmis WAV tamponlari (tema::olay -> WAV byte dizisi)
  static final Map<String, Uint8List> _wavCache = <String, Uint8List>{};

  // Win32 native bellek referansi (ses calarken GC/free olmamasi icin tutulur)
  static ffi.Pointer<ffi.Uint8>? _activeNativeBuf;
  static int Function(ffi.Pointer<ffi.Void>, int, int)? _playSoundW;
  static ffi.Pointer<ffi.Uint8> Function(int, int)? _localAlloc;
  static int Function(ffi.Pointer<ffi.Uint8>)? _localFree;
  static bool _winmmChecked = false;

  static bool get isMuted => mutedNotifier.value;

  static void setThemeId(String themeId) {
    _activeThemeId = themeId;
  }

  static Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final f = File('${dir.path}/BadmintonMasaHakemi/sound_muted.txt');
      if (await f.exists()) {
        final raw = (await f.readAsString()).trim().toLowerCase();
        mutedNotifier.value = raw == 'true' || raw == '1';
      }
    } catch (_) {}
  }

  static Future<void> setMuted(bool muted) async {
    mutedNotifier.value = muted;
    if (muted) {
      _stopNativeSound();
    }
    try {
      final dir = await getApplicationDocumentsDirectory();
      final folder = Directory('${dir.path}/BadmintonMasaHakemi');
      if (!await folder.exists()) {
        await folder.create(recursive: true);
      }
      await File('${folder.path}/sound_muted.txt').writeAsString(muted ? 'true' : 'false');
    } catch (_) {}
  }

  static Future<void> toggleMuted() => setMuted(!isMuted);

  static bool get _isRunningInTest {
    try {
      return Platform.environment.containsKey('FLUTTER_TEST');
    } catch (_) {
      return false;
    }
  }

  static void _ensureWinmm() {
    if (_winmmChecked) return;
    _winmmChecked = true;
    if (kIsWeb || !Platform.isWindows || _isRunningInTest) return;
    try {
      final winmm = ffi.DynamicLibrary.open('winmm.dll');
      final kernel32 = ffi.DynamicLibrary.open('kernel32.dll');
      _playSoundW = winmm.lookupFunction<
          ffi.Int32 Function(ffi.Pointer<ffi.Void>, ffi.IntPtr, ffi.Uint32),
          int Function(ffi.Pointer<ffi.Void>, int, int)>('PlaySoundW');
      _localAlloc = kernel32.lookupFunction<
          ffi.Pointer<ffi.Uint8> Function(ffi.Uint32, ffi.IntPtr),
          ffi.Pointer<ffi.Uint8> Function(int, int)>('LocalAlloc');
      _localFree = kernel32.lookupFunction<
          ffi.IntPtr Function(ffi.Pointer<ffi.Uint8>),
          int Function(ffi.Pointer<ffi.Uint8>)>('LocalFree');
    } catch (_) {
      _playSoundW = null;
      _localAlloc = null;
      _localFree = null;
    }
  }

  static void _stopNativeSound() {
    if (_playSoundW == null) return;
    try {
      _playSoundW!(ffi.nullptr, 0, 0);
    } catch (_) {}
  }

  /// Aktif tema ve olay icin kisa, modern sentez ses efekti calar.
  static void play(UiSoundEvent event, {String? themeOverride}) {
    if (isMuted || kIsWeb || _isRunningInTest) return;
    if (!Platform.isWindows) return;

    _ensureWinmm();
    if (_playSoundW == null || _localAlloc == null || _localFree == null) return;

    final theme = themeOverride ?? _activeThemeId;
    final cacheKey = '$theme::${event.name}';
    final bytes = _wavCache.putIfAbsent(
      cacheKey,
      () => synthesizeWav(themeId: theme, event: event),
    );

    try {
      // Onceki calinan sesi durdur ve native buffer'i serbest birak
      _playSoundW!(ffi.nullptr, 0, 0);
      if (_activeNativeBuf != null && _activeNativeBuf!.address != 0) {
        _localFree!(_activeNativeBuf!);
        _activeNativeBuf = null;
      }

      // LMEM_FIXED (0x0000) ile yeni tampon ayir ve WAV kopyala
      final ptr = _localAlloc!(0x0000, bytes.length);
      if (ptr.address == 0) return;
      ptr.asTypedList(bytes.length).setAll(0, bytes);
      _activeNativeBuf = ptr;

      // SND_ASYNC (0x0001) | SND_NODEFAULT (0x0002) | SND_MEMORY (0x0004)
      const int flags = 0x0001 | 0x0002 | 0x0004;
      _playSoundW!(ptr.cast<ffi.Void>(), 0, flags);
    } catch (_) {}
  }

  /// Saf Dart ile 16-bit mono 44.1kHz PCM WAV uretir (test edilebilir).
  static Uint8List synthesizeWav({
    required String themeId,
    required UiSoundEvent event,
  }) {
    const int sampleRate = 22050;
    final List<_ToneNote> notes = _notesFor(themeId, event);
    double totalSec = 0.0;
    for (final n in notes) {
      final end = n.startSec + n.durationSec;
      if (end > totalSec) totalSec = end;
    }
    final int numSamples = math.max(1, (totalSec * sampleRate).ceil());
    final samples = Int16List(numSamples);

    for (final note in notes) {
      final int startIdx = (note.startSec * sampleRate).floor().clamp(0, numSamples);
      final int lenSamples = math.max(1, (note.durationSec * sampleRate).floor());
      final int endIdx = math.min(numSamples, startIdx + lenSamples);

      for (int i = startIdx; i < endIdx; i++) {
        final double t = (i - startIdx) / sampleRate;
        final double progress = (i - startIdx) / lenSamples;
        final double freq = note.freqStart + (note.freqEnd - note.freqStart) * progress;

        // Yumusak zarf (click-free attack + eksponansiyel decay)
        final double attack = progress < 0.08 ? (progress / 0.08) : 1.0;
        final double release = math.pow(1.0 - progress, note.decayPower).toDouble();
        final double env = attack * release;

        final double phase = 2.0 * math.pi * freq * t;
        double wave;
        switch (note.wave) {
          case _WaveType.sine:
            wave = math.sin(phase);
            break;
          case _WaveType.glass:
            wave = 0.72 * math.sin(phase) + 0.28 * math.sin(phase * 2.01);
            break;
          case _WaveType.cyber:
            wave = 0.65 * math.sin(phase) +
                0.25 * math.sin(phase * 1.5) +
                0.10 * math.sin(phase * 3.0);
            break;
          case _WaveType.marimba:
            wave = 0.80 * math.sin(phase) + 0.20 * math.sin(phase * 4.0) * (1.0 - progress);
            break;
          case _WaveType.harp:
            wave = 0.62 * math.sin(phase) +
                0.26 * math.sin(phase * 2.0) +
                0.12 * math.sin(phase * 3.0);
            break;
        }

        final int added = (wave * env * note.gain * 14000).round();
        final int mixed = (samples[i] + added).clamp(-32000, 32000);
        samples[i] = mixed;
      }
    }

    return _encodePcm16Wav(samples, sampleRate);
  }

  static List<_ToneNote> _notesFor(String themeId, UiSoundEvent event) {
    switch (themeId) {
      case 'solar_rally':
        switch (event) {
          case UiSoundEvent.tabSwitch:
            return const [_ToneNote(0.0, 0.085, 523, 698, 0.30, _WaveType.marimba, 1.9)];
          case UiSoundEvent.dialogOpen:
            return const [
              _ToneNote(0.0, 0.08, 523, 523, 0.28, _WaveType.marimba, 1.8),
              _ToneNote(0.06, 0.12, 784, 880, 0.30, _WaveType.marimba, 2.0),
            ];
          case UiSoundEvent.themeSwitch:
          case UiSoundEvent.modeSwitch:
            return const [
              _ToneNote(0.0, 0.10, 523, 523, 0.30, _WaveType.marimba, 1.7),
              _ToneNote(0.075, 0.11, 659, 659, 0.32, _WaveType.marimba, 1.7),
              _ToneNote(0.15, 0.18, 784, 1046, 0.34, _WaveType.marimba, 2.0),
            ];
          case UiSoundEvent.success:
            return const [
              _ToneNote(0.0, 0.09, 659, 659, 0.30, _WaveType.marimba, 1.8),
              _ToneNote(0.07, 0.15, 880, 880, 0.32, _WaveType.marimba, 2.0),
            ];
          case UiSoundEvent.buttonTap:
            return const [_ToneNote(0.0, 0.05, 620, 760, 0.22, _WaveType.marimba, 2.0)];
        }
      case 'emerald_court':
        switch (event) {
          case UiSoundEvent.tabSwitch:
            return const [_ToneNote(0.0, 0.075, 660, 990, 0.28, _WaveType.cyber, 1.6)];
          case UiSoundEvent.dialogOpen:
            return const [
              _ToneNote(0.0, 0.07, 554, 830, 0.26, _WaveType.cyber, 1.5),
              _ToneNote(0.055, 0.10, 880, 1175, 0.28, _WaveType.cyber, 1.8),
            ];
          case UiSoundEvent.themeSwitch:
          case UiSoundEvent.modeSwitch:
            return const [
              _ToneNote(0.0, 0.08, 440, 587, 0.30, _WaveType.cyber, 1.5),
              _ToneNote(0.07, 0.09, 587, 880, 0.32, _WaveType.cyber, 1.5),
              _ToneNote(0.14, 0.16, 880, 1318, 0.34, _WaveType.cyber, 1.8),
            ];
          case UiSoundEvent.success:
            return const [
              _ToneNote(0.0, 0.08, 740, 740, 0.28, _WaveType.cyber, 1.5),
              _ToneNote(0.065, 0.14, 1108, 1108, 0.32, _WaveType.cyber, 1.9),
            ];
          case UiSoundEvent.buttonTap:
            return const [_ToneNote(0.0, 0.045, 840, 1020, 0.21, _WaveType.cyber, 1.8)];
        }
      case 'crimson_smash':
        switch (event) {
          case UiSoundEvent.tabSwitch:
            return const [_ToneNote(0.0, 0.07, 280, 460, 0.34, _WaveType.sine, 1.8)];
          case UiSoundEvent.dialogOpen:
            return const [
              _ToneNote(0.0, 0.075, 240, 350, 0.34, _WaveType.sine, 1.6),
              _ToneNote(0.06, 0.11, 523, 659, 0.30, _WaveType.cyber, 1.8),
            ];
          case UiSoundEvent.themeSwitch:
          case UiSoundEvent.modeSwitch:
            return const [
              _ToneNote(0.0, 0.09, 220, 330, 0.38, _WaveType.sine, 1.5),
              _ToneNote(0.075, 0.10, 392, 523, 0.34, _WaveType.cyber, 1.6),
              _ToneNote(0.15, 0.20, 587, 784, 0.36, _WaveType.cyber, 1.9),
            ];
          case UiSoundEvent.success:
            return const [
              _ToneNote(0.0, 0.08, 392, 392, 0.32, _WaveType.cyber, 1.6),
              _ToneNote(0.07, 0.16, 587, 784, 0.34, _WaveType.cyber, 1.8),
            ];
          case UiSoundEvent.buttonTap:
            return const [_ToneNote(0.0, 0.045, 340, 500, 0.24, _WaveType.sine, 1.8)];
        }
      case 'azure_feather':
        switch (event) {
          case UiSoundEvent.tabSwitch:
            return const [_ToneNote(0.0, 0.11, 1046, 1046, 0.24, _WaveType.glass, 2.0)];
          case UiSoundEvent.dialogOpen:
            return const [
              _ToneNote(0.0, 0.10, 880, 880, 0.23, _WaveType.glass, 1.8),
              _ToneNote(0.06, 0.14, 1318, 1318, 0.25, _WaveType.glass, 2.2),
            ];
          case UiSoundEvent.themeSwitch:
          case UiSoundEvent.modeSwitch:
            return const [
              _ToneNote(0.0, 0.13, 784, 784, 0.24, _WaveType.glass, 1.8),
              _ToneNote(0.08, 0.15, 1046, 1046, 0.26, _WaveType.glass, 2.0),
              _ToneNote(0.16, 0.22, 1568, 1568, 0.28, _WaveType.glass, 2.2),
            ];
          case UiSoundEvent.success:
            return const [
              _ToneNote(0.0, 0.12, 1046, 1046, 0.24, _WaveType.glass, 1.9),
              _ToneNote(0.09, 0.18, 1568, 1568, 0.26, _WaveType.glass, 2.1),
            ];
          case UiSoundEvent.buttonTap:
            return const [_ToneNote(0.0, 0.055, 1175, 1175, 0.19, _WaveType.glass, 2.0)];
        }
      case 'violet_ace':
        switch (event) {
          case UiSoundEvent.tabSwitch:
            return const [_ToneNote(0.0, 0.08, 698, 1046, 0.28, _WaveType.glass, 1.7)];
          case UiSoundEvent.dialogOpen:
            return const [
              _ToneNote(0.0, 0.075, 587, 784, 0.26, _WaveType.glass, 1.6),
              _ToneNote(0.06, 0.12, 988, 1318, 0.28, _WaveType.cyber, 1.9),
            ];
          case UiSoundEvent.themeSwitch:
          case UiSoundEvent.modeSwitch:
            return const [
              _ToneNote(0.0, 0.09, 494, 659, 0.28, _WaveType.glass, 1.6),
              _ToneNote(0.075, 0.11, 740, 988, 0.30, _WaveType.glass, 1.7),
              _ToneNote(0.15, 0.18, 1175, 1480, 0.32, _WaveType.cyber, 2.0),
            ];
          case UiSoundEvent.success:
            return const [
              _ToneNote(0.0, 0.09, 740, 740, 0.28, _WaveType.glass, 1.7),
              _ToneNote(0.075, 0.16, 1175, 1480, 0.30, _WaveType.glass, 2.0),
            ];
          case UiSoundEvent.buttonTap:
            return const [_ToneNote(0.0, 0.048, 880, 1046, 0.20, _WaveType.glass, 1.9)];
        }
      case 'gold_podium':
        switch (event) {
          case UiSoundEvent.tabSwitch:
            return const [
              _ToneNote(0.0, 0.12, 440, 440, 0.24, _WaveType.harp, 2.1),
              _ToneNote(0.03, 0.12, 659, 659, 0.20, _WaveType.harp, 2.1),
            ];
          case UiSoundEvent.dialogOpen:
            return const [
              _ToneNote(0.0, 0.13, 392, 392, 0.24, _WaveType.harp, 2.0),
              _ToneNote(0.06, 0.15, 494, 494, 0.24, _WaveType.harp, 2.0),
              _ToneNote(0.12, 0.19, 587, 587, 0.26, _WaveType.harp, 2.2),
            ];
          case UiSoundEvent.themeSwitch:
          case UiSoundEvent.modeSwitch:
            return const [
              _ToneNote(0.0, 0.16, 330, 330, 0.26, _WaveType.harp, 1.8),
              _ToneNote(0.07, 0.18, 440, 440, 0.26, _WaveType.harp, 1.9),
              _ToneNote(0.14, 0.20, 554, 554, 0.28, _WaveType.harp, 2.0),
              _ToneNote(0.21, 0.26, 659, 659, 0.30, _WaveType.harp, 2.2),
            ];
          case UiSoundEvent.success:
            return const [
              _ToneNote(0.0, 0.13, 440, 440, 0.25, _WaveType.harp, 2.0),
              _ToneNote(0.07, 0.19, 659, 659, 0.28, _WaveType.harp, 2.2),
            ];
          case UiSoundEvent.buttonTap:
            return const [_ToneNote(0.0, 0.065, 554, 554, 0.19, _WaveType.harp, 2.1)];
        }
      case 'mint_drop':
        switch (event) {
          case UiSoundEvent.tabSwitch:
            return const [_ToneNote(0.0, 0.085, 880, 660, 0.26, _WaveType.marimba, 2.0)];
          case UiSoundEvent.dialogOpen:
            return const [
              _ToneNote(0.0, 0.08, 698, 587, 0.25, _WaveType.marimba, 1.9),
              _ToneNote(0.06, 0.12, 880, 1046, 0.27, _WaveType.glass, 2.1),
            ];
          case UiSoundEvent.themeSwitch:
          case UiSoundEvent.modeSwitch:
            return const [
              _ToneNote(0.0, 0.09, 587, 587, 0.26, _WaveType.marimba, 1.8),
              _ToneNote(0.07, 0.11, 784, 784, 0.28, _WaveType.marimba, 1.9),
              _ToneNote(0.14, 0.18, 1046, 1175, 0.30, _WaveType.glass, 2.1),
            ];
          case UiSoundEvent.success:
            return const [
              _ToneNote(0.0, 0.09, 784, 784, 0.26, _WaveType.marimba, 1.9),
              _ToneNote(0.07, 0.15, 1175, 1175, 0.28, _WaveType.glass, 2.1),
            ];
          case UiSoundEvent.buttonTap:
            return const [_ToneNote(0.0, 0.05, 784, 698, 0.20, _WaveType.marimba, 2.1)];
        }
      case 'indigo_tempo':
        switch (event) {
          case UiSoundEvent.tabSwitch:
            return const [_ToneNote(0.0, 0.06, 622, 932, 0.28, _WaveType.cyber, 1.6)];
          case UiSoundEvent.dialogOpen:
            return const [
              _ToneNote(0.0, 0.06, 466, 622, 0.26, _WaveType.cyber, 1.5),
              _ToneNote(0.05, 0.09, 740, 1108, 0.28, _WaveType.cyber, 1.7),
            ];
          case UiSoundEvent.themeSwitch:
          case UiSoundEvent.modeSwitch:
            return const [
              _ToneNote(0.0, 0.07, 466, 622, 0.28, _WaveType.cyber, 1.5),
              _ToneNote(0.06, 0.08, 622, 932, 0.30, _WaveType.cyber, 1.5),
              _ToneNote(0.12, 0.14, 932, 1244, 0.32, _WaveType.cyber, 1.8),
            ];
          case UiSoundEvent.success:
            return const [
              _ToneNote(0.0, 0.07, 622, 622, 0.28, _WaveType.cyber, 1.5),
              _ToneNote(0.06, 0.13, 932, 1244, 0.32, _WaveType.cyber, 1.8),
            ];
          case UiSoundEvent.buttonTap:
            return const [_ToneNote(0.0, 0.04, 740, 932, 0.20, _WaveType.cyber, 1.8)];
        }
      case 'coral_net':
        switch (event) {
          case UiSoundEvent.tabSwitch:
            return const [_ToneNote(0.0, 0.09, 494, 659, 0.28, _WaveType.marimba, 1.8)];
          case UiSoundEvent.dialogOpen:
            return const [
              _ToneNote(0.0, 0.09, 440, 523, 0.26, _WaveType.marimba, 1.8),
              _ToneNote(0.065, 0.13, 659, 784, 0.28, _WaveType.harp, 2.0),
            ];
          case UiSoundEvent.themeSwitch:
          case UiSoundEvent.modeSwitch:
            return const [
              _ToneNote(0.0, 0.10, 440, 440, 0.28, _WaveType.marimba, 1.7),
              _ToneNote(0.075, 0.12, 554, 554, 0.30, _WaveType.marimba, 1.8),
              _ToneNote(0.15, 0.19, 659, 880, 0.32, _WaveType.harp, 2.0),
            ];
          case UiSoundEvent.success:
            return const [
              _ToneNote(0.0, 0.10, 554, 554, 0.28, _WaveType.marimba, 1.8),
              _ToneNote(0.075, 0.16, 880, 880, 0.30, _WaveType.harp, 2.0),
            ];
          case UiSoundEvent.buttonTap:
            return const [_ToneNote(0.0, 0.05, 587, 659, 0.20, _WaveType.marimba, 2.0)];
        }
      case 'alpine_ice':
        switch (event) {
          case UiSoundEvent.tabSwitch:
            return const [_ToneNote(0.0, 0.095, 1175, 1318, 0.23, _WaveType.glass, 2.1)];
          case UiSoundEvent.dialogOpen:
            return const [
              _ToneNote(0.0, 0.09, 988, 1175, 0.22, _WaveType.glass, 1.9),
              _ToneNote(0.06, 0.14, 1480, 1760, 0.24, _WaveType.glass, 2.2),
            ];
          case UiSoundEvent.themeSwitch:
          case UiSoundEvent.modeSwitch:
            return const [
              _ToneNote(0.0, 0.11, 880, 988, 0.24, _WaveType.glass, 1.9),
              _ToneNote(0.08, 0.13, 1175, 1318, 0.25, _WaveType.glass, 2.0),
              _ToneNote(0.16, 0.20, 1480, 1760, 0.27, _WaveType.glass, 2.2),
            ];
          case UiSoundEvent.success:
            return const [
              _ToneNote(0.0, 0.10, 1175, 1175, 0.24, _WaveType.glass, 1.9),
              _ToneNote(0.08, 0.17, 1760, 1760, 0.26, _WaveType.glass, 2.2),
            ];
          case UiSoundEvent.buttonTap:
            return const [_ToneNote(0.0, 0.048, 1318, 1480, 0.18, _WaveType.glass, 2.1)];
        }
      default: // classic
        switch (event) {
          case UiSoundEvent.tabSwitch:
            return const [_ToneNote(0.0, 0.06, 660, 740, 0.22, _WaveType.sine, 2.0)];
          case UiSoundEvent.dialogOpen:
            return const [_ToneNote(0.0, 0.08, 587, 784, 0.22, _WaveType.sine, 2.0)];
          case UiSoundEvent.themeSwitch:
          case UiSoundEvent.modeSwitch:
            return const [
              _ToneNote(0.0, 0.09, 523, 659, 0.24, _WaveType.sine, 1.8),
              _ToneNote(0.08, 0.14, 659, 784, 0.26, _WaveType.sine, 2.0),
            ];
          case UiSoundEvent.success:
            return const [
              _ToneNote(0.0, 0.08, 659, 659, 0.24, _WaveType.sine, 1.8),
              _ToneNote(0.07, 0.14, 880, 880, 0.26, _WaveType.sine, 2.0),
            ];
          case UiSoundEvent.buttonTap:
            return const [_ToneNote(0.0, 0.04, 700, 760, 0.18, _WaveType.sine, 2.0)];
        }
    }
  }

  static Uint8List _encodePcm16Wav(Int16List samples, int sampleRate) {
    final int dataSize = samples.length * 2;
    final int fileSize = 36 + dataSize;
    final buffer = ByteData(44 + dataSize);

    // RIFF header
    buffer.setUint8(0, 0x52); // R
    buffer.setUint8(1, 0x49); // I
    buffer.setUint8(2, 0x46); // F
    buffer.setUint8(3, 0x46); // F
    buffer.setUint32(4, fileSize, Endian.little);
    buffer.setUint8(8, 0x57); // W
    buffer.setUint8(9, 0x41); // A
    buffer.setUint8(10, 0x56); // V
    buffer.setUint8(11, 0x45); // E

    // fmt subchunk
    buffer.setUint8(12, 0x66); // f
    buffer.setUint8(13, 0x6D); // m
    buffer.setUint8(14, 0x74); // t
    buffer.setUint8(15, 0x20); // ' '
    buffer.setUint32(16, 16, Endian.little); // PCM
    buffer.setUint16(20, 1, Endian.little); // AudioFormat = 1
    buffer.setUint16(22, 1, Endian.little); // Mono
    buffer.setUint32(24, sampleRate, Endian.little);
    buffer.setUint32(28, sampleRate * 2, Endian.little); // ByteRate
    buffer.setUint16(32, 2, Endian.little); // BlockAlign
    buffer.setUint16(34, 16, Endian.little); // BitsPerSample

    // data subchunk
    buffer.setUint8(36, 0x64); // d
    buffer.setUint8(37, 0x61); // a
    buffer.setUint8(38, 0x74); // t
    buffer.setUint8(39, 0x61); // a
    buffer.setUint32(40, dataSize, Endian.little);

    for (int i = 0; i < samples.length; i++) {
      buffer.setInt16(44 + i * 2, samples[i], Endian.little);
    }
    return buffer.buffer.asUint8List();
  }
}

enum _WaveType { sine, glass, cyber, marimba, harp }

class _ToneNote {
  final double startSec;
  final double durationSec;
  final double freqStart;
  final double freqEnd;
  final double gain;
  final _WaveType wave;
  final double decayPower;

  const _ToneNote(
    this.startSec,
    this.durationSec,
    this.freqStart,
    this.freqEnd,
    this.gain,
    this.wave,
    this.decayPower,
  );
}
