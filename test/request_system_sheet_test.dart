import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:highscoreapp/db.dart';
import 'package:highscoreapp/repository.dart';
import 'package:highscoreapp/services/entitlement_service.dart';
import 'package:highscoreapp/services/prefs.dart';
import 'package:highscoreapp/services/screenscraper_service.dart';
import 'package:highscoreapp/services/storage_service.dart';
import 'package:highscoreapp/services/system_request_service.dart';
import 'package:highscoreapp/store.dart';
import 'package:highscoreapp/ui/request_system_sheet.dart';
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  testWidgets('a failed request shows its error inside the open sheet',
      (tester) async {
    late AppRepository repo;
    await tester.runAsync(() async {
      final db = await openAppDatabaseAt(
        '${Directory.systemTemp.createTempSync('req').path}/t.db',
        factory: databaseFactoryFfiNoIsolate,
      );
      repo = AppRepository(db);
    });
    final store = AppStore(
      repo: repo,
      storage: StorageService(),
      screenscraper: ScreenscraperService(),
      entitlements: EntitlementService(backend: BetaTestStore(MemoryPrefs())),
      prefs: MemoryPrefs(),
      systemRequests: SystemRequestService(
        prefs: MemoryPrefs(),
        // Airplane mode: the connection fails outright.
        client: MockClient(
          (_) async => throw const SocketException('Network is unreachable'),
        ),
      ),
    );
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showModalBottomSheet<bool>(
              context: context,
              isScrollControlled: true,
              builder: (_) => RequestSystemSheet(store: store),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // An empty name is flagged on the field itself.
    await tester.tap(find.text('Send request'));
    await tester.pump();
    expect(find.text('Enter the system you want added.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Sega Genesis');
    await tester.runAsync(() async {
      await tester.tap(find.text('Send request'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump();
    expect(find.byKey(const Key('request-send-error')), findsOneWidget);
    expect(find.textContaining("Couldn't send your request"), findsOneWidget);
    // The sheet stays open with the text kept, ready to try again.
    expect(find.text('Sega Genesis'), findsOneWidget);
    expect(find.text('Send request'), findsOneWidget);
  });
}
