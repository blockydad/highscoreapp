import 'package:flutter/material.dart';

import 'app.dart';
import 'db.dart';
import 'repository.dart';
import 'services/entitlement_service.dart';
import 'services/screenscraper_service.dart';
import 'services/storage_service.dart';
import 'store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
  entitlements.addListener(store.notifyListeners);
  runApp(App(store: store));
}
