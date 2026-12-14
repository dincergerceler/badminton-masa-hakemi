import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'badminton_core.dart';

class PoolPlayer {
  String id;
  String ad;
  String kulup;
  String antrenor;

  PoolPlayer({
    required this.id,
    required this.ad,
    this.kulup = '',
    this.antrenor = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'ad': ad,
        'kulup': kulup,
        'antrenor': antrenor,
      };

  factory PoolPlayer.fromJson(Map<String, dynamic> j) => PoolPlayer(
        id: (j['id'] ?? '').toString(),
        ad: trUpper((j['ad'] ?? '').toString()),
        kulup: trUpper((j['kulup'] ?? '').toString()),
        antrenor: trUpper((j['antrenor'] ?? '').toString()),
      );
}

class PoolService {
  Future<File> _fileForCategory(String category) async {
    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory('${dir.path}/BadmintonMasaHakemi/havuz');
    if (!await folder.exists()) {
      await folder.create(recursive: true);
    }
    return File('${folder.path}/havuz_${catSlug(category)}.json');
  }

  Future<List<PoolPlayer>> load(String category) async {
    try {
      final f = await _fileForCategory(category);
      if (!await f.exists()) return [];
      final raw = await f.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map((e) => PoolPlayer.fromJson(e))
          .where((p) => p.ad.trim().isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> save(String category, List<PoolPlayer> list) async {
    final f = await _fileForCategory(category);
    final data = list.map((e) => e.toJson()).toList();
    await f.writeAsString(const JsonEncoder.withIndent('  ').convert(data));
  }
}
