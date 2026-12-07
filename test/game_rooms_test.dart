import 'package:flutter_test/flutter_test.dart';
import 'package:highscoreapp/models.dart';
import 'package:highscoreapp/repository.dart';
import 'package:highscoreapp/rooms/demo_rooms_backend.dart';
import 'package:highscoreapp/rooms/rooms_backend.dart';
import 'package:highscoreapp/rooms/rooms_models.dart';
import 'package:highscoreapp/rooms/rooms_service.dart';
import 'package:highscoreapp/services/entitlement_service.dart';
import 'package:highscoreapp/services/prefs.dart';
import 'package:highscoreapp/services/screenscraper_service.dart';
import 'package:highscoreapp/services/storage_service.dart';
import 'package:highscoreapp/store.dart';
import 'package:highscoreapp/ui/rooms/create_room_screen.dart';
import 'package:highscoreapp/ui/rooms/room_screen.dart';
import 'package:highscoreapp/ui/rooms/rooms_screen.dart';
import 'package:highscoreapp/ui/rooms/rooms_widgets.dart';
import 'package:highscoreapp/ui/rooms/share_to_rooms_sheet.dart';
import 'package:highscoreapp/ui/journal_icon.dart';
import 'package:highscoreapp/ui/premium.dart';
import 'package:highscoreapp/ui/system_carousel.dart';
import 'package:material_ui/material_ui.dart';

/// Like a fresh app start: signed in, but the room name hasn't loaded
/// until restore() runs.
class _ColdStartBackend extends DemoRoomsBackend {
  _ColdStartBackend() : super(seeded: false);

  bool restored = false;

  @override
  String? get playerName => restored ? super.playerName : null;

  @override
  Future<void> restore() async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    restored = true;
  }
}

class _NoRepo implements AppRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

SharedScore _s(
  String uid,
  String title,
  int score,
  String on, {
  String? mode,
}) => SharedScore(
  id: '$uid-$title-$score',
  uid: uid,
  gameKey: gameKeyFor('atari-2600', 'Atari 2600', title),
  gameTitle: title,
  systemName: 'Atari 2600',
  systemKey: 'atari-2600',
  score: score,
  achievedOn: on,
  mode: mode,
);

void main() {
  group('matching and codes', () {
    test('game keys ignore punctuation, tags and case', () {
      expect(
        gameKeyFor('atari-2600', 'Atari 2600', 'Ms. Pac-Man'),
        gameKeyFor('atari-2600', 'Atari 2600', 'ms pacman (USA)'),
      );
      expect(
        gameKeyFor('atari-2600', 'Atari 2600', 'Joust'),
        isNot(gameKeyFor('atari-7800', 'Atari 7800', 'Joust')),
      );
    });

    test('"2" and "II" match, and box-art names line up with typed titles', () {
      expect(
        gameKeyFor('arcade', 'Arcade', 'Street Fighter 2'),
        gameKeyFor('arcade', 'Arcade', 'Street Fighter II'),
      );
      expect(
        gameKeyFor('arcade', 'Arcade', 'Bomberman 64'),
        isNot(gameKeyFor('arcade', 'Arcade', 'Bomberman VI')),
      );
      expect(
        gameKeyForArt('snes', 'SNES', 'Street Fighter II Turbo (USA).png'),
        gameKeyFor('snes', 'SNES', 'street fighter 2 turbo'),
      );
    });

    test('room codes are cleaned and grouped', () {
      expect(cleanRoomCode('k7q-2xd'), 'K7Q2XD');
      expect(cleanRoomCode('O0 I1'), ''); // look-alikes are never used
      expect(formatRoomCode('K7Q2XD'), 'K7Q-2XD');
    });
  });

  group('boards', () {
    test("keep each player's best, highest first", () {
      final boards = Board.fromScores([
        _s('a', 'Joust', 100, '2026-01-01'),
        _s('a', 'Joust', 300, '2026-01-02'),
        _s('b', 'Joust', 200, '2026-01-03'),
      ]);
      expect(boards, hasLength(1));
      expect(boards.single.entries.map((e) => e.score), [300, 200]);
    });

    test('modes split boards and the newest board comes first', () {
      final boards = Board.fromScores([
        _s('a', 'Joust', 100, '2026-01-01', mode: 'Game 1'),
        _s('a', 'Joust', 100, '2026-01-01', mode: 'Game 2'),
        _s('a', 'Missile Command', 5, '2026-02-01'),
      ]);
      expect(boards, hasLength(3));
      expect(boards.first.gameTitle, 'Missile Command');
    });
  });

  test('mode and difficulty ignore case, spaces and punctuation', () {
    final boards = Board.fromScores([
      _s('a', 'Joust', 100, '2026-01-01', mode: 'Hard'),
      _s('b', 'Joust', 200, '2026-01-02', mode: ' hard '),
      _s('c', 'Joust', 300, '2026-01-03', mode: 'HARD!'),
    ]);
    expect(boards, hasLength(1));
    expect(boards.single.entries, hasLength(3));
  });

  group('demo backend', () {
    test('an owner with members must transfer or delete to leave', () async {
      final b = DemoRoomsBackend(seeded: false);
      await b.signIn();
      await b.setPlayerName('JOSH');
      final room = await b.createRoom(name: 'Club', color: roomColors.first);
      b.addSampleMember(room.id, 'dana', 'DANA');
      expect(() => b.leaveRoom(room.id), throwsA(isA<RoomsException>()));

      await b.transferAndLeave(room.id, 'dana');
      expect(await b.rooms().first, isEmpty);

      final second = await b.createRoom(name: 'Two', color: roomColors.first);
      b.addSampleMember(second.id, 'mike', 'MIKE');
      await b.deleteRoom(second.id);
      expect(await b.rooms().first, isEmpty);
    });

    test('rooms are private until joined by code', () async {
      final b = DemoRoomsBackend();
      await b.signIn();
      expect(await b.rooms().first, isEmpty);
      final id = await b.joinRoom('k7q-2xd');
      expect((await b.rooms().first).single.id, id);
    });

    test('a wrong code is refused with a friendly message', () async {
      final b = DemoRoomsBackend();
      await b.signIn();
      expect(() => b.joinRoom('AAAAAA'), throwsA(isA<Object>()));
    });

    test('scores shared to chosen people stay visible to the sharer', () async {
      final b = DemoRoomsBackend();
      await b.signIn();
      final id = await b.joinRoom('K7Q2XD');
      await b.shareScore(
        id,
        const ShareRequest(
          gameKey: 'atari-2600:joust',
          gameTitle: 'Joust',
          systemName: 'Atari 2600',
          score: 30000,
          achievedOn: '2026-12-06',
        ),
        audience: ['demo-dana'],
      );
      final mine = (await b.scores(id).first).where(
        (s) => s.uid == DemoRoomsBackend.me,
      );
      expect(mine.single.score, 30000);
    });

    test('leaving as owner hands the room on', () async {
      final b = DemoRoomsBackend();
      await b.signIn();
      final room = await b.createRoom(name: 'Mine', color: roomColors.first);
      await b.leaveRoom(room.id);
      expect(await b.rooms().first, isEmpty);
    });
  });

  testWidgets('create a room from the empty state', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    // A real status bar, which the Scaffold strips from its body's insets.
    tester.view.padding = const FakeViewPadding(top: 63);
    tester.view.viewPadding = const FakeViewPadding(top: 63);
    addTearDown(tester.view.reset);

    final entitlements = EntitlementService(
      backend: BetaTestStore(MemoryPrefs()),
    );
    final prefs = MemoryPrefs();
    final store = AppStore(
      repo: _NoRepo(),
      storage: StorageService(),
      screenscraper: ScreenscraperService(),
      entitlements: entitlements,
      prefs: prefs,
      rooms: RoomsService(
        prefs: prefs,
        backend: DemoRoomsBackend(seeded: false),
      ),
    );
    await tester.runAsync(() async {
      await entitlements.init();
      await entitlements.purchasePremium();
    });

    await tester.pumpWidget(MaterialApp(home: RoomsScreen(store: store)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('rooms-sign-in')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('rooms-name-field')), 'josh');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('NO ROOMS\nYET'), findsOneWidget);
    // Same title bar and heading position as the home screen, and the
    // Back to Journal button.
    expect(
      tester.getSize(find.byType(AppBar)).height,
      64 + MediaQueryData.fromView(tester.view).padding.top,
    );
    // Where "Game Journal" sits on home: centred in the band from the bar
    // to the top of the cards, for a body of the window minus status bar
    // (24dp) and the 64dp bar.
    final band = SystemCarousel.cardTopFor(2400 / 2.625 - 24 - 64);
    final barBottom = tester.getBottomLeft(find.byType(AppBar)).dy;
    expect(
      tester
              .getCenter(
                find.descendant(
                  of: find.byType(NeonHeading),
                  matching: find.text('Game Rooms'),
                ),
              )
              .dy -
          barBottom,
      moreOrLessEquals(band / 2, epsilon: 1),
    );
    expect(find.byType(BackToJournalButton), findsOneWidget);

    // The lobby's only top-right button is the gear: Settings and sign out.
    await tester.tap(find.byKey(const Key('rooms-gear-menu')));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Sign Out of Game Rooms'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create a room'));
    await tester.pumpAndSettle();
    expect(find.byType(CreateRoomScreen), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('room-name-field')),
      'Saturday Arcade Club',
    );
    await tester.pump();
    await tester.scrollUntilVisible(
      find.byKey(const Key('create-room-button')),
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('room-form')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.byKey(const Key('create-room-button')));
    await tester.pumpAndSettle();
    expect(find.text('ROOM READY!'), findsOneWidget);
    expect(find.byType(RoomCodeTiles), findsOneWidget);

    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    // The new room opens, with the creator as its only member.
    expect(find.byType(RoomScreen), findsOneWidget);
    await tester.tap(find.text('Members'));
    await tester.pumpAndSettle();
    expect(find.text('JOSH (you)'), findsOneWidget);

    // The owner renames the room and changes its marquee color.
    await tester.tap(find.byKey(const Key('room-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('room-edit')));
    await tester.pumpAndSettle();
    expect(find.text('Edit room'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('room-name-field')),
      'Sunday Arcade Club',
    );
    await tester.tap(find.bySemanticsLabel('Color 2'));
    await tester.pump();
    for (final k in ['plate-font-bungee', 'plate-effect-chrome']) {
      await tester.scrollUntilVisible(
        find.byKey(Key(k)),
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('room-form')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(find.byKey(Key(k)));
      await tester.pump();
    }
    await tester.scrollUntilVisible(
      find.byKey(const Key('create-room-button')),
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('room-form')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.byKey(const Key('create-room-button')));
    await tester.pumpAndSettle();
    expect(find.text('Sunday Arcade Club'), findsWidgets);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Sunday Arcade Club'), findsWidgets);
    // The lobby card draws the new name plate.
    final plate = tester.widget<RoomNamePlate>(find.byType(RoomNamePlate));
    expect(plate.style.font, 'bungee');
    expect(plate.style.effect, 'chrome');
  });

  testWidgets('Transfer and leave lights up once a member is picked', (
    tester,
  ) async {
    String? popped;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => popped = await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const TransferOwnerScreen(
                  members: [
                    RoomMember(uid: 'dana', name: 'DANA', role: 'member'),
                    RoomMember(uid: 'mike', name: 'MIKE', role: 'member'),
                  ],
                ),
              ),
            ),
            child: const Text('go'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    NeonButton button() =>
        tester.widget(find.byKey(const Key('transfer-and-leave')));
    expect(button().onPressed, isNull);
    // Cancel backs out without picking anyone.
    await tester.tap(find.byKey(const Key('transfer-cancel')));
    await tester.pumpAndSettle();
    expect(popped, isNull);
    expect(find.byType(TransferOwnerScreen), findsNothing);
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('MIKE'));
    await tester.pump();
    expect(button().onPressed, isNotNull);
    await tester.tap(find.byKey(const Key('transfer-and-leave')));
    await tester.pumpAndSettle();
    expect(popped, 'mike');
  });

  testWidgets('first share after a fresh start opens the room picker',
      (tester) async {
    final entitlements =
        EntitlementService(backend: BetaTestStore(MemoryPrefs()));
    final prefs = MemoryPrefs();
    final backend = _ColdStartBackend();
    final store = AppStore(
      repo: _NoRepo(),
      storage: StorageService(),
      screenscraper: ScreenscraperService(),
      entitlements: entitlements,
      prefs: prefs,
      rooms: RoomsService(prefs: prefs, backend: backend),
    );
    await tester.runAsync(() async {
      await entitlements.init();
      await entitlements.purchasePremium();
      await backend.signIn();
      await backend.setPlayerName('JOSH');
      await backend.createRoom(name: 'Club', color: roomColors.first);
    });
    expect(backend.playerName, isNull); // not loaded yet, as after a restart

    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => openShareToRooms(
            context,
            store,
            game: Game(id: 1, systemId: 1, name: 'Joust', createdAt: '2026-12-01'),
            system: RetroSystem(
              id: 1,
              name: 'Atari 2600',
              accentColors: ['#FF0000'],
              screenscraperId: '26',
              seedKey: 'atari-2600',
            ),
            score: ScoreEntry(
              id: 1,
              gameId: 1,
              score: 12000,
              achievedOn: '2026-12-01',
              createdAt: '2026-12-01',
            ),
          ),
          child: const Text('share'),
        ),
      ),
    ));
    await tester.tap(find.text('share'));
    await tester.pump();
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    expect(find.byType(ShareToRoomsSheet), findsOneWidget);
    expect(find.byType(RoomsScreen), findsNothing);
  });

  testWidgets('free players see the Premium gate', (tester) async {
    final entitlements = EntitlementService(
      backend: BetaTestStore(MemoryPrefs()),
    );
    final prefs = MemoryPrefs();
    final store = AppStore(
      repo: _NoRepo(),
      storage: StorageService(),
      screenscraper: ScreenscraperService(),
      entitlements: entitlements,
      prefs: prefs,
      rooms: RoomsService(prefs: prefs, backend: DemoRoomsBackend()),
    );
    await tester.runAsync(entitlements.init);
    await tester.pumpWidget(MaterialApp(home: RoomsScreen(store: store)));
    await tester.pumpAndSettle();
    expect(find.text('Unlock Game Rooms'), findsOneWidget);
    expect(find.byKey(const Key('rooms-sign-in')), findsNothing);
  });
}
