import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/router_settings.dart';

abstract class RouterSettingsStore {
  Future<RouterSettings> load();

  Future<void> save(RouterSettings settings);
}

class MemoryRouterSettingsStore implements RouterSettingsStore {
  MemoryRouterSettingsStore([this.settings = const RouterSettings()]);

  RouterSettings settings;

  @override
  Future<RouterSettings> load() async => settings;

  @override
  Future<void> save(RouterSettings settings) async {
    this.settings = settings;
  }
}

class PrefsRouterSettingsStore implements RouterSettingsStore {
  static const storageKey = 'hitung_stok.router';

  @override
  Future<RouterSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) return const RouterSettings();
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, dynamic>) return const RouterSettings();
      return RouterSettings.fromJson(json);
    } on FormatException {
      return const RouterSettings();
    }
  }

  @override
  Future<void> save(RouterSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, jsonEncode(settings.toJson()));
  }
}
