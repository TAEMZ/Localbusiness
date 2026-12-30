import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persisted app preferences including Low-Data image optimization mode.
class AppPreferencesProvider extends ChangeNotifier {
  static const _lowDataKey = 'low_data_mode_enabled';

  bool _lowDataMode = false;

  bool get lowDataMode => _lowDataMode;

  AppPreferencesProvider() {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(_lowDataKey) ?? false;
      if (saved != _lowDataMode) {
        _lowDataMode = saved;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> setLowDataMode(bool enabled) async {
    if (_lowDataMode == enabled) return;
    _lowDataMode = enabled;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_lowDataKey, enabled);
    } catch (_) {}
  }
}
