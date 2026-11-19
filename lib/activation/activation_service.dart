import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'secure_device_store.dart';

class ActivationException implements Exception {
  const ActivationException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ActivationService {
  ActivationService({
    SecureDeviceStore? secureStore,
    http.Client? client,
    Uri? baseUri,
  })  : _secureStore = secureStore ?? SecureDeviceStore(),
        _client = client ?? http.Client(),
        _baseUri = baseUri ??
            Uri.parse(const String.fromEnvironment(
              'KALLAH_API_BASE_URL',
              defaultValue: 'https://api.kallah.in',
            ));

  static const String _activationPath = '/api/v1/devices/activate';

  final SecureDeviceStore _secureStore;
  final http.Client _client;
  final Uri _baseUri;

  Future<ActivationSession?> restoreSession() async {
    final session = await _secureStore.readActivation();
    if (session == null) return null;
    if (!session.expiresAt.isAfter(DateTime.now().toUtc())) return null;
    return session;
  }

  Future<ActivationSession> activate({
    required String username,
    required String password,
    required String licenseKey,
    required String deviceKey,
  }) async {
    if (username.trim().isEmpty ||
        password.isEmpty ||
        licenseKey.trim().isEmpty ||
        deviceKey.trim().isEmpty) {
      throw const ActivationException('நான்கு தகவல்களையும் நிரப்பவும்.');
    }

    final installationInstanceId =
        await _secureStore.getOrCreateInstallationInstanceId();
    final activationRequestId = SecureDeviceStore.generateUuidV4();

    final response = await _client
        .post(
          _baseUri.resolve(_activationPath),
          headers: const {
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'email': username.trim(),
            'password': password,
            'activation_key': licenseKey.trim().toUpperCase(),
            'installation_key': deviceKey.trim().toUpperCase(),
            'platform': Platform.operatingSystem,
            'installation_instance_id': installationInstanceId,
            'activation_request_id': activationRequestId,
          }),
        )
        .timeout(const Duration(seconds: 25));

    Map<String, dynamic> root;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) {
        throw const FormatException('JSON object expected');
      }
      root = Map<String, dynamic>.from(decoded);
    } on FormatException {
      throw ActivationException(
        'Activation server சரியான JSON response தரவில்லை (HTTP ${response.statusCode}).',
      );
    }

    final nested = root['data'] ?? root['activation'] ?? root['result'];
    final data = nested is Map ? Map<String, dynamic>.from(nested) : root;

    final statusText =
        (data['status'] ?? root['status'] ?? '').toString().toLowerCase();
    final successFlag = data['success'] ?? root['success'];
    final rejectedStatus = const {
      'failed',
      'failure',
      'error',
      'denied',
      'rejected',
      'inactive',
    }.contains(statusText);

    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        successFlag == false ||
        rejectedStatus) {
      throw ActivationException(_serverMessage(root, data));
    }

    final database = data['database'];
    final nestedDatabaseKey = database is Map
        ? (database['sqlite_key_hex'] ??
            database['database_key'] ??
            database['key'] ??
            database['sqlite_key'])
        : null;
    final rawDatabaseKey = _readString(data, const [
          'sqlite_key_hex',
          'database_key',
          'sqlite_key',
          'db_key',
        ]) ??
        (nestedDatabaseKey is String ? nestedDatabaseKey : null);

    if (rawDatabaseKey == null) {
      throw const ActivationException(
        'Activation response-ல் per-device database_key இல்லை. '
        'Database பாதுகாப்புக்காக activation நிறுத்தப்பட்டது.',
      );
    }

    final databaseKey = _normalizeDatabaseKey(rawDatabaseKey);
    final expiresAt = _readExpiry(
      data['expires_at'] ??
          data['license_expires_at'] ??
          data['valid_until'] ??
          root['expires_at'],
    );

    if (expiresAt == null) {
      throw const ActivationException(
        'Activation response-ல் சரியான expires_at இல்லை.',
      );
    }

    return ActivationSession(
      username: username.trim(),
      licenseKey: licenseKey.trim(),
      deviceKey: deviceKey.trim(),
      databaseKey: databaseKey,
      expiresAt: expiresAt,
      accessToken: _readString(data, const [
        'access_token',
        'token',
        'bearer_token',
      ]),
      refreshToken: _readString(data, const ['refresh_token']),
      tenantUid: _readId(data, const ['tenant_uid', 'tenant_id']),
      branchUid: _readId(data, const ['branch_uid', 'branch_id']),
    );
  }

  Future<void> persistSession(ActivationSession session) =>
      _secureStore.saveActivation(session);

  String _serverMessage(
    Map<String, dynamic> root,
    Map<String, dynamic> data,
  ) {
    final nestedError = data['error'] ?? root['error'];
    final nestedMessage = nestedError is Map
        ? _readString(
            Map<String, dynamic>.from(nestedError),
            const ['message', 'detail', 'code'],
          )
        : null;
    final message = nestedMessage ??
        _readString(data, const [
          'message',
          'detail',
          'error_description',
          'error',
        ]) ??
        _readString(root, const [
          'message',
          'detail',
          'error_description',
          'error',
        ]);
    return message ??
        'Activation தோல்வியடைந்தது. Keys மற்றும் license status சரிபார்க்கவும்.';
  }

  String? _readId(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
      if (value is num) return value.toString();
    }
    return null;
  }

  String? _readString(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return null;
  }

  DateTime? _readExpiry(Object? value) {
    if (value is num) {
      final numeric = value.toInt();
      final milliseconds =
          numeric > 1000000000000 ? numeric : numeric * 1000;
      return DateTime.fromMillisecondsSinceEpoch(
        milliseconds,
        isUtc: true,
      );
    }
    if (value is String) return DateTime.tryParse(value)?.toUtc();
    return null;
  }

  String _normalizeDatabaseKey(String value) {
    final trimmed = value.trim();
    List<int> bytes;

    if (trimmed.length == 64 &&
        RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(trimmed)) {
      bytes = List<int>.generate(
        32,
        (index) => int.parse(
          trimmed.substring(index * 2, index * 2 + 2),
          radix: 16,
        ),
      );
    } else {
      try {
        bytes = base64Url.decode(base64Url.normalize(trimmed));
      } on FormatException {
        try {
          bytes = base64.decode(base64.normalize(trimmed));
        } on FormatException {
          throw const ActivationException(
            'Server database_key format தவறாக உள்ளது.',
          );
        }
      }
    }

    if (bytes.length != 32) {
      throw const ActivationException(
        'Server database_key 32-byte key ஆக இருக்க வேண்டும்.',
      );
    }
    return base64UrlEncode(bytes);
  }

  void dispose() => _client.close();
}
