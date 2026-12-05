import 'package:flutter_test/flutter_test.dart';
import 'package:highscoreapp/models.dart';
import 'package:highscoreapp/repository.dart';
import 'package:highscoreapp/services/entitlement_service.dart';
import 'package:highscoreapp/services/prefs.dart';
import 'package:highscoreapp/services/screenscraper_service.dart';
import 'package:highscoreapp/services/storage_service.dart';
import 'package:highscoreapp/store.dart';
import 'package:highscoreapp/ui/add_game_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

class _FakeDb implements Database {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRepo extends AppRepository {
  _FakeRepo() : super(_FakeDb());

  @override
  Future<Map<int, int>> gamesPerSystem() async => const {};

  @override
  Future<List<RetroSystem>> getSystems() async => [
        RetroSystem(
          id: 1,
          name: 'Atari 2600',
          accentColors: ['#6B4226'],
          screenscraperId: '26',
        ),
      ];
}

/// Regression test: on Android the system navigation bar used to cover the
/// "Save game" button in the Add game sheet.
void main() {
  const dpr = 2.75;
  const navBar = 48.0; // 3-button navigation
  const keyboard = 320.0;

  Future<Rect> saveButtonRect(WidgetTester tester, {required bool keyboardOpen}) async {
    tester.view.devicePixelRatio = dpr;
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.viewPadding = const FakeViewPadding(top: 24 * dpr, bottom: navBar * dpr);
    tester.view.padding = keyboardOpen
        ? const FakeViewPadding(top: 24 * dpr)
        : const FakeViewPadding(top: 24 * dpr, bottom: navBar * dpr);
    if (keyboardOpen) {
      tester.view.viewInsets = const FakeViewPadding(bottom: keyboard * dpr);
    }
    addTearDown(tester.view.reset);

    final store = AppStore(
      repo: _FakeRepo(),
      storage: StorageService(),
      screenscraper: ScreenscraperService(),
      entitlements: EntitlementService(backend: BetaTestStore(MemoryPrefs())),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: ctx,
                  isScrollControlled: true,
                  builder: (_) => AddGameSheet(store: store),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return tester.getRect(
      find.ancestor(of: find.text('Save game'), matching: find.byType(FilledButton)),
    );
  }

  const screenHeight = 2400 / dpr;

  testWidgets('Save game sits above the navigation bar', (tester) async {
    final rect = await saveButtonRect(tester, keyboardOpen: false);
    expect(rect.bottom, lessThanOrEqualTo(screenHeight - navBar));
  });

  testWidgets('Save game sits above the keyboard', (tester) async {
    final rect = await saveButtonRect(tester, keyboardOpen: true);
    expect(rect.bottom, lessThanOrEqualTo(screenHeight - keyboard));
  });
}
