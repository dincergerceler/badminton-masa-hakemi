import 'package:flutter/material.dart';
import 'realistic_nav_icons.dart';
import 'studio_dialog_frame.dart';
import 'theme_nav_icons.dart';

enum UiNavLayout {
  classicRail,           // 0) Klasik Zumrut: Standart Sol NavigationRail
  solarCapsuleDock,      // 1) Solar Rally Pro: Solda Asimetrik Spor Kapsul Dock
  courtRibbonTop,        // 2) Emerald Grand Court: Ustte Tam Genislikte Kort Seridi Menu
  arenaBroadcastLeft,    // 3) Crimson Smash Arena: Solda Genis Stadyum Yayin Paneli
  floatingDockBottom,    // 4) Azure Feather Drift: Altta Ortali Yuzen Ada Menusu
  rightCommandDock,      // 5) Violet Ace Studio: Sag Tarafta Dikey Komuta Dock'u
  podiumRightSidebar,    // 6) Golden Podium Cup: Sag Tarafta Genis Sampiyonluk Paneli
  topFloatingPills,      // 7) Mint Drop Shot: Ustte Ortali Yuzen Hap Sekme Adasi
  leftIconPillRail,      // 8) Indigo Tempo Drive: Solda Ince Yuzen Moduler Serit
  bottomFullAthleticBar, // 9) Coral Net Breeze: Altta Tam Genislikte Atletik Skor Seridi
  leftFramedGlassDock,   // 10) Alpine Ice Precision: Solda Buzlu Cerceveli Kart Menusu
}

class DargPalette {
  static const Color canvasBg = Color(0xFFF1F4F9);
  static const Color surfaceWhite = Color(0xFFFFFFFF);
  static const Color subPanelBg = Color(0xFFF8FAFC);
  static const Color crimsonHeaderStart = Color(0xFF1E293B);
  static const Color crimsonHeaderEnd = Color(0xFF334155);
  static const Color crimsonAction = Color(0xFF2B6CB0);
  static const Color royalBlue = Color(0xFF3B6E8C);
  static const Color softBlueTint = Color(0xFFEBF4F8);
  static const Color softBlueBorder = Color(0xFFC6DCE8);
  static const Color mintTint = Color(0xFFE6F4EF);
  static const Color mintText = Color(0xFF236B58);
  static const Color slateDark = Color(0xFF334155);
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textMuted = Color(0xFF64748B);
  static const Color borderLight = Color(0xFFD6DFEB);
}

class UiTemplateSpec {
  final String id;
  final String name;
  final String subtitle;
  final String badge;
  final String layoutLabel;
  final UiNavLayout layout;
  final NavIconPack iconPack;
  final String? fontFamily;
  final Color primaryColor;
  final Color accentColor;
  final List<Color> headerGradient;
  final Color headerBorderColor;
  final bool lightHeaderText;
  final bool forceDark;
  final double cardRadius;
  final double buttonRadius;
  final double inputRadius;
  final IconData previewIcon;

  final Color canvasBg;
  final Color surfaceColor;
  final Color subPanelColor;
  final Color borderColor;
  final Color softTintBg;
  final Color softTintBorder;
  final Color primaryButtonBg;
  final Color primaryButtonFg;
  final Color secondaryButtonBg;
  final Color secondaryButtonFg;
  final Color textPrimaryColor;
  final Color textMutedColor;
  final Color sidebarBg;

  const UiTemplateSpec({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.badge,
    required this.layoutLabel,
    required this.layout,
    required this.iconPack,
    this.fontFamily,
    required this.primaryColor,
    required this.accentColor,
    required this.headerGradient,
    required this.headerBorderColor,
    this.lightHeaderText = false,
    this.forceDark = false,
    this.cardRadius = 16,
    this.buttonRadius = 12,
    this.inputRadius = 14,
    required this.previewIcon,
    this.canvasBg = DargPalette.canvasBg,
    this.surfaceColor = DargPalette.surfaceWhite,
    this.subPanelColor = DargPalette.subPanelBg,
    this.borderColor = DargPalette.borderLight,
    this.softTintBg = DargPalette.softBlueTint,
    this.softTintBorder = DargPalette.softBlueBorder,
    this.primaryButtonBg = DargPalette.crimsonAction,
    this.primaryButtonFg = Colors.white,
    this.secondaryButtonBg = DargPalette.softBlueTint,
    this.secondaryButtonFg = DargPalette.royalBlue,
    this.textPrimaryColor = DargPalette.textPrimary,
    this.textMutedColor = DargPalette.textMuted,
    this.sidebarBg = DargPalette.surfaceWhite,
  });

  /// Arka plan gradyaninin bitis rengi (const field degistirmeden Hot Reload uyumlu).
  Color get canvasBgEnd {
    switch (id) {
      case 'solar_rally': // 1) Kort Çizgisi Klasik
        return const Color(0xFFE5F6EA);
      case 'azure_feather': // 2) Tüytop Uçuşu
        return const Color(0xFFF7F2E7);
      case 'emerald_court': // 3) Hakem Masası Pro
        return const Color(0xFF0E1612);
      case 'gold_podium': // 4) Turnuva Kürsüsü
        return const Color(0xFFF3EFE4);
      case 'mint_drop': // 5) Kort Kenarı Hızlı
        return const Color(0xFFE4F8EA);
      case 'coral_net': // 6) Raket & File Atölyesi
        return const Color(0xFFF3E8D9);
      case 'indigo_tempo': // 7) Gece Salonu Sessiz
        return const Color(0xFF0B1120);
      case 'alpine_ice': // 8) Gündüz Şampiyonası
        return const Color(0xFFEFF5FF);
      case 'violet_ace': // 9) Kulüp & Antrenör
        return const Color(0xFFE9EEF1);
      case 'crimson_smash': // 10) Final Kortu
        return const Color(0xFFF5ECE0);
      default:
        return canvasBg;
    }
  }
}

class AppUiTemplates {
  static String _activeId = 'classic';

  static String get activeId => _activeId;
  static UiTemplateSpec get active => byId(_activeId);
  static bool get isDargActive => _activeId != 'classic';

  static void setActiveId(String id) {
    _activeId = all.any((e) => e.id == id) ? id : 'classic';
  }

  /// Secili temaya ozgu benzersiz kart geometrisi.
  static OutlinedBorder cardShapeFor(
    UiTemplateSpec spec, {
    Color? borderOverride,
    double? widthOverride,
  }) {
    final borderColor = borderOverride ?? spec.borderColor;
    final width = widthOverride ?? (spec.id == 'gold_podium' ? 1.35 : 1.15);
    switch (spec.id) {
      case 'solar_rally':
        return RoundedRectangleBorder(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(22),
            topRight: Radius.circular(7),
            bottomLeft: Radius.circular(7),
            bottomRight: Radius.circular(22),
          ),
          side: BorderSide(color: borderColor, width: width),
        );
      case 'emerald_court':
        return BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(11),
          side: BorderSide(color: borderColor, width: width),
        );
      case 'crimson_smash':
        return RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: borderColor, width: width),
        );
      case 'azure_feather':
        return RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: BorderSide(color: borderColor, width: width),
        );
      case 'violet_ace':
        return RoundedRectangleBorder(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(7),
            topRight: Radius.circular(22),
            bottomLeft: Radius.circular(22),
            bottomRight: Radius.circular(7),
          ),
          side: BorderSide(color: borderColor, width: width),
        );
      case 'gold_podium':
        return RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: borderColor, width: width),
        );
      case 'mint_drop':
        return RoundedRectangleBorder(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
            bottomLeft: Radius.circular(8),
            bottomRight: Radius.circular(8),
          ),
          side: BorderSide(color: borderColor, width: width),
        );
      case 'indigo_tempo':
        return ContinuousRectangleBorder(
          borderRadius: BorderRadius.circular(30),
          side: BorderSide(color: borderColor, width: width),
        );
      case 'coral_net':
        return RoundedRectangleBorder(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(22),
            topRight: Radius.circular(22),
            bottomRight: Radius.circular(22),
            bottomLeft: Radius.circular(5),
          ),
          side: BorderSide(color: borderColor, width: width),
        );
      case 'alpine_ice':
        return BeveledRectangleBorder(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(6),
            topRight: Radius.circular(14),
            bottomLeft: Radius.circular(14),
            bottomRight: Radius.circular(6),
          ),
          side: BorderSide(color: borderColor, width: width),
        );
      case 'classic':
      default:
        return RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(spec.cardRadius),
          side: BorderSide(color: borderColor, width: width),
        );
    }
  }

  /// Secili temaya ozgu benzersiz buton geometrisi.
  static OutlinedBorder buttonShapeFor(UiTemplateSpec spec) {
    switch (spec.id) {
      case 'solar_rally':
        return const RoundedRectangleBorder(
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(5),
            bottomLeft: Radius.circular(5),
            bottomRight: Radius.circular(18),
          ),
        );
      case 'emerald_court':
        return BeveledRectangleBorder(borderRadius: BorderRadius.circular(9));
      case 'crimson_smash':
        return RoundedRectangleBorder(borderRadius: BorderRadius.circular(8));
      case 'azure_feather':
      case 'mint_drop':
        return const StadiumBorder();
      case 'violet_ace':
        return const RoundedRectangleBorder(
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(5),
            topRight: Radius.circular(18),
            bottomLeft: Radius.circular(18),
            bottomRight: Radius.circular(5),
          ),
        );
      case 'gold_podium':
        return RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
      case 'indigo_tempo':
        return ContinuousRectangleBorder(borderRadius: BorderRadius.circular(22));
      case 'coral_net':
        return const RoundedRectangleBorder(
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(18),
            bottomRight: Radius.circular(18),
            bottomLeft: Radius.circular(4),
          ),
        );
      case 'alpine_ice':
        return const BeveledRectangleBorder(
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(4),
            topRight: Radius.circular(11),
            bottomLeft: Radius.circular(11),
            bottomRight: Radius.circular(4),
          ),
        );
      default:
        return RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(spec.buttonRadius),
        );
    }
  }

  /// Sayfa basliklari, kart ikonlari ve diyalog rozetleri icin temaya ozgu ikon kapsul sekli.
  static ShapeDecoration iconPodDecorationFor(
    UiTemplateSpec spec, {
    required Color bg,
    required Color border,
    double borderWidth = 1.25,
  }) {
    switch (spec.id) {
      case 'solar_rally':
        return ShapeDecoration(
          color: bg,
          shape: RoundedRectangleBorder(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(15),
              topRight: Radius.circular(4),
              bottomLeft: Radius.circular(4),
              bottomRight: Radius.circular(15),
            ),
            side: BorderSide(color: border, width: borderWidth),
          ),
        );
      case 'emerald_court':
        return ShapeDecoration(
          color: bg,
          shape: BeveledRectangleBorder(
            borderRadius: BorderRadius.circular(9),
            side: BorderSide(color: border, width: borderWidth),
          ),
        );
      case 'crimson_smash':
        return ShapeDecoration(
          color: bg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(color: border, width: borderWidth),
          ),
        );
      case 'azure_feather':
      case 'gold_podium':
        return ShapeDecoration(
          color: bg,
          shape: CircleBorder(
            side: BorderSide(color: border, width: borderWidth),
          ),
        );
      case 'violet_ace':
        return ShapeDecoration(
          color: bg,
          shape: RoundedRectangleBorder(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(4),
              topRight: Radius.circular(15),
              bottomLeft: Radius.circular(15),
              bottomRight: Radius.circular(4),
            ),
            side: BorderSide(color: border, width: borderWidth),
          ),
        );
      case 'mint_drop':
        return ShapeDecoration(
          color: bg,
          shape: RoundedRectangleBorder(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomLeft: Radius.circular(5),
              bottomRight: Radius.circular(5),
            ),
            side: BorderSide(color: border, width: borderWidth),
          ),
        );
      case 'indigo_tempo':
        return ShapeDecoration(
          color: bg,
          shape: ContinuousRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: border, width: borderWidth),
          ),
        );
      case 'coral_net':
        return ShapeDecoration(
          color: bg,
          shape: RoundedRectangleBorder(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
              bottomRight: Radius.circular(16),
              bottomLeft: Radius.circular(4),
            ),
            side: BorderSide(color: border, width: borderWidth),
          ),
        );
      case 'alpine_ice':
        return ShapeDecoration(
          color: bg,
          shape: BeveledRectangleBorder(
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(4),
              topRight: Radius.circular(10),
              bottomLeft: Radius.circular(10),
              bottomRight: Radius.circular(4),
            ),
            side: BorderSide(color: border, width: borderWidth),
          ),
        );
      case 'classic':
      default:
        return ShapeDecoration(
          color: bg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
            side: BorderSide(color: border, width: borderWidth),
          ),
        );
    }
  }

  /// Varsayilan Klasik Zumrut + Solar Rally Pro + 9 yepyeni modern badminton arayuzu (toplam 11):
  static const List<UiTemplateSpec> all = <UiTemplateSpec>[
    // 0) KLASIK ZUMRUT (Dokunulmayan varsayilan)
    UiTemplateSpec(
      id: 'classic',
      name: 'Klasik Zümrüt',
      subtitle: 'Broadcast Studio koyu başlık, zümrüt vurgular ve klasik sol ray menü',
      badge: 'Varsayılan',
      layoutLabel: 'Sol Ray Menü • Broadcast Studio',
      layout: UiNavLayout.classicRail,
      iconPack: NavIconPack.classic3d,
      primaryColor: StudioPalette.emeraldAction,
      accentColor: StudioPalette.heroBorderAccent,
      headerGradient: StudioPalette.heroGradient,
      headerBorderColor: StudioPalette.heroBorderAccent,
      lightHeaderText: true,
      cardRadius: 16,
      buttonRadius: 12,
      inputRadius: 12,
      previewIcon: Icons.eco_rounded,
      canvasBg: StudioPalette.lightCanvas,
      surfaceColor: Colors.white,
      subPanelColor: Color(0xFFF8FAFC),
      borderColor: StudioPalette.lightBorder,
      primaryButtonBg: StudioPalette.emeraldAction,
      primaryButtonFg: Colors.white,
    ),

    // 1) KORT ÇİZGİSİ KLASİK (Açık saha yeşili çizgiler, üstte şerit hakem barı, süzülen tüytop)
    UiTemplateSpec(
      id: 'solar_rally',
      name: 'Kort Çizgisi Klasik',
      subtitle: 'Açık saha yeşili çizgiler, üstte şerit hakem barı ve süzülen tüytop arka planı',
      badge: 'Tema 1',
      layoutLabel: 'Üst Hakem Şeridi • Saha Yeşili',
      layout: UiNavLayout.courtRibbonTop,
      iconPack: NavIconPack.solarRally,
      primaryColor: Color(0xFF15803D),
      accentColor: Color(0xFF22C55E),
      headerGradient: [Color(0xFF14532D), Color(0xFF15803D), Color(0xFF166534)],
      headerBorderColor: Color(0xFF86EFAC),
      lightHeaderText: true,
      forceDark: false,
      cardRadius: 14,
      buttonRadius: 10,
      inputRadius: 11,
      previewIcon: Icons.grid_on_rounded,
      canvasBg: Color(0xFFF3FBF5),
      surfaceColor: Color(0xFFFFFFFF),
      subPanelColor: Color(0xFFF7FCF8),
      borderColor: Color(0xFFC6E8CF),
      softTintBg: Color(0xFFDCFCE7),
      softTintBorder: Color(0xFF86EFAC),
      primaryButtonBg: Color(0xFF15803D),
      primaryButtonFg: Colors.white,
      secondaryButtonBg: Color(0xFFDCFCE7),
      secondaryButtonFg: Color(0xFF14532D),
      textPrimaryColor: Color(0xFF0F291A),
      textMutedColor: Color(0xFF476B56),
      sidebarBg: Color(0xFFFFFFFF),
    ),

    // 2) HAKEM MASASI PRO (Koyu grafit/orman tonları, sol menülü kontrol düzeni, file çizgisi)
    UiTemplateSpec(
      id: 'emerald_court',
      name: 'Hakem Masası Pro',
      subtitle: 'Koyu grafit ve orman yeşili tonları, sol menülü kontrol düzeni ve file çizgisi arka planı',
      badge: 'Tema 3',
      layoutLabel: 'Sol Hakem Kontrol Paneli • Koyu Grafit',
      layout: UiNavLayout.arenaBroadcastLeft,
      iconPack: NavIconPack.emeraldCourt,
      primaryColor: Color(0xFF10B981),
      accentColor: Color(0xFF34D399),
      headerGradient: [Color(0xFF121816), Color(0xFF1A2521), Color(0xFF13382B)],
      headerBorderColor: Color(0xFF10B981),
      lightHeaderText: true,
      forceDark: true,
      cardRadius: 12,
      buttonRadius: 9,
      inputRadius: 10,
      previewIcon: Icons.sports_tennis_rounded,
      canvasBg: Color(0xFF131A17),
      surfaceColor: Color(0xFF1B2420),
      subPanelColor: Color(0xFF222E29),
      borderColor: Color(0xFF2F4038),
      softTintBg: Color(0xFF103026),
      softTintBorder: Color(0xFF10B981),
      primaryButtonBg: Color(0xFF10B981),
      primaryButtonFg: Color(0xFF071D15),
      secondaryButtonBg: Color(0xFF23332C),
      secondaryButtonFg: Color(0xFF6EE7B7),
      textPrimaryColor: Color(0xFFF1F5F3),
      textMutedColor: Color(0xFF94A89F),
      sidebarBg: Color(0xFF17201C),
    ),

    // 3) FİNAL KORTU (Bordo/koyu kırmızı ve krem, prestijli şampiyona bannerı ve özel pencereler)
    UiTemplateSpec(
      id: 'crimson_smash',
      name: 'Final Kortu',
      subtitle: 'Bordo ve krem şampiyona atmosferi, prestijli final bannerı ve özel pencere çerçeveleri',
      badge: 'Tema 10',
      layoutLabel: 'Sol Final Kortu Dock • Bordo & Krem',
      layout: UiNavLayout.solarCapsuleDock,
      iconPack: NavIconPack.crimsonSmash,
      primaryColor: Color(0xFF7F1D1D),
      accentColor: Color(0xFFB45309),
      headerGradient: [Color(0xFF450A0A), Color(0xFF7F1D1D), Color(0xFF991B1B)],
      headerBorderColor: Color(0xFFF59E0B),
      lightHeaderText: true,
      forceDark: false,
      cardRadius: 14,
      buttonRadius: 10,
      inputRadius: 11,
      previewIcon: Icons.emoji_events_rounded,
      canvasBg: Color(0xFFFDF8F0),
      surfaceColor: Color(0xFFFFFFFF),
      subPanelColor: Color(0xFFFAF3E8),
      borderColor: Color(0xFFE7D3C1),
      softTintBg: Color(0xFFFEF3C7),
      softTintBorder: Color(0xFFF59E0B),
      primaryButtonBg: Color(0xFF7F1D1D),
      primaryButtonFg: Color(0xFFFFFBF2),
      secondaryButtonBg: Color(0xFFFEE2E2),
      secondaryButtonFg: Color(0xFF7F1D1D),
      textPrimaryColor: Color(0xFF211212),
      textMutedColor: Color(0xFF6E5454),
      sidebarBg: Color(0xFFFFFFFF),
    ),

    // 4) TÜYTOP UÇUŞU (Ferah krem/beyaz saha, yumuşak tüytop süzülme arka planı, kartlı akış)
    UiTemplateSpec(
      id: 'azure_feather',
      name: 'Tüytop Uçuşu',
      subtitle: 'Ferah krem ve beyaz saha, ağır çekim süzülen tüytop arka planı ve kartlı akış',
      badge: 'Tema 2',
      layoutLabel: 'Alt Yüzen Saha Barı • Ferah Krem',
      layout: UiNavLayout.floatingDockBottom,
      iconPack: NavIconPack.azureFeather,
      primaryColor: Color(0xFF0F766E),
      accentColor: Color(0xFFD97706),
      headerGradient: [Color(0xFFFFFDF7), Color(0xFFFAF6EC), Color(0xFFF3EFE4)],
      headerBorderColor: Color(0xFF0F766E),
      lightHeaderText: false,
      forceDark: false,
      cardRadius: 20,
      buttonRadius: 999,
      inputRadius: 16,
      previewIcon: Icons.air_rounded,
      canvasBg: Color(0xFFFFFDF7),
      surfaceColor: Color(0xFFFFFFFF),
      subPanelColor: Color(0xFFFAF7F0),
      borderColor: Color(0xFFE4DDD0),
      softTintBg: Color(0xFFE6F7F5),
      softTintBorder: Color(0xFF5EEAD4),
      primaryButtonBg: Color(0xFF0F766E),
      primaryButtonFg: Colors.white,
      secondaryButtonBg: Color(0xFFFEF3C7),
      secondaryButtonFg: Color(0xFF92400E),
      textPrimaryColor: Color(0xFF1F2933),
      textMutedColor: Color(0xFF5B6670),
      sidebarBg: Color(0xFFFFFFFF),
    ),

    // 5) KULÜP & ANTRENÖR (Zümrüt ve açık gri, grup sıralama ve maç takibi odaklı modüler düzen)
    UiTemplateSpec(
      id: 'violet_ace',
      name: 'Kulüp & Antrenör',
      subtitle: 'Zümrüt ve açık gri tonlar, grup sıralama ve maç takibi odaklı modüler düzen',
      badge: 'Tema 9',
      layoutLabel: 'Sağ Modüler Panel • Zümrüt & Gri',
      layout: UiNavLayout.rightCommandDock,
      iconPack: NavIconPack.violetAce,
      primaryColor: Color(0xFF047857),
      accentColor: Color(0xFF334155),
      headerGradient: [Color(0xFF064E3B), Color(0xFF047857), Color(0xFF1E293B)],
      headerBorderColor: Color(0xFF34D399),
      lightHeaderText: true,
      forceDark: false,
      cardRadius: 14,
      buttonRadius: 10,
      inputRadius: 11,
      previewIcon: Icons.groups_rounded,
      canvasBg: Color(0xFFF3F5F7),
      surfaceColor: Color(0xFFFFFFFF),
      subPanelColor: Color(0xFFF8FAFB),
      borderColor: Color(0xFFD2DCE2),
      softTintBg: Color(0xFFECFDF5),
      softTintBorder: Color(0xFF6EE7B7),
      primaryButtonBg: Color(0xFF047857),
      primaryButtonFg: Colors.white,
      secondaryButtonBg: Color(0xFFE2E8F0),
      secondaryButtonFg: Color(0xFF1E293B),
      textPrimaryColor: Color(0xFF1E293B),
      textMutedColor: Color(0xFF526071),
      sidebarBg: Color(0xFFFFFFFF),
    ),

    // 6) TURNUVA KÜRSÜSÜ (Lacivert ve altın/sarı aksanlar, geniş turnuva bannerı, kupa/madalya)
    UiTemplateSpec(
      id: 'gold_podium',
      name: 'Turnuva Kürsüsü',
      subtitle: 'Lacivert ve altın aksanlar, geniş turnuva başlık bannerı ve kupa-madalya ikonları',
      badge: 'Tema 4',
      layoutLabel: 'Sağ Kürsü Paneli • Lacivert & Altın',
      layout: UiNavLayout.podiumRightSidebar,
      iconPack: NavIconPack.goldPodium,
      primaryColor: Color(0xFF0F2547),
      accentColor: Color(0xFFD4AF37),
      headerGradient: [Color(0xFF091830), Color(0xFF0F2547), Color(0xFF1C3A6B)],
      headerBorderColor: Color(0xFFD4AF37),
      lightHeaderText: true,
      forceDark: false,
      cardRadius: 16,
      buttonRadius: 11,
      inputRadius: 12,
      previewIcon: Icons.workspace_premium_rounded,
      canvasBg: Color(0xFFFBF9F2),
      surfaceColor: Color(0xFFFFFFFF),
      subPanelColor: Color(0xFFF7F4EA),
      borderColor: Color(0xFFE4D9BF),
      softTintBg: Color(0xFFFEF9E7),
      softTintBorder: Color(0xFFE6C667),
      primaryButtonBg: Color(0xFF0F2547),
      primaryButtonFg: Color(0xFFFFFAEB),
      secondaryButtonBg: Color(0xFFFEF3C7),
      secondaryButtonFg: Color(0xFF92400E),
      textPrimaryColor: Color(0xFF0F1E36),
      textMutedColor: Color(0xFF536073),
      sidebarBg: Color(0xFFF9F6EC),
    ),

    // 7) KORT KENARI HIZLI (Canlı çim yeşili ve beyaz kort çizgileri, hızlı skor odaklı yatay satırlar)
    UiTemplateSpec(
      id: 'mint_drop',
      name: 'Kort Kenarı Hızlı',
      subtitle: 'Canlı çim yeşili ve beyaz kort çizgileri, hızlı skor odaklı yatay maç satırları',
      badge: 'Tema 5',
      layoutLabel: 'Üst Hızlı Skor Sekmeleri • Çim Yeşili',
      layout: UiNavLayout.topFloatingPills,
      iconPack: NavIconPack.mintDrop,
      primaryColor: Color(0xFF16A34A),
      accentColor: Color(0xFF059669),
      headerGradient: [Color(0xFF14532D), Color(0xFF16A34A), Color(0xFF15803D)],
      headerBorderColor: Color(0xFFFFFFFF),
      lightHeaderText: true,
      forceDark: false,
      cardRadius: 12,
      buttonRadius: 999,
      inputRadius: 12,
      previewIcon: Icons.scoreboard_rounded,
      canvasBg: Color(0xFFF2FBF4),
      surfaceColor: Color(0xFFFFFFFF),
      subPanelColor: Color(0xFFF7FDF9),
      borderColor: Color(0xFFBBF7D0),
      softTintBg: Color(0xFFDCFCE7),
      softTintBorder: Color(0xFF4ADE80),
      primaryButtonBg: Color(0xFF16A34A),
      primaryButtonFg: Colors.white,
      secondaryButtonBg: Color(0xFFDCFCE7),
      secondaryButtonFg: Color(0xFF14532D),
      textPrimaryColor: Color(0xFF0D2818),
      textMutedColor: Color(0xFF446B52),
      sidebarBg: Color(0xFFFFFFFF),
    ),

    // 8) GECE SALONU SESSİZ (Göz yormayan koyu lacivert-çivit, yumuşak tüytop izleri, sade kartlar)
    UiTemplateSpec(
      id: 'indigo_tempo',
      name: 'Gece Salonu Sessiz',
      subtitle: 'Göz yormayan koyu lacivert-çivit, yumuşak ışık ve tüytop izleriyle sade kartlar',
      badge: 'Tema 7',
      layoutLabel: 'Sol İnce Gece Şeridi • Koyu Lacivert',
      layout: UiNavLayout.leftIconPillRail,
      iconPack: NavIconPack.indigoTempo,
      primaryColor: Color(0xFF60A5FA),
      accentColor: Color(0xFF93C5FD),
      headerGradient: [Color(0xFF0B1324), Color(0xFF142038), Color(0xFF1B2B4B)],
      headerBorderColor: Color(0xFF60A5FA),
      lightHeaderText: true,
      forceDark: true,
      cardRadius: 16,
      buttonRadius: 12,
      inputRadius: 12,
      previewIcon: Icons.nights_stay_rounded,
      canvasBg: Color(0xFF0F172A),
      surfaceColor: Color(0xFF17223B),
      subPanelColor: Color(0xFF1E2B48),
      borderColor: Color(0xFF304269),
      softTintBg: Color(0xFF1E3254),
      softTintBorder: Color(0xFF60A5FA),
      primaryButtonBg: Color(0xFF3B82F6),
      primaryButtonFg: Colors.white,
      secondaryButtonBg: Color(0xFF223354),
      secondaryButtonFg: Color(0xFFBFDBFE),
      textPrimaryColor: Color(0xFFE2E8F0),
      textMutedColor: Color(0xFF94A3B8),
      sidebarBg: Color(0xFF131D33),
    ),

    // 9) RAKET & FİLE ATÖLYESİ (Sıcak kum/ahşap/toprak tonları, raket-file ikonları, iki bölmeli)
    UiTemplateSpec(
      id: 'coral_net',
      name: 'Raket & File Atölyesi',
      subtitle: 'Sıcak kum, ahşap ve toprak tonları, raket-file hareketli ikonları ve iki bölmeli ekran',
      badge: 'Tema 6',
      layoutLabel: 'Alt Ahşap Kort Barı • Kum & Toprak',
      layout: UiNavLayout.bottomFullAthleticBar,
      iconPack: NavIconPack.coralNet,
      primaryColor: Color(0xFF9A5B25),
      accentColor: Color(0xFFC27834),
      headerGradient: [Color(0xFF5C3415), Color(0xFF8C4F1E), Color(0xFFA86429)],
      headerBorderColor: Color(0xFFE7C298),
      lightHeaderText: true,
      forceDark: false,
      cardRadius: 15,
      buttonRadius: 11,
      inputRadius: 12,
      previewIcon: Icons.sports_rounded,
      canvasBg: Color(0xFFFAF5EE),
      surfaceColor: Color(0xFFFFFFFF),
      subPanelColor: Color(0xFFF6EFE5),
      borderColor: Color(0xFFE3D2BE),
      softTintBg: Color(0xFFF5E6D3),
      softTintBorder: Color(0xFFD9A673),
      primaryButtonBg: Color(0xFF9A5B25),
      primaryButtonFg: Colors.white,
      secondaryButtonBg: Color(0xFFF3E4D2),
      secondaryButtonFg: Color(0xFF6E3E16),
      textPrimaryColor: Color(0xFF2B1C10),
      textMutedColor: Color(0xFF6E5745),
      sidebarBg: Color(0xFFFFFCF8),
    ),

    // 10) GÜNDÜZ ŞAMPİYONASI (Yüksek okunabilirlikli açık beyaz ve mavi, üstte büyük banner, net tablolar)
    UiTemplateSpec(
      id: 'alpine_ice',
      name: 'Gündüz Şampiyonası',
      subtitle: 'Yüksek okunabilirlikli açık beyaz ve mavi, geniş turnuva bannerı ve net grup tabloları',
      badge: 'Tema 8',
      layoutLabel: 'Sol Çerçeveli Menü • Beyaz & Mavi',
      layout: UiNavLayout.leftFramedGlassDock,
      iconPack: NavIconPack.alpineIce,
      primaryColor: Color(0xFF1D4ED8),
      accentColor: Color(0xFF0284C7),
      headerGradient: [Color(0xFFFFFFFF), Color(0xFFF4F8FF), Color(0xFFE8F1FF)],
      headerBorderColor: Color(0xFF1D4ED8),
      lightHeaderText: false,
      forceDark: false,
      cardRadius: 12,
      buttonRadius: 10,
      inputRadius: 10,
      previewIcon: Icons.wb_sunny_rounded,
      canvasBg: Color(0xFFFFFFFF),
      surfaceColor: Color(0xFFFFFFFF),
      subPanelColor: Color(0xFFF8FAFC),
      borderColor: Color(0xFFCBD9EC),
      softTintBg: Color(0xFFEFF6FF),
      softTintBorder: Color(0xFF93C5FD),
      primaryButtonBg: Color(0xFF1D4ED8),
      primaryButtonFg: Colors.white,
      secondaryButtonBg: Color(0xFFDBEAFE),
      secondaryButtonFg: Color(0xFF1E40AF),
      textPrimaryColor: Color(0xFF0F172A),
      textMutedColor: Color(0xFF475569),
      sidebarBg: Color(0xFFF8FAFD),
    ),
  ];

  static UiTemplateSpec byId(String id) {
    return all.firstWhere((e) => e.id == id, orElse: () => all.first);
  }

  static ThemeData applyToTheme(ThemeData base, UiTemplateSpec spec) {
    setActiveId(spec.id);
    if (spec.id == 'classic') return base;

    final brightness = spec.forceDark ? Brightness.dark : Brightness.light;
    final scheme = ColorScheme.fromSeed(
      seedColor: spec.primaryColor,
      primary: spec.primaryButtonBg,
      onPrimary: spec.primaryButtonFg,
      primaryContainer: spec.softTintBg,
      onPrimaryContainer: spec.secondaryButtonFg,
      secondary: spec.accentColor,
      onSecondary: Colors.white,
      surface: spec.surfaceColor,
      onSurface: spec.textPrimaryColor,
      onSurfaceVariant: spec.textMutedColor,
      outline: spec.borderColor,
      outlineVariant: spec.borderColor,
      brightness: brightness,
    );

    final OutlinedBorder cardShape = cardShapeFor(spec);
    final OutlinedBorder buttonShape = buttonShapeFor(spec);
    final bool elevatedSoft =
        spec.id == 'azure_feather' || spec.id == 'mint_drop' || spec.id == 'gold_podium';

    return base.copyWith(
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: spec.canvasBg,
      canvasColor: spec.surfaceColor,
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: spec.surfaceColor,
        surfaceTintColor: Colors.transparent,
        elevation: elevatedSoft ? 2 : 0,
        shadowColor: spec.primaryColor.withOpacity(0.10),
        shape: cardShape,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: spec.surfaceColor,
        surfaceTintColor: Colors.transparent,
        shape: cardShapeFor(
          spec,
          borderOverride: spec.primaryColor.withOpacity(0.75),
          widthOverride: 1.4,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: spec.primaryButtonBg,
        foregroundColor: spec.primaryButtonFg,
        shape: buttonShape,
        elevation: elevatedSoft ? 5 : 3,
      ),
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        filled: true,
        fillColor: spec.surfaceColor,
        labelStyle: TextStyle(
          color: spec.textMutedColor,
          fontWeight: FontWeight.w600,
          fontSize: 12.5,
        ),
        hintStyle: TextStyle(
          color: spec.textMutedColor,
          fontSize: 13,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(spec.inputRadius),
          borderSide: BorderSide(color: spec.borderColor, width: 1.2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(spec.inputRadius),
          borderSide: BorderSide(color: spec.borderColor, width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(spec.inputRadius),
          borderSide: BorderSide(color: spec.primaryColor, width: 1.8),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: spec.primaryButtonBg,
          foregroundColor: spec.primaryButtonFg,
          elevation: elevatedSoft ? 2 : 0,
          shadowColor: spec.primaryButtonBg.withOpacity(0.28),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          shape: buttonShape,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: spec.primaryButtonBg,
          foregroundColor: spec.primaryButtonFg,
          elevation: elevatedSoft ? 2 : 0,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: buttonShape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: spec.textPrimaryColor,
          backgroundColor: spec.surfaceColor,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          shape: buttonShape,
          side: BorderSide(
            color: spec.borderColor,
            width: 1.25,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: spec.secondaryButtonFg,
          shape: buttonShape,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: spec.primaryColor,
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: spec.softTintBg,
        selectedColor: spec.primaryButtonBg,
        labelStyle: TextStyle(color: spec.secondaryButtonFg, fontWeight: FontWeight.w700),
        side: BorderSide(color: spec.softTintBorder),
        shape: buttonShape,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return spec.primaryButtonFg;
          return spec.textMutedColor;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return spec.primaryButtonBg;
          return spec.borderColor;
        }),
      ),
      dividerTheme: DividerThemeData(
        color: spec.borderColor,
        thickness: 1,
      ),
    );
  }
}

class UiTemplateAppBarBackground extends StatelessWidget {
  final UiTemplateSpec spec;

  const UiTemplateAppBarBackground({super.key, required this.spec});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: spec.headerGradient,
        ),
        border: Border(
          bottom: BorderSide(
            color: spec.headerBorderColor.withOpacity(0.75),
            width: 1.6,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.18),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
    );
  }
}

class AnimatedTemplateNavIcon extends StatelessWidget {
  final int index;
  final bool selected;
  final UiTemplateSpec spec;
  final double size;

  const AnimatedTemplateNavIcon({
    super.key,
    required this.index,
    required this.selected,
    required this.spec,
    this.size = 28,
  });

  @override
  Widget build(BuildContext context) {
    return ThemeNavIcon(
      index: index,
      selected: selected,
      pack: spec.iconPack,
      primaryColor: spec.primaryColor,
      accentColor: spec.accentColor,
      size: size,
    );
  }
}

/// Klasik Zumrut + Solar Rally Pro + 9 yeni badminton arayuz yerlesimini yoneten ana kabuk.
/// Hicbir arayuzun uzerinde tema / arayuz ismi yazmaz.
class UiTemplateBodyShell extends StatelessWidget {
  final UiTemplateSpec spec;
  final bool isWide;
  final int navIndex;
  final List<String> navLabels;
  final ValueChanged<int> onSelectNav;
  final Widget content;
  final Widget developerBadge;

  const UiTemplateBodyShell({
    super.key,
    required this.spec,
    required this.isWide,
    required this.navIndex,
    required this.navLabels,
    required this.onSelectNav,
    required this.content,
    required this.developerBadge,
  });

  @override
  Widget build(BuildContext context) {
    if (!isWide) {
      return Container(
        color: spec.id == 'classic' ? null : spec.canvasBg,
        child: ClipRect(child: content),
      );
    }

    switch (spec.layout) {
      case UiNavLayout.classicRail:
        return _buildClassicRail();
      case UiNavLayout.solarCapsuleDock:
        return _buildSolarCapsuleDockLayout();
      case UiNavLayout.courtRibbonTop:
        return _buildCourtRibbonTopLayout();
      case UiNavLayout.arenaBroadcastLeft:
        return _buildArenaBroadcastLeftLayout();
      case UiNavLayout.floatingDockBottom:
        return _buildFloatingDockBottomLayout();
      case UiNavLayout.rightCommandDock:
        return _buildRightCommandDockLayout();
      case UiNavLayout.podiumRightSidebar:
        return _buildPodiumRightSidebarLayout();
      case UiNavLayout.topFloatingPills:
        return _buildTopFloatingPillsLayout();
      case UiNavLayout.leftIconPillRail:
        return _buildLeftIconPillRailLayout();
      case UiNavLayout.bottomFullAthleticBar:
        return _buildBottomFullAthleticBarLayout();
      case UiNavLayout.leftFramedGlassDock:
        return _buildLeftFramedGlassDockLayout();
    }
  }

  // ---------------------------------------------------------------------------
  // 0) KLASIK ZUMRUT — Standart Sol NavigationRail (Degistirilmedi)
  // ---------------------------------------------------------------------------
  Widget _buildClassicRail() {
    return Row(
      children: [
        LayoutBuilder(
          builder: (railCtx, railConstraints) {
            final showDeveloperFooter =
                MediaQuery.of(railCtx).size.height >= 640 &&
                railConstraints.maxHeight >= 560;
            final compactRail = railConstraints.maxHeight < 480;
            final double railIconSize = compactRail ? 24 : 30;
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: railConstraints.maxHeight),
                child: IntrinsicHeight(
                  child: NavigationRail(
                    selectedIndex: navIndex,
                    onDestinationSelected: onSelectNav,
                    labelType: NavigationRailLabelType.all,
                    destinations: [
                      for (int i = 0; i < navLabels.length; i++)
                        NavigationRailDestination(
                          icon: RealisticNavIcon(index: i, selected: false, size: railIconSize),
                          selectedIcon: RealisticNavIcon(index: i, selected: true, size: railIconSize),
                          label: Text(
                            navLabels[i],
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    trailing: showDeveloperFooter
                        ? Expanded(
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 12, left: 6, right: 6),
                                child: developerBadge,
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
              ),
            );
          },
        ),
        Container(width: 1, color: StudioPalette.lightBorder),
        Expanded(child: ClipRect(child: content)),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 1) SOLAR RALLY PRO — Solda Asimetrik Spor Kapsul Dock (Korunan tasarim)
  // ---------------------------------------------------------------------------
  Widget _buildSolarCapsuleDockLayout() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [spec.canvasBg, spec.canvasBgEnd],
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 112,
            margin: const EdgeInsets.fromLTRB(14, 14, 0, 14),
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(28),
                topRight: Radius.circular(10),
                bottomLeft: Radius.circular(10),
                bottomRight: Radius.circular(28),
              ),
              border: Border.all(color: spec.borderColor, width: 1.4),
              boxShadow: [
                BoxShadow(
                  color: spec.primaryColor.withOpacity(0.10),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              children: [
                Expanded(
                  child: ListView.separated(
                    itemCount: navLabels.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final selected = i == navIndex;
                      return InkWell(
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(6),
                          bottomLeft: Radius.circular(6),
                          bottomRight: Radius.circular(20),
                        ),
                        onTap: () => onSelectNav(i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
                          decoration: BoxDecoration(
                            gradient: selected
                                ? LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [spec.primaryColor, spec.accentColor],
                                  )
                                : null,
                            color: selected ? null : spec.subPanelColor,
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(20),
                              topRight: Radius.circular(6),
                              bottomLeft: Radius.circular(6),
                              bottomRight: Radius.circular(20),
                            ),
                            border: Border.all(
                              color: selected ? Colors.white.withOpacity(0.65) : spec.borderColor,
                            ),
                            boxShadow: selected
                                ? [
                                    BoxShadow(
                                      color: spec.accentColor.withOpacity(0.28),
                                      blurRadius: 10,
                                      offset: const Offset(0, 3),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ThemeNavIcon(
                                index: i,
                                selected: selected,
                                pack: spec.iconPack,
                                primaryColor: spec.primaryColor,
                                accentColor: spec.accentColor,
                                size: 30,
                              ),
                              const SizedBox(height: 5),
                              Text(
                                navLabels[i],
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                                  color: selected ? Colors.white : spec.textPrimaryColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                FittedBox(fit: BoxFit.scaleDown, child: developerBadge),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: ClipRect(child: content),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 2) EMERALD GRAND COURT — Ustte Tam Genislikte Pahli Kort Seridi Menu
  // ---------------------------------------------------------------------------
  Widget _buildCourtRibbonTopLayout() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [spec.canvasBg, spec.canvasBgEnd],
        ),
      ),
      child: Column(
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: ShapeDecoration(
              color: Colors.white,
              shape: BeveledRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: spec.primaryColor.withOpacity(0.35), width: 1.3),
              ),
              shadows: [
                BoxShadow(
                  color: spec.primaryColor.withOpacity(0.10),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (int i = 0; i < navLabels.length; i++) ...[
                          if (i > 0) const SizedBox(width: 8),
                          InkWell(
                            onTap: () => onSelectNav(i),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 165),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                              decoration: ShapeDecoration(
                                gradient: i == navIndex
                                    ? LinearGradient(
                                        colors: [spec.primaryColor, const Color(0xFF059669)],
                                      )
                                    : null,
                                color: i == navIndex ? null : spec.subPanelColor,
                                shape: BeveledRectangleBorder(
                                  borderRadius: BorderRadius.circular(9),
                                  side: BorderSide(
                                    color: i == navIndex ? spec.accentColor : spec.borderColor,
                                    width: i == navIndex ? 1.5 : 1.0,
                                  ),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ThemeNavIcon(
                                    index: i,
                                    selected: i == navIndex,
                                    pack: spec.iconPack,
                                    primaryColor: spec.primaryColor,
                                    accentColor: spec.accentColor,
                                    size: 25,
                                  ),
                                  const SizedBox(width: 9),
                                  Text(
                                    navLabels[i],
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: i == navIndex ? FontWeight.w800 : FontWeight.w600,
                                      color: i == navIndex ? Colors.white : spec.textPrimaryColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  height: 44,
                  child: FittedBox(fit: BoxFit.scaleDown, child: developerBadge),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
              child: ClipRect(child: content),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 3) CRIMSON SMASH ARENA — Solda Genis Stadyum Yayin Paneli
  // ---------------------------------------------------------------------------
  Widget _buildArenaBroadcastLeftLayout() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [spec.canvasBg, spec.canvasBgEnd],
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 196,
            margin: const EdgeInsets.fromLTRB(12, 12, 0, 12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF1F1629), Color(0xFF3B1220), Color(0xFF1A1423)],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: spec.accentColor.withOpacity(0.75), width: 1.6),
              boxShadow: [
                BoxShadow(
                  color: spec.primaryColor.withOpacity(0.18),
                  blurRadius: 18,
                  offset: const Offset(2, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(10, 14, 10, 10),
                    itemCount: navLabels.length,
                    itemBuilder: (_, i) {
                      final selected = i == navIndex;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => onSelectNav(i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                            decoration: BoxDecoration(
                              gradient: selected
                                  ? LinearGradient(
                                      colors: [spec.primaryColor, const Color(0xFFB91C1C)],
                                    )
                                  : null,
                              color: selected ? null : Colors.white.withOpacity(0.06),
                              borderRadius: BorderRadius.circular(10),
                              border: Border(
                                left: BorderSide(
                                  color: selected ? spec.accentColor : Colors.transparent,
                                  width: 4,
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                ThemeNavIcon(
                                  index: i,
                                  selected: selected,
                                  pack: spec.iconPack,
                                  primaryColor: spec.primaryColor,
                                  accentColor: spec.accentColor,
                                  size: 28,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    navLabels[i],
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                                      color: selected ? Colors.white : const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                ),
                                if (selected)
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    size: 18,
                                    color: spec.accentColor,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 4, 10, 12),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.95),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: spec.accentColor.withOpacity(0.7)),
                    ),
                    child: FittedBox(fit: BoxFit.scaleDown, child: developerBadge),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: ClipRect(child: content),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 4) AZURE FEATHER DRIFT — Altta Ortali Yuzen Bulut/Ada Menusu
  // ---------------------------------------------------------------------------
  Widget _buildFloatingDockBottomLayout() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [spec.canvasBg, spec.canvasBgEnd],
        ),
      ),
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.80),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: spec.borderColor, width: 1.25),
                  boxShadow: [
                    BoxShadow(
                      color: spec.primaryColor.withOpacity(0.08),
                      blurRadius: 20,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: content,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.96),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: spec.primaryColor.withOpacity(0.35), width: 1.4),
                      boxShadow: [
                        BoxShadow(
                          color: spec.primaryColor.withOpacity(0.14),
                          blurRadius: 22,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (int i = 0; i < navLabels.length; i++) ...[
                            if (i > 0) const SizedBox(width: 6),
                            InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: () => onSelectNav(i),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 190),
                                padding: EdgeInsets.symmetric(
                                  horizontal: i == navIndex ? 16 : 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  gradient: i == navIndex
                                      ? LinearGradient(colors: [spec.primaryColor, spec.accentColor])
                                      : null,
                                  color: i == navIndex ? null : spec.subPanelColor,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: i == navIndex ? Colors.white : spec.borderColor,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    ThemeNavIcon(
                                      index: i,
                                      selected: i == navIndex,
                                      pack: spec.iconPack,
                                      primaryColor: spec.primaryColor,
                                      accentColor: spec.accentColor,
                                      size: 26,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      navLabels[i],
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: i == navIndex ? FontWeight.w800 : FontWeight.w600,
                                        color: i == navIndex ? Colors.white : spec.textPrimaryColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  height: 48,
                  child: FittedBox(fit: BoxFit.scaleDown, child: developerBadge),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 5) VIOLET ACE STUDIO — Sag Tarafta Ters Asimetrik Dikey Komuta Dock'u
  // ---------------------------------------------------------------------------
  Widget _buildRightCommandDockLayout() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [spec.canvasBg, spec.canvasBgEnd],
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: ClipRect(child: content),
            ),
          ),
          Container(
            width: 116,
            margin: const EdgeInsets.fromLTRB(0, 14, 14, 14),
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(10),
                topRight: Radius.circular(28),
                bottomLeft: Radius.circular(28),
                bottomRight: Radius.circular(10),
              ),
              border: Border.all(color: spec.borderColor, width: 1.4),
              boxShadow: [
                BoxShadow(
                  color: spec.primaryColor.withOpacity(0.12),
                  blurRadius: 20,
                  offset: const Offset(-4, 6),
                ),
              ],
            ),
            child: Column(
              children: [
                Expanded(
                  child: ListView.separated(
                    itemCount: navLabels.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final selected = i == navIndex;
                      return InkWell(
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(6),
                          topRight: Radius.circular(20),
                          bottomLeft: Radius.circular(20),
                          bottomRight: Radius.circular(6),
                        ),
                        onTap: () => onSelectNav(i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 165),
                          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
                          decoration: BoxDecoration(
                            gradient: selected
                                ? LinearGradient(
                                    begin: Alignment.topRight,
                                    end: Alignment.bottomLeft,
                                    colors: [spec.primaryColor, spec.accentColor],
                                  )
                                : null,
                            color: selected ? null : spec.subPanelColor,
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(6),
                              topRight: Radius.circular(20),
                              bottomLeft: Radius.circular(20),
                              bottomRight: Radius.circular(6),
                            ),
                            border: Border.all(
                              color: selected ? Colors.white.withOpacity(0.7) : spec.borderColor,
                            ),
                            boxShadow: selected
                                ? [
                                    BoxShadow(
                                      color: spec.primaryColor.withOpacity(0.24),
                                      blurRadius: 10,
                                      offset: const Offset(0, 3),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ThemeNavIcon(
                                index: i,
                                selected: selected,
                                pack: spec.iconPack,
                                primaryColor: spec.primaryColor,
                                accentColor: spec.accentColor,
                                size: 30,
                              ),
                              const SizedBox(height: 5),
                              Text(
                                navLabels[i],
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                                  color: selected ? Colors.white : spec.textPrimaryColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                FittedBox(fit: BoxFit.scaleDown, child: developerBadge),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 6) GOLDEN PODIUM CUP — Sag Tarafta Genis Altin Kenarlikli Sampiyonluk Paneli
  // ---------------------------------------------------------------------------
  Widget _buildPodiumRightSidebarLayout() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [spec.canvasBg, spec.canvasBgEnd],
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: ClipRect(child: content),
            ),
          ),
          Container(
            width: 196,
            margin: const EdgeInsets.fromLTRB(0, 12, 12, 12),
            padding: const EdgeInsets.fromLTRB(10, 14, 10, 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: spec.primaryColor.withOpacity(0.45), width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: spec.primaryColor.withOpacity(0.11),
                  blurRadius: 20,
                  offset: const Offset(-4, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ListView.builder(
                    itemCount: navLabels.length,
                    itemBuilder: (_, i) {
                      final selected = i == navIndex;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => onSelectNav(i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                            decoration: BoxDecoration(
                              gradient: selected
                                  ? LinearGradient(
                                      colors: [spec.accentColor, spec.primaryColor],
                                    )
                                  : null,
                              color: selected ? null : spec.subPanelColor,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: selected ? const Color(0xFFF59E0B) : spec.borderColor,
                                width: selected ? 1.5 : 1.0,
                              ),
                            ),
                            child: Row(
                              children: [
                                ThemeNavIcon(
                                  index: i,
                                  selected: selected,
                                  pack: spec.iconPack,
                                  primaryColor: spec.primaryColor,
                                  accentColor: spec.accentColor,
                                  size: 28,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    navLabels[i],
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                                      color: selected ? Colors.white : spec.textPrimaryColor,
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
                const SizedBox(height: 6),
                FittedBox(fit: BoxFit.scaleDown, child: developerBadge),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 7) MINT DROP SHOT — Ustte Ortali Yuzen Hap Sekme Adasi
  // ---------------------------------------------------------------------------
  Widget _buildTopFloatingPillsLayout() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [spec.canvasBg, spec.canvasBgEnd],
        ),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: spec.borderColor, width: 1.4),
                      boxShadow: [
                        BoxShadow(
                          color: spec.primaryColor.withOpacity(0.11),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (int i = 0; i < navLabels.length; i++) ...[
                            if (i > 0) const SizedBox(width: 6),
                            InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: () => onSelectNav(i),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 175),
                                padding: EdgeInsets.symmetric(
                                  horizontal: i == navIndex ? 16 : 12,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  gradient: i == navIndex
                                      ? LinearGradient(colors: [spec.primaryColor, spec.accentColor])
                                      : null,
                                  color: i == navIndex ? null : spec.subPanelColor,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: i == navIndex ? Colors.white : spec.borderColor,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    ThemeNavIcon(
                                      index: i,
                                      selected: i == navIndex,
                                      pack: spec.iconPack,
                                      primaryColor: spec.primaryColor,
                                      accentColor: spec.accentColor,
                                      size: 25,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      navLabels[i],
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: i == navIndex ? FontWeight.w800 : FontWeight.w600,
                                        color: i == navIndex ? Colors.white : spec.textPrimaryColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  height: 44,
                  child: FittedBox(fit: BoxFit.scaleDown, child: developerBadge),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
              child: ClipRect(child: content),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 8) INDIGO TEMPO DRIVE — Solda Ince Yuzen Moduler Serit (Tempo Cizgili)
  // ---------------------------------------------------------------------------
  Widget _buildLeftIconPillRailLayout() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [spec.canvasBg, spec.canvasBgEnd],
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 98,
            margin: const EdgeInsets.fromLTRB(12, 14, 0, 14),
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
            decoration: ShapeDecoration(
              color: spec.sidebarBg,
              shape: ContinuousRectangleBorder(
                borderRadius: BorderRadius.circular(36),
                side: BorderSide(color: spec.borderColor, width: 1.4),
              ),
              shadows: [
                BoxShadow(
                  color: spec.primaryColor.withOpacity(0.11),
                  blurRadius: 18,
                  offset: const Offset(2, 6),
                ),
              ],
            ),
            child: Column(
              children: [
                Expanded(
                  child: ListView.separated(
                    itemCount: navLabels.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final selected = i == navIndex;
                      return InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => onSelectNav(i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                          decoration: ShapeDecoration(
                            color: selected ? spec.primaryColor : Colors.transparent,
                            shape: ContinuousRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                              side: BorderSide(
                                color: selected ? spec.accentColor : Colors.transparent,
                                width: 1.5,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                width: 3.5,
                                height: selected ? 26 : 0,
                                decoration: BoxDecoration(
                                  color: spec.accentColor,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                              Expanded(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    ThemeNavIcon(
                                      index: i,
                                      selected: selected,
                                      pack: spec.iconPack,
                                      primaryColor: spec.primaryColor,
                                      accentColor: spec.accentColor,
                                      size: 28,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      navLabels[i],
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                                        color: selected ? Colors.white : spec.textPrimaryColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                FittedBox(fit: BoxFit.scaleDown, child: developerBadge),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: ClipRect(child: content),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 9) CORAL NET BREEZE — Altta Tam Genislikte Atletik Skor Seridi
  // ---------------------------------------------------------------------------
  Widget _buildBottomFullAthleticBarLayout() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [spec.canvasBg, spec.canvasBgEnd],
        ),
      ),
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              child: ClipRect(child: content),
            ),
          ),
          Container(
            margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(22),
                topRight: Radius.circular(22),
                bottomRight: Radius.circular(22),
                bottomLeft: Radius.circular(6),
              ),
              border: Border.all(color: spec.borderColor, width: 1.4),
              boxShadow: [
                BoxShadow(
                  color: spec.primaryColor.withOpacity(0.12),
                  blurRadius: 18,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (int i = 0; i < navLabels.length; i++) ...[
                          if (i > 0) const SizedBox(width: 8),
                          InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => onSelectNav(i),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 165),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                              decoration: BoxDecoration(
                                gradient: i == navIndex
                                    ? LinearGradient(
                                        colors: [spec.primaryColor, spec.accentColor],
                                      )
                                    : null,
                                color: i == navIndex ? null : spec.subPanelColor,
                                borderRadius: const BorderRadius.only(
                                  topLeft: Radius.circular(18),
                                  topRight: Radius.circular(18),
                                  bottomRight: Radius.circular(18),
                                  bottomLeft: Radius.circular(4),
                                ),
                                border: Border.all(
                                  color: i == navIndex ? Colors.white : spec.borderColor,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ThemeNavIcon(
                                    index: i,
                                    selected: i == navIndex,
                                    pack: spec.iconPack,
                                    primaryColor: spec.primaryColor,
                                    accentColor: spec.accentColor,
                                    size: 26,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    navLabels[i],
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: i == navIndex ? FontWeight.w800 : FontWeight.w600,
                                      color: i == navIndex ? Colors.white : spec.textPrimaryColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  height: 44,
                  child: FittedBox(fit: BoxFit.scaleDown, child: developerBadge),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 10) ALPINE ICE PRECISION — Solda Buzlu Cerceveli Kart Menusu
  // ---------------------------------------------------------------------------
  Widget _buildLeftFramedGlassDockLayout() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [spec.canvasBg, spec.canvasBgEnd],
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 164,
            margin: const EdgeInsets.fromLTRB(12, 12, 0, 12),
            padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
            decoration: ShapeDecoration(
              color: Colors.white.withOpacity(0.92),
              shape: BeveledRectangleBorder(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(6),
                  topRight: Radius.circular(18),
                  bottomLeft: Radius.circular(18),
                  bottomRight: Radius.circular(6),
                ),
                side: BorderSide(color: spec.accentColor.withOpacity(0.38), width: 1.5),
              ),
              shadows: [
                BoxShadow(
                  color: spec.accentColor.withOpacity(0.10),
                  blurRadius: 18,
                  offset: const Offset(2, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ListView.separated(
                    itemCount: navLabels.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final selected = i == navIndex;
                      return InkWell(
                        onTap: () => onSelectNav(i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                          decoration: ShapeDecoration(
                            gradient: selected
                                ? LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [spec.primaryColor, spec.accentColor],
                                  )
                                : null,
                            color: selected ? null : spec.subPanelColor,
                            shape: BeveledRectangleBorder(
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(4),
                                topRight: Radius.circular(12),
                                bottomLeft: Radius.circular(12),
                                bottomRight: Radius.circular(4),
                              ),
                              side: BorderSide(
                                color: selected ? Colors.white.withOpacity(0.75) : spec.borderColor,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              ThemeNavIcon(
                                index: i,
                                selected: selected,
                                pack: spec.iconPack,
                                primaryColor: spec.primaryColor,
                                accentColor: spec.accentColor,
                                size: 26,
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  navLabels[i],
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                                    color: selected ? Colors.white : spec.textPrimaryColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                FittedBox(fit: BoxFit.scaleDown, child: developerBadge),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: ClipRect(child: content),
            ),
          ),
        ],
      ),
    );
  }
}

/// 11 Arayuz ve Tema Secici (Klasik Zumrut + Solar Rally Pro + 9 Yeni Badminton Arayuzu).
Future<void> showUiTemplatePickerDialog(
  BuildContext context, {
  required String currentTemplateId,
  required ValueChanged<String> onSelect,
}) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) {
      final activeSpec = AppUiTemplates.byId(currentTemplateId);
      final isCustom = activeSpec.id != 'classic';
      final cs = Theme.of(ctx).colorScheme;
      return StudioDialogFrame(
        icon: Icons.auto_awesome_mosaic_rounded,
        title: 'Arayüz ve Tema Stüdyosu',
        subtitle: 'Klasik Zümrüt + 10 birbirinden farklı modern badminton tasarımı',
        maxWidth: 720,
        body: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < AppUiTemplates.all.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                Builder(
                  builder: (itemCtx) {
                    final spec = AppUiTemplates.all[i];
                    final isSelected = spec.id == currentTemplateId;
                    final accent = spec.primaryColor;
                    return Material(
                      color: isSelected
                          ? accent.withOpacity(0.12)
                          : (isCustom ? activeSpec.subPanelColor : Colors.white),
                      shape: AppUiTemplates.cardShapeFor(
                        spec,
                        borderOverride: isSelected
                            ? accent
                            : (isCustom ? activeSpec.borderColor : StudioPalette.lightBorder),
                        widthOverride: isSelected ? 2.0 : 1.15,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () {
                          onSelect(spec.id);
                          Navigator.pop(ctx);
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              Container(
                                width: 54,
                                height: 54,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: spec.headerGradient,
                                  ),
                                  border: Border.all(color: accent.withOpacity(0.6)),
                                ),
                                alignment: Alignment.center,
                                child: ThemeNavIcon(
                                  index: 2,
                                  selected: true,
                                  pack: spec.iconPack,
                                  primaryColor: spec.primaryColor,
                                  accentColor: spec.accentColor,
                                  size: 32,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            spec.name,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 14,
                                              color: isCustom ? activeSpec.textPrimaryColor : null,
                                            ),
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: accent,
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            spec.badge,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      spec.subtitle,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: isCustom
                                            ? activeSpec.textMutedColor
                                            : Theme.of(itemCtx).textTheme.bodySmall?.color,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: accent.withOpacity(0.12),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              spec.layoutLabel,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                                color: accent,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        for (int k = 0; k < 5; k++) ...[
                                          if (k > 0) const SizedBox(width: 4),
                                          ThemeNavIcon(
                                            index: k,
                                            selected: k == 2,
                                            pack: spec.iconPack,
                                            primaryColor: spec.primaryColor,
                                            accentColor: spec.accentColor,
                                            size: 18,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              if (isSelected)
                                Icon(Icons.check_circle_rounded, color: accent, size: 24)
                              else
                                Icon(
                                  Icons.radio_button_unchecked_rounded,
                                  color: isCustom
                                      ? activeSpec.textMutedColor.withOpacity(0.5)
                                      : cs.outline,
                                  size: 20,
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Kapat'),
          ),
        ],
      );
    },
  );
}
