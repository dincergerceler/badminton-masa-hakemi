import 'package:badminton_masa_hakemi/core/badminton_core.dart';
import 'package:badminton_masa_hakemi/core/pdf_service.dart';
import 'package:badminton_masa_hakemi/core/school_sports_mode.dart';
import 'package:badminton_masa_hakemi/core/smart_draw_engine.dart';
import 'package:badminton_masa_hakemi/core/team_match_model.dart';
import 'package:badminton_masa_hakemi/core/tournament_stats.dart';
import 'package:badminton_masa_hakemi/core/tr_upper_formatter.dart';
import 'package:badminton_masa_hakemi/core/ui_sound_service.dart';
import 'package:badminton_masa_hakemi/main.dart' show IosLandscapeViewportScaler;
import 'package:badminton_masa_hakemi/ui/il_draw_animation_dialog.dart';
import 'package:badminton_masa_hakemi/ui/school_draw_dialog.dart';
import 'package:badminton_masa_hakemi/ui/studio_dialog_frame.dart';
import 'package:badminton_masa_hakemi/ui/team_score_studio_dialog.dart';
import 'package:badminton_masa_hakemi/ui/tabs/info_tab.dart';
import 'package:badminton_masa_hakemi/ui/tabs/players_tab.dart';
import 'package:badminton_masa_hakemi/ui/tabs/standings_tab.dart';
import 'package:badminton_masa_hakemi/ui/theme.dart';
import 'package:badminton_masa_hakemi/ui/theme_cinematic_kit.dart';
import 'package:badminton_masa_hakemi/ui/ui_template_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

void main() {
  testWidgets('StandingsTab renders tournament standings smoke test', (
    WidgetTester tester,
  ) async {
    final tournament = Tournament(
      category: 'TEK ERKEKLER',
      nGroups: 1,
      groupSize: 4,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StandingsTab(tournament: tournament),
        ),
      ),
    );

    expect(find.text('Lig Usulü Puan Durumu'), findsOneWidget);
    expect(find.text('LİG USULÜ SIRALAMA'), findsOneWidget);
  });

  test('Offline NotoSans Turkish PDF fonts load from assets', () async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final regularData = await rootBundle.load('assets/fonts/NotoSans-Regular.ttf');
    final boldData = await rootBundle.load('assets/fonts/NotoSans-Bold.ttf');

    expect(regularData.lengthInBytes, greaterThan(0));
    expect(boldData.lengthInBytes, greaterThan(0));

    final regularFont = pw.Font.ttf(regularData);
    final boldFont = pw.Font.ttf(boldData);

    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: regularFont, bold: boldFont),
    );
    doc.addPage(
      pw.Page(
        build: (_) => pw.Text(
          'TÜRKİYE BADMİNTON FEDERASYONU — Ğğ İı Şş Öö Üü Çç',
          style: pw.TextStyle(font: boldFont),
        ),
      ),
    );
    final pdfBytes = await doc.save();
    expect(pdfBytes.length, greaterThan(0));
  });

  test('TeamMatchStore preserves lineups separately for Group A and Group B match #1', () {
    const cat = 'ERKEK TAKIMI';
    TeamMatchStore.clearCategories([cat]);

    // A Grubu Mac #1 (global m.no = 1, grup ici display matchNo = 1)
    final sheetA = TeamMatchStore.sheetFor(
      category: cat,
      matchNo: 1,
      storageMatchNo: 1,
      groupLabel: 'A',
      codeA: 'A1',
      teamA: 'CELAL SÖNMEZ SPOR LİSESİ',
      codeB: 'A2',
      teamB: 'LATİF DÖRTÇELİK MTAL',
      rosterA: ['ALİ YILMAZ', 'VELİ DEMİR'],
      rosterB: ['CAN KAYA', 'EFE ŞAHİN'],
    );
    final draftA = TeamMatchSheet.fromJson(sheetA.toJson());
    draftA.subMatches[0].playersA = ['ALİ YILMAZ'];
    draftA.subMatches[0].playersB = ['CAN KAYA'];
    TeamMatchStore.saveSheet(cat, 1, draftA);

    // B Grubu Mac #1 (global m.no = 7, grup ici display matchNo = 1)
    final sheetB = TeamMatchStore.sheetFor(
      category: cat,
      matchNo: 1,
      storageMatchNo: 7,
      groupLabel: 'B',
      codeA: 'B1',
      teamA: 'LOKMAN HEKİM MTAL',
      codeB: 'B2',
      teamB: 'GÜRSU MTAL',
      rosterA: ['MEHMET ACAR'],
      rosterB: ['AHMET ÇELİK'],
    );
    final draftB = TeamMatchSheet.fromJson(sheetB.toJson());
    draftB.subMatches[0].playersA = ['MEHMET ACAR'];
    draftB.subMatches[0].playersB = ['AHMET ÇELİK'];
    TeamMatchStore.saveSheet(cat, 7, draftB);

    // Tekrar A Grubu Mac #1 acildiginda sporcular korunmali
    final reloadedA = TeamMatchStore.sheetFor(
      category: cat,
      matchNo: 1,
      storageMatchNo: 1,
      groupLabel: 'A',
      codeA: 'A1',
      teamA: 'CELAL SÖNMEZ SPOR LİSESİ',
      codeB: 'A2',
      teamB: 'LATİF DÖRTÇELİK MTAL',
      rosterA: ['ALİ YILMAZ', 'VELİ DEMİR'],
      rosterB: ['CAN KAYA', 'EFE ŞAHİN'],
    );
    expect(reloadedA.matchNo, 1);
    expect(reloadedA.subMatches[0].playersA, ['ALİ YILMAZ']);
    expect(reloadedA.subMatches[0].playersB, ['CAN KAYA']);

    // Tekrar B Grubu Mac #1 acildiginda sporcular korunmali
    final reloadedB = TeamMatchStore.sheetFor(
      category: cat,
      matchNo: 1,
      storageMatchNo: 7,
      groupLabel: 'B',
      codeA: 'B1',
      teamA: 'LOKMAN HEKİM MTAL',
      codeB: 'B2',
      teamB: 'GÜRSU MTAL',
      rosterA: ['MEHMET ACAR'],
      rosterB: ['AHMET ÇELİK'],
    );
    expect(reloadedB.matchNo, 1);
    expect(reloadedB.subMatches[0].playersA, ['MEHMET ACAR']);
    expect(reloadedB.subMatches[0].playersB, ['AHMET ÇELİK']);
  });

  testWidgets('All 11 UI templates have unique layouts, icon packs, and render cleanly without showing theme names', (
    WidgetTester tester,
  ) async {
    expect(AppUiTemplates.all.length, 11);
    expect(AppTheme.presets.length, 11);
    expect(AppUiTemplates.all.first.id, 'classic');
    expect(AppUiTemplates.all.map((e) => e.layout).toSet().length, 11);
    expect(AppUiTemplates.all.map((e) => e.iconPack).toSet().length, 11);

    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const labels = ['Turnuva', 'Sporcular', 'Maçlar', 'Puan / Eleme', 'Hakemler'];

    for (final spec in AppUiTemplates.all) {
      final theme = AppUiTemplates.applyToTheme(AppTheme.light(), spec);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: UiTemplateBodyShell(
              spec: spec,
              isWide: true,
              navIndex: 2,
              navLabels: labels,
              onSelectNav: (_) {},
              content: const Center(child: Text('İçerik')),
              developerBadge: const Text('DARG'),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('İçerik'), findsOneWidget);
      expect(find.text(spec.name), findsNothing);
      expect(find.text(spec.name.toUpperCase()), findsNothing);
    }
    AppUiTemplates.setActiveId('classic');
  });

  test('SchoolDrawEngine supports auto BAY, manual BAY (e.g. B2), and unique reshuffles', () {
    const slots = ['A1', 'A2', 'A3', 'A4', 'B1', 'B2', 'B3', 'B4'];
    final teams = [
      for (int i = 1; i <= 7; i++) SchoolDrawTeam(schoolName: 'OKUL $i'),
    ];

    // 1) Otomatik BAY (7 takim / 8 slot -> B4)
    final autoBays = SchoolDrawEngine.computeAutoBaySlots(
      groups: const ['A', 'B'],
      groupSize: 4,
      bayCount: 1,
    );
    expect(autoBays, {'B4'});

    // 2) Manuel BAY: kullanici B2'yi BAY secer
    final draw1 = SchoolDrawEngine.generateDraw(
      allSlotCodes: slots,
      teams: teams,
      baySlots: const {'B2'},
    );
    expect(draw1.assignments['B2'], isNull);
    expect(draw1.overflow, isEmpty);
    expect(draw1.assignments.values.whereType<SchoolDrawTeam>().length, 7);

    // 3) Tekrar kura cekildiginde onceki dizilimden kesinlikle farkli olmalı
    final sig1 = SchoolDrawEngine.signatureOf(slots, draw1.assignments);
    final draw2 = SchoolDrawEngine.generateDraw(
      allSlotCodes: slots,
      teams: teams,
      baySlots: const {'B2'},
      previousSignature: sig1,
    );
    final sig2 = SchoolDrawEngine.signatureOf(slots, draw2.assignments);
    expect(draw2.assignments['B2'], isNull);
    expect(sig2, isNot(equals(sig1)));
  });

  test('Dynamic BAY scores (15 vs 21) and Group/Knockout 5-match vs 3-win rules work', () {
    final t = Tournament(
      category: 'ERKEK TAKIMI',
      nGroups: 1,
      groupSize: 4,
    );
    t.players[0].ad = 'OKUL A';
    t.players[1].ad = 'BAY';
    t.players[2].ad = 'OKUL C';
    t.players[3].ad = 'OKUL D';

    // 15 sayi modu -> BAY skoru 15-0, 15-0 olmali
    t.info['okul_set_sayisi'] = '15';
    t.applyAutoByes();
    final byeMatch = t.fixture.firstWhere((m) => m.a.code == 'A1' && m.b.code == 'A2');
    final res15 = t.resultOf(byeMatch.no);
    expect(res15?.bye, isTrue);
    expect(res15?.sets, [[15, 0], [15, 0]]);
    expect(res15?.scoreText(), contains('15-0, 15-0'));

    // 21 sayi moduna gecince BAY skoru 21-0, 21-0 olmali
    t.info['okul_set_sayisi'] = '21';
    t.applyAutoByes();
    final res21 = t.resultOf(byeMatch.no);
    expect(res21?.sets, [[21, 0], [21, 0]]);
    expect(res21?.scoreText(), contains('21-0, 21-0'));

    // Varsayilan Grup kurali: 5 macin tamami (3-0 yetmez, 3-2 / 4-1 / 5-0 kazanir)
    expect(t.teamGroupRequiresAllFive, isTrue);
    expect(t.decideTeamMatchWinner(stage: 'G', winsA: 3, winsB: 0), isNull);
    expect(t.decideTeamMatchWinner(stage: 'G', winsA: 3, winsB: 2), 'A');

    // Grup kurali 3 galibiyet secilirse 3-0 aninda kazanir
    t.info['okul_grup_mac_kurali'] = 'first3';
    expect(t.decideTeamMatchWinner(stage: 'G', winsA: 3, winsB: 0), 'A');

    // Varsayilan Eleme kurali (QF/SF/F): 5 mactan 3'u kazanir
    expect(t.teamKnockoutRequiresAllFive, isFalse);
    expect(t.decideTeamMatchWinner(stage: 'QF', winsA: 3, winsB: 1), 'A');
    expect(t.decideTeamMatchWinner(stage: 'F', winsA: 0, winsB: 3), 'B');

    // Eleme kurali 5 mac tamami secilirse 3-1 yetmez, 4-1 kazanir
    t.info['okul_eleme_mac_kurali'] = 'all5';
    expect(t.decideTeamMatchWinner(stage: 'SF', winsA: 3, winsB: 1), isNull);
    expect(t.decideTeamMatchWinner(stage: 'SF', winsA: 4, winsB: 1), 'A');
  });

  testWidgets('TeamScoreStudioDialog shows all 5 sub-matches without scrolling at 1280x720', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final t = Tournament(category: 'ERKEK TAKIMI', nGroups: 1, groupSize: 4);
    t.info['okul_set_sayisi'] = '15';
    final m = t.fixture.first;
    final sheet = TeamMatchSheet(
      matchNo: 1,
      category: 'ERKEK TAKIMI',
      groupLabel: 'A',
      codeA: 'A1',
      teamA: 'LATİF DÖRTÇELİK MTAL',
      codeB: 'A2',
      teamB: 'TİCARET VE SANAYİ ODASI GÜRSU MTAL',
      rosterA: const ['MURAT ŞEVELET'],
      rosterB: const ['ENSAR ÇOBANOĞLU'],
    );
    sheet.subMatches[0].playersA = ['MURAT ŞEVELET'];
    sheet.subMatches[0].playersB = ['ENSAR ÇOBANOĞLU'];
    for (final sm in sheet.subMatches) {
      sm.sets = [[15, 4], [15, 6]];
    }

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => showTeamScoreStudioDialog(
                  context: ctx,
                  tournament: t,
                  match: m,
                  initialSheet: sheet,
                ),
                child: const Text('Aç'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Aç'));
    await tester.pumpAndSettle();

    // Tum 5 alt mac tek ekranda kaydirma olmadan gorunur olmali
    expect(find.text('1. TEK'), findsOneWidget);
    expect(find.text('2. TEK'), findsOneWidget);
    expect(find.text('3. TEK'), findsOneWidget);
    expect(find.text('1. ÇİFT'), findsOneWidget);
    expect(find.text('2. ÇİFT'), findsOneWidget);
    expect(find.text('KAZANDI'), findsNWidgets(5));
    expect(find.text('KAZANAN'), findsWidgets);
    expect(find.text('2 P'), findsOneWidget);
    expect(find.text('0 P'), findsOneWidget);
    expect(find.text('1 P'), findsNothing);
    expect(find.text('Skorları Kaydet'), findsOneWidget);

    // "Tum Skorlari Temizle" butonuna tiklayinca onay penceresi acilmali
    await tester.tap(find.byTooltip('Tüm Skorları Temizle'));
    await tester.pumpAndSettle();
    expect(find.text('Tüm Skorları Temizle'), findsOneWidget);
    expect(find.text('Vazgeç'), findsOneWidget);
    expect(find.text('Evet, Skorları Temizle'), findsOneWidget);

    // Vazgec denince skorlar korunmali
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(find.text('KAZANDI'), findsNWidgets(5));

    // Onaylaninca tum skorlar temizlenmeli
    await tester.tap(find.byTooltip('Tüm Skorları Temizle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Evet, Skorları Temizle'));
    await tester.pumpAndSettle();
    expect(find.text('KAZANDI'), findsNothing);

    // Her alt macin altinda 15-0 Hukmen Galip butonlari bulunmali ve 15-0 / 15-0 doldurmali
    expect(find.text('Hükmen Galip A1 (15-0)'), findsNWidgets(5));
    expect(find.text('Hükmen Galip A2 (15-0)'), findsNWidgets(5));
    await tester.tap(find.text('Hükmen Galip A1 (15-0)').first);
    await tester.pumpAndSettle();
    expect(find.text('Hükmen (2-0)'), findsOneWidget);
    expect(find.text('KAZANDI'), findsOneWidget);
  });

  testWidgets('StudioDialogFrame renders cleanly in both modal and fullViewport modes', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(
          body: StudioDialogFrame(
            icon: Icons.emoji_events_rounded,
            title: 'Test Stüdyo Penceresi',
            subtitle: 'Broadcast Studio Alt Başlık',
            body: Center(child: Text('İçerik Gövdesi')),
            actions: [Text('Kaydet')],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Test Stüdyo Penceresi'), findsOneWidget);
    expect(find.text('İçerik Gövdesi'), findsOneWidget);
  });

  test('Direct Elimination modes (R16, QF, SF, F) build fixtures, auto-BAY, and persist JSON', () {
    // 1) Direkt Son 16
    final t = Tournament(category: 'TEK ERKEKLER', sharedThirds: false);
    t.setDirectKnockout('R16');
    expect(t.isDirectKnockout, isTrue);
    expect(t.isLeague, isFalse);
    expect(t.directKnockoutStage, 'R16');
    expect(t.players.length, 16);
    expect(t.fixture.where((m) => m.stage == 'G'), isEmpty);
    expect(t.fixture.where((m) => m.stage == 'R16').length, 8);
    expect(t.fixture.where((m) => m.stage == 'QF').length, 4);
    expect(t.fixture.where((m) => m.stage == 'SF').length, 2);
    expect(t.fixture.where((m) => m.stage == 'F').length, 1);
    expect(t.fixture.where((m) => m.stage == 'B34').length, 1);

    // 2) Direkt Ceyrek Final + Otomatik BAY + JSON round-trip
    t.setDirectKnockout('QF', newSharedThirds: true);
    expect(t.players.length, 8);
    expect(t.fixture.where((m) => m.stage == 'QF').length, 4);
    expect(t.fixture.where((m) => m.stage == 'B34'), isEmpty);

    t.players[0].ad = 'SPORCU 1';
    t.players[1].ad = 'BAY';
    t.applyAutoByes();
    final qf1 = t.fixture.firstWhere((m) => m.stage == 'QF');
    expect(t.resultOf(qf1.no)?.bye, isTrue);
    expect(t.resultOf(qf1.no)?.winner, 'A');

    final reloaded = Tournament.fromJson(t.toJson());
    expect(reloaded.isDirectKnockout, isTrue);
    expect(reloaded.directKnockoutStage, 'QF');
    expect(reloaded.players.length, 8);
    expect(reloaded.fixture.where((m) => m.stage == 'QF').length, 4);

    // 3) Direkt Yari Final (4 slot) ve Direkt Final (2 slot)
    t.setDirectKnockout('SF');
    expect(t.players.length, 4);
    expect(t.fixture.where((m) => m.stage == 'SF').length, 2);
    expect(t.fixture.where((m) => m.stage == 'F').length, 1);

    t.setDirectKnockout('F');
    expect(t.players.length, 2);
    expect(t.fixture.length, 1);
    expect(t.fixture.first.stage, 'F');

    // 4) Direkt Eleme icin dengeli BAY slotlari (cift slotlar)
    final directBays = SchoolDrawEngine.computeAutoBaySlots(
      groups: const ['E'],
      groupSize: 8,
      bayCount: 2,
    );
    expect(directBays, {'E8', 'E6'});
  });

  test('Official match sheet headers format Group, R16, QF, SF, B34, Final & Team sub-matches', () {
    final tGroup = Tournament(category: 'ERKEK TAKIMI', nGroups: 2, groupSize: 4);
    final mA1 = tGroup.fixture.firstWhere((m) => m.stage == 'G' && m.grup == 'A');
    expect(
      PdfService.buildMatchSheetHeaderLabel(tGroup, mA1, subSlot: '1. TEK'),
      'A GRUBU • 1.MAÇ 1.TEK MAÇI',
    );
    expect(
      PdfService.buildMatchSheetHeaderLabel(tGroup, mA1, subSlot: '2. ÇİFT'),
      'A GRUBU • 1.MAÇ 2.ÇİFT MAÇI',
    );

    final tKo = Tournament(category: 'TEK ERKEKLER', sharedThirds: false);
    tKo.setDirectKnockout('R16');
    final r16m1 = tKo.fixture.firstWhere((m) => m.stage == 'R16');
    final qfm1 = tKo.fixture.firstWhere((m) => m.stage == 'QF');
    final sfm1 = tKo.fixture.firstWhere((m) => m.stage == 'SF');
    final b34m = tKo.fixture.firstWhere((m) => m.stage == 'B34');
    final finm = tKo.fixture.firstWhere((m) => m.stage == 'F');

    expect(PdfService.buildMatchSheetHeaderLabel(tKo, r16m1), 'SON 16 • 1.MAÇ');
    expect(PdfService.buildMatchSheetHeaderLabel(tKo, qfm1), 'ÇEYREK FİNAL • 1.MAÇ');
    expect(
      PdfService.buildMatchSheetHeaderLabel(tKo, qfm1, subSlot: '1. TEK'),
      'ÇEYREK FİNAL • 1.MAÇ 1.TEK MAÇI',
    );
    expect(PdfService.buildMatchSheetHeaderLabel(tKo, sfm1), 'YARI FİNAL • 1.MAÇ');
    expect(PdfService.buildMatchSheetHeaderLabel(tKo, b34m), '3.-4. MAÇI');
    expect(PdfService.buildMatchSheetHeaderLabel(tKo, finm), 'FİNAL MAÇI');
    expect(
      PdfService.buildMatchSheetHeaderLabel(tKo, finm, subSlot: '1. TEK'),
      'FİNAL • 1.TEK MAÇI',
    );
  });

  test('Grouped match fixture list PDF builds cleanly for multi-group tournaments', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final t = Tournament(category: 'ERKEK TAKIMI', nGroups: 2, groupSize: 4);
    t.info['ad'] = 'OKUL SPORLARI BADMİNTON';
    t.players[0].ad = 'CELAL SÖNMEZ SPOR LİSESİ';
    t.players[1].ad = 'LOKMAN HEKİM MTAL';
    t.players[4].ad = 'TOPHANE MTAL';
    t.players[5].ad = 'GÜRSU ANADOLU LİSESİ';
    t.applyAutoByes();

    final pdfBytes = await PdfService.buildGroupedMatchFixtureListBytes(t);
    expect(pdfBytes.length, greaterThan(1000));
  });

  testWidgets('Il animated draw studio preserves same-club & seed rules and completes cleanly', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final t = Tournament(category: 'TEK ERKEKLER', nGroups: 4, groupSize: 4);
    final pool = [
      {'ad': 'ALİ YILMAZ', 'kulup': 'BURSA', 'antrenor': ''},
      {'ad': 'VELİ KAYA', 'kulup': 'BURSA', 'antrenor': ''},
      {'ad': 'CAN DEMİR', 'kulup': 'İSTANBUL', 'antrenor': ''},
      {'ad': 'EFE ŞAHİN', 'kulup': 'ANKARA', 'antrenor': ''},
    ];

    IlDrawProposal? accepted;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () async {
                  accepted = await showIlAnimatedDrawDialog(
                    context: ctx,
                    tournament: t,
                    generateProposal: ({String? previousSignature}) {
                      final probe = Tournament.fromJson(t.toJson());
                      final conflicts = probe.drawRemainingPlayers(
                        pool,
                        avoidSameClub: true,
                      );
                      return IlDrawProposal(
                        players: probe.players,
                        conflicts: conflicts,
                        regulationApplied: false,
                        signature: IlDrawProposal.signatureOf(probe.players),
                      );
                    },
                    seedAssignments: const {'ALİ YILMAZ||BURSA': 1},
                    avoidSameClub: true,
                    keepExisting: false,
                    useRegulationByes: false,
                  );
                },
                child: const Text('Kura Başlat'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Kura Başlat'));
    await tester.pump();
    expect(find.text('Aynı Kulüp Ayrımı Aktif'), findsOneWidget);

    // Yavaslatilmis animasyonun tamamlanmasi icin zamani ilerlet
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();

    expect(find.text('Kurayı Onayla ve Uygula'), findsOneWidget);
    expect(find.text('Tekrar Kura Çek'), findsOneWidget);
    await tester.tap(find.text('Kurayı Onayla ve Uygula'));
    await tester.pumpAndSettle();

    expect(accepted, isNotNull);
    expect(accepted!.conflicts, 0);
  });

  test('UiSoundService synthesizes valid PCM16 WAV chimes for all 11 themes and supports mute', () {
    for (final spec in AppUiTemplates.all) {
      for (final ev in UiSoundEvent.values) {
        final wav = UiSoundService.synthesizeWav(themeId: spec.id, event: ev);
        expect(wav.length, greaterThan(44));
        // RIFF header check
        expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
        expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
      }
    }
    UiSoundService.mutedNotifier.value = true;
    expect(UiSoundService.isMuted, isTrue);
    UiSoundService.mutedNotifier.value = false;
    expect(UiSoundService.isMuted, isFalse);
  });

  testWidgets('All 10 custom themes render distinct top header bars, transitions, canvases & intros cleanly without theme names', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final customSpecs = AppUiTemplates.all.where((s) => s.id != 'classic').toList();
    expect(customSpecs.length, 10);

    for (final spec in customSpecs) {
      final theme = AppUiTemplates.applyToTheme(AppTheme.light(), spec);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            appBar: UiThemeTopHeaderBar(
              spec: spec,
              mode: TournamentMode.okulSporlari,
              onModeChanged: (_) {},
              currentCategory: 'ERKEK TAKIMI',
              subtitleText: 'ERKEK TAKIMI • 2x4',
              activeCategories: kSchoolSportsCategories,
              onSelectCategory: (_) {},
              currentUiTemplateId: spec.id,
              currentThemeId: spec.id,
              onSelectUiTemplate: (_) {},
              onSelectTheme: (_) {},
              isFullscreen: false,
              onToggleFullscreen: () {},
              onRequestExit: () {},
            ),
            body: UiThemeAtmosphericCanvas(
              spec: spec,
              child: UiThemeTabTransition(
                spec: spec,
                navIndex: 1,
                child: const Center(child: Text('Tema Govde')),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Tema Govde'), findsOneWidget);
      // Uygulama uzerinde tema ismi kesinlikle yazmamali
      expect(find.text(spec.name), findsNothing);
      expect(find.text(spec.name.toUpperCase()), findsNothing);

      // Sinematik tema gecis introsu testi
      bool finished = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: ThemeCinematicIntroOverlay(
            spec: spec,
            duration: const Duration(milliseconds: 200),
            onFinished: () => finished = true,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 80));
      expect(find.text(spec.name), findsNothing);
      expect(find.textContaining(spec.name.toUpperCase()), findsNothing);
      await tester.pump(const Duration(milliseconds: 240));
      expect(finished, isTrue);
    }
    AppUiTemplates.setActiveId('classic');
  });

  test('SmartDrawEngine keeps S1 seeds in opposite halves, protects seed clubs, varies draws & reports mandatory conflicts', () {
    // Kullanicinin ekran goruntusundeki gercek 16 kisilik senaryo:
    // 5 KESTEL, 5 OSMANGAZI (MERVE S1), 3 AKADEMI 16 (ASLI S1), 3 FERDI SPORCULAR
    final pool = <Map<String, String>>[
      {'ad': 'CENK', 'kulup': 'KESTEL', 'antrenor': ''},
      {'ad': 'KEMAL', 'kulup': 'KESTEL', 'antrenor': ''},
      {'ad': 'CEMAL', 'kulup': 'KESTEL', 'antrenor': ''},
      {'ad': 'SERHAT', 'kulup': 'KESTEL', 'antrenor': ''},
      {'ad': 'KAĞAN', 'kulup': 'KESTEL', 'antrenor': ''},
      {'ad': 'MEHMET', 'kulup': 'OSMANGAZİ BELEDİYE SK', 'antrenor': ''},
      {'ad': 'KEREM', 'kulup': 'OSMANGAZİ BELEDİYE SK', 'antrenor': ''},
      {'ad': 'MERVE', 'kulup': 'OSMANGAZİ BELEDİYE SK', 'antrenor': ''},
      {'ad': 'NİDA', 'kulup': 'OSMANGAZİ BELEDİYE SK', 'antrenor': ''},
      {'ad': 'İSMAİL', 'kulup': 'OSMANGAZİ BELEDİYE SK', 'antrenor': ''},
      {'ad': 'NAZLI', 'kulup': 'AKADEMİ 16 SK', 'antrenor': ''},
      {'ad': 'NAZ', 'kulup': 'AKADEMİ 16 SK', 'antrenor': ''},
      {'ad': 'ASLI', 'kulup': 'AKADEMİ 16 SK', 'antrenor': ''},
      {'ad': 'HASAN', 'kulup': 'FERDİ SPORCULAR', 'antrenor': ''},
      {'ad': 'MERT', 'kulup': 'FERDİ SPORCULAR', 'antrenor': ''},
      {'ad': 'COŞKUN', 'kulup': 'FERDİ SPORCULAR', 'antrenor': ''},
    ];
    final s1List = [
      {'ad': 'MERVE', 'kulup': 'OSMANGAZİ BELEDİYE SK', 'antrenor': ''},
      {'ad': 'ASLI', 'kulup': 'AKADEMİ 16 SK', 'antrenor': ''},
    ];

    String? prevSig;
    final seenSigs = <String>{};

    // 4 grup: ust yari (A, C), alt yari (B, D); CF capraz rakipler: A<->B, C<->D
    const topHalf = {'A', 'C'};
    const qfOpp = {'A': 'B', 'B': 'A', 'C': 'D', 'D': 'C'};

    for (int round = 0; round < 6; round++) {
      final t = Tournament(category: 'TEK ERKEKLER', nGroups: 4, groupSize: 4);
      final outcome = SmartDrawEngine.runSmartDraw(
        tournament: t,
        poolEntries: pool,
        avoidSameClub: true,
        seed1List: s1List,
        previousSignature: prevSig,
        seed: 1000 + round * 777,
      );

      // 1) Her kurada farkli dizilim uretmeli
      if (prevSig != null) {
        expect(outcome.signature, isNot(equals(prevSig)));
      }
      seenSigs.add(outcome.signature);
      prevSig = outcome.signature;

      // 2) Seri 1'ler (MERVE & ASLI) kesinlikle zit eleme yarilarinda olmali (final oncesi eslesmez!)
      final merveSlot = outcome.players.firstWhere((p) => p.ad == 'MERVE').kura;
      final asliSlot = outcome.players.firstWhere((p) => p.ad == 'ASLI').kura;
      final merveG = merveSlot[0];
      final asliG = asliSlot[0];
      expect(topHalf.contains(merveG), isNot(equals(topHalf.contains(asliG))));
      expect(qfOpp[merveG], isNot(equals(asliG)));

      // 3) MERVE (S1 - OSMANGAZI) kendi grubunda baska OSMANGAZI sporcusu olmamali!
      final osmInMerveGroup = outcome.players
          .where((p) => p.kura[0] == merveG && p.kulup == 'OSMANGAZİ BELEDİYE SK')
          .length;
      expect(osmInMerveGroup, 1);

      // 4) ASLI (S1 - AKADEMI 16, 3 sporcu) kendi grubunda VE ilk eleme rakip grubunda baska AKADEMI 16 olmamali!
      final akaInAsliGroup = outcome.players
          .where((p) => p.kura[0] == asliG && p.kulup == 'AKADEMİ 16 SK')
          .length;
      final akaInAsliQfOpp = outcome.players
          .where((p) => p.kura[0] == qfOpp[asliG] && p.kulup == 'AKADEMİ 16 SK')
          .length;
      expect(akaInAsliGroup, 1);
      expect(akaInAsliQfOpp, 0);

      // 5) 5'er kisilik KESTEL ve OSMANGAZI icin mecburi cakismalar antrenor uyarisi olarak raporlanmali
      expect(outcome.audit.seedConflictCount, 0);
      expect(outcome.audit.hasCoachAlerts, isTrue);
      expect(
        outcome.audit.coachAlerts.any((c) => c.club == 'KESTEL'),
        isTrue,
      );
      expect(
        outcome.audit.coachAlerts.any((c) => c.club == 'OSMANGAZİ BELEDİYE SK'),
        isTrue,
      );
      // FERDI SPORCULAR asla kulup cakismasi olarak raporlanmamali
      expect(
        outcome.audit.coachAlerts.any((c) => c.club.contains('FERD')),
        isFalse,
      );
    }
    expect(seenSigs.length, greaterThanOrEqualTo(5));
  });

  test('TournamentStatsCalculator deduplicates athletes, infers mixed partners, supports explicit gender and team mode', () {
    final tekErkek = Tournament(category: 'TEK ERKEKLER', nGroups: 1, groupSize: 4);
    tekErkek.players[0]
      ..ad = 'ALİ YILMAZ'
      ..kulup = 'KESTEL'
      ..antrenor = 'CENGİZ HOCA';
    tekErkek.players[1]
      ..ad = 'KEREM KAYA'
      ..kulup = 'FERDİ SPORCULAR'
      ..antrenor = '';

    final tekKiz = Tournament(category: 'TEK KIZLAR', nGroups: 1, groupSize: 4);
    tekKiz.players[0]
      ..ad = 'ASLI DEMİR'
      ..kulup = 'AKADEMİ 16 SK'
      ..antrenor = 'NURSEL ÇAKIR';

    final karisik = Tournament(category: 'KARIŞIK ÇİFTLER', nGroups: 1, groupSize: 4);
    // ALİ YILMAZ (zaten Tek Erkekler'de E) + ZEYNEP AK (sadece Karışık'ta -> otomatik K cikarilmali)
    karisik.players[0]
      ..ad = 'ALİ YILMAZ - ZEYNEP AK'
      ..kulup = 'KESTEL'
      ..antrenor = 'CENGİZ HOCA';
    // İkisi de sadece Karışık'ta oynayan çift: DENİZ CAN - TOPRAK EGE
    karisik.players[1]
      ..ad = 'DENİZ CAN - TOPRAK EGE'
      ..kulup = 'OSMANGAZİ BELEDİYE SK'
      ..antrenor = 'UMUT ÇETİN';

    final allMap = {
      'TEK ERKEKLER': tekErkek,
      'TEK KIZLAR': tekKiz,
      'KARIŞIK ÇİFTLER': karisik,
    };

    final stats = TournamentStatsCalculator.compute(
      mode: TournamentMode.ilBirinciligi,
      allTournaments: allMap,
    );

    // Benzersiz 6 sporcu: ALİ, KEREM, ASLI, ZEYNEP, DENİZ, TOPRAK
    expect(stats.totalAthletes, 6);
    expect(stats.maleAthletes, 3);
    expect(stats.femaleAthletes, 3);
    // FERDİ SPORCULAR kulüp sayısına dahil edilmez -> KESTEL, AKADEMİ 16 SK, OSMANGAZİ BELEDİYE SK = 3
    expect(stats.clubCount, 3);
    expect(stats.coachCount, 3);
    // Sadece Karışık'ta oynayan 3 sporcu (ZEYNEP, DENİZ, TOPRAK) kontrol bekliyor
    expect(stats.mixedCheckCount, 3);

    // Manuel cinsiyet atama (ör. DENİZ CAN -> Kız, TOPRAK EGE -> Erkek)
    TournamentStatsCalculator.setAthleteGender(
      tournaments: allMap.values,
      athleteName: 'DENİZ CAN',
      gender: 'K',
    );
    TournamentStatsCalculator.setAthleteGender(
      tournaments: allMap.values,
      athleteName: 'TOPRAK EGE',
      gender: 'E',
    );
    final updated = TournamentStatsCalculator.compute(
      mode: TournamentMode.ilBirinciligi,
      allTournaments: allMap,
    );
    final deniz = updated.athletes.firstWhere((a) => a.name == 'DENİZ CAN');
    final toprak = updated.athletes.firstWhere((a) => a.name == 'TOPRAK EGE');
    expect(deniz.gender, 'K');
    expect(deniz.isExplicit, isTrue);
    expect(toprak.gender, 'E');
    expect(toprak.isExplicit, isTrue);
    expect(updated.mixedCheckCount, 1); // sadece ZEYNEP onaysız kaldı

    // Okul Sporları Takım Modu kontrolü
    SchoolSportsStore.clearCategories([
      TournamentMode.okulSporlari.storeKey('ERKEK TAKIMI'),
      TournamentMode.okulSporlari.storeKey('KIZ TAKIMI'),
    ]);
    final erkekTakim = Tournament(category: 'ERKEK TAKIMI', nGroups: 1, groupSize: 4);
    erkekTakim.players[0]
      ..ad = 'TOPHANE MTAL'
      ..kulup = 'TOPHANE MTAL'
      ..antrenor = 'MEHMET HOCA';
    SchoolSportsStore.saveRoster(
      category: TournamentMode.okulSporlari.storeKey('ERKEK TAKIMI'),
      roster: SchoolTeamRoster(
        teamCode: 'A1',
        schoolName: 'TOPHANE MTAL',
        players: ['CAN', 'EFE', 'MERT'],
        coaches: ['MEHMET HOCA'],
      ),
    );
    final kizTakim = Tournament(category: 'KIZ TAKIMI', nGroups: 1, groupSize: 4);
    kizTakim.players[0]
      ..ad = 'CELAL SÖNMEZ SPOR LİSESİ'
      ..kulup = 'CELAL SÖNMEZ SPOR LİSESİ'
      ..antrenor = 'AYŞE HOCA';
    SchoolSportsStore.saveRoster(
      category: TournamentMode.okulSporlari.storeKey('KIZ TAKIMI'),
      roster: SchoolTeamRoster(
        teamCode: 'A1',
        schoolName: 'CELAL SÖNMEZ SPOR LİSESİ',
        players: ['ELİF', 'NİDA'],
        coaches: ['AYŞE HOCA'],
      ),
    );
    final teamStats = TournamentStatsCalculator.compute(
      mode: TournamentMode.okulSporlari,
      allTournaments: {'ERKEK TAKIMI': erkekTakim, 'KIZ TAKIMI': kizTakim},
    );
    expect(teamStats.teamCount, 2);
    expect(teamStats.maleTeamCount, 1);
    expect(teamStats.femaleTeamCount, 1);
    expect(teamStats.totalAthletes, 5);
    expect(teamStats.maleAthletes, 3);
    expect(teamStats.femaleAthletes, 2);
    expect(teamStats.clubCount, 2);
    expect(teamStats.coachCount, 2);
  });

  testWidgets('InfoTab renders live statistics dashboard and PlayersTab groups pool by club', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final t = Tournament(category: 'TEK ERKEKLER', nGroups: 2, groupSize: 4);
    t.players[0]
      ..ad = 'KEREM'
      ..kulup = 'OSMANGAZİ BELEDİYE SK'
      ..antrenor = 'UMUT ÇETİN';
    t.players[1]
      ..ad = 'ASLI'
      ..kulup = 'AKADEMİ 16 SK'
      ..antrenor = 'NURSEL ÇAKIR';
    t.players[2]
      ..ad = 'HASAN'
      ..kulup = 'FERDİ SPORCULAR'
      ..antrenor = '';

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: InfoTab(
            tournament: t,
            allTournaments: {'TEK ERKEKLER': t},
            onChanged: () {},
            onSharedInfoChanged: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Anlık Müsabaka İstatistikleri'), findsOneWidget);
    expect(find.text('Toplam Sporcu'), findsOneWidget);
    expect(find.text('Kız Sporcu'), findsOneWidget);
    expect(find.text('Erkek Sporcu'), findsOneWidget);
    expect(find.text('Kulüp Sayısı'), findsOneWidget);
    expect(find.text('Takım Sayısı'), findsNothing);
    expect(find.text('Antrenör Sayısı'), findsOneWidget);

    // Okul Sporları ve Anadolu Yıldızlar Ligi modlarında Takım Sayısı görünmeli
    for (final teamMode in [
      TournamentMode.okulSporlari,
      TournamentMode.anadoluYildizlarLigi,
    ]) {
      final teamT = Tournament(category: 'ERKEK TAKIMI', nGroups: 1, groupSize: 4);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: InfoTab(
              tournament: teamT,
              allTournaments: {'ERKEK TAKIMI': teamT},
              mode: teamMode,
              onChanged: () {},
              onSharedInfoChanged: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Takım Sayısı'), findsOneWidget);
    }

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlayersTab(
            tournament: t,
            onChanged: () {},
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    // Havuzu aç
    await tester.tap(find.textContaining('Kulübe Göre Sıralı'));
    await tester.pump(const Duration(milliseconds: 250));

    // Kulüp başlıkları görünmeli ve AKADEMİ 16 SK, OSMANGAZİ'den önce; FERDİ en sonda olmalı
    expect(find.text('AKADEMİ 16 SK'), findsOneWidget);
    expect(find.text('OSMANGAZİ BELEDİYE SK'), findsOneWidget);
    expect(find.text('FERDİ / KULÜPSÜZ'), findsOneWidget);

    final akaY = tester.getTopLeft(find.text('AKADEMİ 16 SK')).dy;
    final osmY = tester.getTopLeft(find.text('OSMANGAZİ BELEDİYE SK')).dy;
    final ferdiY = tester.getTopLeft(find.text('FERDİ / KULÜPSÜZ')).dy;
    expect(akaY, lessThan(osmY));
    expect(osmY, lessThan(ferdiY));
  });

  testWidgets('Doubles add & bulk dialogs render side-by-side boxes, validate 2nd player, and auto-save mixed genders', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final mixed = Tournament(category: 'KARIŞIK ÇİFTLER', nGroups: 2, groupSize: 4);
    PlayersTab.clearSessionsForMode(TournamentMode.ilBirinciligi);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlayersTab(
            tournament: mixed,
            onChanged: () {},
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    // 1) Tekli Çift Ekle penceresinde yan yana Kız Sporcu + Erkek Sporcu kutuları
    await tester.tap(find.text('Sporcu Ekle'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Kız Sporcu'), findsOneWidget);
    expect(find.text('Erkek Sporcu'), findsOneWidget);

    // Sadece 1. sporcu yazılırsa 2. sporcuyu atlamayı engellemeli
    await tester.enterText(find.widgetWithText(TextField, 'Kız Sporcu'), 'AYŞE DEMİR');
    await tester.tap(find.text('Havuz Listesine Ekle'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('2. sporcuyu unutmayın'), findsOneWidget);

    // 2. sporcuyu girip kaydet -> hem havuza eklenmeli hem cinsiyetler otomatik kaydedilmeli
    await tester.enterText(find.widgetWithText(TextField, 'Erkek Sporcu'), 'ALİ YILMAZ');
    await tester.tap(find.text('Havuz Listesine Ekle'));
    await tester.pump(const Duration(milliseconds: 250));

    final pool = PlayersTab.drawPoolEntriesFor(TournamentMode.ilBirinciligi, 'KARIŞIK ÇİFTLER');
    expect(pool.length, 1);
    expect(pool.first['ad'], 'AYŞE DEMİR - ALİ YILMAZ');

    final gMap = TournamentStatsCalculator.readGenderMap(mixed);
    expect(gMap['AYŞE DEMİR'], 'K');
    expect(gMap['ALİ YILMAZ'], 'E');

    // 2) Toplu Çift Aktar penceresinde yan yana sütun başlıkları ve Enter geçişi
    await tester.tap(find.text('Toplu Sporcu Ekle'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Toplu Çift Sporcu Aktar (Kulüp Bazlı)'), findsOneWidget);
    expect(find.text('Kız Sporcu'), findsWidgets);
    expect(find.text('Erkek Sporcu'), findsWidgets);

    await tester.tap(find.text('İptal'));
    await tester.pump(const Duration(milliseconds: 250));
  });

  test('Official results PDF builds with SPORCULAR VE KULÜPLERİ and athlete club info', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final t = Tournament(category: 'TEK ERKEKLER', nGroups: 1, groupSize: 4);
    t.players[0]
      ..ad = 'ALİ YILMAZ'
      ..kulup = 'OSMANGAZİ BELEDİYE SK';
    t.players[1]
      ..ad = 'KEREM KAYA'
      ..kulup = 'AKADEMİ 16 SK';

    final rows = PdfService.autoRowsForCategory(t);
    expect(rows.isNotEmpty, isTrue);
    expect(rows.first.length, 3);

    final bytes = await PdfService.buildAllResultsBytes(
      {'TEK ERKEKLER': t},
      manualOverrides: {
        'TEK ERKEKLER': [
          ['1', 'ALİ YILMAZ', 'OSMANGAZİ BELEDİYE SK'],
          ['2', 'KEREM KAYA', ''], // kulup otomatik players listesinden cekilmeli
        ],
      },
    );
    expect(bytes.length, greaterThan(1500));
    expect(PdfPreviewPage.countPdfPages(bytes), greaterThanOrEqualTo(1));
  });

  testWidgets('PdfPreviewPage shows readable black title and multi-copy selector', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final doc = pw.Document();
    doc.addPage(pw.Page(build: (_) => pw.Center(child: pw.Text('Sayfa 1'))));
    doc.addPage(pw.Page(build: (_) => pw.Center(child: pw.Text('Sayfa 2'))));
    final sampleBytes = await doc.save();
    expect(PdfPreviewPage.countPdfPages(sampleBytes), 2);

    await tester.pumpWidget(
      MaterialApp(
        home: PdfPreviewPage(
          title: 'Baskı Önizleme — Müsabaka Sonuç Listesi',
          fileName: 'Test.pdf',
          initialPageFormat: PdfPageFormat.a4,
          buildPdf: (_) async => sampleBytes,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    final titleWidget = tester.widget<Text>(
      find.text('Baskı Önizleme — Müsabaka Sonuç Listesi'),
    );
    expect(titleWidget.style?.color, const Color(0xFF0F172A));
    expect(find.text('Kopya Sayısı:'), findsOneWidget);
    expect(find.text('Yazdır'), findsOneWidget);

    // Kopya sayisini + ile 3'e cikar
    await tester.tap(find.byIcon(Icons.add_circle_outline_rounded));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byIcon(Icons.add_circle_outline_rounded));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Yazdır (3 Kopya)'), findsOneWidget);
  });

  testWidgets('Solar Rally Pro + 9 new badminton themes transform intros, dialogs, banners, and tabs cleanly', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    const expectedIds = {
      'classic',
      'solar_rally',
      'emerald_court',
      'crimson_smash',
      'azure_feather',
      'violet_ace',
      'gold_podium',
      'mint_drop',
      'indigo_tempo',
      'coral_net',
      'alpine_ice',
    };
    expect(AppUiTemplates.all.map((e) => e.id).toSet(), expectedIds);
    expect(AppUiTemplates.all.map((e) => e.layout).toSet().length, 11);
    expect(AppUiTemplates.all.map((e) => e.iconPack).toSet().length, 11);

    final sampleT = Tournament(category: 'TEK ERKEKLER', nGroups: 1, groupSize: 4);
    sampleT.players[0]
      ..ad = 'ALİ YILMAZ'
      ..kulup = 'OSMANGAZİ';

    for (final spec in AppUiTemplates.all.where((e) => e.id != 'classic')) {
      final theme = AppUiTemplates.applyToTheme(AppTheme.light(), spec);

      // 1) Intro resmi yazilari icermeli ama tema ismini gostermemeli
      bool introDone = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: ThemeCinematicIntroOverlay(
            spec: spec,
            showSchoolLogo: true,
            duration: const Duration(milliseconds: 220),
            onFinished: () => introDone = true,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 80));
      expect(find.text('BADMİNTON MASA HAKEMİ'), findsOneWidget);
      expect(find.text('Geliştirici: Dinçer GERÇELER'), findsOneWidget);
      expect(find.textContaining(spec.name), findsNothing);
      expect(find.textContaining(spec.name.toUpperCase()), findsNothing);
      await tester.pump(const Duration(milliseconds: 260));
      expect(introDone, isTrue);

      // 2) Dialog giris animasyonu + cerceve testi
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: StudioDialogFrame(
              icon: Icons.emoji_events_rounded,
              title: 'Tema Test Penceresi',
              subtitle: 'Müsabaka Ayarları',
              body: const Text('Dialog Gövde'),
              actions: const [Text('Kapat')],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Dialog Gövde'), findsOneWidget);

      // 3) InfoTab ve StandingsTab yeni temalarda tasmasiz acilmali
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: InfoTab(
              tournament: sampleT,
              allTournaments: {'TEK ERKEKLER': sampleT},
              onChanged: () {},
              onSharedInfoChanged: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Turnuva Merkezi • TEK ERKEKLER'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(body: StandingsTab(tournament: sampleT)),
        ),
      );
      await tester.pump();
      expect(find.text('Lig Usulü Puan Durumu'), findsOneWidget);
    }

    // Varsayilan temaya geri don
    AppUiTemplates.setActiveId('classic');
  });

  testWidgets('Team mode groupTable and StandingsTab aggregate all 5 sub-matches sets and points', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final storeKey = TournamentMode.okulSporlari.storeKey('ERKEK TAKIMI');
    TeamMatchStore.clearCategories([storeKey]);
    addTearDown(() => TeamMatchStore.clearCategories([storeKey]));

    final t = Tournament(category: 'ERKEK TAKIMI', nGroups: 2, groupSize: 4);
    t.players[0]
      ..ad = 'GÜRSU ANADOLU LİSESİ'
      ..kulup = 'GÜRSU ANADOLU LİSESİ';
    t.players[1]
      ..ad = 'OTOMOTİV ENDÜSTRİSİ MTAL'
      ..kulup = 'OTOMOTİV ENDÜSTRİSİ MTAL';

    final match1 = t.fixture.firstWhere(
      (m) => m.stage == 'G' && m.a.code == 'A1' && m.b.code == 'A2',
    );
    // Seri sonucu 4-1 kaydedilmiş olsun
    t.results[match1.no] = MatchResult(
      sets: const [
        [4, 1],
      ],
      walkoverWinner: 'A',
    );

    final sheet = TeamMatchStore.sheetFor(
      category: storeKey,
      matchNo: match1.no,
      storageMatchNo: match1.no,
      groupLabel: 'A',
      codeA: 'A1',
      teamA: 'GÜRSU ANADOLU LİSESİ',
      codeB: 'A2',
      teamB: 'OTOMOTİV ENDÜSTRİSİ MTAL',
      rosterA: const [],
      rosterB: const [],
    );
    // 1. TEK: 15-0, 15-0 (A1 2-0, 30-0)
    sheet.subMatches[0]
      ..sets = [
        [15, 0],
        [15, 0],
      ]
      ..walkoverWinner = 'A';
    // 2. TEK: 15-10, 15-12 (A1 2-0, 30-22)
    sheet.subMatches[1].sets = [
      [15, 10],
      [15, 12],
    ];
    // 3. TEK: 10-15, 15-13, 15-11 (A1 2-1, 40-39)
    sheet.subMatches[2].sets = [
      [10, 15],
      [15, 13],
      [15, 11],
    ];
    // 1. ÇİFT: 12-15, 11-15 (A2 0-2, 23-30)
    sheet.subMatches[3].sets = [
      [12, 15],
      [11, 15],
    ];
    // 2. ÇİFT: 15-8, 15-9 (A1 2-0, 30-17)
    sheet.subMatches[4].sets = [
      [15, 8],
      [15, 9],
    ];
    TeamMatchStore.saveSheet(storeKey, match1.no, sheet);

    // Beklenen toplamlar (A1):
    // Alt Maç: 4-1 (Alt Av: +3)
    // Set: (2+2+2+0+2)=8 - (0+0+1+2+0)=3 (Set Av: +5)
    // Sayı: (30+30+40+23+30)=153 - (0+22+39+30+17)=108 (Sayı Av: +45)
    final table = t.groupTable('A', teamStoreCategory: storeKey);
    final rowA1 = table.rows.firstWhere((r) => r.kura == 'A1');
    final rowA2 = table.rows.firstWhere((r) => r.kura == 'A2');

    expect(rowA1.o, 1);
    expect(rowA1.g, 1);
    expect(rowA1.m, 0);
    expect(rowA1.subWon, 4);
    expect(rowA1.subLost, 1);
    expect(rowA1.subAv, 3);
    expect(rowA1.setsWon, 8);
    expect(rowA1.setsLost, 3);
    expect(rowA1.av, 5);
    expect(rowA1.ptsWon, 153);
    expect(rowA1.ptsLost, 108);
    expect(rowA1.pa, 45);

    expect(rowA2.subWon, 1);
    expect(rowA2.subLost, 4);
    expect(rowA2.setsWon, 3);
    expect(rowA2.setsLost, 8);
    expect(rowA2.av, -5);
    expect(rowA2.ptsWon, 108);
    expect(rowA2.ptsLost, 153);
    expect(rowA2.pa, -45);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StandingsTab(
            tournament: t,
            mode: TournamentMode.okulSporlari,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Alt Maç'), findsWidgets);
    expect(find.text('Alt Av.'), findsWidgets);
    expect(find.text('Set (A-Y)'), findsWidgets);
    expect(find.text('Sayı (A-Y)'), findsWidgets);
    expect(find.text('4-1'), findsOneWidget);
    expect(find.text('8-3'), findsOneWidget);
    expect(find.text('153-108'), findsOneWidget);
    expect(find.text('+45'), findsOneWidget);
    expect(find.text('-45'), findsOneWidget);
  });

  testWidgets('IosLandscapeViewportScaler renders full desktop view on iPhone 12 Pro Max landscape (926x428)', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(926, 428);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final t = Tournament(category: 'TEK ERKEKLER', nGroups: 2, groupSize: 4);
    Size? capturedVirtualSize;

    await tester.pumpWidget(
      MaterialApp(
        builder: (ctx, child) => IosLandscapeViewportScaler(
          forceEnable: true,
          child: child ?? const SizedBox.shrink(),
        ),
        home: Scaffold(
          body: Builder(
            builder: (ctx) {
              capturedVirtualSize = MediaQuery.of(ctx).size;
              return StandingsTab(tournament: t);
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(capturedVirtualSize, isNotNull);
    expect(capturedVirtualSize!.width, greaterThanOrEqualTo(1180));
    expect(capturedVirtualSize!.height, greaterThanOrEqualTo(679));
    expect(find.text('Grup Puan Durumları'), findsOneWidget);
  });

  testWidgets('IosDictationUppercaseGuard converts dictated text to Turkish ALL-CAPS after silence without cutting off dictation', (
    WidgetTester tester,
  ) async {
    expect(formatTextForPlatform('gürsu anadolu lisesi'), 'GÜRSU ANADOLU LİSESİ');
    addTearDown(IosDictationUppercaseGuard.resetForTest);

    final ctrl = TextEditingController();
    final focusA = FocusNode();
    final focusB = FocusNode();
    addTearDown(() {
      ctrl.dispose();
      focusA.dispose();
      focusB.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              TextField(controller: ctrl, focusNode: focusA),
              TextField(focusNode: focusB),
            ],
          ),
        ),
      ),
    );

    focusA.requestFocus();
    await tester.pump();

    // Uzun sesli dikte simülasyonu: yazım sırasında kesilmeden metin birikir
    ctrl.text = 'gürsu ticaret ve sanayi odası';
    IosDictationUppercaseGuard.notifyUppercaseFieldEdited(
      forceForTest: true,
      silenceDelay: const Duration(milliseconds: 300),
    );
    // Hemen dönüşmemeli (mikrofonu kesmemek için)
    expect(ctrl.text, 'gürsu ticaret ve sanayi odası');

    // Sessizlik süresi dolunca otomatik Türkçe BÜYÜK HARF olmalı
    await tester.pump(const Duration(milliseconds: 350));
    expect(ctrl.text, 'GÜRSU TİCARET VE SANAYİ ODASI');

    // İkinci test: kutudan çıkıldığında (unfocus) anında BÜYÜK HARF olmalı
    ctrl.text = 'ismail efe bilici';
    IosDictationUppercaseGuard.notifyUppercaseFieldEdited(
      forceForTest: true,
      silenceDelay: const Duration(seconds: 5),
    );
    focusB.requestFocus();
    await tester.pump();
    expect(ctrl.text, 'İSMAİL EFE BİLİCİ');

    // Türkçe NFD/NFC ve konuşulan rakam dönüşüm doğrulamaları
    expect(trUpper('gidici'), 'GİDİCİ');
    expect(trUpper('gI\u0307dI\u0307cI\u0307'), 'GİDİCİ');
    expect(trUpper('s\u0327ahin c\u0327elik'), 'ŞAHİN ÇELİK');

    expect(TurkishSpokenNumberConverter.toDigits('bir'), '1');
    expect(TurkishSpokenNumberConverter.toDigits('iki yüz elli dört'), '254');
    expect(TurkishSpokenNumberConverter.toDigits('ikiyüz elli dört'), '254');
    expect(TurkishSpokenNumberConverter.toDigits('ikiyüzellidört'), '254');
    expect(
      TurkishSpokenNumberConverter.toDigits(
        'sıfır beş yüz otuz iki yüz yirmi üç kırk beş altmış yedi',
      ),
      '05321234567',
    );
    expect(
      TurkishSpokenNumberConverter.toDigits(
        'tr sıfır dokuz iki yüz elli dört',
        allowIbanPrefix: true,
      ),
      'TR09254',
    );
  });
}
