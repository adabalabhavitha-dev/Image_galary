import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/constants.dart';

/// Service wrapping [SharedPreferences] for persisting user settings,
/// favorite photo IDs, and permission tracking flags.
class PreferencesService {
  SharedPreferences? _prefs;

  /// Creates a [PreferencesService], optionally accepting a pre-initialized
  /// [SharedPreferences] instance for testing.
  PreferencesService({this._prefs});

  Future<SharedPreferences> get _instance async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  /// Loads the persisted [ThemeMode], defaulting to [ThemeMode.system].
  Future<ThemeMode> getThemeMode() async {
    final prefs = await _instance;
    final index = prefs.getInt(AppConstants.prefsThemeModeKey);
    if (index != null && index >= 0 && index < ThemeMode.values.length) {
      return ThemeMode.values[index];
    }
    return ThemeMode.system;
  }

  /// Persists the selected [ThemeMode].
  Future<void> setThemeMode(ThemeMode mode) async {
    final prefs = await _instance;
    await prefs.setInt(AppConstants.prefsThemeModeKey, mode.index);
  }

  /// Loads whether the gallery uses grid view (`true`) or list view (`false`).
  Future<bool> getIsGridView() async {
    final prefs = await _instance;
    return prefs.getBool(AppConstants.prefsIsGridKey) ?? true;
  }

  /// Persists the grid vs. list view preference.
  Future<void> setIsGridView(bool isGrid) async {
    final prefs = await _instance;
    await prefs.setBool(AppConstants.prefsIsGridKey, isGrid);
  }

  /// Loads the saved column count, clamped to [AppConstants.minColumns]..[AppConstants.maxColumns].
  Future<int> getColumnCount() async {
    final prefs = await _instance;
    final count = prefs.getInt(AppConstants.prefsColumnCountKey) ??
        AppConstants.defaultColumns;
    return count.clamp(AppConstants.minColumns, AppConstants.maxColumns);
  }

  /// Persists the grid column count after clamping to allowed limits.
  Future<void> setColumnCount(int count) async {
    final prefs = await _instance;
    final clamped =
        count.clamp(AppConstants.minColumns, AppConstants.maxColumns);
    await prefs.setInt(AppConstants.prefsColumnCountKey, clamped);
  }

  /// Loads the persisted set of favorite photo asset IDs.
  Future<Set<String>> getFavoriteIds() async {
    final prefs = await _instance;
    final list = prefs.getStringList(AppConstants.prefsFavoritesKey) ?? [];
    return list.toSet();
  }

  /// Persists the set of favorite photo asset IDs.
  Future<void> setFavoriteIds(Set<String> ids) async {
    final prefs = await _instance;
    await prefs.setStringList(AppConstants.prefsFavoritesKey, ids.toList());
  }

  /// Loads whether media permission was previously recorded as granted.
  Future<bool> getPermissionGranted() async {
    final prefs = await _instance;
    return prefs.getBool(AppConstants.prefsPermissionGrantedKey) ?? false;
  }

  /// Persists whether media permission is currently granted.
  Future<void> setPermissionGranted(bool granted) async {
    final prefs = await _instance;
    await prefs.setBool(AppConstants.prefsPermissionGrantedKey, granted);
  }

  /// Loads whether the app has already prompted the user for media permission.
  Future<bool> getHasAskedPermission() async {
    final prefs = await _instance;
    return prefs.getBool(AppConstants.prefsHasAskedPermissionKey) ?? false;
  }

  /// Persists whether the app has prompted the user for media permission.
  Future<void> setHasAskedPermission(bool asked) async {
    final prefs = await _instance;
    await prefs.setBool(AppConstants.prefsHasAskedPermissionKey, asked);
  }
}
