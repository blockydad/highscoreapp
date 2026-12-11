import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:highscoreapp/db.dart';
import 'package:highscoreapp/models.dart';
import 'package:highscoreapp/repository.dart';
import 'package:highscoreapp/services/entitlement_service.dart';
import 'package:highscoreapp/services/media_paths.dart';
import 'package:highscoreapp/services/prefs.dart';
import 'package:highscoreapp/services/screenscraper_service.dart';
import 'package:highscoreapp/services/storage_service.dart';
import 'package:highscoreapp/services/twin_galaxies/tg_client.dart';
import 'package:highscoreapp/services/twin_galaxies/tg_evidence.dart';
import 'package:highscoreapp/ui/twin_galaxies/tg_evidence_screen.dart';
import 'package:highscoreapp/services/twin_galaxies/tg_models.dart';
import 'package:highscoreapp/services/twin_galaxies/tg_sanitize.dart';
import 'package:highscoreapp/services/twin_galaxies/twin_galaxies_service.dart';
import 'package:highscoreapp/store.dart';
import 'package:highscoreapp/ui/game_detail_screen.dart';
import 'package:highscoreapp/ui/share_card.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// A track shaped like tg_record_list_tracks_v1 returns (made-up rules).
Map<String, Object?> track(
  int id,
  String slug, {
  List<String> truncated = const [],
  Object? rules,
}) => {
  'gameId': 1479,
  'platformId': 5,
  'variationId': id,
  'gameSlug': 'pitfall',
  'platformSlug': 'atari-2600-vcs',
  'variationSlug': slug,
  'title': 'Track $id',
  'acceptsNewScores': true,
  'direction': 'higher',
  'publicRulesRevision': 'a' * 64,
  'rules':
      rules ??
      {
        'track': r'Use default settings.<br />\nMax score is 1,000.',
        'additional': '',
        'platform': '',
      },
  'truncatedFields': truncated,
};

Map<String, Object?> page(
  List<Map<String, Object?>> items,
  int page,
  int? next,
) => {
  'data': {
    'page': page,
    'items': items,
    'total': 6,
    'nextPage': next,
    'pageLimitReached': false,
  },
  'coverage': 'Discovery includes public traditional tracks.',
};

/// A fake TG MCP endpoint. [onCall] answers tools/call by tool name + args.
class FakeTg {
  FakeTg(this.onCall);
  final Map<String, Object?> Function(String tool, Map<String, Object?> args)
  onCall;
  final List<http.Request> requests = [];
  int toolCalls = 0;
  http.Response? next;

  late final client = MockClient((req) async {
    requests.add(req);
    if (next != null) {
      final r = next!;
      next = null;
      return r;
    }
    final body = jsonDecode(req.body) as Map<String, Object?>;
    final method = body['method'];
    if (method == 'initialize') {
      return http.Response(
        jsonEncode({
          'jsonrpc': '2.0',
          'id': body['id'],
          'result': {'protocolVersion': '2025-06-18', 'capabilities': {}},
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    }
    if (method == 'notifications/initialized') return http.Response('', 202);
    toolCalls++;
    final params = body['params'] as Map<String, Object?>;
    final structured = onCall(
      params['name'] as String,
      (params['arguments'] as Map).cast<String, Object?>(),
    );
    return http.Response(
      jsonEncode({
        'jsonrpc': '2.0',
        'id': body['id'],
        'result': {
          'content': [
            {'type': 'text', 'text': jsonEncode(structured)},
          ],
          'structuredContent': structured,
          'isError': false,
        },
      }),
      200,
      headers: {'content-type': 'application/json'},
    );
  });
}

void main() {
  sqfliteFfiInit();

  group('sanitize', () {
    test('keeps the words and lines, drops markup', () {
      expect(
        TgSanitize.toPlainText(
          r'Players must use default settings.           <br />\nMaximum is 114,000 points.<br />\n<br />\nNTSC &amp; PAL',
        ),
        'Players must use default settings.\nMaximum is 114,000 points.\n\nNTSC & PAL',
      );
    });

    test('removes pasted Word style blocks, scripts and comments entirely', () {
      final out = TgSanitize.toPlainText(
        r'Switches are not used. <br />\n      <style> <!--  /* Font Definitions */  @font-face &nbsp;{font-family:"Cambria Math";** --> </style>'
        '<script>alert(1)</script><!-- hidden --><b onclick="x()">Bold</b> text<img src=x onerror=alert(1)>',
      );
      expect(out, 'Switches are not used.\nBold text');
      expect(out, isNot(contains('font')));
      expect(out, isNot(contains('alert')));
    });

    test('unclosed style or script drops the rest', () {
      expect(
        TgSanitize.toPlainText('Rule one.<style>p{color:red}'),
        'Rule one.',
      );
    });

    test('lists become bullets, links keep their address', () {
      expect(
        TgSanitize.toPlainText(
          '<ul><li>One</li><li>Two</li></ul><p>See <a href="https://www.twingalaxies.com/x">the page</a>.</p>'
          '<a href="javascript:alert(1)">bad</a>',
        ),
        '• One\n• Two\nSee the page (https://www.twingalaxies.com/x).\nbad',
      );
    });

    test('entities decode, control and direction characters go', () {
      expect(
        TgSanitize.toPlainText('A&#39;s &lt;3&gt; &#x41; \u202Eevil'),
        "A's <3> A evil",
      );
    });
  });

  group('models', () {
    test('track URL uses platform first, game page uses game first', () {
      final t = TgTrack.fromJson(track(3832, 'ntsc-points'))!;
      expect(
        t.pageUrl,
        'https://www.twingalaxies.com/records/leaderboard/game-performance/atari-2600-vcs/pitfall/ntsc-points',
      );
      final g = TgGameMatch.fromJson({
        'gameId': 1479,
        'platformId': 5,
        'gameSlug': 'pitfall',
        'platformSlug': 'atari-2600-vcs',
        'gameName': 'Pitfall!',
        'platformName': 'Atari 2600 / VCS',
      })!;
      expect(
        g.pageUrl,
        'https://www.twingalaxies.com/games/leaderboard-details/pitfall/atari-2600-vcs',
      );
    });

    test('truncated or missing rule fields mark the track incomplete', () {
      expect(TgTrack.fromJson(track(1, 'a'))!.isComplete, isTrue);
      final cut = TgTrack.fromJson(
        track(1, 'a', truncated: ['rules.additional']),
      )!;
      expect(cut.isComplete, isFalse);
      expect(cut.incompleteFields, ['rules.additional']);
      final missing = TgTrack.fromJson(track(1, 'a', rules: {'track': 'x'}))!;
      expect(missing.isComplete, isFalse);
      expect(missing.missingRuleFields, ['rules.additional', 'rules.platform']);
      final extra = {
        ...track(1, 'a'),
        'unavailableFields': ['rules.platform'],
      };
      expect(TgTrack.fromJson(extra)!.isComplete, isFalse);
    });
  });

  group('client', () {
    test('only the two approved tools can be called', () async {
      final tg = FakeTg((_, _) => page([], 1, null));
      final c = TgClient(httpClient: tg.client);
      expect(() => c.callTool('tg_read_first_visit', {}), throwsArgumentError);
      expect(tg.requests, isEmpty);
    });

    test(
      'initializes once, sends no Origin header, returns structured content',
      () async {
        final tg = FakeTg((tool, args) => page([track(1, 'a')], 1, null));
        final c = TgClient(httpClient: tg.client);
        final r1 = await c.callTool('tg_record_list_tracks_v1', {'gameId': 1});
        await c.callTool('tg_record_list_tracks_v1', {'gameId': 1});
        expect((r1['data'] as Map)['page'], 1);
        final methods = tg.requests
            .map((r) => (jsonDecode(r.body) as Map)['method'])
            .toList();
        expect(methods, [
          'initialize',
          'notifications/initialized',
          'tools/call',
          'tools/call',
        ]);
        for (final r in tg.requests) {
          expect(
            r.headers.keys.map((k) => k.toLowerCase()),
            isNot(contains('origin')),
          );
        }
      },
    );

    test('reads a reply sent as server-sent events', () async {
      final tg = FakeTg((_, _) => {});
      final c = TgClient(httpClient: tg.client);
      // Initialize normally, then answer the tool call as SSE.
      await c.callTool('tg_record_search_games_v1', {'query': 'xx'});
      tg.next = http.Response(
        'event: message\ndata: ${jsonEncode({
          'jsonrpc': '2.0',
          'id': 3,
          'result': {
            'structuredContent': {'ok': 1},
            'isError': false,
          },
        })}\n\n',
        200,
        headers: {'content-type': 'text/event-stream'},
      );
      expect(await c.callTool('tg_record_search_games_v1', {'query': 'xx'}), {
        'ok': 1,
      });
    });

    test('a 429 with Retry-After blocks every call until it passes', () async {
      var now = DateTime(2026, 12, 9, 12);
      final tg = FakeTg((_, _) => page([], 1, null));
      final c = TgClient(httpClient: tg.client, clock: () => now);
      await c.callTool('tg_record_search_games_v1', {'query': 'xx'});
      tg.next = http.Response('slow down', 429, headers: {'retry-after': '30'});
      await expectLater(
        c.callTool('tg_record_search_games_v1', {'query': 'xx'}),
        throwsA(isA<TgRateLimited>()),
      );
      final sent = tg.requests.length;
      now = now.add(const Duration(seconds: 10));
      await expectLater(
        c.callTool('tg_record_search_games_v1', {'query': 'xx'}),
        throwsA(
          isA<TgRateLimited>().having(
            (e) => e.retryAfter.inSeconds,
            'wait',
            20,
          ),
        ),
      );
      expect(tg.requests.length, sent, reason: 'no request while blocked');
      now = now.add(const Duration(seconds: 21));
      await c.callTool('tg_record_search_games_v1', {'query': 'xx'});
      expect(tg.requests.length, sent + 1);
    });

    test('Retry-After as an HTTP date', () {
      final now = DateTime.utc(2026, 12, 9, 12);
      expect(
        TgClient.parseRetryAfter('Wed, 09 Dec 2026 12:00:45 GMT', now),
        const Duration(seconds: 45),
      );
    });

    test('stays under its own per-minute ceiling', () async {
      var now = DateTime(2026, 12, 9, 12);
      final tg = FakeTg((_, _) => page([], 1, null));
      final c = TgClient(httpClient: tg.client, clock: () => now);
      // initialize + notification use 2 of the budget.
      for (var i = 0; i < TgClient.maxRequestsPerMinute - 2; i++) {
        await c.callTool('tg_record_search_games_v1', {'query': 'xx'});
      }
      expect(tg.requests.length, TgClient.maxRequestsPerMinute);
      await expectLater(
        c.callTool('tg_record_search_games_v1', {'query': 'xx'}),
        throwsA(isA<TgRateLimited>()),
      );
      expect(tg.requests.length, TgClient.maxRequestsPerMinute);
      now = now.add(const Duration(minutes: 1));
      await c.callTool('tg_record_search_games_v1', {'query': 'xx'});
    });

    test('a tool error is reported, not treated as data', () async {
      final tg = FakeTg((_, _) => {});
      final c = TgClient(httpClient: tg.client);
      await c.callTool('tg_record_search_games_v1', {'query': 'xx'});
      tg.next = http.Response(
        jsonEncode({
          'jsonrpc': '2.0',
          'id': 3,
          'result': {
            'content': [
              {'type': 'text', 'text': 'bad gameSlug'},
            ],
            'isError': true,
          },
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
      await expectLater(
        c.callTool('tg_record_search_games_v1', {'query': 'xx'}),
        throwsA(
          isA<TgException>().having(
            (e) => e.message,
            'message',
            contains('bad gameSlug'),
          ),
        ),
      );
    });
  });

  group('service and storage', () {
    late AppRepository repo;
    setUp(() async {
      final db = await openAppDatabaseAt(
        inMemoryDatabasePath,
        factory: databaseFactoryFfiNoIsolate,
      );
      repo = AppRepository(db);
    });

    test('rules are cached for a day, then fetched again', () async {
      var now = DateTime(2026, 12, 9, 12);
      final tg = FakeTg(
        (tool, args) => (args['page'] ?? 1) == 1
            ? page([track(1, 'a'), track(2, 'b')], 1, 2)
            : page([track(3, 'c')], 2, null),
      );
      final svc = TwinGalaxiesService(
        repo: repo,
        client: TgClient(httpClient: tg.client, clock: () => now),
        clock: () => now,
      );
      const link = TgLink(
        gameId: 1,
        tgGameId: 1479,
        tgPlatformId: 5,
        tgVariationId: 3,
        gameSlug: 'pitfall',
        platformSlug: 'atari-2600-vcs',
        variationSlug: 'c',
        trackTitle: 'Track 3',
        platformName: 'Atari 2600 / VCS',
        linkedAt: '',
      );
      final first = await svc.rulesFor(link);
      expect(first!.value.variationId, 3, reason: 'follows nextPage to page 2');
      expect(first.fromCache, isFalse);
      expect(tg.toolCalls, 2);

      now = now.add(const Duration(hours: 23));
      final again = await svc.rulesFor(link);
      expect(again!.fromCache, isTrue);
      expect(tg.toolCalls, 2);

      now = now.add(const Duration(hours: 2));
      final fresh = await svc.rulesFor(link);
      expect(fresh!.fromCache, isFalse);
      expect(tg.toolCalls, 4);

      await svc.rulesFor(link, refresh: true);
      expect(tg.toolCalls, 6);
    });

    test('a track TG no longer lists comes back as null', () async {
      final tg = FakeTg((_, _) => page([track(1, 'a')], 1, null));
      final svc = TwinGalaxiesService(
        repo: repo,
        client: TgClient(httpClient: tg.client),
      );
      const link = TgLink(
        gameId: 1,
        tgGameId: 1479,
        tgPlatformId: 5,
        tgVariationId: 99,
        gameSlug: 'pitfall',
        platformSlug: 'atari-2600-vcs',
        variationSlug: 'z',
        trackTitle: 'Gone',
        platformName: '',
        linkedAt: '',
      );
      expect(await svc.rulesFor(link), isNull);
    });

    test('links survive a backup, and go when the game is deleted', () async {
      final system = (await repo.getSystems()).first;
      final gameId = await repo.addGame(systemId: system.id, name: 'Pitfall!');
      final svc = TwinGalaxiesService(
        repo: repo,
        client: TgClient(httpClient: FakeTg((_, _) => {}).client),
      );
      await svc.link(
        gameId,
        TgGameMatch.fromJson({
          'gameId': 1479,
          'platformId': 5,
          'gameSlug': 'pitfall',
          'platformSlug': 'atari-2600-vcs',
          'gameName': 'Pitfall!',
          'platformName': 'Atari 2600 / VCS',
        })!,
        TgTrack.fromJson(track(3832, 'ntsc-points'))!,
      );
      final backup =
          jsonDecode(jsonEncode(await repo.exportBackup()))
              as Map<String, Object?>;
      expect((backup['tg_links'] as List).length, 1);
      expect(
        jsonEncode(backup),
        isNot(contains('Use default settings')),
        reason: 'rules are not backed up',
      );

      await repo.clearTgLink(gameId);
      await repo.importBackup(backup);
      final restored = await repo.getTgLink(gameId);
      expect(restored?.tgVariationId, 3832);
      expect(
        restored?.pageUrl,
        endsWith('/atari-2600-vcs/pitfall/ntsc-points'),
      );

      // Older backups without tg_links still restore.
      await repo.importBackup({...backup}..remove('tg_links'));
      expect(await repo.getTgLink(gameId), isNull);

      await repo.importBackup(backup);
      await repo.deleteGame(gameId);
      expect(await repo.getTgLink(gameId), isNull);
    });
  });

  group('screens', () {
    Future<(AppStore, int, EntitlementService)> setup(
      WidgetTester tester, {
      bool linked = false,
    }) async {
      MediaPaths.setBaseForTesting('/nonexistent');
      late AppRepository repo;
      late int gameId;
      final entitlements = EntitlementService(
        backend: BetaTestStore(MemoryPrefs()),
      );
      await tester.runAsync(() async {
        final db = await openAppDatabaseAt(
          inMemoryDatabasePath,
          factory: databaseFactoryFfiNoIsolate,
        );
        repo = AppRepository(db);
        final system = (await repo.getSystems()).first;
        gameId = await repo.addGame(systemId: system.id, name: 'Pitfall!');
        await repo.addScore(
          gameId: gameId,
          score: 114000,
          achievedOn: '2026-12-01',
        );
        if (linked) {
          await repo.setTgLink(
            TgLink(
              gameId: gameId,
              tgGameId: 1479,
              tgPlatformId: 5,
              tgVariationId: 3832,
              gameSlug: 'pitfall',
              platformSlug: 'atari-2600-vcs',
              variationSlug: 'ntsc-points',
              trackTitle: 'NTSC (Points)',
              platformName: 'Atari 2600 / VCS',
              linkedAt: '2026-12-09',
            ),
          );
        }
        await entitlements.init();
      });
      final store = AppStore(
        repo: repo,
        storage: StorageService(),
        screenscraper: ScreenscraperService(),
        entitlements: entitlements,
        prefs: MemoryPrefs(),
        twinGalaxies: TwinGalaxiesService(
          repo: repo,
          client: TgClient(
            httpClient: MockClient(
              (_) async => throw StateError('no network in tests'),
            ),
          ),
        ),
      );
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      addTearDown(() => MediaPaths.setBaseForTesting(null));
      return (store, gameId, entitlements);
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
    }

    testWidgets(
      'unlinked game offers Find on Twin Galaxies, gated for free users',
      (tester) async {
        final (store, gameId, _) = await setup(tester);
        await tester.pumpWidget(
          MaterialApp(
            home: GameDetailScreen(store: store, gameId: gameId),
          ),
        );
        await settle(tester);
        expect(find.byKey(const ValueKey('tg-find')), findsOneWidget);
        expect(find.byKey(const ValueKey('tg-journal-notice')), findsNothing);
        await tester.tap(find.byKey(const ValueKey('tg-find')));
        await tester.pumpAndSettle();
        expect(find.text('Know the record rules'), findsOneWidget);
      },
    );

    testWidgets(
      'linked game labels scores as journal entries with attribution',
      (tester) async {
        final (store, gameId, _) = await setup(tester, linked: true);
        await tester.pumpWidget(
          MaterialApp(
            home: GameDetailScreen(store: store, gameId: gameId),
          ),
        );
        await settle(tester);
        expect(find.text('NTSC (Points)'), findsOneWidget);
        expect(find.text(tgJournalNotice), findsOneWidget);
        expect(find.text(tgAttribution), findsOneWidget);
        expect(find.textContaining('Twin Galaxies logo'), findsNothing);
      },
    );

    testWidgets('the track card folds away and stays folded', (tester) async {
      final (store, gameId, _) = await setup(tester, linked: true);
      await tester.pumpWidget(
        MaterialApp(
          home: GameDetailScreen(store: store, gameId: gameId),
        ),
      );
      await settle(tester);
      expect(find.byKey(const ValueKey('tg-linked')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('tg-collapse')));
      await settle(tester);
      expect(find.byKey(const ValueKey('tg-linked')), findsNothing);
      expect(find.byKey(const ValueKey('tg-linked-collapsed')), findsOneWidget);
      // Reopening the game keeps it folded.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        MaterialApp(
          home: GameDetailScreen(store: store, gameId: gameId),
        ),
      );
      await settle(tester);
      expect(find.byKey(const ValueKey('tg-linked-collapsed')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('tg-linked-collapsed')));
      await settle(tester);
      expect(find.byKey(const ValueKey('tg-linked')), findsOneWidget);
    });

    testWidgets('share card carries the journal notice only when linked', (
      tester,
    ) async {
      final game = Game(id: 1, systemId: 1, name: 'Pitfall!', createdAt: '');
      final score = ScoreEntry(
        id: 1,
        gameId: 1,
        score: 114000,
        achievedOn: '2026-12-01',
        createdAt: '',
      );
      for (final linked in [false, true]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: ShareCard(
                game: game,
                system: null,
                score: score,
                isPersonalBest: true,
                journalNotice: linked,
              ),
            ),
          ),
        );
        expect(
          find.text(tgJournalNotice),
          linked ? findsOneWidget : findsNothing,
        );
      }
    });
  });

  group('evidence planner', () {
    final t = TgTrack.fromJson(
      track(3832, 'ntsc-points'),
    )!.withCatalogSite('main');

    test('sends only schema identifiers and picked answers', () {
      final args = evidenceRequest(t, {
        'settings': 'match',
        'play': 'continuous',
        'bogus': 'x',
        'rules': 'not-an-option',
      });
      expect(args, {
        'variationId': 3832,
        'rulesTrackId': 3832,
        'publicRulesRevision': 'a' * 64,
        'catalogSite': 'main',
        'target': 'main',
        'entries': 'open',
        'settings': 'match',
        'play': 'continuous',
      });
      expect(evidenceRequestFields.containsAll(args.keys), isTrue);
      expect(args.keys, isNot(contains('gameId')));
    });

    test('a bad revision is never sent, skipped answers stay out', () {
      final raw = {...track(1, 'a'), 'publicRulesRevision': 'not-hex'};
      final args = evidenceRequest(TgTrack.fromJson(raw)!, {});
      expect(args, {
        'variationId': 1,
        'rulesTrackId': 1,
        'target': 'main',
        'entries': 'open',
      });
    });

    test('video-only answers are dropped when the run is not a video', () {
      final args = evidenceRequest(t, {
        'evidenceMethod': 'alternative_unconfirmed',
        'play': 'unknown',
        'prior': 'outcome_unknown',
        'trackProof': 'unknown',
      });
      expect(args.keys, isNot(contains('play')));
      expect(args.keys, isNot(contains('prior')));
      expect(args['trackProof'], 'unknown');
      expect(evidenceRequest(t, {'prior': 'pending'})['prior'], 'pending');
    });

    test('codes read as plain words', () {
      expect(
        tgPlainText('applicable_rule_edition'),
        'Which rules applied on the day you played',
      );
      expect(tgPlainText('gap_in_play'), isNot(contains('_')));
      expect(tgPlainText('Check setup_timestamp first.'), isNot(contains('_')));
      expect(tgListTitles['missing'], 'Still missing');
      const e = TgToolError(
        'x',
        detail: '{"code":"inconsistent_evidence_inputs"}',
      );
      expect(e.code, 'inconsistent_evidence_inputs');
      expect(
        evidenceConflicts({'rules': 'incomplete', 'settings': 'match'}),
        hasLength(1),
      );
      expect(evidenceConflicts({}), isEmpty);
    });

    test('canonicalUrl from TG wins over the built link, only on TG', () {
      final c = TgTrack.fromJson({
        ...track(1, 'a'),
        'canonicalUrl': 'https://www.twingalaxies.com/t/1',
      })!;
      expect(c.pageUrl, 'https://www.twingalaxies.com/t/1');
      final evil = TgTrack.fromJson({
        ...track(1, 'a'),
        'canonicalUrl': 'https://evil.example/t/1',
      })!;
      expect(evil.pageUrl, contains('twingalaxies.com/records/'));
    });

    test('answers: saved, reset, cleared by unlink, never backed up', () async {
      final db = await openAppDatabaseAt(
        inMemoryDatabasePath,
        factory: databaseFactoryFfiNoIsolate,
      );
      final repo = AppRepository(db);
      final system = (await repo.getSystems()).first;
      final g1 = await repo.addGame(systemId: system.id, name: 'A');
      final g2 = await repo.addGame(systemId: system.id, name: 'B');
      await repo.setEvidenceAnswers(g1, 3832, {'play': 'gap'});
      await repo.setEvidenceAnswers(g2, 3832, {'play': 'continuous'});
      expect((await repo.getEvidenceAnswers(g1))!.answers, {'play': 'gap'});
      final backup = jsonEncode(await repo.exportBackup());
      expect(backup, isNot(contains('continuous')));
      await repo.clearEvidenceAnswers(g1);
      expect(await repo.getEvidenceAnswers(g1), isNull);
      expect(await repo.getEvidenceAnswers(g2), isNotNull);
      await repo.clearTgLink(g2);
      expect(await repo.getEvidenceAnswers(g2), isNull);
      await repo.setEvidenceAnswers(g1, 1, {'a': 'b'});
      await repo.setEvidenceAnswers(g2, 1, {'a': 'b'});
      expect(await repo.clearAllEvidenceAnswers(), 2);
    });

    testWidgets('screen shows TG wording, storage notice and the reply', (
      tester,
    ) async {
      MediaPaths.setBaseForTesting('/nonexistent');
      addTearDown(() => MediaPaths.setBaseForTesting(null));
      late AppRepository repo;
      late int gameId;
      final sent = <Map<String, Object?>>[];
      final tg = FakeTg((tool, args) {
        if (tool == 'tg_plan_recording_evidence') {
          sent.add(args);
          // Shaped like a real reply Josh got (Dec 10).
          return {
            'data': {
              'outcome': 'reconcile_existing_attempt',
              'next':
                  'The earlier entry is pending. Return to the original '
                  'submission; a provisional placement is not an accepted '
                  'rank. Do not resend it.',
              'catalogSite': 'main',
              'siteQuestion':
                  'Is this for the MAIN scoreboard or for a Dev1 test?',
              'variationId': 2763,
              'basis': 'caller_reported_only',
              'openQuestions': ['Show the difficulty switch at the start.'],
              'missing': ['applicable_rule_edition', 'track_specific_evidence'],
              'ruleBasis': {
                'variationId': 2763,
                'observationChecksum': 'b' * 64,
                'accountRead': false,
              },
              'prior': {'state': 'pending', 'mayRetry': false},
            },
          };
        }
        return page([track(3832, 'ntsc-points')], 1, null);
      });
      final entitlements = EntitlementService(
        backend: BetaTestStore(MemoryPrefs()),
      );
      await tester.runAsync(() async {
        final db = await openAppDatabaseAt(
          inMemoryDatabasePath,
          factory: databaseFactoryFfiNoIsolate,
        );
        repo = AppRepository(db);
        final system = (await repo.getSystems()).first;
        gameId = await repo.addGame(systemId: system.id, name: 'Pitfall!');
        // The in-memory database is shared across tests: start uncached.
        await repo.tgCachePrune(
          Duration.zero,
          DateTime.now().add(const Duration(days: 1)),
        );
        await entitlements.init();
        await entitlements.purchasePremium();
      });
      final store = AppStore(
        repo: repo,
        storage: StorageService(),
        screenscraper: ScreenscraperService(),
        entitlements: entitlements,
        twinGalaxies: TwinGalaxiesService(
          repo: repo,
          client: TgClient(httpClient: tg.client),
        ),
      );
      final link = TgLink(
        gameId: gameId,
        tgGameId: 1479,
        tgPlatformId: 5,
        tgVariationId: 3832,
        gameSlug: 'pitfall',
        platformSlug: 'atari-2600-vcs',
        variationSlug: 'ntsc-points',
        trackTitle: 'NTSC (Points)',
        platformName: 'Atari 2600 / VCS',
        linkedAt: '',
      );
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: TgEvidenceScreen(store: store, link: link),
        ),
      );
      Future<void> settle() async {
        for (var i = 0; i < 6; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
        }
      }

      await settle();
      expect(find.byKey(const ValueKey('tg-answers-stored')), findsOneWidget);
      // One question at a time: skip to "play" (the 5th), answer it, and
      // skip the rest to the review.
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.byKey(const ValueKey('tg-q-next')));
        await settle();
      }
      expect(find.byKey(const ValueKey('tg-q-help-play')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('tg-q-play-gap')));
      await settle();
      final saved = await tester.runAsync(
        () => repo.getEvidenceAnswers(gameId),
      );
      expect(saved!.answers, {'play': 'gap'});
      while (find.byKey(const ValueKey('tg-q-next')).evaluate().isNotEmpty) {
        await tester.tap(find.byKey(const ValueKey('tg-q-next')));
        await settle();
      }
      await tester.tap(find.byKey(const ValueKey('tg-evidence-ask')));
      await settle();
      expect(sent.single['play'], 'gap');
      expect(sent.single.containsKey('gameId'), isFalse);
      expect(
        find.text('• Show the difficulty switch at the start.'),
        findsOneWidget,
      );
      expect(find.text('You already have an attempt for this'), findsOneWidget);
      expect(
        find.textContaining('The earlier entry is pending.'),
        findsOneWidget,
      );
      expect(find.textContaining('Earlier attempt: Pending'), findsOneWidget);
      expect(find.textContaining('MAIN scoreboard'), findsOneWidget);
      expect(
        find.textContaining('b' * 20),
        findsNothing,
        reason: 'technical fields are not shown',
      );
      expect(find.textContaining('reconcile_existing'), findsNothing);
      expect(find.text('Still missing'), findsOneWidget);
      expect(
        find.text('• Which rules applied on the day you played'),
        findsOneWidget,
      );
      expect(find.textContaining('applicable_rule'), findsNothing);
      await tester.scrollUntilVisible(find.text(tgEvidenceDisclaimer), 300);
      expect(find.text(tgEvidenceDisclaimer), findsOneWidget);
      expect(find.text(tgConfirmRules), findsNothing);
    });

    test(
      'the explainer is due again for each new link and after delete-all',
      () async {
        final prefs = MemoryPrefs();
        final store = AppStore(
          repo: _NoRepo(),
          storage: StorageService(),
          screenscraper: ScreenscraperService(),
          entitlements: EntitlementService(backend: BetaTestStore(prefs)),
          prefs: prefs,
        );
        TgLink linkAt(String at) => TgLink(
          gameId: 7,
          tgGameId: 1,
          tgPlatformId: 5,
          tgVariationId: 3832,
          gameSlug: 'g',
          platformSlug: 'p',
          variationSlug: 'v',
          trackTitle: 't',
          platformName: 'n',
          linkedAt: at,
        );
        final first = await evidenceIntroStamp(store, linkAt('2026-12-11T01'));
        await prefs.setString(evidenceIntroKey(7), first);
        expect(await evidenceIntroStamp(store, linkAt('2026-12-11T01')), first);
        // Unlinked and linked again: a new link, so it shows again.
        expect(
          await evidenceIntroStamp(store, linkAt('2026-12-11T02')),
          isNot(first),
        );
        await resetEvidenceIntros(store);
        expect(
          await evidenceIntroStamp(store, linkAt('2026-12-11T01')),
          isNot(first),
        );
      },
    );
  });
}

class _NoRepo implements AppRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
