import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_preferences.dart';

const _preferencesKey = 'stryker.appPreferences.v1';

class PreferencesRepository {
  const PreferencesRepository(this._preferences);

  final SharedPreferences _preferences;

  Future<AppPreferences?> load() async {
    final raw = _preferences.getString(_preferencesKey);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw) as Map<String, Object?>;
      return AppPreferences.fromJson(json);
    } catch (_) {
      return null;
    }
  }

  Future<AppPreferences> save(AppPreferences preferences) async {
    await _preferences.setString(_preferencesKey, jsonEncode(preferences.toJson()));
    return preferences;
  }
}
