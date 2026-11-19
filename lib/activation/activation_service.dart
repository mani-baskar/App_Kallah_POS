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
  static const String _deviceStatusPath = '/api/v1/devices/status';
  static const String _refreshPath = '/api/v1/auth/refresh';
  static const String _secretAccessRequestPath =
      '/api/v1/devices/secret-access/request';
  static const String _secretAccessVerifyPath =
      '/api/v1/devices/secret-access/verify';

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
      deviceUid: _readId(data, const ['device_id']),
      accessTokenExpiresAt: _readTokenExpiry(data['expires_in']),
    );
  }

  Future<void> persistSession(ActivationSession session) =>
      _secureStore.saveActivation(session);

  Future<SecretAccessChallenge> requestSecretAccess() async {
    final session = await _sessionWithFreshAccessToken();
    final response = await _client
        .post(
          _baseUri.resolve(_secretAccessRequestPath),
          headers: {
            'Accept': 'application/json',
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ${session.accessToken}',
          },
          body: jsonEncode({'purpose': 'secret_page'}),
        )
        .timeout(const Duration(seconds: 15));
    final data = _responseData(response, 'Secret access request');
    final requestId = _readString(data, const ['request_id']);
    final status = (data['status'] ?? '').toString().toLowerCase();
    final expiresAt = _readExpiry(data['expires_at']);

    if (requestId == null ||
        status != 'pending' ||
        expiresAt == null ||
        !expiresAt.isAfter(DateTime.now().toUtc())) {
      throw const ActivationException(
        'Hosting API சரியான pending OTP request-ஐ உருவாக்கவில்லை.',
      );
    }
    return SecretAccessChallenge(
      requestId: requestId,
      expiresAt: expiresAt,
    );
  }

  Future<void> verifySecretAccess({
    required String requestId,
    required String code,
  }) async {
    if (requestId.trim().isEmpty ||
        !RegExp(r'^[0-9]{4}$').hasMatch(code)) {
      throw const ActivationException('4 இலக்க OTP-ஐ சரியாக உள்ளிடவும்.');
    }

    final session = await _sessionWithFreshAccessToken();
    final response = await _client
        .post(
          _baseUri.resolve(_secretAccessVerifyPath),
          headers: {
            'Accept': 'application/json',
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ${session.accessToken}',
          },
          body: jsonEncode({
            'request_id': requestId,
            'code': code,
          }),
        )
        .timeout(const Duration(seconds: 15));
    final data = _responseData(response, 'Secret access verification');
    if (data['verified'] != true) {
      throw const ActivationException(
        'OTP சரிபார்க்கப்படவில்லை. Secret Page திறக்கப்படாது.',
      );
    }
  }

  Future<ActivationSession> _sessionWithFreshAccessToken() async {
    var session = await _secureStore.readActivation();
    if (session == null ||
        !session.expiresAt.isAfter(DateTime.now().toUtc())) {
      throw const ActivationException(
        'இந்த POS device activate செய்யப்படவில்லை அல்லது license காலாவதியாகிவிட்டது.',
      );
    }

    // Older saved sessions did not persist device_id. Recover it only through
    // the existing authenticated status endpoint; never infer it locally.
    if (session.deviceUid == null) {
      final token = session.accessToken;
      if (token == null) {
        throw const ActivationException(
          'Device identity இல்லை. POS device-ஐ மீண்டும் activate செய்யவும்.',
        );
      }
      final statusResponse = await _client
          .get(
            _baseUri.resolve(_deviceStatusPath),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 15));
      final statusData = _responseData(statusResponse, 'Device session');
      final deviceId = _readId(statusData, const ['device_id']);
      if (deviceId == null) {
        throw const ActivationException(
          'Hosting API device ID வழங்கவில்லை. மீண்டும் activate செய்யவும்.',
        );
      }
      session = session.copyWith(deviceUid: deviceId);
      await _secureStore.saveActivation(session);
    }

    final accessExpiry = session.accessTokenExpiresAt;
    if (session.accessToken != null &&
        accessExpiry != null &&
        accessExpiry.isAfter(
          DateTime.now().toUtc().add(const Duration(seconds: 30)),
        )) {
      return session;
    }

    final deviceId = int.tryParse(session.deviceUid ?? '');
    final refreshToken = session.refreshToken;
    if (deviceId == null || deviceId <= 0 || refreshToken == null) {
      throw const ActivationException(
        'Online session காலாவதியாகிவிட்டது. Device-ஐ மீண்டும் activate செய்யவும்.',
      );
    }

    final refreshResponse = await _client
        .post(
          _baseUri.resolve(_refreshPath),
          headers: const {
            'Accept': 'application/json',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'refresh_token': refreshToken,
            'device_id': deviceId,
          }),
        )
        .timeout(const Duration(seconds: 15));
    final refreshed = _responseData(refreshResponse, 'Session refresh');
    final accessToken = _readString(refreshed, const [
      'access_token',
      'token',
      'bearer_token',
    ]);
    final rotatedRefreshToken =
        _readString(refreshed, const ['refresh_token']);
    final expiresIn = refreshed['expires_in'];
    if (accessToken == null ||
        rotatedRefreshToken == null ||
        expiresIn is! num ||
        expiresIn <= 0) {
      throw const ActivationException(
        'Hosting API புதிய authenticated session வழங்கவில்லை.',
      );
    }

    final updated = session.copyWith(
      accessToken: accessToken,
      refreshToken: rotatedRefreshToken,
      deviceUid: deviceId.toString(),
      accessTokenExpiresAt: _readTokenExpiry(expiresIn),
    );
    await _secureStore.saveActivation(updated);
    return updated;
  }

  Map<String, dynamic> _responseData(
    http.Response response,
    String operation,
  ) {
    Map<String, dynamic> root;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) throw const FormatException();
      root = Map<String, dynamic>.from(decoded);
    } on FormatException {
      throw ActivationException(
        '$operation: Hosting API சரியான JSON response தரவில்லை '
        '(HTTP ${response.statusCode}).',
      );
    }

    final nested = root['data'] ?? root['result'] ?? root['activation'];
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
      'expired',
    }.contains(statusText);

    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        successFlag == false ||
        rejectedStatus) {
      throw ActivationException(_serverMessage(root, data));
    }
    return data;
  }

  DateTime? _readTokenExpiry(Object? value) {
    if (value is! num || value <= 0) return null;
    return DateTime.now().toUtc().add(Duration(seconds: value.toInt()));
  }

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

class SecretAccessChallenge {
  const SecretAccessChallenge({
    required this.requestId,
    required this.expiresAt,
  });

  final String requestId;
  final DateTime expiresAt;
}
