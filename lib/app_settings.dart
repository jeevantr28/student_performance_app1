import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppSettingsController extends ChangeNotifier {
  static const _themeKey = 'app_theme_mode';
  static const _largeTextKey = 'app_large_text';
  static const _marksThresholdKey = 'app_marks_warning_threshold';
  static const _attendanceThresholdKey = 'app_attendance_warning_threshold';

  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  ThemeMode _themeMode = ThemeMode.system;
  bool _largeText = false;
  int _marksThreshold = 50;
  int _attendanceThreshold = 75;

  ThemeMode get themeMode => _themeMode;
  bool get largeText => _largeText;
  double get textScale => _largeText ? 1.15 : 1.0;
  int get marksThreshold => _marksThreshold;
  int get attendanceThreshold => _attendanceThreshold;

  Future<void> load() async {
    try {
      final storedTheme = await _preferences.getString(_themeKey);
      _themeMode = ThemeMode.values.firstWhere(
        (mode) => mode.name == storedTheme,
        orElse: () => ThemeMode.system,
      );
      _largeText = await _preferences.getBool(_largeTextKey) ?? false;
      _marksThreshold = await _preferences.getInt(_marksThresholdKey) ?? 50;
      _attendanceThreshold =
          await _preferences.getInt(_attendanceThresholdKey) ?? 75;
    } catch (_) {
      // Keep the built-in defaults if local settings cannot be read.
    }
    notifyListeners();
  }

  void setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    _saveThemeMode(mode);
  }

  Future<void> _saveThemeMode(ThemeMode mode) async {
    try {
      await _preferences.setString(_themeKey, mode.name);
    } catch (_) {
      // The selection still applies for the current session.
    }
  }

  void setLargeText(bool enabled) {
    if (_largeText == enabled) return;
    _largeText = enabled;
    notifyListeners();
    _saveLargeText(enabled);
  }

  Future<void> _saveLargeText(bool enabled) async {
    try {
      await _preferences.setBool(_largeTextKey, enabled);
    } catch (_) {
      // The selection still applies for the current session.
    }
  }

  void setWarningThresholds({required int marks, required int attendance}) {
    _marksThreshold = marks.clamp(0, 100);
    _attendanceThreshold = attendance.clamp(0, 100);
    notifyListeners();
    _saveWarningThresholds();
  }

  Future<void> _saveWarningThresholds() async {
    try {
      await _preferences.setInt(_marksThresholdKey, _marksThreshold);
      await _preferences.setInt(_attendanceThresholdKey, _attendanceThreshold);
    } catch (_) {
      // Keep the selected limits active for the current session.
    }
  }
}

class AppSettingsScope extends InheritedWidget {
  const AppSettingsScope({
    super.key,
    required this.controller,
    required super.child,
  });

  final AppSettingsController controller;

  static AppSettingsController of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<AppSettingsScope>()!
      .controller;

  @override
  bool updateShouldNotify(AppSettingsScope oldWidget) =>
      controller != oldWidget.controller;
}
