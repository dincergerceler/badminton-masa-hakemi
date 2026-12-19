import 'package:flutter/material.dart';

import '../core/backup_vault_service.dart';
import '../core/school_sports_mode.dart';
import '../core/tr_upper_formatter.dart';
import 'studio_dialog_frame.dart';

/// Bulut & Yerel Yedek Kasası (Tek Tıkla Yedekle / Geri Yükle) penceresi.
Future<void> showBackupVaultDialog({
  required BuildContext context,
  required TournamentMode mode,
  required Future<Map<String, dynamic>> Function() buildCurrentPayload,
  required Future<void> Function(
    Map<String, dynamic> payload,
    String sourceLabel,
  ) onRestorePayload,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => _BackupVaultDialog(
      mode: mode,
      buildCurrentPayload: buildCurrentPayload,
      onRestorePayload: onRestorePayload,
    ),
  );
}

class _BackupVaultDialog extends StatefulWidget {
  final TournamentMode mode;
  final Future<Map<String, dynamic>> Function() buildCurrentPayload;
  final Future<void> Function(
    Map<String, dynamic> payload,
    String sourceLabel,
  ) onRestorePayload;

  const _BackupVaultDialog({
    required this.mode,
    required this.buildCurrentPayload,
    required this.onRestorePayload,
  });

  @override
  State<_BackupVaultDialog> createState() => _BackupVaultDialogState();
}

class _BackupVaultDialogState extends State<_BackupVaultDialog>
    with SingleTickerProviderStateMixin {
  final _vault = BackupVaultService.instance;
  final _labelCtrl = TextEditingController();
  late final TabController _tabCtrl;

  List<BackupVaultEntry> _cloudList = const [];
  List<BackupVaultEntry> _localList = const [];
  bool _loadingCloud = true;
  bool _loadingLocal = true;
  bool _busy = false;
  String? _cloudError;
  String? _bannerMsg;
  bool _bannerIsError = false;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    _tabCtrl.addListener(() {
      if (mounted) setState(() {});
    });
    _refreshAll();
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshAll() async {
    await Future.wait([_refreshCloud(), _refreshLocal()]);
  }

  Future<void> _refreshCloud() async {
    if (mounted) {
      setState(() {
        _loadingCloud = true;
        _cloudError = null;
      });
    }
    final res = await _vault.listCloudBackups();
    if (!mounted) return;
    setState(() {
      _loadingCloud = false;
      if (res.ok) {
        _cloudList = res.data ?? const [];
        _cloudError = null;
      } else {
        _cloudList = const [];
        _cloudError = res.message;
      }
    });
  }

  Future<void> _refreshLocal() async {
    if (mounted) setState(() => _loadingLocal = true);
    final items = await _vault.listLocalBackups();
    if (!mounted) return;
    setState(() {
      _loadingLocal = false;
      _localList = items;
    });
  }

  String _formatDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year;
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d.$m.$y  $h:$min';
  }

  Future<void> _saveToCloud() async {
    setState(() {
      _busy = true;
      _bannerMsg = null;
    });
    final payload = await widget.buildCurrentPayload();
    final note = _labelCtrl.text.trim().isEmpty
        ? 'MANUEL YEDEK'
        : _labelCtrl.text.trim();
    // Her bulut yedeği aynı zamanda yerel kurtarma noktası olarak da saklanır
    await _vault.saveLocalBackup(
      payload: payload,
      mode: widget.mode,
      label: note,
      isAuto: false,
    );
    final res = await _vault.saveCloudBackup(
      payload: payload,
      mode: widget.mode,
      label: note,
      isAuto: false,
    );
    if (!mounted) return;
    _labelCtrl.clear();
    setState(() {
      _busy = false;
      _bannerMsg = res.message;
      _bannerIsError = !res.ok;
    });
    await _refreshAll();
  }

  Future<void> _saveToLocal() async {
    setState(() {
      _busy = true;
      _bannerMsg = null;
    });
    final payload = await widget.buildCurrentPayload();
    final note = _labelCtrl.text.trim().isEmpty
        ? 'YEREL YEDEK'
        : _labelCtrl.text.trim();
    final res = await _vault.saveLocalBackup(
      payload: payload,
      mode: widget.mode,
      label: note,
      isAuto: false,
    );
    if (!mounted) return;
    _labelCtrl.clear();
    setState(() {
      _busy = false;
      _bannerMsg = res.message;
      _bannerIsError = !res.ok;
    });
    await _refreshLocal();
    _tabCtrl.animateTo(1);
  }

  Future<void> _restoreEntry(BackupVaultEntry entry) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yedeği Geri Yükle'),
        content: Text(
          '"${entry.label}" (${_formatDate(entry.createdAt)}) yedeği yüklenecek.\n\n'
          'Mevcut durumunuz güvenlik için önce otomatik yerel kurtarma noktası olarak kaydedilecektir. Devam edilsin mi?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Evet, Yükle'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() {
      _busy = true;
      _bannerMsg = null;
    });

    // Önce mevcut durumu yerel güvenlik kopyası olarak sakla
    final currentPayload = await widget.buildCurrentPayload();
    await _vault.saveLocalBackup(
      payload: currentPayload,
      mode: widget.mode,
      label: 'GERİ YÜKLEME ÖNCESİ OTOMATİK',
      isAuto: true,
    );

    final res = entry.isCloud
        ? await _vault.loadCloudBackupPayload(entry.id)
        : await _vault.loadLocalBackupPayload(entry.id);

    if (!mounted) return;
    if (!res.ok || res.data == null) {
      setState(() {
        _busy = false;
        _bannerMsg = res.message;
        _bannerIsError = true;
      });
      return;
    }

    await widget.onRestorePayload(
      res.data!,
      '${entry.label} (${entry.deviceLabel})',
    );
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _deleteEntry(BackupVaultEntry entry) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yedeği Sil'),
        content: Text(
          '"${entry.label}" (${_formatDate(entry.createdAt)}) kaydı kalıcı olarak silinecek.\n\nDevam etmek istiyor musunuz?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('İptal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Evet, Sil'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() => _busy = true);
    if (entry.isCloud) {
      final res = await _vault.deleteCloudBackup(entry.id);
      if (mounted) {
        setState(() {
          _bannerMsg = res.message;
          _bannerIsError = !res.ok;
        });
      }
      await _refreshCloud();
    } else {
      await _vault.deleteLocalBackup(entry.id);
      if (mounted) {
        setState(() {
          _bannerMsg = 'Yerel kurtarma noktası silindi.';
          _bannerIsError = false;
        });
      }
      await _refreshLocal();
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _confirmAndClearActiveTab() async {
    final isCloudTab = _tabCtrl.index == 0;
    final count = isCloudTab ? _cloudList.length : _localList.length;
    if (count == 0) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isCloudTab
              ? 'Tüm Bulut Yedeklerini Sil'
              : 'Tüm Yerel Kurtarma Noktalarını Sil',
        ),
        content: Text(
          isCloudTab
              ? 'Bu turnuvaya ait $count adet bulut yedeği kalıcı olarak silinecek. Bu işlem geri alınamaz.\n\nDevam etmek istiyor musunuz?'
              : 'Bu cihazdaki $count adet yerel kurtarma noktası kalıcı olarak silinecek. Bu işlem geri alınamaz.\n\nDevam etmek istiyor musunuz?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('İptal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Evet, Tümünü Sil ($count)'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() {
      _busy = true;
      _bannerMsg = null;
    });
    if (isCloudTab) {
      final res = await _vault.clearAllCloudBackups();
      if (mounted) {
        setState(() {
          _bannerMsg = res.message;
          _bannerIsError = !res.ok;
        });
      }
      await _refreshCloud();
    } else {
      final res = await _vault.clearAllLocalBackups();
      if (mounted) {
        setState(() {
          _bannerMsg = res.message;
          _bannerIsError = !res.ok;
        });
      }
      await _refreshLocal();
    }
    if (mounted) setState(() => _busy = false);
  }

  Widget _buildList(
    List<BackupVaultEntry> entries, {
    required bool loading,
    String? errorMsg,
    required String emptyText,
  }) {
    if (loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: CircularProgressIndicator(),
        ),
      );
    }
    if (errorMsg != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFDC2626).withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: const Color(0xFFDC2626).withOpacity(0.35),
            ),
          ),
          child: Text(
            errorMsg,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ),
      );
    }
    if (entries.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            emptyText,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: Colors.black54),
          ),
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      itemCount: entries.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (ctx, i) {
        final e = entries[i];
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: Theme.of(ctx).colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: Theme.of(ctx).colorScheme.outlineVariant.withOpacity(0.6),
            ),
          ),
          child: Row(
            children: [
              Icon(
                e.isCloud
                    ? Icons.cloud_done_outlined
                    : (e.isAuto
                        ? Icons.history_rounded
                        : Icons.save_outlined),
                size: 20,
                color: e.isCloud
                    ? const Color(0xFF0284C7)
                    : (e.isAuto
                        ? const Color(0xFFD97706)
                        : const Color(0xFF059669)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e.label,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_formatDate(e.createdAt)} • ${e.deviceLabel} • ${e.modeDisplayLabel}${e.isAuto ? ' • Otomatik' : ''}',
                      style: TextStyle(
                        fontSize: 11.2,
                        color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonalIcon(
                onPressed: _busy ? null : () => _restoreEntry(e),
                icon: const Icon(Icons.restore_rounded, size: 16),
                label: Text(
                  e.isCloud ? 'Yükle' : 'Geri Yükle',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              IconButton(
                tooltip: 'Sil',
                onPressed: _busy ? null : () => _deleteEntry(e),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 19,
                  color: Color(0xFFB91C1C),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return StudioDialogFrame(
      icon: Icons.backup_rounded,
      title: 'Bulut & Yerel Yedek Kasası',
      subtitle:
          'Yanlışlıkla silmelere karşı otomatik kurtarma ve Telefon ↔ PC tek tıkla yedek yükleme',
      maxWidth: 720,
      body: SizedBox(
        height: 430,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _labelCtrl,
                    autocorrect: false,
                    enableSuggestions: false,
                    enableIMEPersonalizedLearning: false,
                    spellCheckConfiguration:
                        const SpellCheckConfiguration.disabled(),
                    textCapitalization: TextCapitalization.none,
                    inputFormatters: [TrUpperCaseFormatter()],
                    decoration: const InputDecoration(
                      labelText: 'Yedek Notu (Opsiyonel)',
                      hintText: 'Örn: ÖĞLE ARASI ÖNCESİ / GRUP MAÇLARI BİTTİ',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: _busy ? null : _saveToCloud,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0284C7),
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.cloud_upload_rounded, size: 17),
                  label: const Text('Buluta Yedekle'),
                ),
                const SizedBox(width: 6),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _saveToLocal,
                  icon: const Icon(Icons.save_alt_rounded, size: 17),
                  label: const Text('Yerel Al'),
                ),
              ],
            ),
            if (_bannerMsg != null) ...[
              const SizedBox(height: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: (_bannerIsError
                          ? const Color(0xFFDC2626)
                          : const Color(0xFF059669))
                      .withOpacity(0.11),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _bannerMsg!,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _bannerIsError
                        ? const Color(0xFFB91C1C)
                        : const Color(0xFF047857),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            TabBar(
              controller: _tabCtrl,
              tabs: [
                Tab(
                  icon: const Icon(Icons.cloud_outlined, size: 18),
                  text: 'Bulut Yedekleri (${_cloudList.length})',
                ),
                Tab(
                  icon: const Icon(Icons.history_rounded, size: 18),
                  text:
                      'Yerel Kurtarma Noktaları (${_localList.length}/${BackupVaultService.maxLocalSnapshots})',
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: TabBarView(
                controller: _tabCtrl,
                children: [
                  _buildList(
                    _cloudList,
                    loading: _loadingCloud,
                    errorMsg: _cloudError,
                    emptyText:
                        'Henüz bulut yedeği yok.\nYukarıdan "Buluta Yedekle" diyerek tüm turnuvayı kaydedin; diğer cihazdan tek tıkla yükleyin.',
                  ),
                  _buildList(
                    _localList,
                    loading: _loadingLocal,
                    emptyText:
                        'Henüz yerel kurtarma noktası yok.\nSıfırlama ve yedek yükleme öncesinde otomatik oluşturulur veya "Yerel Al" ile kendiniz oluşturabilirsiniz.',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        if ((_tabCtrl.index == 0 ? _cloudList.length : _localList.length) > 0)
          OutlinedButton.icon(
            onPressed: _busy ? null : _confirmAndClearActiveTab,
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFB91C1C),
              side: BorderSide(color: Colors.red.shade300),
            ),
            icon: const Icon(Icons.delete_sweep_outlined, size: 17),
            label: Text(
              _tabCtrl.index == 0
                  ? 'Bulutu Temizle (${_cloudList.length})'
                  : 'Tümünü Temizle (${_localList.length})',
            ),
          ),
        OutlinedButton.icon(
          onPressed: _busy ? null : _refreshAll,
          icon: const Icon(Icons.refresh_rounded, size: 17),
          label: const Text('Yenile'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Kapat'),
        ),
      ],
    );
  }
}
