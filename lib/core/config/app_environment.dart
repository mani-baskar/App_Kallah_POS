import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Target Hosting MariaDB sector selected via X-Kallah-Env on the single API.
enum KallahDbEnv {
  dev('dev', 'DEV', 'dnatechy_kallah'),
  tst('tst', 'TST', 'dnatechy_kallah_tst'),
  prd('prd', 'PRD', 'dnatechy_kallah_prd');

  const KallahDbEnv(this.headerValue, this.shortLabel, this.databaseName);

  final String headerValue;
  final String shortLabel;
  final String databaseName;

  static KallahDbEnv fromValue(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final env in values) {
      if (env.headerValue == normalized) return env;
    }
    return KallahDbEnv.dev;
  }
}

/// Central environment config for KALLAH POS (single API + X-Kallah-Env DB switch).
abstract final class AppEnvironment {
  static const String _prefKey = 'kallah_db_env';

  static final ValueNotifier<KallahDbEnv> current = ValueNotifier<KallahDbEnv>(
    KallahDbEnv.fromValue(
      const String.fromEnvironment('KALLAH_ENV', defaultValue: 'dev'),
    ),
  );

  static Uri get apiBaseUri => Uri.parse(
    const String.fromEnvironment(
      'KALLAH_API_BASE_URL',
      defaultValue: 'https://api.kallah.in',
    ),
  );

  static Map<String, String> get envHeader => {
    'X-Kallah-Env': current.value.headerValue,
  };

  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefKey);
      if (saved != null && saved.trim().isNotEmpty) {
        current.value = KallahDbEnv.fromValue(saved);
      }
    } catch (_) {
      // Fall back to compile-time KALLAH_ENV default.
    }
  }

  static Future<void> setEnv(KallahDbEnv env) async {
    current.value = env;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, env.headerValue);
    } catch (_) {
      // In-memory switch still applies for the active session.
    }
  }
}
