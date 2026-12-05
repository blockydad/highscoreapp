import 'package:flutter_test/flutter_test.dart';
import 'package:highscoreapp/db.dart';
import 'package:highscoreapp/repository.dart';
import 'package:highscoreapp/services/entitlement_service.dart';
import 'package:highscoreapp/services/media_paths.dart';
import 'package:highscoreapp/services/prefs.dart';
import 'package:highscoreapp/services/screenscraper_service.dart';
import 'package:highscoreapp/services/storage_service.dart';
import 'package:highscoreapp/store.dart';
import 'package:highscoreapp/ui/game_detail_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  testWidgets('a score can be deleted from its delete button after confirming',
      (tester) async {
    MediaPaths.setBaseForTesting('/nonexistent');
    late AppRepository repo;
    late int gameId;
    await tester.runAsync(() async {
      final db = await openAppDatabaseAt(
        inMemoryDatabasePath,
        factory: databaseFactoryFfiNoIsolate,
      );
      repo = AppRepository(db);
      final system = (await repo.getSystems()).first;
      gameId = await repo.addGame(systemId: system.id, name: 'Joust');
      await repo.addScore(gameId: gameId, score: 4200, achievedOn: '2026-12-01');
      await repo.addScore(gameId: gameId, score: 900, achievedOn: '2026-12-02');
    });
    final store = AppStore(
      repo: repo,
      storage: StorageService(),
      screenscraper: ScreenscraperService(),
      entitlements: EntitlementService(backend: BetaTestStore(MemoryPrefs())),
    );

    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
    }

    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: GameDetailScreen(store: store, gameId: gameId)),
    );
    await settle();
    expect(find.text('4,200'), findsOneWidget);
    expect(find.byTooltip('Delete score'), findsNWidgets(2));

    // Cancel keeps the score.
    await tester.tap(find.byTooltip('Delete score').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await settle();
    expect(find.text('4,200'), findsOneWidget);

    // Confirm removes it.
    await tester.tap(find.byTooltip('Delete score').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await settle();
    expect(find.text('4,200'), findsNothing);
    expect(find.text('900'), findsOneWidget);
    final remaining = await tester.runAsync(() => repo.getScores(gameId));
    expect(remaining!.map((s) => s.score), [900]);
    MediaPaths.setBaseForTesting(null);
  });
}
