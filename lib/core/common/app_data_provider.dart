import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'json_loader.dart';
import '../database/app_database.dart';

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
  AppDatabase? _database;

  // The activated database is a read-only display source for server modules.
  // The existing bundled JSON remains the fallback before first sync.
  void bindDatabase(AppDatabase? database) => _database = database;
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
  static const _menuStyleKey = 'kallah.ui.menu_style.v1';

  // Read contract: future SQLite data source-உம் இதே result shape தர வேண்டும்.
  Future<Object?> read(
    String resource, {
    Map<String, Object?> params = const {},
  }) async {
    switch (resource) {
      case 'modules':
        final assets = await _json.readFolder(_moduleFolder);
        final db = _database;
        if (db == null) return assets;
        final rows = await db.readSystemModules();
        if (rows.isEmpty) return assets;
        final overrides = {
          for (final row in rows) row['module_key']: row,
        };
        final assetKeys = <String>{};
        final merged = <Map<String, dynamic>>[];
        for (final item in assets) {
          final key = item['id'];
          if (key is String) assetKeys.add(key);
          final override = overrides[key];
          merged.add({
            ...item,
            if (override != null)
              'status': override['enabled'] == 1 ? 'enable' : 'disable',
          });
        }
        for (final row in rows) {
          if (assetKeys.contains(row['module_key'])) continue;
          merged.add({
            'id': row['module_key'],
            'title': row['title'],
            'group': row['group_key'],
            'icon': row['icon_key'],
            'order': row['display_order'],
            'status': row['enabled'] == 1 ? 'enable' : 'disable',
          });
        }
        return merged;
      case 'features':
        final db = _database;
        return db == null
            ? <Map<String, Object?>>[]
            : db.readSystemFeatures();
      case 'branch.roster':
      case 'branch.devices':
      case 'branch.users':
        final db = _database;
        final roster = db == null ? null : await db.readSystemRoster();
        final rawDevices = roster?['devices'];
        final devices = <Map<String, Object?>>[
          if (rawDevices is List)
            for (final row in rawDevices)
              if (row is Map)
                <String, Object?>{
                  // Device ID stays internal. UI uses the Admin device label.
                  'label': row['label'],
                  'platform': row['platform'],
                  'status': row['status'],
                },
        ];
        final rawUsers = roster?['users'];
        final users = rawUsers is List
            ? rawUsers
            : <Map<String, Object?>>[];
        if (resource == 'branch.devices') return devices;
        if (resource == 'branch.users') return users;
        return <String, Object?>{
          'devices': devices,
          'users': users,
        };
      case 'business':
        return _json.readObject(_businessAsset);
      case 'dashboard':
        return _json.readObject(_dashboardAsset);
      case 'ui.theme':
        return _prefs.getString(_themeKey);
      case 'ui.menu_style':
        return _prefs.getString(_menuStyleKey);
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
      case 'ui.menu_style':
        if (data is! String || data.trim().isEmpty) {
          throw ArgumentError.value(data, 'data', 'Menu style ID expected');
        }
        await _prefs.setString(_menuStyleKey, data);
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
