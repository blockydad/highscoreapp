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
import 'package:highscoreapp/ui/game_detail_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  testWidgets('long-press a score to edit it in place', (tester) async {
    MediaPaths.setBaseForTesting('/nonexistent');
    addTearDown(() => MediaPaths.setBaseForTesting(null));
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    late AppRepository repo;
    late int gameId;
    await tester.runAsync(() async {
      final db = await openAppDatabaseAt(
        '${Directory.systemTemp.createTempSync('edit').path}/t.db',
        factory: databaseFactoryFfiNoIsolate,
      );
      repo = AppRepository(db);
      final system = (await repo.getSystems()).first;
      gameId = await repo.addGame(systemId: system.id, name: 'Joust');
      final mode = await repo.getOrCreateMode(gameId, 'Expert');
      await repo.addScore(
        gameId: gameId,
        score: 42000,
        modeId: mode,
        playedOn: 'fpga',
        controller: 'Wico Bat Handle',
        achievedOn: '2026-12-01',
      );
    });
    final store = AppStore(
      repo: repo,
      storage: StorageService(),
      screenscraper: ScreenscraperService(),
      entitlements: EntitlementService(backend: BetaTestStore(MemoryPrefs())),
    );
    Future<void> settle() async {
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pumpAndSettle();
      }
    }

    await tester.pumpWidget(
      MaterialApp(home: GameDetailScreen(store: store, gameId: gameId)),
    );
    await settle();
    expect(find.textContaining('Where: FPGA'), findsOneWidget);
    expect(find.textContaining('Controller: Wico Bat Handle'), findsOneWidget);
    await tester.longPress(find.text('42,000'));
    await settle();
    expect(find.text('Edit high score'), findsOneWidget);
    // Prefilled with the score as entered.
    expect(find.widgetWithText(TextField, '42000'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Expert'), findsOneWidget);

    expect(find.text('FPGA'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Wico Bat Handle'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, '42000'), '24000');
    await tester.enterText(
      find.widgetWithText(TextField, 'Wico Bat Handle'),
      '  ',
    );
    await tester.tap(find.text('Save changes'));
    await settle();

    expect(find.text('24,000'), findsOneWidget);
    expect(find.text('42,000'), findsNothing);
    final scores = (await tester.runAsync(() => repo.getScores(gameId)))!;
    expect(scores.single.score, 24000);
    expect(scores.single.modeLabel, 'Expert');
    expect(scores.single.achievedOn, '2026-12-01');
    expect(scores.single.playedOn, 'fpga');
    expect(scores.single.playedOnLabel, 'FPGA');
    expect(scores.single.controller, isNull);
  });
}
