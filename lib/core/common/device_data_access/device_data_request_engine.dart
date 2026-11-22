import 'dart:convert';

import '../../../activation/secure_device_store.dart';
import '../../database/app_database.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../sync/infrastructure/infrastructure_engine.dart';
import '../sync/sync_policy.dart';
import 'device_data_access_policy.dart';

/// The channel must verify a server signature before returning a claim, claim
/// the UID atomically for this installation, recheck cancellation/expiry at
/// submission, and deduplicate results by the same request and command UIDs.
abstract interface class DeviceCommandChannel {
  String get installation;
  Future<Map<String, Object?>?> claim(ActivationSession session);
  Future<bool> authorized(
    ActivationSession session,
    Map<String, Object?> claim,
  );
  Future<void> submit(ActivationSession session, Map<String, Object?> result);
}

/// A registered verifier must authenticate the complete signed envelope,
/// including requester, purpose, policy revision, targets and expiry.
class HttpDeviceCommandChannel implements DeviceCommandChannel {
  HttpDeviceCommandChannel({
    required this.transport,
    required this.proof,
    required this.installation,
    required this.verifyEnvelope,
    required this.checkGrant,
  });
  final BackendTransport transport;
  final InstallationProof proof;
  @override
  final String installation;
  final Future<Map<String, Object?>> Function(Map<String, Object?> signed)
  verifyEnvelope;
  final Future<bool> Function(ActivationSession, Map<String, Object?>)
  checkGrant;

  @override
  Future<Map<String, Object?>?> claim(ActivationSession session) async {
    final inbox = await transport.exchange(
      session,
      'GET',
      '/api/v1/devices/commands',
      query: {'installation_uid': installation, 'limit': '1'},
      proof: proof,
    );
    final commands = inbox['commands'];
    if (commands is! List || commands.length > 1) {
      throw const FormatException('Invalid command inbox');
    }
    if (commands.isEmpty) return null;
    return verifyEnvelope(Map<String, Object?>.from(commands.single as Map));
  }

  @override
  Future<bool> authorized(
    ActivationSession session,
    Map<String, Object?> claim,
  ) => checkGrant(session, claim);
  @override
  Future<void> submit(
    ActivationSession session,
    Map<String, Object?> result,
  ) async {
    final uid = Uri.encodeComponent(result['command_uid'] as String);
    final receipt = await transport.exchange(
      session,
      'POST',
      '/api/v1/devices/commands/$uid/result',
      payload: result,
      proof: proof,
    );
    if (receipt['command_uid'] != result['command_uid'] ||
        receipt['request_uid'] != result['request_uid'] ||
        receipt['installation_uid'] != installation ||
        receipt['accepted'] != true) {
      throw const FormatException('Device result receipt mismatch');
    }
  }
}

class DeviceDataRequestEngine {
  DeviceDataRequestEngine(this.database, this.sessionProvider, {this.channel});
  final AppDatabase database;
  final Future<ActivationSession> Function() sessionProvider;
  final DeviceCommandChannel? channel;

  // Persist only replay identifiers until expiry. A crash after claiming a
  // request therefore fails closed; personal or diagnostic rows are never cached.
  Future<bool> _consume(
    String installation,
    String command,
    String request,
    int expires,
  ) async {
    final prefs = SharedPreferencesAsync();
    final key = 'kallah.deviceReads.v1.$installation';
    final encoded = await prefs.getString(key);
    final claims = encoded == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(jsonDecode(encoded) as Map);
    final now = DateTime.now().millisecondsSinceEpoch;
    claims.removeWhere((_, expiry) => (expiry as int) <= now);
    if (claims.containsKey('c:$command') ||
        claims.containsKey('r:$request') ||
        claims.length >= 256) {
      return false;
    }
    claims['c:$command'] = expires;
    claims['r:$request'] = expires;
    await prefs.setString(key, jsonEncode(claims));
    return true;
  }

  Future<void> check(bool Function() active) async {
    final transport = channel;
    if (transport == null || !active()) return;
    final session = await sessionProvider();
    if (session.tenantUid == null ||
        session.tenantUid != database.tenantUid ||
        session.branchUid == null ||
        session.branchUid != database.branchUid ||
        session.deviceUid != database.deviceId?.toString() ||
        session.accessToken?.isNotEmpty != true ||
        !session.expiresAt.isAfter(DateTime.now()) ||
        transport.installation.isEmpty ||
        !active()) {
      return;
    }
    final claim = await transport.claim(session);
    if (claim == null || !active()) return;
    final request = claim['request_uid'], command = claim['command_uid'];
    bool identifier(Object? v) =>
        v is String && RegExp(r'^[a-zA-Z0-9_-]{1,128}$').hasMatch(v);
    if (!identifier(request) ||
        !identifier(command) ||
        claim['installation_uid'] != transport.installation ||
        claim['tenant_uid'] != session.tenantUid ||
        claim['branch_uid'] != session.branchUid ||
        claim['device_uid'] != session.deviceUid) {
      throw const FormatException('Command target mismatch');
    }
    final envelope = {
      'request_uid': request,
      'command_uid': command,
      'installation_uid': transport.installation,
      'tenant_uid': session.tenantUid,
      'branch_uid': session.branchUid,
      'device_uid': session.deviceUid,
    };
    final created = claim['created_ms'], expires = claim['expires_ms'];
    final now = DateTime.now().millisecondsSinceEpoch;
    final valid =
        claim.keys.every(
          const {
            'request_uid',
            'command_uid',
            'installation_uid',
            'tenant_uid',
            'branch_uid',
            'device_uid',
            'query_id',
            'query_version',
            'requester',
            'purpose',
            'permission',
            'parameters',
            'policy_revision',
            'created_ms',
            'expires_ms',
          }.contains,
        ) &&
        SyncPolicy.remoteQueries(DeviceDataAccessPolicy.table)
            .contains(claim['query_id']) &&
        claim['query_version'] == DeviceDataAccessPolicy.version &&
        claim['purpose'] == DeviceDataAccessPolicy.purpose &&
        claim['permission'] == DeviceDataAccessPolicy.permission &&
        identifier(claim['requester']) &&
        identifier(claim['policy_revision']) &&
        claim['parameters'] is Map &&
        (claim['parameters'] as Map).isEmpty &&
        created is int &&
        expires is int &&
        created <= now &&
        expires > now &&
        expires - created <= DeviceDataAccessPolicy.maxLifetime.inMilliseconds;
    Future<void> reject() => transport.submit(session, {
      ...envelope,
      'status': 'REJECTED',
      'reason': 'POLICY_DENIED',
    });
    if (!valid ||
        !await transport.authorized(session, claim) ||
        !await database.hasActiveDeviceAssignment()) {
      if (active()) await reject();
      return;
    }
    if (!active()) return;
    if (!await _consume(
      transport.installation,
      command as String,
      request as String,
      expires,
    )) {
      if (active()) await reject();
      return;
    }
    if (!active() || DateTime.now().millisecondsSinceEpoch >= expires) return;
    final summary = await database
        .queueSummary(limit: DeviceDataAccessPolicy.countLimit + 1)
        .timeout(DeviceDataAccessPolicy.timeout);
    final count = summary.single['pending_count'] as int;
    final truncated = count > DeviceDataAccessPolicy.countLimit;
    final rows = [
      {'pending_count': truncated ? DeviceDataAccessPolicy.countLimit : count},
    ];
    final finished = DateTime.now().millisecondsSinceEpoch;
    if (!active()) return;
    if (finished >= expires ||
        !session.expiresAt.isAfter(DateTime.now()) ||
        utf8.encode(jsonEncode(rows)).length >
            DeviceDataAccessPolicy.maxBytes) {
      await reject();
      return;
    }
    await transport.submit(session, {
      ...envelope,
      'status': 'COMPLETED',
      'query_id': DeviceDataAccessPolicy.query,
      'query_version': DeviceDataAccessPolicy.version,
      'policy_revision': claim['policy_revision'],
      'executed_ms': finished,
      'fields': DeviceDataAccessPolicy.fields,
      'row_count': rows.length,
      'truncated': truncated,
      'rows': rows,
    });
  }
}
