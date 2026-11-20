import 'dart:convert';

import 'package:app_kallah_pos/activation/activation_service.dart';
import 'package:app_kallah_pos/activation/secure_device_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _SavedDeviceStore extends SecureDeviceStore {
  ActivationSession? saved;
  String? instanceId = '11111111-1111-4111-8111-111111111111';
  int writes = 0;

  @override
  Future<ActivationSession?> readActivation() async => saved;

  @override
  Future<String?> readInstallationInstanceId() async => instanceId;

  @override
  Future<void> saveActivation(ActivationSession session) async {
    writes++;
    saved = session;
  }
}

ActivationSession _expiredSession({String? token = 'synthetic-signed-token'}) =>
    ActivationSession(
      username: 'synthetic@example.invalid',
      licenseKey: 'synthetic-license',
      deviceKey: 'synthetic-device',
      databaseKey: 'original-local-key',
      expiresAt: DateTime.now().toUtc().subtract(const Duration(days: 1)),
      accessToken: token,
      refreshToken: 'synthetic-revoked-refresh',
      deviceUid: '501',
    );

void main() {
  test(
    'Recovery requests OTP with saved identity without refreshing login',
    () async {
      final store = _SavedDeviceStore()..saved = _expiredSession();
      final requests = <http.Request>[];
      final service = ActivationService(
        secureStore: store,
        client: MockClient((request) async {
          requests.add(request);
          expect(
            request.url.path,
            '/api/v1/devices/secret-access/recovery/request',
          );
          expect(
            request.headers['Authorization'],
            'Bearer synthetic-signed-token',
          );
          expect(jsonDecode(request.body), {
            'purpose': 'secret_page',
            'installation_instance_id': store.instanceId,
          });
          return http.Response(
            jsonEncode({
              'data': {
                'request_id': 'synthetic-request',
                'status': 'pending',
                'expires_at': DateTime.now()
                    .toUtc()
                    .add(const Duration(seconds: 90))
                    .toIso8601String(),
              },
            }),
            200,
          );
        }),
      );
      addTearDown(service.dispose);

      final challenge = await service.requestSecretAccess(recovery: true);
      expect(challenge.requestId, 'synthetic-request');
      expect(requests, hasLength(1));
      expect(store.writes, 0);
      expect(store.saved!.databaseKey, 'original-local-key');
    },
  );

  test(
    'Recovery OTP verification uses the same installation and no refresh',
    () async {
      final store = _SavedDeviceStore()..saved = _expiredSession();
      var calls = 0;
      final service = ActivationService(
        secureStore: store,
        client: MockClient((request) async {
          calls++;
          expect(
            request.url.path,
            '/api/v1/devices/secret-access/recovery/verify',
          );
          expect(
            request.headers['Authorization'],
            'Bearer synthetic-signed-token',
          );
          expect(jsonDecode(request.body), {
            'request_id': 'synthetic-request',
            'code': '0042',
            'installation_instance_id': store.instanceId,
          });
          return http.Response('{"data":{"verified":true}}', 200);
        }),
      );
      addTearDown(service.dispose);
      await service.verifySecretAccess(
        requestId: 'synthetic-request',
        code: '0042',
        recovery: true,
      );
      expect(calls, 1);
      expect(store.writes, 0);
    },
  );

  test('Rejected recovery OTP is never accepted locally', () async {
    final store = _SavedDeviceStore()..saved = _expiredSession();
    final service = ActivationService(
      secureStore: store,
      client: MockClient(
        (_) async => http.Response('{"data":{"verified":false}}', 200),
      ),
    );
    addTearDown(service.dispose);
    await expectLater(
      service.verifySecretAccess(
        requestId: 'synthetic-request',
        code: '9999',
        recovery: true,
      ),
      throwsA(isA<ActivationException>()),
    );
  });

  test(
    'Missing saved token or installation denies recovery before network',
    () async {
      for (final missingToken in [true, false]) {
        final store = _SavedDeviceStore()
          ..saved = _expiredSession(
            token: missingToken ? null : 'synthetic-token',
          )
          ..instanceId = missingToken ? 'saved-instance' : null;
        var calls = 0;
        final service = ActivationService(
          secureStore: store,
          client: MockClient((_) async {
            calls++;
            return http.Response('{}', 500);
          }),
        );
        try {
          await expectLater(
            service.requestSecretAccess(recovery: true),
            throwsA(isA<ActivationException>()),
          );
          expect(calls, 0);
          expect(store.writes, 0);
        } finally {
          service.dispose();
        }
      }
    },
  );

  test(
    'Normal Secret Access still rejects an expired business session',
    () async {
      final store = _SavedDeviceStore()..saved = _expiredSession();
      var calls = 0;
      final service = ActivationService(
        secureStore: store,
        client: MockClient((_) async {
          calls++;
          return http.Response('{}', 500);
        }),
      );
      addTearDown(service.dispose);
      await expectLater(
        service.requestSecretAccess(),
        throwsA(isA<ActivationException>()),
      );
      expect(calls, 0);
    },
  );

  test(
    'Fresh re-activation validation ignores stale expired/revoked stored session',
    () async {
      final store = _SavedDeviceStore()
        ..saved = _expiredSession(token: 'old-revoked-token');
      final freshExpiry = DateTime.now().toUtc().add(const Duration(days: 30));
      final leaseExpiry = DateTime.now().toUtc().add(const Duration(days: 7));
      final freshSession = ActivationSession(
        username: 'synthetic@example.invalid',
        licenseKey: 'NEW-LICENSE-KEY',
        deviceKey: 'synthetic-device',
        databaseKey: 'original-local-key',
        expiresAt: freshExpiry,
        accessToken: 'fresh-active-token',
        refreshToken: 'fresh-refresh-token',
        tenantUid: '10',
        branchUid: '20',
        deviceUid: '501',
        accessTokenExpiresAt:
            DateTime.now().toUtc().add(const Duration(minutes: 15)),
        offlineLease: 'v1.payload.sig',
        offlineLeaseExpiresAt: leaseExpiry,
      );
      final service = ActivationService(
        secureStore: store,
        client: MockClient((request) async {
          expect(request.url.path, '/api/v1/devices/status');
          expect(
            request.headers['Authorization'],
            'Bearer fresh-active-token',
          );
          return http.Response(
            jsonEncode({
              'data': {
                'activated': true,
                'device_id': 501,
                'tenant_id': 10,
                'branch_id': 20,
                'branch_code': 'MAIN',
                'branch_name': 'Main Branch',
                'business_type': 'retail',
                'license_expires_at': freshExpiry.toIso8601String(),
                'offline_lease': 'v1.payload.sig',
                'offline_lease_expires_at': leaseExpiry.toIso8601String(),
              },
            }),
            200,
          );
        }),
      );
      addTearDown(service.dispose);

      final verified = await service.validateDeviceSession(
        freshSession,
        preferStoredSession: false,
      );
      expect(verified.accessToken, 'fresh-active-token');
      expect(verified.licenseKey, 'NEW-LICENSE-KEY');
      expect(store.writes, 1);
      expect(store.saved!.accessToken, 'fresh-active-token');
      expect(service.verifiedBranchDetails?.branchCode, 'MAIN');
    },
  );
}
