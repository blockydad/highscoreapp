import 'package:shared_preferences/shared_preferences.dart';

/// A tiny key-value store for app settings. The app uses the phone's shared
/// preferences; tests use [MemoryPrefs].
abstract class Prefs {
  Future<String?> getString(String key);
  Future<void> setString(String key, String? value);

  Future<bool> getBool(String key, {bool fallback = false}) async {
    final v = await getString(key);
    return v == null ? fallback : v == 'true';
  }

  Future<void> setBool(String key, bool value) =>
      setString(key, value ? 'true' : 'false');
}

class DevicePrefs extends Prefs {
  late final SharedPreferencesAsync _prefs = SharedPreferencesAsync();

  @override
  Future<String?> getString(String key) async => _prefs.getString(key);

  @override
  Future<void> setString(String key, String? value) async => value == null
      ? _prefs.remove(key)
      : _prefs.setString(key, value);
}

class MemoryPrefs extends Prefs {
  final Map<String, String> values = {};

  @override
  Future<String?> getString(String key) async => values[key];

  @override
  Future<void> setString(String key, String? value) async {
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }
}
