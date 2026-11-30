import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'repository.dart';
import 'services/entitlement_service.dart';
import 'services/screenscraper_service.dart';
import 'services/storage_service.dart';

class AppStore extends ChangeNotifier {
  AppStore({
    required this.repo,
    required this.storage,
    required this.screenscraper,
    required this.entitlements,
  });

  final AppRepository repo;
  final StorageService storage;
  final ScreenscraperService screenscraper;
  final EntitlementService entitlements;

  ThemeMode themeMode = ThemeMode.system;

  bool get isPremium => entitlements.isPremium;

  void attachEntitlements() {
    entitlements.addListener(() {
      notifyListeners();
    });
  }

  void setThemeMode(ThemeMode mode) {
    themeMode = mode;
    notifyListeners();
  }

  Future<void> reload() async {
    notifyListeners();
  }
}
