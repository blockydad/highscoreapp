import 'package:flutter/widgets.dart';

import 'app.dart';
import 'db.dart';
import 'repository.dart';
import 'services/entitlement_service.dart';
import 'services/home_widgets.dart';
import 'services/media_paths.dart';
import 'services/screenscraper_service.dart';
import 'services/storage_service.dart';
import 'store.dart';
import 'ui/widget_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Google Play's memory limits (P90 RSS and bitmap memory): keep decoded
  // images to a modest budget, and let them go while the app is hidden.
  PaintingBinding.instance.imageCache.maximumSizeBytes = 48 << 20;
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
  // Reads the bundled Firebase config if there is one; no network, and no
  // account until a Premium player opens Game Rooms.
  await store.rooms.init();
  store.attachEntitlements();
  // Premium automatic backup runs whenever the app goes to the background,
  // and the home-screen widgets pick up any new scores then too.
  HomeWidgets.listen();
  HomeWidgets.publish(repo);
  AppLifecycleListener(
    onHide: () {
      PaintingBinding.instance.imageCache
        ..clear()
        ..clearLiveImages();
      store.autoBackup();
      HomeWidgets.publish(repo);
    },
  );
  runApp(App(store: store));
}

/// Entry point for the High Score Marquee's setup screen, run by the
/// widget's configuration activity on Android.
@pragma('vm:entry-point')
Future<void> widgetConfigMain() => runWidgetConfig();
