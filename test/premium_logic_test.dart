import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:highscoreapp/services/entitlement_service.dart';
import 'package:highscoreapp/services/libretro_boxart_service.dart';
import 'package:highscoreapp/services/plan_limits.dart';
import 'package:highscoreapp/services/prefs.dart';
import 'package:highscoreapp/services/system_request_service.dart';

void main() {
  group('free plan limits', () {
    test('a new user can add to any system', () {
      expect(
        PlanLimits.checkAddGame(
          premium: false,
          gamesPerSystem: {},
          systemId: 5,
        ),
        LimitBlock.none,
      );
    });

    test('the first system becomes the only system', () {
      expect(
        PlanLimits.checkAddGame(
          premium: false,
          gamesPerSystem: {5: 3},
          systemId: 5,
        ),
        LimitBlock.none,
      );
      expect(
        PlanLimits.checkAddGame(
          premium: false,
          gamesPerSystem: {5: 3},
          systemId: 6,
        ),
        LimitBlock.systemLimit,
      );
    });

    test('30 games is the cap', () {
      expect(
        PlanLimits.checkAddGame(
          premium: false,
          gamesPerSystem: {5: 29},
          systemId: 5,
        ),
        LimitBlock.none,
      );
      expect(
        PlanLimits.checkAddGame(
          premium: false,
          gamesPerSystem: {5: 30},
          systemId: 5,
        ),
        LimitBlock.gameLimit,
      );
    });

    test('users already over the limit keep data but cannot add', () {
      final over = {5: 40, 6: 2};
      for (final id in [5, 6, 7]) {
        expect(
          PlanLimits.checkAddGame(
            premium: false,
            gamesPerSystem: over,
            systemId: id,
          ),
          isNot(LimitBlock.none),
        );
      }
      expect(
        PlanLimits.checkAddGame(
          premium: true,
          gamesPerSystem: over,
          systemId: 7,
        ),
        LimitBlock.none,
      );
    });

    test(
      'moving the only game to another system is fine; splitting is not',
      () {
        expect(
          PlanLimits.checkMoveGame(
            premium: false,
            gamesPerSystem: {5: 1},
            fromSystemId: 5,
            toSystemId: 6,
          ),
          LimitBlock.none,
        );
        expect(
          PlanLimits.checkMoveGame(
            premium: false,
            gamesPerSystem: {5: 2},
            fromSystemId: 5,
            toSystemId: 6,
          ),
          LimitBlock.systemLimit,
        );
      },
    );
  });

  group('beta test store', () {
    late DateTime now;
    late EntitlementService e;
    late BetaTestStore store;

    setUp(() async {
      now = DateTime(2026, 12, 5, 9);
      store = BetaTestStore(MemoryPrefs(), clock: () => now);
      e = EntitlementService(backend: store);
      await e.init();
    });

    test('starts free with the trial available', () {
      expect(e.status, PlanStatus.free);
      expect(e.isPremium, isFalse);
      expect(e.trialAvailable, isTrue);
      expect(e.isTestStore, isTrue);
      expect(e.priceLabel, '\$4.99/year');
    });

    test('buying starts a 7-day trial that renews into a paid year', () async {
      expect(await e.purchasePremium(), isTrue);
      expect(e.status, PlanStatus.trial);
      expect(e.subscription.expiresAt, DateTime(2026, 12, 12, 9));
      expect(e.trialAvailable, isFalse);
      now = DateTime(2026, 12, 13);
      await e.refresh();
      expect(e.status, PlanStatus.premium);
      expect(e.subscription.expiresAt, DateTime(2027, 12, 12, 9));
    });

    test('cancelling during the trial ends premium at the trial end', () async {
      await e.purchasePremium();
      await e.applyTestChange((s) => s.setAutoRenew(false));
      expect(e.isPremium, isTrue);
      await e.applyTestChange((s) => s.skipToEndOfPeriod());
      expect(e.status, PlanStatus.free);
      // The trial is used up: buying again goes straight to a paid year.
      expect(e.trialAvailable, isFalse);
      await e.purchasePremium();
      expect(e.status, PlanStatus.premium);
    });

    test('reset gives a brand-new user', () async {
      await e.purchasePremium();
      await e.applyTestChange((s) => s.reset());
      expect(e.status, PlanStatus.free);
      expect(e.trialAvailable, isTrue);
    });
  });

  group('libretro box art matching', () {
    final files = File(
      'test/fixtures/libretro-atari-2600.txt',
    ).readAsLinesSync();

    test('exact titles prefer the USA release', () {
      expect(
        LibretroBoxArtService.bestMatch('Adventure', files),
        'Adventure (USA).png',
      );
      expect(
        LibretroBoxArtService.bestMatch('river raid', files),
        'River Raid (USA).png',
      );
      expect(
        LibretroBoxArtService.bestMatch('Donkey Kong', files),
        'Donkey Kong (USA).png',
      );
    });

    test('a short name finds the full title', () {
      expect(
        LibretroBoxArtService.bestMatch('Pitfall', files),
        "Pitfall! - Pitfall Harry's Jungle Adventure (USA).png",
      );
      expect(
        LibretroBoxArtService.bestMatch('Pitfall II', files),
        'Pitfall II - Lost Caverns (USA).png',
      );
    });

    test('punctuation and case do not matter', () {
      expect(
        LibretroBoxArtService.bestMatch('yars revenge', files),
        "Yars' Revenge (USA).png",
      );
    });

    test('no match returns null', () {
      expect(LibretroBoxArtService.bestMatch('Halo Infinite', files), isNull);
      expect(LibretroBoxArtService.bestMatch('', files), isNull);
    });

    test('"The" at the end of a title is moved to the front', () {
      expect(
        LibretroBoxArtService.normalize('Legend of Zelda, The (USA).png'),
        LibretroBoxArtService.normalize('The Legend of Zelda'),
      );
    });
  });

  test('system requests are kept until they can be sent', () async {
    final service = SystemRequestService(prefs: MemoryPrefs());
    await service.submit(
      SystemRequest(name: 'Atari Lynx', createdAt: DateTime(2026, 12, 5)),
    );
    await service.submit(
      SystemRequest(
        name: 'Sega Genesis',
        details: 'Mega Drive outside the US',
        createdAt: DateTime(2026, 12, 6),
      ),
    );
    final all = await service.pending();
    expect(all.map((r) => r.name), ['Atari Lynx', 'Sega Genesis']);
    expect(all.last.details, 'Mega Drive outside the US');
  });

  test('a system request is posted to the form service', () async {
    http.Request? posted;
    final service = SystemRequestService(
      prefs: MemoryPrefs(),
      client: MockClient((req) async {
        posted = req;
        return http.Response('{"ok":true}', 200);
      }),
    );
    final ok = await service.send(
      SystemRequest(
        name: 'Atari Lynx',
        details: 'The handheld',
        createdAt: DateTime(2026, 12, 5),
      ),
    );
    expect(ok, isTrue);
    expect(posted!.url, SystemRequestService.endpoint);
    expect(posted!.headers['Accept'], 'application/json');
    final body = jsonDecode(posted!.body) as Map;
    expect(body['_subject'], 'Attract Mode system request: Atari Lynx');
    expect(body['system'], 'Atari Lynx');
    expect(body['details'], 'The handheld');
    expect((await service.pending()).single.name, 'Atari Lynx');
  });

  test('a failed system request reports false and is still kept', () async {
    final service = SystemRequestService(
      prefs: MemoryPrefs(),
      client: MockClient((_) async => http.Response('nope', 422)),
    );
    final ok = await service.send(
      SystemRequest(name: 'Sega Genesis', createdAt: DateTime(2026, 12, 5)),
    );
    expect(ok, isFalse);
    expect((await service.pending()).single.name, 'Sega Genesis');
  });
}
