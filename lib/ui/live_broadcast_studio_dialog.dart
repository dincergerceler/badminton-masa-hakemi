import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/badminton_core.dart';
import '../core/device_sync_service.dart';
import '../core/live_broadcast_models.dart';
import '../core/live_broadcast_service.dart';
import '../core/school_sports_mode.dart';
import '../core/spectator_export_service.dart';
import '../core/ui_sound_service.dart';
import 'studio_dialog_frame.dart';
import 'ui_template_shell.dart';

/// Üst çubukta yerel SQLite + Supabase canlı yayın durumunu gösteren kompakt rozet.
class LiveBroadcastStatusChip extends StatelessWidget {
  final VoidCallback onTap;
  final bool lightHeader;
  final bool compact;
  final ShapeBorder? shapeOverride;
  final LiveBroadcastService? service;

  const LiveBroadcastStatusChip({
    super.key,
    required this.onTap,
    this.lightHeader = true,
    this.compact = false,
    this.shapeOverride,
    this.service,
  });

  @override
  Widget build(BuildContext context) {
    final svc = service ?? LiveBroadcastService.instance;
    return ValueListenableBuilder<LiveSyncStatus>(
      valueListenable: svc.statusNotifier,
      builder: (ctx, status, _) {
        final (Color dotColor, IconData icon) = _visualsFor(status.state);
        final fgColor = lightHeader
            ? Colors.white
            : Theme.of(ctx).colorScheme.primary;
        final bgColor = status.state == LiveSyncConnectionState.online
            ? const Color(0xFF10B981).withOpacity(lightHeader ? 0.24 : 0.14)
            : (status.state == LiveSyncConnectionState.offlinePending ||
                    status.state == LiveSyncConnectionState.errorPending)
                ? const Color(0xFFF59E0B).withOpacity(lightHeader ? 0.26 : 0.16)
                : (lightHeader
                    ? Colors.white.withOpacity(0.14)
                    : Theme.of(ctx).colorScheme.primaryContainer.withOpacity(0.45));

        final borderColor = status.state == LiveSyncConnectionState.online
            ? const Color(0xFF34D399).withOpacity(0.85)
            : (status.state == LiveSyncConnectionState.offlinePending ||
                    status.state == LiveSyncConnectionState.errorPending)
                ? const Color(0xFFFBBF24).withOpacity(0.9)
                : (lightHeader
                    ? Colors.white.withOpacity(0.42)
                    : Theme.of(ctx).colorScheme.primary.withOpacity(0.4));

        final tooltip = '${status.shortLabel} — ${status.detailLabel}';
        final shape = shapeOverride ??
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: borderColor, width: 1.15),
            );

        return Tooltip(
          message: tooltip,
          child: Material(
            color: bgColor,
            shape: shape,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                UiSoundService.play(UiSoundEvent.buttonTap);
                onTap();
              },
              child: SizedBox(
                height: 34,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: dotColor,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: dotColor.withOpacity(0.65),
                              blurRadius: 5,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 5),
                      Icon(icon, size: 16.5, color: fgColor),
                      if (!compact) ...[
                        const SizedBox(width: 5),
                        Text(
                          status.shortLabel,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: fgColor,
                            fontSize: 11.2,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.15,
                          ),
                        ),
                      ] else if (status.pendingCount > 0) ...[
                        const SizedBox(width: 3),
                        Text(
                          '${status.pendingCount}',
                          style: TextStyle(
                            color: fgColor,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  static (Color, IconData) _visualsFor(LiveSyncConnectionState state) {
    switch (state) {
      case LiveSyncConnectionState.online:
        return (const Color(0xFF34D399), Icons.podcasts_rounded);
      case LiveSyncConnectionState.syncing:
        return (const Color(0xFF38BDF8), Icons.sync_rounded);
      case LiveSyncConnectionState.offlinePending:
        return (const Color(0xFFFBBF24), Icons.cloud_off_rounded);
      case LiveSyncConnectionState.errorPending:
        return (const Color(0xFFF87171), Icons.cloud_sync_rounded);
      case LiveSyncConnectionState.unconfigured:
        return (const Color(0xFFFCD34D), Icons.settings_input_antenna_rounded);
      case LiveSyncConnectionState.disabled:
        return (const Color(0xFF94A3B8), Icons.sensors_rounded);
    }
  }
}

/// Canlı Yayın (Supabase + Yerel SQLite) kontrol ve ayar stüdyosu penceresi.
Future<void> showLiveBroadcastStudioDialog({
  required BuildContext context,
  required Map<String, Tournament> activeCategoriesMap,
  required Tournament currentTournament,
  required TournamentMode mode,
  LiveBroadcastService? service,
}) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => _LiveBroadcastStudioDialog(
      activeCategoriesMap: activeCategoriesMap,
      currentTournament: currentTournament,
      mode: mode,
      service: service ?? LiveBroadcastService.instance,
    ),
  );
}

class _LiveBroadcastStudioDialog extends StatefulWidget {
  final Map<String, Tournament> activeCategoriesMap;
  final Tournament currentTournament;
  final TournamentMode mode;
  final LiveBroadcastService service;

  const _LiveBroadcastStudioDialog({
    required this.activeCategoriesMap,
    required this.currentTournament,
    required this.mode,
    required this.service,
  });

  @override
  State<_LiveBroadcastStudioDialog> createState() =>
      _LiveBroadcastStudioDialogState();
}

class _LiveBroadcastStudioDialogState
    extends State<_LiveBroadcastStudioDialog> {
  late final TextEditingController _urlCtrl;
  late final TextEditingController _keyCtrl;
  late final TextEditingController _codeCtrl;
  late final TextEditingController _secretCtrl;

  late bool _enabled;
  late bool _autoSync;
  late bool _deviceSyncEnabled;
  late int _retrySeconds;
  bool _obscureKey = true;
  bool _testing = false;
  bool _publishing = false;
  bool _exportingWeb = false;
  bool _deviceSyncBusy = false;
  LiveConnectionTestResult? _testResult;
  String? _infoBanner;

  @override
  void initState() {
    super.initState();
    final cfg = widget.service.config;
    _enabled = cfg.enabled;
    _autoSync = cfg.autoSync;
    _deviceSyncEnabled = cfg.deviceSyncEnabled;
    _retrySeconds = cfg.retryIntervalSeconds;
    _urlCtrl = TextEditingController(text: cfg.supabaseUrl);
    _keyCtrl = TextEditingController(text: cfg.supabaseAnonKey);
    final initialCode = cfg.tournamentCode.trim().isNotEmpty
        ? cfg.tournamentCode.trim()
        : LiveBroadcastConfig.suggestTournamentCode(
            widget.currentTournament.info['ad'],
          );
    _codeCtrl = TextEditingController(text: initialCode);
    _secretCtrl = TextEditingController(text: cfg.broadcastSecret);
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _keyCtrl.dispose();
    _codeCtrl.dispose();
    _secretCtrl.dispose();
    super.dispose();
  }

  LiveBroadcastConfig _buildDraftConfig() {
    return LiveBroadcastConfig(
      enabled: _enabled,
      supabaseUrl: _urlCtrl.text.trim(),
      supabaseAnonKey: _keyCtrl.text.trim(),
      tournamentCode: LiveBroadcastConfig.slugifyCode(_codeCtrl.text),
      broadcastSecret: _secretCtrl.text.trim(),
      autoSync: _autoSync,
      retryIntervalSeconds: _retrySeconds,
      deviceSyncEnabled: _deviceSyncEnabled,
    );
  }

  Future<void> _runConnectionTest() async {
    setState(() {
      _testing = true;
      _testResult = null;
      _infoBanner = null;
    });
    final res = await widget.service.testConnection(_buildDraftConfig());
    if (!mounted) return;
    setState(() {
      _testing = false;
      _testResult = res;
    });
  }

  Future<void> _copySchemaSql() async {
    await Clipboard.setData(
      const ClipboardData(text: LiveBroadcastService.supabaseSchemaSql),
    );
    if (!mounted) return;
    setState(() {
      _infoBanner =
          'Supabase SQL şeması panoya kopyalandı. Supabase Dashboard > SQL Editor içine yapıştırıp çalıştırabilirsiniz.';
    });
  }

  Future<void> _openCloudCleanupManager() async {
    final draft = _buildDraftConfig();
    if (!draft.hasValidUrl || draft.supabaseAnonKey.trim().isEmpty) {
      setState(() {
        _infoBanner =
            'Buluttaki yayınları listelemek için önce Supabase Proje URL ve API Anahtarını girin.';
      });
      return;
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => _CloudCleanupDialog(
        config: draft,
        service: widget.service,
      ),
    );
  }

  Future<void> _exportSpectatorWebFolder({String? targetParentDir}) async {
    final draft = _buildDraftConfig();
    if (!draft.hasValidUrl || draft.supabaseAnonKey.trim().isEmpty) {
      setState(() {
        _infoBanner = null;
        _testResult = const LiveConnectionTestResult(
          ok: false,
          message:
              'İzleyici web dosyasını oluşturabilmek için önce Supabase Proje URL ve '
              'Supabase Anon / Publishable Key bilgilerini girip kaydedin.',
        );
      });
      return;
    }

    setState(() {
      _exportingWeb = true;
      _testResult = null;
      _infoBanner = null;
    });

    try {
      final result = await SpectatorExportService.exportSpectatorFolder(
        config: draft,
        targetParentDir: targetParentDir,
      );
      if (!mounted) return;
      setState(() {
        _exportingWeb = false;
        _infoBanner =
            'İzleyici web klasörü oluşturuldu: ${result.folderPath}';
      });

      await showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (ctx) => StudioDialogFrame(
          icon: Icons.public_rounded,
          title: 'İzleyici Web Klasörü Hazır',
          subtitle: 'Kendi Supabase Bilgilerinizle Özelleştirildi',
          accentColor: const Color(0xFF059669),
          maxWidth: 580,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Özelleştirilmiş canlı skor izleyici dosyaları aşağıdaki klasöre kaydedildi:',
                style: TextStyle(fontSize: 13.2, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: const Color(0xFF059669).withOpacity(0.09),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: const Color(0xFF059669).withOpacity(0.45),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectableText(
                      result.folderPath,
                      style: const TextStyle(
                        fontSize: 12.8,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Oluşturulan dosyalar: ${result.copiedFiles.join(", ")}',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      draft.hasBroadcastSecret
                          ? 'Erişim Güvenliği: Dinamik Supabase şifre koruması aktif (şifreyi sonradan değiştirseniz veya kaldırsanız bile Netlify\'a yeniden yükleme gerekmez).'
                          : 'Erişim Güvenliği: Herkese açık (ileride Yayın Gizli Anahtarı eklerseniz Netlify\'a yeniden yüklemeden otomatik şifrelenir).',
                      style: TextStyle(
                        fontSize: 11.6,
                        fontWeight: FontWeight.w700,
                        color: draft.hasBroadcastSecret
                            ? const Color(0xFF0F766E)
                            : Theme.of(ctx).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: const Color(0xFF0284C7).withOpacity(0.09),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: const Color(0xFF0284C7).withOpacity(0.42),
                  ),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.cloud_upload_outlined,
                      size: 19,
                      color: Color(0xFF0284C7),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Ücretsiz Canlı Link Alma (Netlify Drop):\n'
                        'Tarayıcıda app.netlify.com/drop adresini açıp oluşan "web_spectator" '
                        'klasörünü doğrudan sayfanın üzerine sürükleyip bırakarak anında canlı izleyici linki alabilirsiniz.',
                        style: TextStyle(fontSize: 12.2, height: 1.42),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            OutlinedButton.icon(
              onPressed: () async {
                final picked = await FilePicker.platform.getDirectoryPath(
                  dialogTitle: 'web_spectator Klasörünün Oluşturulacağı Konumu Seçin',
                );
                if (picked != null && picked.trim().isNotEmpty && ctx.mounted) {
                  Navigator.of(ctx).pop();
                  await _exportSpectatorWebFolder(targetParentDir: picked);
                }
              },
              icon: const Icon(Icons.drive_file_move_outlined, size: 17),
              label: const Text('Farklı Klasöre Kaydet'),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF059669),
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                await SpectatorExportService.openFolderInExplorer(
                  result.folderPath,
                );
              },
              icon: const Icon(Icons.folder_open_rounded, size: 17),
              label: const Text('Klasörü Gezginde Aç'),
            ),
            OutlinedButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Kapat'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _exportingWeb = false;
        _testResult = LiveConnectionTestResult(
          ok: false,
          message: 'İzleyici web dosyası oluşturulamadı: $e',
        );
      });
    }
  }

  Future<void> _saveAndOptionallyPublish({required bool publishNow}) async {
    final previousConfig = widget.service.config;
    final draft = _buildDraftConfig();
    if (draft.tournamentCode.isNotEmpty &&
        _codeCtrl.text.trim() != draft.tournamentCode) {
      _codeCtrl.text = draft.tournamentCode;
    }

    final secretChanged =
        previousConfig.broadcastSecret.trim() != draft.broadcastSecret.trim();

    setState(() {
      _publishing = true;
      _testResult = null;
      _infoBanner = null;
    });

    // Gizli anahtar eklendiyse, değiştirildiyse veya silindiyse Supabase'de anında güncelle
    if (draft.enabled && draft.isConfigured && secretChanged) {
      final secretSync = await widget.service.syncTournamentSecret(
        nextConfig: draft,
        previousSecret: previousConfig.broadcastSecret,
      );
      if (!secretSync.ok) {
        if (!mounted) return;
        setState(() {
          _publishing = false;
          _testResult = secretSync;
        });
        return;
      }
    }

    await widget.service.updateConfig(
      draft,
      triggerSyncIfEnabled: !publishNow,
    );

    if (publishNow) {
      if (!draft.enabled || !draft.isConfigured) {
        if (!mounted) return;
        setState(() {
          _publishing = false;
          _infoBanner =
              'Yayın başlatmak için "Canlı Yayını Etkinleştir" seçeneğini açıp Supabase URL, API Anahtarı ve Turnuva Kodunu girin.';
        });
        return;
      }
      await widget.service.publishAllCategories(
        categoriesMap: widget.activeCategoriesMap,
        mode: widget.mode,
        force: true,
      );
      if (!mounted) return;
      final st = widget.service.status;
      setState(() {
        _publishing = false;
        if (st.state == LiveSyncConnectionState.online) {
          _testResult = null;
          _infoBanner =
              'Aktif moddaki tüm kategorilerin maç skorları ve grup tabloları Supabase\'e başarıyla gönderildi!';
        } else if (st.state == LiveSyncConnectionState.errorPending &&
            (st.lastError ?? '').trim().isNotEmpty) {
          _infoBanner = null;
          _testResult = LiveConnectionTestResult(
            ok: false,
            message: st.lastError!.trim(),
          );
        } else {
          _testResult = null;
          _infoBanner =
              'Veriler yerel SQLite kuyruğuna alındı (${st.pendingCount} bekliyor). İnternet bağlantısı sağlandığında otomatik aktarılacak.';
        }
      });
      return;
    }

    if (mounted) {
      setState(() => _publishing = false);
      Navigator.of(context).pop();
    }
  }

  String _formatTime(DateTime? dt) {
    if (dt == null) return 'Henüz yok';
    final local = dt.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    final ss = local.second.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final spec = AppUiTemplates.active;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return StudioDialogFrame(
      icon: Icons.podcasts_rounded,
      title: 'Canlı Yayın & Çevrimdışı Senkronizasyon',
      subtitle: 'Yerel SQLite Öncelikli • Supabase PostgreSQL Realtime',
      accentColor: const Color(0xFF10B981),
      maxWidth: 740,
      maxHeight: 740,
      body: ValueListenableBuilder<LiveSyncStatus>(
        valueListenable: widget.service.statusNotifier,
        builder: (ctx, status, _) {
          final statusColor = switch (status.state) {
            LiveSyncConnectionState.online => const Color(0xFF059669),
            LiveSyncConnectionState.syncing => const Color(0xFF0284C7),
            LiveSyncConnectionState.offlinePending => const Color(0xFFD97706),
            LiveSyncConnectionState.errorPending => const Color(0xFFDC2626),
            LiveSyncConnectionState.unconfigured => const Color(0xFFB45309),
            LiveSyncConnectionState.disabled => const Color(0xFF64748B),
          };

          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                // 1) Anlık Durum Özeti Kartı
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(isDark ? 0.16 : 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: statusColor.withOpacity(0.45),
                      width: 1.2,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            status.state == LiveSyncConnectionState.online
                                ? Icons.cloud_done_rounded
                                : status.state ==
                                        LiveSyncConnectionState.offlinePending
                                    ? Icons.cloud_off_rounded
                                    : Icons.storage_rounded,
                            color: statusColor,
                            size: 21,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              status.shortLabel,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w900,
                                color: statusColor,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: (status.sqliteReady
                                      ? const Color(0xFF059669)
                                      : const Color(0xFFD97706))
                                  .withOpacity(0.14),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.storage_rounded,
                                  size: 13.5,
                                  color: status.sqliteReady
                                      ? const Color(0xFF059669)
                                      : const Color(0xFFD97706),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  status.sqliteReady
                                      ? 'SQLite Aktif'
                                      : 'SQLite Hazırlanıyor',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: status.sqliteReady
                                        ? const Color(0xFF059669)
                                        : const Color(0xFFD97706),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        status.detailLabel,
                        style: TextStyle(
                          fontSize: 12.2,
                          height: 1.38,
                          color: cs.onSurface.withOpacity(0.86),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 14,
                        runSpacing: 6,
                        children: [
                          _miniMetric(
                            context,
                            Icons.hourglass_bottom_rounded,
                            'Bekleyen Kuyruk',
                            '${status.pendingCount} kategori',
                          ),
                          _miniMetric(
                            context,
                            Icons.save_outlined,
                            'Son Yerel Kayıt',
                            _formatTime(status.lastLocalSavedAt),
                          ),
                          _miniMetric(
                            context,
                            Icons.cloud_upload_outlined,
                            'Son Bulut Aktarımı',
                            _formatTime(status.lastSyncedAt),
                          ),
                        ],
                      ),
                      if (status.lastError != null &&
                          status.lastError!.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.amber.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(
                              color: Colors.amber.shade700.withOpacity(0.45),
                            ),
                          ),
                          child: Text(
                            status.lastError!,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: isDark
                                  ? Colors.amber.shade200
                                  : Colors.amber.shade900,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // 2) Anahtarlar: Canlı Yayın & Otomatik Senkronizasyon
                Card(
                  margin: EdgeInsets.zero,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: cs.outlineVariant.withOpacity(0.7)),
                  ),
                  child: Column(
                    children: [
                      SwitchListTile(
                        dense: true,
                        value: _enabled,
                        onChanged: (v) => setState(() => _enabled = v),
                        title: const Text(
                          'Bulut Canlı Yayınını Etkinleştir (Supabase)',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                          ),
                        ),
                        subtitle: const Text(
                          'Kayıt önce yerel SQLite veritabanına yazılır; internet yoksa hata vermeden kuyruğa alınır.',
                          style: TextStyle(fontSize: 11.5),
                        ),
                        secondary: Icon(
                          Icons.podcasts_rounded,
                          color: _enabled ? const Color(0xFF059669) : cs.outline,
                        ),
                      ),
                      Divider(
                        height: 1,
                        color: cs.outlineVariant.withOpacity(0.5),
                      ),
                      SwitchListTile(
                        dense: true,
                        value: _autoSync,
                        onChanged: _enabled
                            ? (v) => setState(() => _autoSync = v)
                            : null,
                        title: const Text(
                          'Maç Skoru ve Grup Tablosu Değişince Otomatik Gönder',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        subtitle: const Text(
                          'Skor girildiğinde veya grup puan tablosu güncellendiğinde arka planda anında yayınlar.',
                          style: TextStyle(fontSize: 11.5),
                        ),
                        secondary: Icon(
                          Icons.autorenew_rounded,
                          color: _enabled && _autoSync
                              ? spec.primaryColor
                              : cs.outline,
                        ),
                      ),
                      Divider(
                        height: 1,
                        color: cs.outlineVariant.withOpacity(0.5),
                      ),
                      SwitchListTile(
                        dense: true,
                        value: _deviceSyncEnabled,
                        onChanged: (v) => setState(() => _deviceSyncEnabled = v),
                        title: const Text(
                          'Cihazlar Arası Eşzamanlama (Telefon ↔ Bilgisayar)',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                        subtitle: Text(
                          _secretCtrl.text.trim().isEmpty
                              ? 'Güvenlik için aşağıdan "Yayın Gizli Anahtarı" girmeniz gerekir. İki cihazda aynı URL, Key, Yayın Kodu ve Gizli Anahtar girilmelidir.'
                              : 'Telefonda veya bilgisayarda yapılan skor ve liste değişiklikleri ~4 saniye içinde diğer cihaza otomatik aktarılır.',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        secondary: Icon(
                          Icons.sync_alt_rounded,
                          color: _deviceSyncEnabled
                              ? const Color(0xFF0284C7)
                              : cs.outline,
                        ),
                      ),
                      if (_deviceSyncEnabled)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          child: ValueListenableBuilder<DeviceSyncStatus>(
                            valueListenable: DeviceSyncService.instance.statusNotifier,
                            builder: (ctx, dStatus, _) {
                              final label = switch (dStatus.state) {
                                DeviceSyncStateKind.synced =>
                                  'Eşzamanlı • Sürüm #${dStatus.localRevision}${dStatus.lastRemoteDevice.isNotEmpty ? ' (${dStatus.lastRemoteDevice})' : ''}',
                                DeviceSyncStateKind.syncing => 'Eşzamanlanıyor...',
                                DeviceSyncStateKind.offline => 'Çevrimdışı (bağlantı bekleniyor)',
                                DeviceSyncStateKind.needsSecret => 'Yayın Gizli Anahtarı gerekli',
                                DeviceSyncStateKind.needsConfig => 'Supabase bilgileri eksik',
                                DeviceSyncStateKind.error => dStatus.lastError ?? 'Hata',
                                DeviceSyncStateKind.idle => 'Hazır (Sürüm #${dStatus.localRevision})',
                                DeviceSyncStateKind.disabled => 'Kapalı (Ayarları Kaydet ile açılır)',
                              };
                              return Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Chip(
                                    visualDensity: VisualDensity.compact,
                                    avatar: const Icon(Icons.devices_rounded, size: 15),
                                    label: Text(
                                      label,
                                      style: const TextStyle(fontSize: 11.2, fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: _deviceSyncBusy
                                        ? null
                                        : () async {
                                            setState(() => _deviceSyncBusy = true);
                                            await widget.service.updateConfig(
                                              _buildDraftConfig(),
                                              triggerSyncIfEnabled: false,
                                            );
                                            final res = await DeviceSyncService.instance.pushNow(force: true);
                                            if (!mounted) return;
                                            setState(() {
                                              _deviceSyncBusy = false;
                                              _infoBanner = res.message;
                                            });
                                          },
                                    icon: const Icon(Icons.cloud_upload_outlined, size: 16),
                                    label: const Text('Bu Cihazdan Gönder', style: TextStyle(fontSize: 11.5)),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: _deviceSyncBusy
                                        ? null
                                        : () async {
                                            setState(() => _deviceSyncBusy = true);
                                            await widget.service.updateConfig(
                                              _buildDraftConfig(),
                                              triggerSyncIfEnabled: false,
                                            );
                                            final res = await DeviceSyncService.instance.pullNow(force: true);
                                            if (!mounted) return;
                                            setState(() {
                                              _deviceSyncBusy = false;
                                              _infoBanner = res.message;
                                            });
                                          },
                                    icon: const Icon(Icons.cloud_download_outlined, size: 16),
                                    label: const Text('Buluttan Şimdi Çek', style: TextStyle(fontSize: 11.5)),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // 3) Supabase Bağlantı Formu
                Text(
                  'Supabase Bağlantı Bilgileri',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13.5,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _urlCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Supabase Proje URL',
                    hintText: 'https://xxxxxxxxxxxx.supabase.co',
                    prefixIcon: Icon(Icons.link_rounded),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _keyCtrl,
                  obscureText: _obscureKey,
                  decoration: InputDecoration(
                    labelText: 'Supabase Anon / Publishable Key',
                    hintText: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...',
                    prefixIcon: const Icon(Icons.key_rounded),
                    isDense: true,
                    suffixIcon: IconButton(
                      tooltip: _obscureKey ? 'Anahtarı Göster' : 'Anahtarı Gizle',
                      icon: Icon(
                        _obscureKey
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 19,
                      ),
                      onPressed: () => setState(() => _obscureKey = !_obscureKey),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: _codeCtrl,
                        decoration: InputDecoration(
                          labelText: 'Turnuva Yayın Kodu (Slug)',
                          hintText: 'bursa-il-birinciligi-2026',
                          prefixIcon: const Icon(Icons.tag_rounded),
                          isDense: true,
                          suffixIcon: IconButton(
                            tooltip: 'Turnuva adından otomatik kod üret',
                            icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                            onPressed: () {
                              setState(() {
                                _codeCtrl.text =
                                    LiveBroadcastConfig.suggestTournamentCode(
                                  widget.currentTournament.info['ad'],
                                );
                              });
                            },
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _secretCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Yayın Gizli Anahtarı (Opsiyonel)',
                          hintText: 'x-broadcast-secret',
                          prefixIcon: Icon(Icons.shield_outlined),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // 4) Tekrar Deneme Aralığı + Hızlı Araçlar
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Bağlantı kontrol aralığı:',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    for (final sec in const [8, 12, 20, 30])
                      ChoiceChip(
                        label: Text('$sec sn'),
                        selected: _retrySeconds == sec,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(() => _retrySeconds = sec),
                      ),
                  ],
                ),

                const SizedBox(height: 12),

                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _testing ? null : _runConnectionTest,
                      icon: _testing
                          ? const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.wifi_tethering_rounded, size: 17),
                      label: Text(_testing ? 'Test Ediliyor...' : 'Bağlantıyı Test Et'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _copySchemaSql,
                      icon: const Icon(Icons.code_rounded, size: 17),
                      label: const Text('SQL Tablo Şemasını Kopyala'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _openCloudCleanupManager,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFB91C1C),
                      ),
                      icon: const Icon(Icons.delete_sweep_outlined, size: 17),
                      label: const Text('Bulut Yayınlarını Temizle'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: _publishing
                          ? null
                          : () => _saveAndOptionallyPublish(publishNow: true),
                      icon: _publishing
                          ? const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.cloud_upload_rounded, size: 17),
                      label: Text(
                        _publishing
                            ? 'Gönderiliyor...'
                            : 'Tüm Kategorileri Şimdi Gönder',
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed:
                          _exportingWeb ? null : () => _exportSpectatorWebFolder(),
                      icon: _exportingWeb
                          ? const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.public_rounded, size: 17),
                      label: Text(
                        _exportingWeb
                            ? 'Oluşturuluyor...'
                            : 'İzleyici Web Dosyasını Oluştur',
                      ),
                    ),
                  ],
                ),

                if (_testResult != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: (_testResult!.ok
                              ? const Color(0xFF059669)
                              : const Color(0xFFDC2626))
                          .withOpacity(0.11),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: (_testResult!.ok
                                ? const Color(0xFF059669)
                                : const Color(0xFFDC2626))
                            .withOpacity(0.45),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _testResult!.ok
                              ? Icons.check_circle_rounded
                              : Icons.error_outline_rounded,
                          size: 18,
                          color: _testResult!.ok
                              ? const Color(0xFF059669)
                              : const Color(0xFFDC2626),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _testResult!.message,
                            style: const TextStyle(
                              fontSize: 12.2,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                if (_infoBanner != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0284C7).withOpacity(0.11),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: const Color(0xFF0284C7).withOpacity(0.42),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: Color(0xFF0284C7),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _infoBanner!,
                            style: const TextStyle(
                              fontSize: 12.2,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Kapat'),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF059669),
            foregroundColor: Colors.white,
          ),
          onPressed: () => _saveAndOptionallyPublish(publishNow: false),
          icon: const Icon(Icons.save_rounded, size: 18),
          label: const Text(
            'Ayarları Kaydet',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }

  Widget _miniMetric(
    BuildContext context,
    IconData icon,
    String label,
    String value,
  ) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: cs.onSurfaceVariant),
        const SizedBox(width: 4),
        Text(
          '$label: ',
          style: TextStyle(
            fontSize: 11.5,
            color: cs.onSurfaceVariant,
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _CloudCleanupDialog extends StatefulWidget {
  final LiveBroadcastConfig config;
  final LiveBroadcastService service;

  const _CloudCleanupDialog({
    required this.config,
    required this.service,
  });

  @override
  State<_CloudCleanupDialog> createState() => _CloudCleanupDialogState();
}

class _CloudCleanupDialogState extends State<_CloudCleanupDialog> {
  bool _loading = true;
  String? _error;
  String? _info;
  String? _deletingCode;
  List<CloudTournamentSummary> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.service.fetchCloudTournaments(widget.config);
      if (!mounted) return;
      setState(() {
        _items = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Bulut yayınları yüklenemedi: $e';
      });
    }
  }

  Future<void> _confirmAndDelete(CloudTournamentSummary item) async {
    final confirmed = await showStudioConfirmDialog(
      context: context,
      icon: Icons.delete_forever_rounded,
      title: 'Bulut Yayınını Sil',
      subtitle: item.tournamentCode,
      message:
          '"${item.tournamentName}" (${item.eventDate.isNotEmpty ? item.eventDate : item.tournamentCode}) '
          'yayınına ait ${item.categoryCount} kategori, tüm maç skorları ve grup tabloları '
          'Supabase bulut veritabanından kalıcı olarak silinecektir.\n\n'
          'Not: Yerel bilgisayarınızdaki SQLite kayıtları etkilenmez.',
      cancelLabel: 'Vazgeç',
      confirmLabel: 'Evet, Buluttan Sil',
      confirmColor: const Color(0xFFDC2626),
      accentColor: const Color(0xFFEF4444),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _deletingCode = item.tournamentCode;
      _error = null;
      _info = null;
    });

    final res = await widget.service.deleteCloudTournament(
      cfg: widget.config,
      tournamentCode: item.tournamentCode,
    );
    if (!mounted) return;

    setState(() {
      _deletingCode = null;
      if (res.ok) {
        _info = res.message;
        _items = _items
            .where((e) => e.tournamentCode != item.tournamentCode)
            .toList();
      } else {
        _error = res.message;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return StudioDialogFrame(
      icon: Icons.cloud_sync_rounded,
      title: 'Bulut Yayınlarını Yönet ve Temizle',
      subtitle: 'Supabase üzerinde kayıtlı turnuva yayınları (yerel veriler etkilenmez)',
      accentColor: const Color(0xFFDC2626),
      maxWidth: 640,
      maxHeight: 560,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) ...[
            Container(
              padding: const EdgeInsets.all(10),
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFDC2626).withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: const Color(0xFFDC2626).withOpacity(0.45),
                ),
              ),
              child: Text(
                _error!,
                style: const TextStyle(
                  fontSize: 12.2,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFB91C1C),
                ),
              ),
            ),
          ],
          if (_info != null) ...[
            Container(
              padding: const EdgeInsets.all(10),
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF059669).withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: const Color(0xFF059669).withOpacity(0.45),
                ),
              ),
              child: Text(
                _info!,
                style: const TextStyle(
                  fontSize: 12.2,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF047857),
                ),
              ),
            ),
          ],
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Text(
                  'Supabase üzerinde aktif yayın kaydı bulunamadı.',
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 340),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (ctx, i) {
                  final item = _items[i];
                  final isDeleting = _deletingCode == item.tournamentCode;
                  final dateOrCode = item.eventDate.isNotEmpty
                      ? '${item.eventDate} • Kod: ${item.tournamentCode}'
                      : 'Kod: ${item.tournamentCode}';
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: cs.outlineVariant.withOpacity(0.75),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.tournamentName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '$dateOrCode • ${item.categoryCount} kategori',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            backgroundColor:
                                const Color(0xFFDC2626).withOpacity(0.12),
                            foregroundColor: const Color(0xFFB91C1C),
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: _deletingCode != null
                              ? null
                              : () => _confirmAndDelete(item),
                          icon: isDeleting
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.delete_outline_rounded, size: 17),
                          label: Text(isDeleting ? 'Siliniyor...' : 'Sil'),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
      actions: [
        OutlinedButton.icon(
          onPressed: _loading ? null : _load,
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
