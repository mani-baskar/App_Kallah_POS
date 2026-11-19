import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'json_loader.dart';

// UI-க்கு JSON file path / future SQLite table தெரிய வேண்டியதில்லை.
// ஒரே read/write entry point; புதிய resource mappings இங்கே சேர்க்க வேண்டும்.
class AppDataProvider {
  AppDataProvider({
    JsonLoader? jsonLoader,
    SharedPreferencesAsync? preferences,
  })  : _json = jsonLoader ?? JsonLoader(),
        _preferencesCache = preferences;

  static final AppDataProvider shared = AppDataProvider();

  final JsonLoader _json;
  SharedPreferencesAsync? _preferencesCache;

  SharedPreferencesAsync get _prefs =>
      _preferencesCache ??= SharedPreferencesAsync();

  static const _moduleFolder =
      'lib/core/database/Data Inject/Modules/';
  static const _dashboardAsset =
      'lib/core/database/Data Inject/Modules/Dashboard.json';
  static const _businessAsset =
      'lib/core/database/Data Inject/business.json';

  // Existing keys அப்படியே; saved theme/icon layout reset ஆகக்கூடாது.
  static const _themeKey = 'kallah.ui.theme.v1';
  static const _shortcutsKey = 'kallah.ui.shortcuts.v1';

  // Read contract: future SQLite data source-உம் இதே result shape தர வேண்டும்.
  Future<Object?> read(
    String resource, {
    Map<String, Object?> params = const {},
  }) async {
    switch (resource) {
      case 'modules':
        return _json.readFolder(_moduleFolder);
      case 'business':
        return _json.readObject(_businessAsset);
      case 'dashboard':
        return _json.readObject(_dashboardAsset);
      case 'ui.theme':
        return _prefs.getString(_themeKey);
      case 'ui.shortcuts':
        final saved = await _prefs.getString(_shortcutsKey);
        if (saved == null) return null;
        final decoded = jsonDecode(saved);
        if (decoded is! List || !decoded.every((item) => item is String)) {
          throw const FormatException('Invalid saved shortcut list');
        }
        return List<String>.from(decoded);
      default:
        throw UnsupportedError('Unknown resource: $resource');
    }
  }

  // Bundled JSON read-only. UI preferences மட்டும் இப்போது எழுத முடியும்.
  // Sales/Purchase update-ஐ fake-success செய்ய மாட்டோம்.
  Future<void> write(
    String resource, {
    required Object? data,
    String action = 'save',
  }) async {
    switch (resource) {
      case 'ui.theme':
        if (data is! String) {
          throw ArgumentError.value(data, 'data', 'Theme string expected');
        }
        await _prefs.setString(_themeKey, data);
        return;
      case 'ui.shortcuts':
        if (data is! List<String>) {
          throw ArgumentError.value(data, 'data', 'Shortcut list expected');
        }
        await _prefs.setString(_shortcutsKey, jsonEncode(data));
        return;
      default:
        throw UnsupportedError(
          'Write not configured for $resource ($action). '
          'Bundled JSON cannot be edited at runtime.',
        );
    }
  }
}
