import 'package:flutter/material.dart';
import '../utils/database.dart';

/// Manages the active [ThemeMode] and persists the user's preference in SQLite.
class ThemeController extends ChangeNotifier {
  ThemeController({DatabaseManager? db}) : _db = db;

  static const String _settingKey = 'theme_mode';
  final DatabaseManager? _db;

  ThemeMode _mode = ThemeMode.system;
  ThemeMode get mode => _mode;

  bool get isDark => _mode == ThemeMode.dark;

  /// Loads persisted theme mode from [DatabaseManager] if available.
  Future<void> load() async {
    final db = _db;
    if (db == null) return;
    try {
      final raw = await db.getAppSetting(_settingKey, 'system');
      _mode = _parseMode(raw);
      notifyListeners();
    } catch (_) {
      // Keep default system mode if DB is not ready yet.
    }
  }

  /// Updates the active [ThemeMode] and persists it.
  Future<void> setMode(ThemeMode newMode) async {
    if (_mode == newMode) return;
    _mode = newMode;
    notifyListeners();
    final db = _db;
    if (db != null) {
      try {
        await db.setAppSetting(_settingKey, _serializeMode(newMode));
      } catch (_) {
        // Non-fatal persistence error.
      }
    }
  }

  /// Toggles between light and dark mode (resolving system via [brightness]).
  Future<void> toggleLightDark(Brightness currentBrightness) async {
    final next =
        currentBrightness == Brightness.dark ? ThemeMode.light : ThemeMode.dark;
    await setMode(next);
  }

  static ThemeMode _parseMode(String value) {
    switch (value) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  static String _serializeMode(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
    }
  }
}
