import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../services/prefs.dart';
import 'demo_rooms_backend.dart';
import 'firebase_rooms_backend.dart';
import 'rooms_backend.dart';

/// Decides whether Game Rooms is on, and with which backend.
///
/// - Firebase is configured (google-services.json was in the build): the
///   real backend. Starting Firebase only reads that bundled config; nothing
///   goes over the network, and no account exists, until a Premium player
///   opens Game Rooms and signs in.
/// - Not configured: Game Rooms stays hidden, unless the player turns on the
///   offline preview in Settings, which uses sample rooms kept in memory.
class RoomsService extends ChangeNotifier {
  RoomsService({required this.prefs, RoomsBackend? backend})
    : _firebase = backend;

  final Prefs prefs;
  RoomsBackend? _firebase;
  RoomsBackend? _demo;
  bool _preview = false;

  static const _previewKey = 'game_rooms_preview';

  /// True when the real Firebase backend is set up in this build.
  bool get configured => _firebase != null;

  /// True when the offline preview is on. In a build with Firebase it is
  /// only offered after a long-press on Game Rooms in Settings, for testing
  /// with sample rooms; while on, it stands in for the real rooms.
  bool get preview => _preview;

  bool _unlocked = false;

  /// Whether Settings shows the preview switch.
  bool get previewOffered => !configured || _preview || _unlocked;

  /// Shows the preview switch in a build with Firebase (hidden gesture).
  void unlockPreview() {
    if (_unlocked) return;
    _unlocked = true;
    notifyListeners();
  }

  /// The backend in use, or null when Game Rooms is hidden.
  RoomsBackend? get backend =>
      preview ? (_demo ??= DemoRoomsBackend()) : _firebase;

  bool get visible => backend != null;

  /// Starts Firebase if this build has its config. Never throws.
  Future<void> init() async {
    _preview = await prefs.getBool(_previewKey).catchError((_) => false);
    if (_firebase == null) {
      try {
        await Firebase.initializeApp();
        _firebase = FirebaseRoomsBackend();
        // Load the saved sign-in and room name in the background, so the
        // share button knows who you are without opening the lobby first.
        unawaited(_firebase!.restore().whenComplete(notifyListeners));
      } catch (e) {
        // No google-services.json in this build: Game Rooms stays off.
        debugPrint('Game Rooms off: $e');
      }
    }
    notifyListeners();
  }

  Future<void> setPreview(bool on) async {
    _preview = on;
    if (!on) _demo = null;
    await prefs.setBool(_previewKey, on).catchError((_) {});
    notifyListeners();
  }

  /// Lets screens tell the rest of the app that sign-in state changed.
  void changed() => notifyListeners();
}
