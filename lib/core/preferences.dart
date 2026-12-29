import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _themeKey = 'theme_mode';
const _notificationsKey = 'push_notifications_enabled';
const _lastFidKey = 'push_last_fid';

/// Small wrapper around SharedPreferences. With no backing store (tests) it
/// behaves like a fresh install: system theme, notifications off.
class AppPreferences {
  AppPreferences(this._prefs);

  final SharedPreferences? _prefs;

  ThemeMode get themeMode {
    switch (_prefs?.getString(_themeKey)) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    await _prefs?.setString(_themeKey, mode.name);
  }

  bool get notificationsEnabled => _prefs?.getBool(_notificationsKey) ?? false;

  Future<void> setNotificationsEnabled(bool enabled) async {
    await _prefs?.setBool(_notificationsKey, enabled);
  }

  String? get lastFid => _prefs?.getString(_lastFidKey);

  Future<void> setLastFid(String? fid) async {
    if (fid == null || fid.isEmpty) {
      await _prefs?.remove(_lastFidKey);
    } else {
      await _prefs?.setString(_lastFidKey, fid);
    }
  }
}

final appPreferencesProvider = Provider<AppPreferences>(
  (ref) => AppPreferences(null),
);
