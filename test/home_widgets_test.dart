import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:highscoreapp/db.dart';
import 'package:highscoreapp/repository.dart';
import 'package:highscoreapp/services/home_widgets.dart';
import 'package:highscoreapp/services/media_paths.dart';
import 'package:highscoreapp/ui/widget_config.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  Future<AppRepository> repoWithScores() async {
    final db = await openAppDatabaseAt(
      '${Directory.systemTemp.createTempSync('widgets').path}/t.db',
      factory: databaseFactoryFfiNoIsolate,
    );
    final repo = AppRepository(db);
    final systems = await repo.getSystems();
    final a2600 = systems.firstWhere((s) => s.seedKey == 'atari-2600');
    final lynx = systems.firstWhere((s) => s.seedKey == 'atari-lynx');
    final missile = await repo.addGame(systemId: a2600.id, name: 'Missile Command');
    await repo.addScore(gameId: missile, score: 21900, achievedOn: '2026-05-02');
    await repo.addScore(gameId: missile, score: 23450, achievedOn: '2026-04-12');
    final cali = await repo.addGame(systemId: lynx.id, name: 'California Games');
    await repo.addScore(gameId: cali, score: 1200, achievedOn: '2026-06-01');
    await repo.addGame(systemId: a2600.id, name: 'Pitfall!'); // no scores
    return repo;
  }

  test('the widget feed lists each scored game once, newest best first',
      () async {
    MediaPaths.setBaseForTesting('/nonexistent');
    addTearDown(() => MediaPaths.setBaseForTesting(null));
    final feed = await HomeWidgets.buildFeed(await repoWithScores());
    final games = (feed['games'] as List).cast<Map<String, Object?>>();
    expect(games.map((g) => g['name']), ['California Games', 'Missile Command']);
    final missile = games[1];
    expect(missile['system'], 'atari-2600');
    expect(missile['systemName'], 'ATARI 2600');
    expect(missile['score'], '23,450');
    expect(missile['date'], 'APR 12, 2026');
    expect(missile['art'], isNull);
  });

  test('publish writes the feed under the documents directory', () async {
    final base = Directory.systemTemp.createTempSync('docs').path;
    MediaPaths.setBaseForTesting(base);
    addTearDown(() => MediaPaths.setBaseForTesting(null));
    await HomeWidgets.publish(await repoWithScores());
    final file = File('$base/widgets/feed.json');
    expect(file.existsSync(), isTrue);
    expect(file.readAsStringSync(), contains('Missile Command'));
  });

  testWidgets('marquee setup defaults to All systems and returns the pick',
      (tester) async {
    late AppRepository repo;
    await tester.runAsync(() async => repo = await repoWithScores());
    final systems = (await tester.runAsync(repo.getSystems))!;
    String? picked = 'unset';
    await tester.pumpWidget(
      MaterialApp(
        home: WidgetConfigScreen(
          systems: systems,
          onDone: (key) async => picked = key,
        ),
      ),
    );
    expect(find.text('SELECT SYSTEM'), findsOneWidget);
    expect(find.text('All systems'), findsOneWidget);
    await tester.tap(find.byKey(const Key('addWidget')));
    await tester.pump();
    expect(picked, isNull);

    picked = 'unset';
    await tester.pumpWidget(
      MaterialApp(
        home: WidgetConfigScreen(
          key: const Key('second'),
          systems: systems,
          onDone: (key) async => picked = key,
        ),
      ),
    );
    await tester.tap(find.text('Atari 2600'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('addWidget')));
    await tester.pump();
    expect(picked, 'atari-2600');
  });
}
