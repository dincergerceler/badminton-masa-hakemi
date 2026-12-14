import 'package:flutter/material.dart';
import '../../core/badminton_core.dart';
import '../../core/pdf_service.dart';
import '../../core/school_sports_mode.dart';
import '../theme_cinematic_kit.dart';
import '../ui_template_shell.dart';

class StandingsTab extends StatelessWidget {
  final Tournament tournament;
  final TournamentMode mode;

  const StandingsTab({
    super.key,
    required this.tournament,
    this.mode = TournamentMode.ilBirinciligi,
  });

  Widget _buildRealisticTrophy() {
    return SizedBox(
      width: 24,
      height: 26,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Sol kulp
          Positioned(
            left: 1,
            top: 4,
            child: Container(
              width: 6,
              height: 10,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: const Color(0xFFB7791F), width: 1.8),
              ),
            ),
          ),
          // Sag kulp
          Positioned(
            right: 1,
            top: 4,
            child: Container(
              width: 6,
              height: 10,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: const Color(0xFFB7791F), width: 1.8),
              ),
            ),
          ),
          // Kaide / taban
          Positioned(
            bottom: 0,
            child: Container(
              width: 14,
              height: 4,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(1.5),
                gradient: const LinearGradient(
                  colors: [Color(0xFF5D3A00), Color(0xFF975A16), Color(0xFF5D3A00)],
                ),
              ),
            ),
          ),
          // Govde / sap
          Positioned(
            bottom: 3,
            child: Container(
              width: 5,
              height: 5,
              color: const Color(0xFFD69E2E),
            ),
          ),
          // Kupa haznesi
          Positioned(
            top: 2,
            child: Container(
              width: 14,
              height: 13,
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(3),
                  bottom: Radius.circular(7),
                ),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFFFFF3B0),
                    Color(0xFFFFC107),
                    Color(0xFFB7791F),
                  ],
                ),
                border: Border.all(color: const Color(0xFF744210), width: 1.1),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.22),
                    blurRadius: 2,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRealisticMedal(int rankIndex, {required bool isSharedThird}) {
    final List<Color> gradientColors;
    final Color rimColor;
    final Color innerBg;
    final Color textColor;
    final String badgeText;

    if (rankIndex == 0) {
      // Gercekci Altin Madalya
      gradientColors = const [
        Color(0xFFFFF3B0),
        Color(0xFFFFC107),
        Color(0xFFD48806),
      ];
      rimColor = const Color(0xFF8C5A00);
      innerBg = const Color(0xFFFFCA28);
      textColor = const Color(0xFF5D3A00);
      badgeText = '1';
    } else if (rankIndex == 1) {
      // Gercekci Gumus Madalya
      gradientColors = const [
        Color(0xFFF4F7F9),
        Color(0xFFCFD8DC),
        Color(0xFF78909C),
      ];
      rimColor = const Color(0xFF455A64);
      innerBg = const Color(0xFFECEFF1);
      textColor = const Color(0xFF263238);
      badgeText = '2';
    } else if (rankIndex == 2 || isSharedThird) {
      // Gercekci Bronz Madalya (3. veya ortak 3.luk acikken 4. sporcu)
      gradientColors = const [
        Color(0xFFF6C699),
        Color(0xFFCD7F32),
        Color(0xFF7E4312),
      ];
      rimColor = const Color(0xFF542B09);
      innerBg = const Color(0xFFD98A3C);
      textColor = const Color(0xFF3E1E04);
      badgeText = '3';
    } else {
      // Tik kapaliyken 4. sporcunun madalyasinda 4 yazar
      gradientColors = const [
        Color(0xFFECEFF1),
        Color(0xFFB0BEC5),
        Color(0xFF607D8B),
      ];
      rimColor = const Color(0xFF37474F);
      innerBg = const Color(0xFFCFD8DC);
      textColor = const Color(0xFF263238);
      badgeText = '4';
    }

    return SizedBox(
      width: 24,
      height: 30,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          // Ust kurdele / baglanti halkasi
          Positioned(
            top: 0,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Transform.rotate(
                  angle: 0.28,
                  child: Container(
                    width: 6,
                    height: 10,
                    decoration: BoxDecoration(
                      color: Colors.red.shade700,
                      borderRadius: BorderRadius.circular(1.5),
                    ),
                  ),
                ),
                Transform.rotate(
                  angle: -0.28,
                  child: Container(
                    width: 6,
                    height: 10,
                    decoration: BoxDecoration(
                      color: Colors.blue.shade800,
                      borderRadius: BorderRadius.circular(1.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Madalya dis diski (metalik gradyan + dis cerceve)
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: gradientColors,
              ),
              border: Border.all(color: rimColor, width: 1.4),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.28),
                  blurRadius: 2.5,
                  offset: const Offset(0, 1.5),
                ),
              ],
            ),
            child: Center(
              child: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: innerBg,
                  border: Border.all(color: rimColor.withOpacity(0.55), width: 0.8),
                ),
                alignment: Alignment.center,
                child: Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                    color: textColor,
                    height: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRankingCard(Tournament t, List<String?> ranking) {
    final spec = AppUiTemplates.active;
    final isCustom = spec.id != 'classic';
    return Card(
      color: isCustom ? spec.softTintBg : Colors.amber.withOpacity(0.14),
      shape: isCustom
          ? AppUiTemplates.cardShapeFor(
              spec,
              borderOverride: spec.softTintBorder,
              widthOverride: 1.4,
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _buildRealisticTrophy(),
                const SizedBox(width: 8),
                Text(
                  t.isLeague ? 'Lig Usulü Derece' : 'Turnuva Dereceleri',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (int i = 0; i < 4; i++)
              if (ranking[i] != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      _buildRealisticMedal(i, isSharedThird: t.sharedThirds && i == 3),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${(t.sharedThirds && (i == 2 || i == 3)) ? '3.' : '${i + 1}.'} ${ranking[i]} — ${t.nameOf(ranking[i])}${t.clubOf(ranking[i]).isNotEmpty ? ' (${t.clubOf(ranking[i])})' : ''}',
                          style: TextStyle(
                            fontWeight: i == 0 ? FontWeight.bold : FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = tournament;
    final spec = AppUiTemplates.active;
    final bool isCustom = spec.id != 'classic';
    final ranking = t.finalRanking();
    final hasRanking = ranking.any((e) => e != null);
    final koMatches = t.fixture.where((m) => m.stage != 'G').toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (isCustom)
          UiThemePageBanner(
            spec: spec,
            icon: Icons.leaderboard_rounded,
            title: t.isDirectKnockout
                ? '${t.directKnockoutStageName} — Eleme Durumu'
                : (t.isLeague ? 'Lig Usulü Puan Durumu' : 'Grup Puan Durumları'),
            subtitle: '${t.category} • Canlı averaj, eleme ağacı ve resmi derece kürsüsü',
            trailing: [
              if (!t.isLeague && koMatches.isNotEmpty)
                FilledButton.icon(
                  onPressed: () => PdfService.previewKnockoutBracket(context, t),
                  icon: const Icon(Icons.account_tree_outlined),
                  label: const Text('Eleme Çizelgesi'),
                ),
              FilledButton.tonalIcon(
                onPressed: () => PdfService.previewStandings(context, t),
                icon: const Icon(Icons.print),
                label: const Text('Önizle / Yazdır'),
              ),
            ],
          )
        else
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                t.isDirectKnockout
                    ? '${t.directKnockoutStageName} — Eleme Durumu'
                    : (t.isLeague ? 'Lig Usulü Puan Durumu' : 'Grup Puan Durumları'),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (!t.isLeague && koMatches.isNotEmpty)
                    FilledButton.icon(
                      onPressed: () => PdfService.previewKnockoutBracket(context, t),
                      icon: const Icon(Icons.account_tree_outlined),
                      label: const Text('Eleme Çizelgesi'),
                    ),
                  FilledButton.tonalIcon(
                    onPressed: () => PdfService.previewStandings(context, t),
                    icon: const Icon(Icons.print),
                    label: const Text('Önizle / Yazdır'),
                  ),
                ],
              ),
            ],
          ),
        const SizedBox(height: 10),
        // Lig Usulunde derece karti ustte gorunur
        if (t.isLeague && hasRanking) _buildRankingCard(t, ranking),
        if (!t.isDirectKnockout)
          _buildGroupsSection(context, t, spec),
        if (!t.isLeague && koMatches.isNotEmpty) ...[
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('ELEMELER', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
              IconButton.filledTonal(
                tooltip: 'Eleme Çizelgesini Önizle / Yazdır',
                onPressed: () => PdfService.previewKnockoutBracket(context, t),
                icon: const Icon(Icons.print_outlined),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final m in koMatches)
            Card(
              child: ListTile(
                leading: Chip(label: Text(kStageNames[m.stage] ?? m.stage)),
                title: Text('${t.displaySide(m.a)}  vs  ${t.displaySide(m.b)}'),
                subtitle: Text('Maç #${m.no} • ${t.resultOf(m.no)?.scoreText(setPoints: t.effectiveSetPoints) ?? 'Bekliyor'}'),
              ),
            ),
        ],
        // Gruplu + Eleme turnuvada derece karti elemelerden sonra en altta gorunur
        if (!t.isLeague && hasRanking) ...[
          const SizedBox(height: 12),
          _buildRankingCard(t, ranking),
        ],
      ],
    );
  }

  String _fmtSigned(int v) => v > 0 ? '+$v' : '$v';

  bool _usesTwoColumnGroups(UiTemplateSpec spec) {
    return spec.id == 'solar_rally' ||
        spec.id == 'azure_feather' ||
        spec.id == 'alpine_ice' ||
        spec.id == 'coral_net';
  }

  bool _usesBroadcastHeaderBand(UiTemplateSpec spec) {
    return spec.id == 'emerald_court' ||
        spec.id == 'crimson_smash' ||
        spec.id == 'violet_ace';
  }

  Widget _buildGroupsSection(BuildContext context, Tournament t, UiTemplateSpec spec) {
    if (t.isLeague || t.groups.length <= 1 || !_usesTwoColumnGroups(spec)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final g in t.groups) _buildGroupCard(context, t, g),
        ],
      );
    }

    return LayoutBuilder(
      builder: (ctx, constraints) {
        if (constraints.maxWidth < 1040) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final g in t.groups) _buildGroupCard(ctx, t, g),
            ],
          );
        }
        final rows = <Widget>[];
        for (int i = 0; i < t.groups.length; i += 2) {
          final left = _buildGroupCard(ctx, t, t.groups[i]);
          final right = (i + 1 < t.groups.length)
              ? _buildGroupCard(ctx, t, t.groups[i + 1])
              : const SizedBox.shrink();
          rows.add(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: left),
                const SizedBox(width: 12),
                Expanded(child: right),
              ],
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rows,
        );
      },
    );
  }

  Widget _buildGroupCard(BuildContext context, Tournament t, String g) {
    final spec = AppUiTemplates.active;
    final isCustom = spec.id != 'classic';
    final isBand = _usesBroadcastHeaderBand(spec);
    final isTeam = mode.isTeamMode || t.category.toUpperCase().contains('TAKIM');
    final res = t.groupTable(
      g,
      teamStoreCategory: isTeam ? mode.storeKey(t.category) : null,
    );
    final topLimit = t.isLeague ? 4 : 2;
    final Color qualTint = isCustom
        ? spec.primaryColor.withOpacity(spec.forceDark ? 0.16 : 0.08)
        : Colors.teal.withOpacity(0.08);
    final Color accentStrip = isCustom ? spec.accentColor : Colors.teal;

    final Widget headerRow = isBand
        ? Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  spec.headerGradient.first,
                  spec.headerGradient.last,
                ],
              ),
              border: Border(
                left: BorderSide(color: spec.accentColor, width: 4),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  t.isLeague ? 'LİG USULÜ SIRALAMA' : '$g GRUBU',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                    color: Colors.white,
                    letterSpacing: 0.4,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: res.done
                        ? spec.accentColor.withOpacity(0.24)
                        : Colors.white.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: res.done
                          ? spec.accentColor
                          : Colors.white.withOpacity(0.32),
                    ),
                  ),
                  child: Text(
                    res.done ? 'Tamamlandı' : 'Devam Ediyor',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          )
        : Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isCustom)
                      Container(
                        width: 4,
                        height: 18,
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                          color: accentStrip,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    Text(
                      t.isLeague ? 'LİG USULÜ SIRALAMA' : '$g GRUBU',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ],
                ),
                Chip(
                  label: Text(res.done ? 'Tamamlandı' : 'Devam Ediyor'),
                  backgroundColor: res.done
                      ? (isCustom
                          ? spec.softTintBg
                          : Colors.teal.withOpacity(0.15))
                      : null,
                ),
              ],
            ),
          );

    return Card(
      clipBehavior: Clip.antiAlias,
      shape: isCustom ? AppUiTemplates.cardShapeFor(spec) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          headerRow,
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: _usesTwoColumnGroups(spec) ? 12 : 16,
                columns: [
                  const DataColumn(label: Text('#')),
                  const DataColumn(label: Text('Kura')),
                  DataColumn(label: Text(isTeam ? 'Takım' : 'Sporcu')),
                  const DataColumn(label: Text('O')),
                  const DataColumn(label: Text('G')),
                  const DataColumn(label: Text('M')),
                  if (isTeam) ...[
                    const DataColumn(label: Text('Alt Maç')),
                    const DataColumn(label: Text('Alt Av.')),
                  ],
                  const DataColumn(label: Text('Set (A-Y)')),
                  const DataColumn(label: Text('Set Av.')),
                  const DataColumn(label: Text('Sayı (A-Y)')),
                  const DataColumn(label: Text('Sayı Av.')),
                  const DataColumn(label: Text('Puan')),
                ],
                rows: res.rows.asMap().entries.map((e) {
                  final rank = e.key + 1;
                  final r = e.value;
                  final qualifies = rank <= topLimit;
                  return DataRow(
                    color: qualifies ? WidgetStatePropertyAll(qualTint) : null,
                    cells: [
                      DataCell(Text('$rank', style: TextStyle(fontWeight: qualifies ? FontWeight.bold : FontWeight.normal))),
                      DataCell(Text(r.kura)),
                      DataCell(Text(r.ad)),
                      DataCell(Text('${r.o}')),
                      DataCell(Text('${r.g}')),
                      DataCell(Text('${r.m}')),
                      if (isTeam) ...[
                        DataCell(Text('${r.subWon}-${r.subLost}')),
                        DataCell(Text(_fmtSigned(r.subAv))),
                      ],
                      DataCell(Text('${r.setsWon}-${r.setsLost}')),
                      DataCell(Text(_fmtSigned(r.av))),
                      DataCell(Text('${r.ptsWon}-${r.ptsLost}')),
                      DataCell(Text(_fmtSigned(r.pa))),
                      DataCell(
                        Text(
                          '${r.puan}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isCustom ? spec.primaryColor : null,
                          ),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
