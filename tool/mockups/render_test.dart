// Renders the premium screens to PNGs for design review:
//   flutter test tool/mockups/render_test.dart --dart-define=MOCK_MEDIA=/path
// MOCK_MEDIA holds boxart/*.png and logos/*.png; output goes to MOCK_OUT.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highscoreapp/db.dart';
import 'package:highscoreapp/repository.dart';
import 'package:highscoreapp/services/entitlement_service.dart';
import 'package:highscoreapp/services/media_paths.dart';
import 'package:highscoreapp/services/plan_limits.dart';
import 'package:highscoreapp/services/prefs.dart';
import 'package:highscoreapp/services/screenscraper_service.dart';
import 'package:highscoreapp/services/storage_service.dart';
import 'package:highscoreapp/store.dart';
import 'package:highscoreapp/theme.dart';
import 'package:highscoreapp/ui/card_logo_sheet.dart';
import 'package:highscoreapp/ui/game_detail_screen.dart';
import 'package:highscoreapp/ui/library_screen.dart';
import 'package:highscoreapp/ui/alt_art.dart';
import 'package:highscoreapp/ui/logo.dart';
import 'package:highscoreapp/ui/premium.dart';
import 'package:highscoreapp/ui/request_system_sheet.dart';
import 'package:highscoreapp/ui/settings_screen.dart';
import 'package:highscoreapp/ui/splash_screen.dart';
import 'package:highscoreapp/ui/share_card.dart';
import 'package:highscoreapp/ui/system_games_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const media = String.fromEnvironment('MOCK_MEDIA');
const out = String.fromEnvironment('MOCK_OUT');
const sdk = String.fromEnvironment('FLUTTER_ROOT');
final rootKey = GlobalKey();

Future<void> loadFont(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    loader.addFont(
      File(f).readAsBytes().then((b) => ByteData.view(b.buffer)),
    );
  }
  await loader.load();
}

void main() {
  sqfliteFfiInit();
  late AppRepository repo;
  late Map<String, int> ids;
  late int missile;

  setUpAll(() async {
    final fonts = '$sdk/bin/cache/artifacts/material_fonts';
    await loadFont('Righteous', ['assets/fonts/Righteous-Regular.ttf']);
    await loadFont('EightBitAtari', ['assets/fonts/EightBitAtari-Regular.ttf']);
    await loadFont('MaterialIcons', ['$fonts/MaterialIcons-Regular.otf']);
    await loadFont('Roboto', ['$fonts/Roboto-Regular.ttf']);
  });

  final cache = <String, AppRepository>{};
  Future<void> setup(WidgetTester tester, {String variant = 'a'}) async {
    MediaPaths.setBaseForTesting(media);
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    await tester.runAsync(() async {
      if (cache[variant] != null) {
        repo = cache[variant]!;
      } else {
        final dir = Directory.systemTemp.createTempSync('mock');
        repo = AppRepository(
          await openAppDatabaseAt('${dir.path}/m.db', factory: databaseFactoryFfi),
        );
        cache[variant] = repo;
      }
      ids = {
        for (final s in await repo.getSystems()) s.seedKey ?? s.name: s.id,
      };
      if ((await repo.getGames()).isNotEmpty) return;
      Future<int> g(String sys, String name, [String? art]) => repo.addGame(
            systemId: ids[sys]!,
            name: name,
            boxArtPath: art == null ? null : 'boxart/$art.png',
          );
      missile = await g('atari-2600', 'Missile Command', 'MissileCommandUSA');
      await g('atari-2600', 'Adventure', 'AdventureUSA');
      await g('atari-2600', 'River Raid', 'RiverRaidUSA');
      await g('atari-2600', "Yars' Revenge", 'YarsRevengeUSA');
      await g('atari-2600', 'Pitfall!', 'PitfallPitfallHarrysJungleAdventureUSA');
      if (variant == 'gb') {
        await g('game-boy', 'Tetris');
        return;
      }
      if (variant == 'lynx') {
        await g('atari-lynx', 'California Games');
        return;
      }
      if (variant == 'tg') {
        await g('turbografx-16', 'Bonk\'s Adventure');
        return;
      }
      if (variant == 'a') {
        await g('c64', 'Impossible Mission');
        await g('nes', 'Contra');
        await g('arcade', 'Galaga');
        await g('colecovision', 'Zaxxon');
        await g('odyssey2', 'K.C. Munchkin!');
      }
      final mode = await repo.getOrCreateMode(missile, 'Game 1');
      final diff = await repo.getOrCreateDifficulty(missile, 'A');
      for (final (d, v, m) in [
        ('2026-01-04', 8200, true),
        ('2026-01-19', 11900, true),
        ('2026-02-02', 10400, false),
        ('2026-02-20', 15350, true),
        ('2026-03-08', 14100, true),
        ('2026-03-30', 19800, true),
        ('2026-04-12', 23450, true),
        ('2026-05-02', 21900, false),
      ]) {
        await repo.addScore(
          gameId: missile,
          score: v,
          modeId: m ? mode : null,
          difficultyId: m ? diff : null,
          achievedOn: d,
        );
      }
    });
  }

  Future<AppStore> store({required bool premium}) async {
    final prefs = MemoryPrefs();
    final e = EntitlementService(backend: BetaTestStore(prefs));
    await e.init();
    if (premium) await e.purchasePremium();
    return AppStore(
      prefs: prefs,
      repo: repo,
      storage: StorageService(),
      screenscraper: ScreenscraperService(),
      entitlements: e,
    );
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 300));
    }
    // Decode every image on screen.
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> shot(
    WidgetTester tester,
    String name, {
    Finder? of,
    bool settleFirst = true,
  }) async {
    if (settleFirst) await settle(tester);
    final target = of ?? find.byKey(rootKey);
    final element = target.evaluate().first;
    RenderObject? ro = element.renderObject;
    while (ro != null && ro is! RenderRepaintBoundary) {
      ro = ro.parent;
    }
    final boundary = ro! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final img = await boundary.toImage(pixelRatio: of == null ? 2 : 3);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('$out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  Widget app(Widget home, {ThemeMode mode = ThemeMode.dark}) => RepaintBoundary(
      key: rootKey,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: mode,
        home: home,
      ));

  testWidgets('home', (tester) async {
    await setup(tester);
    final s = await tester.runAsync(() => store(premium: false));
    await tester.pumpWidget(app(LibraryScreen(store: s!)));
    await shot(tester, '1-home-righteous-titles');
  });

  testWidgets('home with custom logo', (tester) async {
    await setup(tester, variant: 'b');
    await tester.runAsync(() => repo.setSystemLogo(ids['atari-2600']!, 'logos/atari-2600.png'));
    final s = await tester.runAsync(() => store(premium: true));
    await tester.pumpWidget(app(LibraryScreen(store: s!)));
    await shot(tester, '2-home-custom-logo');
    await tester.runAsync(() => repo.setSystemLogo(ids['atari-2600']!, null));
  });

  testWidgets('home wide cards', (tester) async {
    await setup(tester);
    await tester.runAsync(() => repo.setSystemLogo(ids['atari-2600']!, 'logos/atari-2600.png'));
    final s = await tester.runAsync(() => store(premium: true));
    await tester.runAsync(() => s!.prefs.setString('home_layout', 'wide'));
    await tester.pumpWidget(app(LibraryScreen(store: s!)));
    await shot(tester, '18-home-wide-cards');
    await tester.drag(find.byKey(const Key('vertical-carousel')), const Offset(0, -420));
    await shot(tester, '19-home-wide-cards-scrolled');
    await tester.runAsync(() => repo.setSystemLogo(ids['atari-2600']!, null));
  });

  testWidgets('game boy card', (tester) async {
    await setup(tester, variant: 'gb');
    await tester.runAsync(() async {
      for (final g in await repo.getGames()) {
        if (g.systemId != ids['game-boy']) await repo.deleteGame(g.id);
      }
    });
    final s = await tester.runAsync(() => store(premium: false));
    await tester.pumpWidget(app(LibraryScreen(store: s!)));
    await shot(tester, '15-game-boy-card');
  });

  testWidgets('turbografx card', (tester) async {
    await setup(tester, variant: 'tg');
    await tester.runAsync(() async {
      for (final g in await repo.getGames()) {
        if (g.systemId != ids['turbografx-16']) await repo.deleteGame(g.id);
      }
    });
    final s = await tester.runAsync(() => store(premium: false));
    await tester.pumpWidget(app(LibraryScreen(store: s!)));
    await shot(tester, '16-turbografx-card');
  });

  testWidgets('lynx card', (tester) async {
    await setup(tester, variant: 'lynx');
    await tester.runAsync(() async {
      for (final g in await repo.getGames()) {
        if (g.systemId != ids['atari-lynx']) await repo.deleteGame(g.id);
      }
    });
    final s = await tester.runAsync(() => store(premium: false));
    await tester.pumpWidget(app(LibraryScreen(store: s!)));
    await shot(tester, '16-lynx-card');
  });

  testWidgets('games list view', (tester) async {
    await setup(tester);
    final s = await tester.runAsync(() => store(premium: true));
    await tester.runAsync(() => s!.prefs.setString('games_view', 'list'));
    final sys = (await tester.runAsync(() => repo.getSystem(ids['atari-2600']!)))!;
    await tester.pumpWidget(app(SystemGamesScreen(store: s!, system: sys)));
    await shot(tester, '16-games-list-view');
  });

  testWidgets('edit score', (tester) async {
    await setup(tester);
    final s = await tester.runAsync(() => store(premium: true));
    final game = (await tester.runAsync(() => repo.getGames()))!
        .firstWhere((g) => g.name == 'Missile Command');
    await tester.pumpWidget(app(GameDetailScreen(store: s!, gameId: game.id)));
    await settle(tester);
    await tester.longPress(find.text('23,450').last);
    await shot(tester, '17-edit-score');
  });

  testWidgets('paywall', (tester) async {
    await setup(tester);
    final s = await tester.runAsync(() => store(premium: false));
    await tester.pumpWidget(app(PaywallScreen(store: s!, highlight: PremiumFeature.systems)));
    await shot(tester, '3-paywall');
  });

  testWidgets('upgrade prompt', (tester) async {
    await setup(tester, variant: 'b');
    final s = await tester.runAsync(() => store(premium: false));
    await tester.pumpWidget(app(LibraryScreen(store: s!)));
    await settle(tester);
    final ctx = tester.element(find.byType(LibraryScreen));
    showUpgradePrompt(ctx, s, PremiumFeature.systems);
    await shot(tester, '4-upgrade-prompt-system-limit');
  });

  testWidgets('game limit prompt', (tester) async {
    await setup(tester, variant: 'b');
    final s = await tester.runAsync(() => store(premium: false));
    await tester.pumpWidget(app(LibraryScreen(store: s!)));
    await settle(tester);
    final ctx = tester.element(find.byType(LibraryScreen));
    showUpgradePrompt(ctx, s, featureForBlock(LimitBlock.gameLimit));
    await shot(tester, '5-upgrade-prompt-30-games');
  });

  testWidgets('game detail premium', (tester) async {
    await setup(tester);
    final s = await tester.runAsync(() => store(premium: true));
    final game = (await tester.runAsync(() => repo.getGames()))!
        .firstWhere((g) => g.name == 'Missile Command');
    await tester.pumpWidget(app(GameDetailScreen(store: s!, gameId: game.id)));
    await shot(tester, '6-score-history-premium');
  });

  testWidgets('game detail free', (tester) async {
    await setup(tester);
    final s = await tester.runAsync(() => store(premium: false));
    final game = (await tester.runAsync(() => repo.getGames()))!
        .firstWhere((g) => g.name == 'Missile Command');
    await tester.pumpWidget(app(GameDetailScreen(store: s!, gameId: game.id)));
    await shot(tester, '7-score-history-free-locked');
  });

  testWidgets('share card', (tester) async {
    await setup(tester);
    final games = (await tester.runAsync(() => repo.getGames()))!;
    final game = games.firstWhere((g) => g.name == 'Missile Command');
    final system = await tester.runAsync(() => repo.getSystem(game.systemId));
    final scores = (await tester.runAsync(() => repo.getScores(game.id)))!;
    await tester.pumpWidget(
      app(
        ShareCardScreen(
          card: ShareCard(
            game: game,
            system: system,
            score: scores.first,
            isPersonalBest: true,
          ),
        ),
      ),
    );
    await shot(tester, '8-share-card-screen');
    await shot(tester, '9-share-card-image', of: find.byType(ShareCard));
  });

  testWidgets('card logo sheet', (tester) async {
    await setup(tester);
    final s = await tester.runAsync(() => store(premium: true));
    final sys = (await tester.runAsync(() => repo.getSystem(ids['atari-2600']!)))!;
    await tester.pumpWidget(app(Scaffold(
      backgroundColor: Colors.black,
      body: Builder(builder: (ctx) {
        return const SizedBox.expand();
      }),
    )));
    await settle(tester);
    final ctx = tester.element(find.byType(Scaffold));
    showDialog<void>(
      context: ctx,
      builder: (_) => AlertDialog(
        title: const Text('Use this logo?'),
        content: CardTitlePreview(
          system: sys,
          logo: MediaPaths.existingFile('logos/atari-2600.png'),
        ),
        actions: [
          TextButton(onPressed: () {}, child: const Text('Cancel')),
          FilledButton(onPressed: () {}, child: const Text('Use logo')),
        ],
      ),
    );
    await shot(tester, '10-card-logo-confirm');
    expect(s, isNotNull);
  });

  testWidgets('settings', (tester) async {
    await setup(tester);
    final s = await tester.runAsync(() => store(premium: true));
    await tester.pumpWidget(app(SettingsScreen(store: s!)));
    await settle(tester);
    await tester.tap(find.text('Beta test store tools'));
    await shot(tester, '11-settings-premium');
  });

  testWidgets('settings bottom with nav bar', (tester) async {
    await setup(tester);
    tester.view.viewPadding = const FakeViewPadding(bottom: 48 * 2.75);
    tester.view.padding = const FakeViewPadding(bottom: 48 * 2.75);
    final s = await tester.runAsync(() => store(premium: false));
    await tester.pumpWidget(app(SettingsScreen(store: s!)));
    await settle(tester);
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await shot(tester, '13-settings-bottom');
    tester.view.resetViewPadding();
    tester.view.resetPadding();
  });

  testWidgets('request a system', (tester) async {
    await setup(tester);
    final s = await tester.runAsync(() => store(premium: true));
    await tester.pumpWidget(app(SettingsScreen(store: s!)));
    await settle(tester);
    showModalBottomSheet<void>(
      context: tester.element(find.byType(ListView)),
      isScrollControlled: true,
      builder: (_) => RequestSystemSheet(store: s),
    );
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, 'Atari Lynx');
    await shot(tester, '14-request-system');
  });

  testWidgets('demo: carousel swipe', (tester) async {
    await setup(tester);
    final s = await tester.runAsync(() => store(premium: false));
    await tester.pumpWidget(app(LibraryScreen(store: s!)));
    await settle(tester);
    // A slow drag left, captured frame by frame.
    final gesture = await tester.startGesture(const Offset(300, 450));
    for (var i = 0; i < 24; i++) {
      await gesture.moveBy(const Offset(-10, 0));
      await tester.pump(const Duration(milliseconds: 16));
      await shot(tester, 'demo-swipe-${i.toString().padLeft(2, '0')}', settleFirst: false);
    }
    await gesture.up();
    for (var i = 24; i < 48; i++) {
      await tester.pump(const Duration(milliseconds: 33));
      await shot(tester, 'demo-swipe-${i.toString().padLeft(2, '0')}', settleFirst: false);
    }
  });

  testWidgets('demo: add game sheet', (tester) async {
    await setup(tester);
    final s = await tester.runAsync(() => store(premium: true));
    await tester.pumpWidget(app(LibraryScreen(store: s!)));
    await settle(tester);
    await tester.tap(find.byTooltip('Add game'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, 'Pitfall');
    await shot(tester, 'demo-add-game');
  });

  testWidgets('demo: chart filter', (tester) async {
    await setup(tester);
    final s = await tester.runAsync(() => store(premium: true));
    final game = (await tester.runAsync(() => repo.getGames()))!
        .firstWhere((g) => g.name == 'Missile Command');
    await tester.pumpWidget(app(GameDetailScreen(store: s!, gameId: game.id)));
    await settle(tester);
    await tester.tap(find.text('Game 1 · A'));
    await shot(tester, 'demo-chart-filter');
  });

  testWidgets('settings free', (tester) async {
    await setup(tester);
    final s = await tester.runAsync(() => store(premium: false));
    await tester.pumpWidget(app(SettingsScreen(store: s!)));
    await shot(tester, '12-settings-free');
  });

  for (final (name, lines, accent, right) in [
    ('e-logged-left', [['Your', 'scores,', 'attractively'], ['logged.']], {'attractively'}, false),
    ('e-final', [['Your', 'scores,', 'attractively'], ['logged.']], <String>{}, false),
    ('f-logged-right', [['Your', 'scores,', 'attractively'], ['logged.']], {'attractively'}, true),
  ]) {
    testWidgets('slogan $name', (tester) async {
      await setup(tester);
      await tester.pumpWidget(app(Scaffold(
        backgroundColor: Colors.black,
        body: Stack(fit: StackFit.expand, children: [
          const Image(image: AssetImage('assets/images/burl.jpg'), fit: BoxFit.cover),
          const ColoredBox(color: Color(0x26000000)),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                radius: 0.75,
                colors: [Color(0xB0000000), Color(0x00000000)],
              ),
            ),
          ),
          Center(
            child: FractionallySizedBox(
              widthFactor: 0.76,
              child: AttractModeLogo(
                showSlogan: true,
                sloganLines: lines,
                accentWords: accent,
                rightAlignLastLine: right,
              ),
            ),
          ),
        ]),
      )));
      await tester.runAsync(() => precacheImage(
          const AssetImage('assets/images/burl.jpg'),
          tester.element(find.byType(Scaffold))));
      await shot(tester, 'slogan-$name');
    });
  }

  for (final (name, lines, accent) in [
    ('a-one-line', [['Your', 'scores,', 'attractively', 'logged.']], <String>{}),
    ('b-one-line-blue', [['Your', 'scores,', 'attractively', 'logged.']], {'attractively'}),
    ('c-two-lines', [['Your', 'scores,'], ['attractively', 'logged.']], <String>{}),
    ('d-two-lines-blue', [['Your', 'scores,'], ['attractively', 'logged.']], {'attractively'}),
  ]) {
    testWidgets('slogan $name', (tester) async {
      await setup(tester);
      await tester.pumpWidget(app(Scaffold(
        backgroundColor: Colors.black,
        body: Stack(fit: StackFit.expand, children: [
          const Image(image: AssetImage('assets/images/burl.jpg'), fit: BoxFit.cover),
          const ColoredBox(color: Color(0x26000000)),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                radius: 0.75,
                colors: [Color(0xB0000000), Color(0x00000000)],
              ),
            ),
          ),
          Center(
            child: FractionallySizedBox(
              widthFactor: 0.76,
              child: AttractModeLogo(
                showSlogan: true,
                sloganLines: lines,
                accentWords: accent,
              ),
            ),
          ),
        ]),
      )));
      await tester.runAsync(() => precacheImage(
          const AssetImage('assets/images/burl.jpg'),
          tester.element(find.byType(Scaffold))));
      await shot(tester, 'slogan-$name');
    });
  }

  testWidgets('splash', (tester) async {
    await setup(tester);
    await tester.pumpWidget(app(SplashScreen(
      next: (_) => const SizedBox(),
      duration: const Duration(seconds: 5),
    )));
    await tester.runAsync(() => precacheImage(
        const AssetImage('assets/images/burl.jpg'),
        tester.element(find.byType(Scaffold))));
    await tester.pump(const Duration(seconds: 1));
    await shot(tester, '0-splash', settleFirst: false);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 1));
  });

  for (final art in LogoArt.values) {
    testWidgets('alt art ${art.name}', (tester) async {
      await setup(tester);
      debugLogoArt = art;
      addTearDown(() => debugLogoArt = LogoArt.shipAndSaucer);
      await tester.pumpWidget(app(SplashScreen(
        next: (_) => const SizedBox(),
        duration: const Duration(seconds: 5),
      )));
      await tester.runAsync(() => precacheImage(
          const AssetImage('assets/images/burl.jpg'),
          tester.element(find.byType(Scaffold))));
      await tester.pump(const Duration(seconds: 1));
      await shot(tester, 'alt-splash-${art.name}', settleFirst: false);
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 1));
    });
    testWidgets('alt icon ${art.name}', (tester) async {
      await setup(tester);
      // Icon tile: full-bleed CRT glass with the art in the safe zone.
      await tester.pumpWidget(app(Scaffold(
        backgroundColor: const Color(0xFF1D1F24),
        body: Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(90),
            child: SizedBox(
              width: 360,
              height: 360,
              child: Stack(fit: StackFit.expand, children: [
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(0, -0.04),
                      radius: 0.72,
                      colors: [Color(0xFF0E1F2B), Color(0xFF071019), Color(0xFF020507)],
                      stops: [0, 0.65, 1],
                    ),
                  ),
                ),
                CustomPaint(painter: _IconArt(art)),
              ]),
            ),
          ),
        ),
      )));
      await shot(tester, 'alt-icon-${art.name}');
    });
  }
}


class _IconArt extends CustomPainter {
  _IconArt(this.art);
  final LogoArt art;
  @override
  void paint(Canvas canvas, Size size) {
    final scan = Paint()..color = const Color(0x59000000);
    for (var y = 0.0; y < size.height; y += 2.8) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 1), scan);
    }
    final r = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: size.width * 0.58,
      height: size.height * 0.46,
    );
    if (art == LogoArt.shipAndSaucer) return;
    paintAltArt(canvas, r, art, centreY: true);
  }
  @override
  bool shouldRepaint(_IconArt old) => false;
}
