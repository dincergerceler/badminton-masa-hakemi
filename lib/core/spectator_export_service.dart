import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'live_broadcast_models.dart';

/// Özelleştirilmiş `web_spectator` klasörü dışa aktarma sonucu.
class SpectatorExportResult {
  final String folderPath;
  final String indexFilePath;
  final List<String> copiedFiles;

  const SpectatorExportResult({
    required this.folderPath,
    required this.indexFilePath,
    required this.copiedFiles,
  });
}

/// Başka illerdeki hakemlerin kod düzenlemeden kendi Supabase bilgileriyle
/// kullanıma hazır `web_spectator` (index.html + tbf_logo.png) klasörü
/// üretmesini sağlayan servis.
class SpectatorExportService {
  static const String defaultFolderName = 'web_spectator';
  static const String _assetTemplatePath = 'web_spectator/index.html';
  static const String _assetLogoPath = 'assets/images/tbf_logo.png';

  /// Şablon HTML içindeki `supabaseUrl`, `supabaseKey`, `tournamentCode` ve
  /// `accessSecretHash` değerlerini JSON-güvenli biçimde günceller.
  static String customizeTemplateHtml({
    required String templateHtml,
    required String supabaseUrl,
    required String supabaseKey,
    String tournamentCode = '',
    String broadcastSecret = '',
  }) {
    var cleanUrl = supabaseUrl.trim();
    while (cleanUrl.endsWith('/')) {
      cleanUrl = cleanUrl.substring(0, cleanUrl.length - 1);
    }
    final cleanKey = supabaseKey.trim();
    final cleanCode = tournamentCode.trim();
    final secretHash = BroadcastSecretHasher.sha256Hex(broadcastSecret);

    final urlPattern = RegExp(r'supabaseUrl:\s*"[^"]*"');
    final keyPattern = RegExp(r'supabaseKey:\s*"[^"]*"');
    final codePattern = RegExp(r'tournamentCode:\s*"[^"]*"');
    final secretHashPattern = RegExp(r'accessSecretHash:\s*"[^"]*"');

    if (!urlPattern.hasMatch(templateHtml) || !keyPattern.hasMatch(templateHtml)) {
      throw StateError(
        'İzleyici şablon dosyasında Supabase yapılandırma alanları bulunamadı.',
      );
    }

    var out = templateHtml.replaceFirst(
      urlPattern,
      'supabaseUrl: ${jsonEncode(cleanUrl)}',
    );
    out = out.replaceFirst(
      keyPattern,
      'supabaseKey: ${jsonEncode(cleanKey)}',
    );
    if (codePattern.hasMatch(out)) {
      out = out.replaceFirst(
        codePattern,
        'tournamentCode: ${jsonEncode(cleanCode)}',
      );
    }
    if (secretHashPattern.hasMatch(out)) {
      out = out.replaceFirst(
        secretHashPattern,
        'accessSecretHash: ${jsonEncode(secretHash)}',
      );
    }
    return out;
  }

  /// Kurulum dizinindeki (`{app}\web_spectator`) veya geliştirme kökündeki
  /// `web_spectator` şablon klasörünü bulur.
  static Future<Directory?> locateTemplateDirectory({
    String? overridePath,
  }) async {
    final candidates = <String>[
      if (overridePath != null && overridePath.trim().isNotEmpty)
        overridePath.trim(),
      p.join(p.dirname(Platform.resolvedExecutable), defaultFolderName),
      p.join(Directory.current.path, defaultFolderName),
    ];

    for (final rawPath in candidates) {
      try {
        final dir = Directory(rawPath);
        final indexFile = File(p.join(dir.path, 'index.html'));
        if (await dir.exists() && await indexFile.exists()) {
          return dir;
        }
      } catch (_) {}
    }
    return null;
  }

  /// Varsayılan hedef üst klasörü (Windows Masaüstü, yoksa Belgeler) döndürür.
  static Future<String> resolveDefaultOutputParentDir() async {
    try {
      if (Platform.isWindows) {
        final userProfile = Platform.environment['USERPROFILE'];
        if (userProfile != null && userProfile.trim().isNotEmpty) {
          final desktop = Directory(p.join(userProfile, 'Desktop'));
          if (await desktop.exists()) return desktop.path;
          final oneDriveDesktop = Directory(
            p.join(userProfile, 'OneDrive', 'Desktop'),
          );
          if (await oneDriveDesktop.exists()) return oneDriveDesktop.path;
        }
      } else {
        final home = Platform.environment['HOME'];
        if (home != null && home.trim().isNotEmpty) {
          final desktop = Directory(p.join(home, 'Desktop'));
          if (await desktop.exists()) return desktop.path;
        }
      }
    } catch (_) {}

    final docs = await getApplicationDocumentsDirectory();
    return docs.path;
  }

  /// Kullanıcının güncel Supabase bilgileriyle özelleştirilmiş `web_spectator`
  /// klasörünü oluşturur ve gerekli statik dosyaları (örn. `tbf_logo.png`) kopyalar.
  static Future<SpectatorExportResult> exportSpectatorFolder({
    required LiveBroadcastConfig config,
    String? targetParentDir,
    String? templateDirOverride,
    bool filterSingleTournamentCode = false,
  }) async {
    if (!config.hasValidUrl || config.supabaseAnonKey.trim().isEmpty) {
      throw ArgumentError(
        'Önce geçerli Supabase Proje URL ve Supabase Anon / Publishable Key bilgilerini girin.',
      );
    }

    final parentPath = (targetParentDir != null && targetParentDir.trim().isNotEmpty)
        ? targetParentDir.trim()
        : await resolveDefaultOutputParentDir();

    final isAlreadyNamed =
        p.basename(parentPath).toLowerCase() == defaultFolderName;
    final outDir = Directory(
      isAlreadyNamed ? parentPath : p.join(parentPath, defaultFolderName),
    );
    if (!await outDir.exists()) {
      await outDir.create(recursive: true);
    }

    final templateDir = await locateTemplateDirectory(
      overridePath: templateDirOverride,
    );

    final String templateHtml;
    if (templateDir != null) {
      templateHtml = await File(p.join(templateDir.path, 'index.html'))
          .readAsString(encoding: utf8);
    } else {
      templateHtml = await rootBundle.loadString(_assetTemplatePath);
    }

    // Şifre koruması Supabase `live_tournaments.broadcast_secret_hash` üzerinden
    // dinamik okunduğu için HTML içine statik parola özeti gömülmez.
    final customizedHtml = customizeTemplateHtml(
      templateHtml: templateHtml,
      supabaseUrl: config.normalizedBaseUrl,
      supabaseKey: config.supabaseAnonKey.trim(),
      tournamentCode:
          filterSingleTournamentCode ? config.normalizedTournamentCode : '',
      broadcastSecret: '',
    );

    final indexFile = File(p.join(outDir.path, 'index.html'));
    await indexFile.writeAsString(customizedHtml, encoding: utf8, flush: true);

    final copiedFiles = <String>['index.html'];

    // Şablon klasöründeki diğer tüm statik dosyaları (logo, görsel, css/js vb.) kopyala
    if (templateDir != null) {
      await for (final entity in templateDir.list(recursive: true, followLinks: false)) {
        if (entity is! File) continue;
        final relPath = p.relative(entity.path, from: templateDir.path);
        if (p.equals(relPath, 'index.html')) continue;
        final destFile = File(p.join(outDir.path, relPath));
        if (!await destFile.parent.exists()) {
          await destFile.parent.create(recursive: true);
        }
        await entity.copy(destFile.path);
        copiedFiles.add(relPath);
      }
    }

    // tbf_logo.png şablon klasöründe yoksa diskteki assets/images veya uygulama varlıklarından kopyala
    final logoDest = File(p.join(outDir.path, 'tbf_logo.png'));
    if (!await logoDest.exists()) {
      final diskLogoCandidates = <String>[
        p.join(Directory.current.path, 'assets', 'images', 'tbf_logo.png'),
        p.join(p.dirname(Platform.resolvedExecutable), 'data', 'flutter_assets', 'assets', 'images', 'tbf_logo.png'),
      ];
      bool copiedFromDisk = false;
      for (final candidate in diskLogoCandidates) {
        final src = File(candidate);
        if (await src.exists()) {
          await src.copy(logoDest.path);
          copiedFiles.add('tbf_logo.png');
          copiedFromDisk = true;
          break;
        }
      }
      if (!copiedFromDisk) {
        try {
          final byteData = await rootBundle.load(_assetLogoPath);
          final bytes = byteData.buffer.asUint8List(
            byteData.offsetInBytes,
            byteData.lengthInBytes,
          );
          await logoDest.writeAsBytes(bytes, flush: true);
          copiedFiles.add('tbf_logo.png');
        } catch (_) {}
      }
    }

    return SpectatorExportResult(
      folderPath: outDir.path,
      indexFilePath: indexFile.path,
      copiedFiles: copiedFiles,
    );
  }

  /// Oluşturulan klasörü işletim sistemi dosya gezgininde açar.
  static Future<bool> openFolderInExplorer(String folderPath) async {
    try {
      if (Platform.isWindows) {
        await Process.start('explorer.exe', [folderPath]);
        return true;
      }
      if (Platform.isMacOS) {
        await Process.start('open', [folderPath]);
        return true;
      }
      if (Platform.isLinux) {
        await Process.start('xdg-open', [folderPath]);
        return true;
      }
    } catch (_) {}
    return false;
  }
}
