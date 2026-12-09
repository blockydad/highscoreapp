import 'package:material_ui/material_ui.dart';

import 'repository.dart';
import 'rooms/rooms_service.dart';
import 'services/cloud_backup_service.dart';
import 'services/entitlement_service.dart';
import 'services/libretro_boxart_service.dart';
import 'services/plan_limits.dart';
import 'services/prefs.dart';
import 'services/screenscraper_service.dart';
import 'services/storage_service.dart';
import 'services/system_request_service.dart';
import 'services/twin_galaxies/twin_galaxies_service.dart';

class AppStore extends ChangeNotifier {
  AppStore({
    required this.repo,
    required this.storage,
    required this.screenscraper,
    required this.entitlements,
    LibretroBoxArtService? libretro,
    CloudBackupService? cloud,
    SystemRequestService? systemRequests,
    Prefs? prefs,
    RoomsService? rooms,
    TwinGalaxiesService? twinGalaxies,
  })  : prefs = prefs ?? DevicePrefs(),
        libretro = libretro ?? LibretroBoxArtService(storage: storage),
        cloud = cloud ?? CloudBackupService(repo: repo),
        systemRequests = systemRequests ?? SystemRequestService(),
        twinGalaxies = twinGalaxies ?? TwinGalaxiesService(repo: repo) {
    this.rooms = rooms ?? RoomsService(prefs: this.prefs);
  }

  final AppRepository repo;
  final StorageService storage;
  final ScreenscraperService screenscraper;
  final LibretroBoxArtService libretro;
  final EntitlementService entitlements;
  final CloudBackupService cloud;
  final SystemRequestService systemRequests;

  /// Premium: link a game to its Twin Galaxies track and read its rules.
  final TwinGalaxiesService twinGalaxies;

  /// Small UI preferences (such as list or tile view).
  final Prefs prefs;

  /// Game Rooms: hidden unless Firebase is configured or the offline
  /// preview is on.
  late final RoomsService rooms;

  ThemeMode themeMode = ThemeMode.system;

  bool get isPremium => entitlements.isPremium;

  void attachEntitlements() {
    entitlements.addListener(notifyListeners);
    cloud.addListener(notifyListeners);
    rooms.addListener(notifyListeners);
  }

  void setThemeMode(ThemeMode mode) {
    themeMode = mode;
    notifyListeners();
  }

  Future<void> reload() async {
    notifyListeners();
  }

  Future<LimitBlock> checkAddGame(int systemId) async => PlanLimits.checkAddGame(
        premium: isPremium,
        gamesPerSystem: await repo.gamesPerSystem(),
        systemId: systemId,
      );

  Future<LimitBlock> checkMoveGame(int from, int to) async =>
      PlanLimits.checkMoveGame(
        premium: isPremium,
        gamesPerSystem: await repo.gamesPerSystem(),
        fromSystemId: from,
        toSystemId: to,
      );

  /// Backs up to Google Drive if it's on and anything changed.
  Future<void> autoBackup() => cloud.autoBackupIfNeeded(premium: isPremium);
}
