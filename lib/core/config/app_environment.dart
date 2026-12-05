import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../activation/secure_device_store.dart';

enum KallahDbEnv {
  dev('dev', 'DEV'),
  tst('tst', 'TST'),
  prd('prd', 'PRD');

  const KallahDbEnv(this.headerValue, this.shortLabel);

  final String headerValue;
  final String shortLabel;

  static KallahDbEnv? tryParse(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    for (final env in values) {
      if (env.headerValue == normalized) return env;
    }
    return null;
  }
}

abstract final class AppEnvironment {
  static const _legacyPrefKey = 'kallah_db_env';
  static final Uri legacyBaseUri = Uri.parse(
    const String.fromEnvironment(
      'KALLAH_API_BASE_URL',
      defaultValue: 'https://api.kallah.in',
    ),
  );
  static final Uri _root = Uri.parse('https://api.kallah.in');
  static KallahDbEnv _legacyEnvironment = KallahDbEnv.tryParse(
    const String.fromEnvironment('KALLAH_ENV', defaultValue: 'dev'),
  ) ?? KallahDbEnv.dev;

  static final ValueNotifier<KallahDbEnv?> _current = ValueNotifier(null);
  static ValueListenable<KallahDbEnv?> get current => _current;

  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _legacyEnvironment =
          KallahDbEnv.tryParse(prefs.getString(_legacyPrefKey)) ?? _legacyEnvironment;
    } catch (_) {
      // Retain the previous build default for legacy activation records.
    }
  }

  static KallahDbEnv? licenseEnvironment(String licenseKey) {
    final prefix = licenseKey.trim().toUpperCase().split('-').first;
    return switch (prefix) {
      'LD' => KallahDbEnv.dev,
      'LT' => KallahDbEnv.tst,
      'LP' => KallahDbEnv.prd,
      _ => null,
    };
  }

  static Uri approvedBase(KallahDbEnv environment) => switch (environment) {
    KallahDbEnv.dev => _root.replace(path: '/dev'),
    KallahDbEnv.tst => _root.replace(path: '/tst'),
    KallahDbEnv.prd => _root.replace(path: '/prd'),
  };

  static Uri activationBase(KallahDbEnv? environment) {
    if (environment == null || legacyBaseUri == _root ||
        legacyBaseUri == approvedBase(environment)) {
      return legacyBaseUri;
    }
    throw StateError('Configured API URL differs from the license environment');
  }

  static bool usesPreviousProductionRoot(ActivationSession session) =>
      session.environment == KallahDbEnv.prd.headerValue &&
      session.apiBaseUrl == _root.toString();

  static void showSession(ActivationSession? session) {
    _current.value = KallahDbEnv.tryParse(
      session?.environment ?? session?.legacyEnvironment,
    );
  }

  static ActivationSession pinLegacySession(ActivationSession session) {
    if (session.apiBaseUrl != null) return session;
    return session.copyWith(
      apiBaseUrl: legacyBaseUri.toString(),
      legacyEnvironment: _legacyEnvironment.headerValue,
    );
  }

  static Uri sessionBase(ActivationSession session) {
    final raw = session.apiBaseUrl;
    final environment = KallahDbEnv.tryParse(session.environment);
    if (session.environment != null && environment == null) {
      throw StateError('Invalid saved activation environment');
    }
    if (usesPreviousProductionRoot(session)) {
      return _root;
    }
    final approved = environment == null
        ? legacyBaseUri
        : approvedBase(environment);
    if ((environment != null || raw != null) && raw != approved.toString()) {
      throw StateError('Invalid saved activation API URL');
    }
    return approved;
  }

  static Map<String, String> sessionHeaders(ActivationSession session) {
    final value = session.environment ??
        session.legacyEnvironment ??
        (session.apiBaseUrl == null ? _legacyEnvironment.headerValue : null);
    if (value == null) return const {};
    final parsed = KallahDbEnv.tryParse(value);
    if (parsed == null) throw StateError('Invalid saved database environment');
    return {'X-Kallah-Env': parsed.headerValue};
  }

  static bool sameRoute(ActivationSession first, ActivationSession second) =>
      sessionBase(first) == sessionBase(second) &&
      sessionHeaders(first)['X-Kallah-Env'] ==
          sessionHeaders(second)['X-Kallah-Env'];

  static Uri endpoint(
    Uri base,
    String path, {
    Map<String, String>? query,
  }) {
    final relative = Uri.parse(path);
    if (base.scheme != 'https' ||
        base.host.isEmpty ||
        base.hasQuery ||
        base.hasFragment ||
        base.userInfo.isNotEmpty ||
        !path.startsWith('/api/v1/') ||
        !relative.path.startsWith('/api/v1/') ||
        relative.hasAuthority ||
        relative.hasQuery ||
        relative.hasFragment ||
        path.split('/').map(Uri.decodeComponent).any(
          (segment) => segment == '.' || segment == '..',
        )) {
      throw const FormatException('Invalid KALLAH API endpoint');
    }
    final prefix = base.path.endsWith('/')
        ? base.path.substring(0, base.path.length - 1)
        : base.path;
    return base.replace(path: '$prefix${relative.path}', queryParameters: query);
  }

  static Future<http.Response> send(
    http.Client client,
    String method,
    Uri uri, {
    required Map<String, String> headers,
    String? body,
  }) async {
    final request = http.Request(method, uri)..followRedirects = false;
    request.headers.addAll(headers);
    if (body != null) request.body = body;
    return http.Response.fromStream(await client.send(request));
  }
}
