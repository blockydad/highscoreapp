import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:highscoreapp/db.dart';
import 'package:highscoreapp/repository.dart';
import 'package:highscoreapp/services/entitlement_service.dart';
import 'package:highscoreapp/services/media_paths.dart';
import 'package:highscoreapp/services/prefs.dart';
import 'package:highscoreapp/services/screenscraper_service.dart';
import 'package:highscoreapp/services/storage_service.dart';
import 'package:highscoreapp/store.dart';
import 'package:highscoreapp/ui/library_screen.dart';
import 'package:highscoreapp/ui/system_carousel.dart';
import 'package:highscoreapp/ui/system_games_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late AppRepository repo;
  late int gameId;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pumpAndSettle();
    }
  }

  Future<void> pumpLibrary(WidgetTester tester) async {
    MediaPaths.setBaseForTesting('/nonexistent');
    addTearDown(() => MediaPaths.setBaseForTesting(null));
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      // A fresh database per test (the shared in-memory one leaks between tests).
      final db = await openAppDatabaseAt(
        '${Directory.systemTemp.createTempSync('gj').path}/t.db',
        factory: databaseFactoryFfiNoIsolate,
      );
      repo = AppRepository(db);
      final c64 = (await repo.getSystems()).singleWhere(
        (s) => s.name == 'Commodore 64',
      );
      gameId = await repo.addGame(systemId: c64.id, name: 'Impossibel Mission');
    });
    final store = AppStore(
      repo: repo,
      storage: StorageService(),
      screenscraper: ScreenscraperService(),
      entitlements: EntitlementService(backend: BetaTestStore(MemoryPrefs())),
    );
    await tester.pumpWidget(MaterialApp(home: LibraryScreen(store: store)));
    await settle(tester);
    // The title bar shows the logo rather than plain text.
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.bySemanticsLabel('Attract Mode'),
      ),
      findsOneWidget,
    );
    // Home shows only systems that have games: one card, Commodore 64.
    expect(find.byType(SystemCard), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is SystemCard && w.summary.system.name == 'Commodore 64',
      ),
      findsOneWidget,
    );
    expect(find.text('1 game'), findsOneWidget); // count only, no best score
    // Tapping the centered card opens that system's games.
    await tester.tap(find.byType(SystemCard));
    await settle(tester);
    expect(find.byType(SystemGamesScreen), findsOneWidget);
    expect(find.text('Impossibel Mission'), findsOneWidget);
    // The settings cog is on every screen but Settings itself.
    expect(find.byTooltip('Settings'), findsOneWidget);
  }

  Future<void> openMenu(WidgetTester tester) async {
    await tester.longPress(find.text('Impossibel Mission'));
    await settle(tester);
    expect(find.text('Add new score'), findsOneWidget);
    expect(find.text('Configure'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
  }

  testWidgets('long press > Delete asks first; Cancel keeps, Yes deletes', (
    tester,
  ) async {
    await pumpLibrary(tester);

    await openMenu(tester);
    await tester.tap(find.text('Delete'));
    await settle(tester);
    expect(
      find.text('You are about to delete this game entirely. Continue?'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(find.text('Impossibel Mission'), findsOneWidget);

    await openMenu(tester);
    await tester.tap(find.text('Delete'));
    await settle(tester);
    await tester.tap(find.text('Yes'));
    await settle(tester);
    expect(find.text('Impossibel Mission'), findsNothing);
    expect(await tester.runAsync(() => repo.getGames()), isEmpty);
  });

  testWidgets('Back to Journal returns home from a game', (tester) async {
    await pumpLibrary(tester);
    await tester.tap(find.text('Impossibel Mission'));
    await settle(tester);
    expect(find.text('Add high score'), findsOneWidget);
    expect(find.byTooltip('Settings'), findsOneWidget);
    await tester.tap(find.text('Back to Journal'));
    await settle(tester);
    expect(find.byType(SystemCard), findsOneWidget);
    expect(find.text('Back to Journal'), findsNothing);
  });

  testWidgets('long press > Configure fixes the name', (tester) async {
    await pumpLibrary(tester);
    await openMenu(tester);
    await tester.tap(find.text('Configure'));
    await settle(tester);
    expect(find.text('Configure game'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Impossibel Mission'),
      'Impossible Mission',
    );
    await tester.tap(find.text('Save changes'));
    await settle(tester);
    final game = (await tester.runAsync(() => repo.getGame(gameId)))!;
    expect(game.name, 'Impossible Mission');
    final system = await tester.runAsync(() => repo.getSystem(game.systemId));
    expect(system!.name, 'Commodore 64'); // system unchanged
    expect(find.text('Impossible Mission'), findsOneWidget);
  });

  testWidgets(
    'long press > Add new score: mode and difficulty are plain text',
    (tester) async {
      await pumpLibrary(tester);
      await openMenu(tester);
      await tester.tap(find.text('Add new score'));
      await settle(tester);
      expect(find.text('Add high score'), findsOneWidget);
      expect(find.byType(DropdownButtonFormField<int>), findsNothing);

      await tester.enterText(
        find.widgetWithText(TextField, 'Score *'),
        '12,500',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Game mode (optional)'),
        'Game 3',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Difficulty level (optional)'),
        'B',
      );
      await tester.tap(find.text('Save score'));
      await settle(tester);

      final scores = (await tester.runAsync(() => repo.getScores(gameId)))!;
      expect(scores.single.score, 12500);
      expect(scores.single.modeLabel, 'Game 3');
      expect(scores.single.difficultyLabel, 'B');
    },
  );

  testWidgets('a fresh journal shows the empty-state hint', (tester) async {
    MediaPaths.setBaseForTesting('/nonexistent');
    addTearDown(() => MediaPaths.setBaseForTesting(null));
    late AppRepository empty;
    await tester.runAsync(() async {
      empty = AppRepository(
        await openAppDatabaseAt(
          '${Directory.systemTemp.createTempSync('gj').path}/e.db',
          factory: databaseFactoryFfiNoIsolate,
        ),
      );
    });
    final store = AppStore(
      repo: empty,
      storage: StorageService(),
      screenscraper: ScreenscraperService(),
      entitlements: EntitlementService(backend: BetaTestStore(MemoryPrefs())),
    );
    await tester.pumpWidget(MaterialApp(home: LibraryScreen(store: store)));
    await settle(tester);
    expect(find.text("You haven't added any games yet!"), findsOneWidget);
    expect(find.byType(EmptyJournalHint), findsOneWidget);
    expect(find.byType(SystemCard), findsNothing);
  });
}
