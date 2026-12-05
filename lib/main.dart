import 'package:flutter/widgets.dart';

import 'app.dart';
import 'db.dart';
import 'repository.dart';
import 'services/entitlement_service.dart';
import 'services/media_paths.dart';
import 'services/screenscraper_service.dart';
import 'services/storage_service.dart';
import 'store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await MediaPaths.init();
  final db = await openAppDatabase();
  final repo = AppRepository(db);
  final entitlements = EntitlementService();
  await entitlements.init();
  final store = AppStore(
    repo: repo,
    storage: StorageService(),
    screenscraper: ScreenscraperService(),
    entitlements: entitlements,
  );
  await store.cloud.load();
  store.attachEntitlements();
  // Premium automatic backup runs whenever the app goes to the background.
  AppLifecycleListener(onHide: store.autoBackup);
  runApp(App(store: store));
}
