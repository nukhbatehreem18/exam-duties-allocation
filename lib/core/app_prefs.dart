import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A tiny store for small numbers that must survive closing the app
/// (what a staff member has read, when the app went to the background).
abstract class AppPrefs {
  int? readInt(String key);

  Future<void> writeInt(String key, int value);

  Future<void> remove(String key);
}

/// Keeps the values only while the app runs. Used by the tests.
class MemoryPrefs implements AppPrefs {
  final _values = <String, int>{};

  @override
  int? readInt(String key) => _values[key];

  @override
  Future<void> writeInt(String key, int value) async {
    _values[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    _values.remove(key);
  }
}

/// Keeps the values on the device (phone or browser).
class SharedAppPrefs implements AppPrefs {
  SharedAppPrefs(this._prefs);

  final SharedPreferences _prefs;

  @override
  int? readInt(String key) => _prefs.getInt(key);

  @override
  Future<void> writeInt(String key, int value) async {
    await _prefs.setInt(key, value);
  }

  @override
  Future<void> remove(String key) async {
    await _prefs.remove(key);
  }
}

/// Memory only by default (the tests). main.dart replaces it with the
/// version that saves on the device.
final appPrefsProvider = Provider<AppPrefs>((ref) => MemoryPrefs());