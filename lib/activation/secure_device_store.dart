import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

// Android Keystore / Windows protected storage-ல் activation metadata மற்றும்
// per-device SQLCipher key மட்டும் சேமிக்கப்படும். Password சேமிக்கப்படாது.
class ActivationSession {
  const ActivationSession({
    required this.username,
    required this.licenseKey,
    required this.deviceKey,
    required this.databaseKey,
    required this.expiresAt,
    this.accessToken,
    this.refreshToken,
    this.tenantUid,
    this.branchUid,
  });

  final String username;
  final String licenseKey;
  final String deviceKey;
  final String databaseKey; // Base64url encoding of a 32-byte key.
  final DateTime expiresAt;
  final String? accessToken;
  final String? refreshToken;
  final String? tenantUid;
  final String? branchUid;

  Map<String, Object?> toJson() => {
        'username': username,
        'license_key': licenseKey,
        'device_key': deviceKey,
        'database_key': databaseKey,
        'expires_at': expiresAt.toUtc().toIso8601String(),
        'access_token': accessToken,
        'refresh_token': refreshToken,
        'tenant_uid': tenantUid,
        'branch_uid': branchUid,
      };

  static ActivationSession? fromJson(Map<String, dynamic> json) {
    String? readString(String key) {
      final value = json[key];
      if (value is! String || value.trim().isEmpty) return null;
      return value;
    }

    final username = readString('username');
    final licenseKey = readString('license_key');
    final deviceKey = readString('device_key');
    final databaseKey = readString('database_key');
    final expiryText = readString('expires_at');
    final expiresAt =
        expiryText == null ? null : DateTime.tryParse(expiryText)?.toUtc();

    if (username == null ||
        licenseKey == null ||
        deviceKey == null ||
        databaseKey == null ||
        expiresAt == null) {
      return null;
    }

    return ActivationSession(
      username: username,
      licenseKey: licenseKey,
      deviceKey: deviceKey,
      databaseKey: databaseKey,
      expiresAt: expiresAt,
      accessToken: readString('access_token'),
      refreshToken: readString('refresh_token'),
      tenantUid: readString('tenant_uid'),
      branchUid: readString('branch_uid'),
    );
  }
}

class SecureDeviceStore {
  SecureDeviceStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const String _activationRecordKey = 'kallah.activation.record.v1';
  final FlutterSecureStorage _storage;

  Future<ActivationSession?> readActivation() async {
    final raw = await _storage.read(key: _activationRecordKey);
    if (raw == null || raw.isEmpty) return null;

    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      throw const FormatException('Stored activation record is invalid');
    }
    return ActivationSession.fromJson(Map<String, dynamic>.from(decoded));
  }

  Future<void> saveActivation(ActivationSession session) async {
    await _storage.write(
      key: _activationRecordKey,
      value: jsonEncode(session.toJson()),
    );
  }
}
