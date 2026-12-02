# Highscore

A local-first Flutter app (iOS + Android) for tracking retro gaming high scores across
44+ year-old systems (Atari 2600, Intellivision, ColecoVision, Odyssey², Astrocade,
Vectrex, Channel F, Arcadia 2001, Atari 5200/7800/8-bit, NES, TRS-80, VIC-20, C64,
Apple II, ZX Spectrum, IBM PC, Arcade and more).

## Features (MVP)

- Game library grouped by system, each system with its own accent color (single color
  or gradient, e.g. ColecoVision rainbow, TRS-80 RGB).
- Per game: name, box art, and multiple concurrent high score entries.
- Each score entry: score (required), game mode (optional, free-form per game),
  difficulty level (optional, free-form per game), date achieved, optional screenshot.
- Box art: manual upload (photos or camera) or one-tap fetch from
  [ScreenScraper](https://www.screenscraper.fr) (premium-gated); fetched art is cached
  in app-private storage so the app works offline afterwards.
- Screenshots are stored in the app's private storage only — they never touch the
  device camera roll.
- Backup/restore from the Settings screen: a .zip with all data plus box art and
  screenshots (older plain-JSON backups still import).
- Premium subscription ($1.99/yr, via RevenueCat) gates screenshot attachments and
  ScreenScraper box-art fetch. Core score tracking always stays free and all data is
  preserved if the subscription lapses.

## Architecture

- `lib/db.dart` — sqflite schema, upgrades, and `syncSeedSystems`, which runs on every
  launch so new or renamed systems in `lib/seed_data.dart` reach existing installs.
  Each seed system has a stable `key`; never change a key once shipped.
- `lib/repository.dart` — all CRUD + backup data export/import (systems are matched,
  never wiped, on import).
- `lib/services/media_paths.dart` — image paths are stored *relative* to the app's
  documents directory (iOS moves that directory on updates).
- `lib/services/backup_service.dart` — .zip backup with images.
- `lib/services/screenscraper_service.dart` — ScreenScraper API2 client (search + game
  info + media download into app storage).
- `lib/services/entitlement_service.dart` — RevenueCat wrapper (`premium` entitlement).
- `lib/services/storage_service.dart` — app-private image storage.
- `lib/ui/` — library grid, game detail, add-game sheet, add-score sheet, settings.

All data is stored locally in SQLite (`highscore.db` in the app documents directory).
No cloud backend is required for the MVP; the repository interface leaves room to add
sync later.

## Running

```sh
flutter pub get
flutter run
```

Optional credentials passed at build time:

```sh
flutter run \
  --dart-define=SS_DEVID=... --dart-define=SS_DEVPASSWORD=... \
  --dart-define=SS_USER=... --dart-define=SS_PASSWORD=... \
  --dart-define=RC_IOS_API_KEY=... --dart-define=RC_ANDROID_API_KEY=...
```

- ScreenScraper: register as a developer at screenscraper.fr to get `devid`/`devpassword`;
  `SS_USER`/`SS_PASSWORD` are an optional end-user account for higher rate limits.
- RevenueCat: create a project at revenuecat.com, add the $1.99/yr subscription in
  App Store Connect / Google Play Console, and pass the public SDK keys. Until keys are
  provided, the app runs fully with premium features locked.

## Store listing prerequisites

- Apple Developer Program ($99/yr) and Google Play Developer account ($25 one-time).
- In-app subscription product configured in both stores, mirrored in RevenueCat with
  entitlement `premium`.
- iOS: `NSCameraUsageDescription` / `NSPhotoLibraryUsageDescription` are already set in
  `ios/Runner/Info.plist`.

CI note: iOS compile check runs on a macOS runner and may queue for several minutes before starting.
