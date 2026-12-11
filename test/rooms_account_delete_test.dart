import 'package:flutter_test/flutter_test.dart';
import 'package:highscoreapp/rooms/demo_rooms_backend.dart';
import 'package:highscoreapp/rooms/rooms_backend.dart';
import 'package:highscoreapp/rooms/rooms_service.dart';
import 'package:highscoreapp/services/entitlement_service.dart';
import 'package:highscoreapp/services/prefs.dart';
import 'package:highscoreapp/services/screenscraper_service.dart';
import 'package:highscoreapp/services/storage_service.dart';
import 'package:highscoreapp/store.dart';
import 'package:highscoreapp/ui/rooms/rooms_settings.dart';
import 'package:material_ui/material_ui.dart';

import 'package:highscoreapp/repository.dart';

/// Records the order of calls, to check rooms are deleted one by one
/// before the account (an older server's account delete would hand them
/// over instead).
class CallLog extends DemoRoomsBackend {
  CallLog() : super(seeded: false);
  final calls = <String>[];
  @override
  Future<void> deleteRoom(String roomId) {
    calls.add('deleteRoom');
    return super.deleteRoom(roomId);
  }

  @override
  Future<void> deleteAccount() {
    calls.add('deleteAccount');
    return super.deleteAccount();
  }
}

class NoRepo implements AppRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Future<(CallLog, String, String)> setUpRooms() async {
    final b = CallLog();
    await b.signIn();
    await b.setPlayerName('JOSH');
    final a = await b.createRoom(name: 'Arcade Night', color: 0xFF7FE3FF);
    final c = await b.createRoom(name: 'Couch Co-op', color: 0xFFFFB86B);
    b.addSampleMember(a.id, 'dana', 'DANA');
    b.addSampleMember(c.id, 'lee', 'LEE');
    return (b, a.id, c.id);
  }

  Future<void> openSettings(WidgetTester tester, RoomsBackend b) async {
    final prefs = MemoryPrefs();
    final store = AppStore(
      repo: NoRepo(),
      storage: StorageService(),
      screenscraper: ScreenscraperService(),
      entitlements: EntitlementService(backend: BetaTestStore(prefs)),
      prefs: prefs,
      rooms: RoomsService(prefs: prefs, backend: b),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: GameRoomsSettings(store: store)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('rooms-delete-account')));
    await tester.pumpAndSettle();
  }

  testWidgets('owners are warned and can hand every room over first', (
    tester,
  ) async {
    final (b, a, c) = await setUpRooms();
    await openSettings(tester, b);
    expect(find.byKey(const Key('delete-owned-rooms-warning')), findsOneWidget);
    expect(find.text('You own 2 rooms'), findsOneWidget);
    await tester.tap(find.byKey(const Key('choose-new-owners')));
    await tester.pumpAndSettle();

    final done = find.byKey(const Key('hand-over-and-delete'));
    for (final (room, heir) in [(a, 'DANA'), (c, 'LEE')]) {
      await tester.tap(find.byKey(Key('heir-for-$room')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(heir).last);
      await tester.pumpAndSettle();
    }
    await tester.tap(done);
    await tester.pumpAndSettle();

    expect(b.uid, isNull, reason: 'account deleted');
    // Rooms live on under their new owners.
    await b.signInAs('dana');
    final rooms = await b.rooms().first;
    expect(rooms.single.name, 'Arcade Night');
    expect(rooms.single.ownerId, 'dana');
  });

  testWidgets('or delete the account and its rooms together', (tester) async {
    final (b, _, _) = await setUpRooms();
    await openSettings(tester, b);
    await tester.tap(find.byKey(const Key('delete-with-rooms')));
    await tester.pumpAndSettle();
    expect(b.uid, isNull);
    expect(b.calls, ['deleteRoom', 'deleteRoom', 'deleteAccount']);
    await b.signInAs('dana');
    expect(await b.rooms().first, isEmpty);
  });

  test(
    'hidden preview: a long-press unlocks sample rooms in a real build',
    () async {
      final real = DemoRoomsBackend(seeded: false);
      final rooms = RoomsService(prefs: MemoryPrefs(), backend: real);
      expect(rooms.configured, isTrue);
      expect(rooms.previewOffered, isFalse);
      expect(rooms.backend, same(real));
      rooms.unlockPreview();
      expect(rooms.previewOffered, isTrue);
      await rooms.setPreview(true);
      expect(rooms.backend, isNot(same(real)));
      expect(rooms.backend, isA<DemoRoomsBackend>());
      await rooms.setPreview(false);
      expect(rooms.backend, same(real));
    },
  );
}
