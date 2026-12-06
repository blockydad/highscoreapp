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
import 'package:highscoreapp/ui/rooms/rooms_screen.dart';
import 'package:highscoreapp/ui/system_carousel.dart';
import 'package:highscoreapp/ui/wide_system_carousel.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  testWidgets('the home layout toggle switches to wide cards and is remembered',
      (tester) async {
    MediaPaths.setBaseForTesting('/nonexistent');
    addTearDown(() => MediaPaths.setBaseForTesting(null));
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    late AppRepository repo;
    await tester.runAsync(() async {
      final db = await openAppDatabaseAt(
        '${Directory.systemTemp.createTempSync('home').path}/t.db',
        factory: databaseFactoryFfiNoIsolate,
      );
      repo = AppRepository(db);
      final systems = await repo.getSystems();
      for (final s in systems.take(4)) {
        await repo.addGame(systemId: s.id, name: 'Game ${s.id}');
      }
    });
    final prefs = MemoryPrefs();
    AppStore makeStore() => AppStore(
          repo: repo,
          storage: StorageService(),
          screenscraper: ScreenscraperService(),
          entitlements:
              EntitlementService(backend: BetaTestStore(MemoryPrefs())),
          prefs: prefs,
        );
    Future<void> settle() async {
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    final firstStore = makeStore();
    await tester.pumpWidget(MaterialApp(home: LibraryScreen(store: firstStore)));
    await settle();
    expect(find.byType(SystemCard), findsWidgets);

    // The couch shows up as soon as the Game Rooms preview is turned on.
    expect(find.byType(GameRoomsButton), findsNothing);
    await tester.runAsync(() => firstStore.rooms.setPreview(true));
    await tester.pump();
    expect(find.byType(GameRoomsButton), findsOneWidget);
    await tester.runAsync(() => firstStore.rooms.setPreview(false));
    await tester.pump();
    expect(find.byType(GameRoomsButton), findsNothing);
    expect(find.byType(WideSystemCard), findsNothing);

    // Flip layout lives in the gear's menu.
    await tester.tap(find.byKey(const Key('home-gear-menu')));
    await settle();
    expect(find.text('Settings'), findsOneWidget);
    await tester.tap(find.byKey(const Key('home-layout-toggle')));
    await settle();
    expect(find.byType(WideSystemCard), findsWidgets);
    expect(find.byType(SystemCard), findsNothing);
    expect(await prefs.getString('home_layout'), 'wide');

    // A fresh home screen opens in the layout last chosen.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(MaterialApp(home: LibraryScreen(store: makeStore())));
    await settle();
    expect(find.byType(WideSystemCard), findsWidgets);

    // Tapping the card in focus opens that system.
    final first = find.byType(WideSystemCard).first;
    await tester.tap(first);
    await settle();
    expect(find.byType(WideSystemCard), findsNothing);
  });
}
