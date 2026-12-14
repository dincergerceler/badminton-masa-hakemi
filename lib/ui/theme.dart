import 'package:flutter/material.dart';
import 'studio_dialog_frame.dart';
import 'ui_template_shell.dart';

class AppThemePreset {
  final String id;
  final String templateId;
  final String name;
  final String subtitle;
  final Color previewColor;
  final Color accentColor;
  final bool isDark;
  final ThemeData Function() build;

  const AppThemePreset({
    required this.id,
    required this.templateId,
    required this.name,
    required this.subtitle,
    required this.previewColor,
    required this.accentColor,
    required this.isDark,
    required this.build,
  });
}

class AppTheme {
  /// Varsayilan Klasik Zumrut + Solar Rally Pro + 9 yepyeni modern badminton arayuzu (toplam 11).
  static final List<AppThemePreset> presets = [
    AppThemePreset(
      id: 'zumrut_acik',
      templateId: 'classic',
      name: 'Klasik Zümrüt',
      subtitle: 'Varsayılan • Klasik sol ray & 3D ikonlar',
      previewColor: const Color(0xFF00796B),
      accentColor: const Color(0xFF26A69A),
      isDark: false,
      build: light,
    ),
    AppThemePreset(
      id: 'solar_rally',
      templateId: 'solar_rally',
      name: 'Kort Çizgisi Klasik',
      subtitle: 'Açık saha yeşili çizgiler • Üst şerit hakem barı & süzülen tüytop',
      previewColor: const Color(0xFF15803D),
      accentColor: const Color(0xFF22C55E),
      isDark: false,
      build: () => AppUiTemplates.applyToTheme(light(), AppUiTemplates.byId('solar_rally')),
    ),
    AppThemePreset(
      id: 'azure_feather',
      templateId: 'azure_feather',
      name: 'Tüytop Uçuşu',
      subtitle: 'Ferah krem & beyaz saha • Yumuşak tüytop süzülmesi & kartlı akış',
      previewColor: const Color(0xFF0F766E),
      accentColor: const Color(0xFFD97706),
      isDark: false,
      build: () => AppUiTemplates.applyToTheme(light(), AppUiTemplates.byId('azure_feather')),
    ),
    AppThemePreset(
      id: 'emerald_court',
      templateId: 'emerald_court',
      name: 'Hakem Masası Pro',
      subtitle: 'Koyu grafit & orman yeşili • Sol kontrol menüsü & file çizgisi',
      previewColor: const Color(0xFF10B981),
      accentColor: const Color(0xFF34D399),
      isDark: true,
      build: () => AppUiTemplates.applyToTheme(light(), AppUiTemplates.byId('emerald_court')),
    ),
    AppThemePreset(
      id: 'gold_podium',
      templateId: 'gold_podium',
      name: 'Turnuva Kürsüsü',
      subtitle: 'Lacivert & altın aksanlar • Geniş turnuva bannerı & kupa-madalya',
      previewColor: const Color(0xFF0F2547),
      accentColor: const Color(0xFFD4AF37),
      isDark: false,
      build: () => AppUiTemplates.applyToTheme(light(), AppUiTemplates.byId('gold_podium')),
    ),
    AppThemePreset(
      id: 'mint_drop',
      templateId: 'mint_drop',
      name: 'Kort Kenarı Hızlı',
      subtitle: 'Canlı çim yeşili & beyaz çizgiler • Hızlı skor odaklı yatay satırlar',
      previewColor: const Color(0xFF16A34A),
      accentColor: const Color(0xFF059669),
      isDark: false,
      build: () => AppUiTemplates.applyToTheme(light(), AppUiTemplates.byId('mint_drop')),
    ),
    AppThemePreset(
      id: 'coral_net',
      templateId: 'coral_net',
      name: 'Raket & File Atölyesi',
      subtitle: 'Sıcak kum & ahşap tonları • Raket-file ikonları & iki bölmeli ekran',
      previewColor: const Color(0xFF9A5B25),
      accentColor: const Color(0xFFC27834),
      isDark: false,
      build: () => AppUiTemplates.applyToTheme(light(), AppUiTemplates.byId('coral_net')),
    ),
    AppThemePreset(
      id: 'indigo_tempo',
      templateId: 'indigo_tempo',
      name: 'Gece Salonu Sessiz',
      subtitle: 'Koyu lacivert-çivit gece modu • Yumuşak ışık & tüytop izleri',
      previewColor: const Color(0xFF3B82F6),
      accentColor: const Color(0xFF93C5FD),
      isDark: true,
      build: () => AppUiTemplates.applyToTheme(light(), AppUiTemplates.byId('indigo_tempo')),
    ),
    AppThemePreset(
      id: 'alpine_ice',
      templateId: 'alpine_ice',
      name: 'Gündüz Şampiyonası',
      subtitle: 'Yüksek kontrastlı beyaz & mavi • Geniş banner & net grup tabloları',
      previewColor: const Color(0xFF1D4ED8),
      accentColor: const Color(0xFF0284C7),
      isDark: false,
      build: () => AppUiTemplates.applyToTheme(light(), AppUiTemplates.byId('alpine_ice')),
    ),
    AppThemePreset(
      id: 'violet_ace',
      templateId: 'violet_ace',
      name: 'Kulüp & Antrenör',
      subtitle: 'Zümrüt & açık gri • Grup sıralama ve maç takibi odaklı modüler düzen',
      previewColor: const Color(0xFF047857),
      accentColor: const Color(0xFF334155),
      isDark: false,
      build: () => AppUiTemplates.applyToTheme(light(), AppUiTemplates.byId('violet_ace')),
    ),
    AppThemePreset(
      id: 'crimson_smash',
      templateId: 'crimson_smash',
      name: 'Final Kortu',
      subtitle: 'Bordo & krem şampiyona atmosferi • Prestijli banner & özel pencereler',
      previewColor: const Color(0xFF7F1D1D),
      accentColor: const Color(0xFFB45309),
      isDark: false,
      build: () => AppUiTemplates.applyToTheme(light(), AppUiTemplates.byId('crimson_smash')),
    ),
  ];

  static AppThemePreset byId(String id) {
    return presets.firstWhere((p) => p.id == id, orElse: () => presets.first);
  }

  static AppThemePreset byTemplateId(String templateId) {
    return presets.firstWhere(
      (p) => p.templateId == templateId,
      orElse: () => presets.first,
    );
  }

  static ThemeData _buildBase({
    required ColorScheme scheme,
    required Color scaffoldBg,
    required Color cardBg,
    required Color iconColor,
    Color? borderColor,
  }) {
    final btnShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    final resolvedBorder = borderColor ?? StudioPalette.lightBorder;

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBg,
      iconTheme: IconThemeData(color: iconColor),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        iconTheme: IconThemeData(color: Colors.white),
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: cardBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: resolvedBorder,
            width: 1.15,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scaffoldBg,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(
            color: StudioPalette.heroBorderAccent.withOpacity(0.45),
            width: 1.3,
          ),
        ),
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: cardBg,
        indicatorColor: StudioPalette.emeraldAction.withOpacity(0.11),
        selectedIconTheme: IconThemeData(color: scheme.primary),
        unselectedIconTheme: IconThemeData(color: iconColor.withOpacity(0.72)),
        selectedLabelTextStyle: TextStyle(
          color: scheme.primary,
          fontWeight: FontWeight.w800,
          fontSize: 12,
        ),
        unselectedLabelTextStyle: const TextStyle(
          color: Color(0xFF475569),
          fontWeight: FontWeight.w600,
          fontSize: 11.5,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cardBg,
        indicatorColor: StudioPalette.emeraldAction.withOpacity(0.12),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return IconThemeData(color: scheme.primary);
          }
          return IconThemeData(color: iconColor.withOpacity(0.72));
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: StudioPalette.emeraldAction,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          shape: btnShape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFF0F172A),
          backgroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          side: BorderSide(color: resolvedBorder, width: 1.2),
          shape: btnShape,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: resolvedBorder, width: 1.2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: resolvedBorder, width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: StudioPalette.emeraldAction, width: 1.8),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: resolvedBorder,
        thickness: 1,
      ),
    );
  }

  /// Varsayilan Klasik Zumrut — Broadcast Studio (Acik)
  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: StudioPalette.emeraldAction,
      primary: StudioPalette.emeraldAction,
      secondary: StudioPalette.heroBorderAccent,
      surface: Colors.white,
      brightness: Brightness.light,
    );
    return _buildBase(
      scheme: scheme,
      scaffoldBg: StudioPalette.lightCanvas,
      cardBg: Colors.white,
      iconColor: const Color(0xFF0F766E),
      borderColor: StudioPalette.lightBorder,
    );
  }
}
