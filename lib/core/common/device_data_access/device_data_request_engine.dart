import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart' show MethodChannel;

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../activation/secure_device_store.dart';
import '../../database/app_database.dart';
import '../../database/database_tables.dart';
import '../image_process/media_backup_bundle.dart';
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
  Future<Map<String, Object?>> requestSnapshotUploadUrls(
    ActivationSession session,
    String commandUid,
    Map<String, Object?> payload,
  ) => throw UnsupportedError('Snapshot upload URLs not configured');
  Future<void> uploadBytesToPresignedUrl(
    String uploadUrl,
    Uint8List bytes,
    String contentType,
  ) => throw UnsupportedError('Presigned upload not configured');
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

  /// Constructs a pinned-key HTTP device command channel that verifies `cmd1.`
  /// Ed25519 envelopes locally and rechecks active device assignment + lease.
  factory HttpDeviceCommandChannel.pinned({
    required BackendTransport transport,
    required InstallationProof proof,
    required String installation,
    required AppDatabase database,
    SignedEnvelopeVerifier? verifier,
  }) {
    final envVerifier = verifier ?? SignedEnvelopeVerifier();
    return HttpDeviceCommandChannel(
      transport: transport,
      proof: proof,
      installation: installation,
      verifyEnvelope: (signed) async {
        final token = signed['signed_envelope'];
        if (token is! String || token.isEmpty) {
          throw const FormatException('Missing signed command envelope');
        }
        return envVerifier.verify(token, expectedPrefix: 'cmd1');
      },
      checkGrant: (session, claim) async {
        if (!await database.hasActiveDeviceAssignment()) return false;
        final permission = claim['permission'];
        return permission is String && permission.isNotEmpty;
      },
    );
  }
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

  @override
  Future<Map<String, Object?>> requestSnapshotUploadUrls(
    ActivationSession session,
    String commandUid,
    Map<String, Object?> payload,
  ) {
    final uid = Uri.encodeComponent(commandUid);
    return transport.exchange(
      session,
      'POST',
      '/api/v1/devices/commands/$uid/snapshot-upload-urls',
      payload: payload,
      proof: proof,
    );
  }

  Future<void> relayBackup(
    ActivationSession session, String commandUid, String requestUid,
    Uint8List bytes, String digest, String expectedKey, {
    int? partBytes,
    bool Function()? canUpload,
  }) async {
    final path = '/api/v1/devices/commands/${Uri.encodeComponent(commandUid)}/snapshot-backup';
    if (bytes.isEmpty || bytes.length > 8 * 1024 * 1024 ||
        (partBytes != null && partBytes != 512 * 1024)) {
      throw const FormatException('Invalid backup size');
    }
    late Map<String, Object?> result;
    if (partBytes == null) {
      // Compatibility with API versions that only advertise a binary relay.
      result = await transport.exchange(
        session, 'POST', path, proof: proof,
        backup: (bytes: bytes, requestUid: requestUid, installation: installation, sha256: digest),
      );
    } else {
      // Each signed JSON request fits the hosting gateway. A retry starts
      // from zero and reuses the original encrypted bytes and command.
      for (var start = 0; start < bytes.length; start += partBytes) {
        if (canUpload?.call() == false) throw StateError('Snapshot request expired');
        final end = (start + partBytes).clamp(0, bytes.length);
        result = await transport.exchange(
          session, 'POST', path, proof: proof, maxBytes: 1024 * 1024,
          payload: {
            'request_uid': requestUid, 'installation_uid': installation,
            'sha256': digest, 'offset': start, 'size_bytes': bytes.length,
            'data': base64Encode(Uint8List.sublistView(bytes, start, end)),
          },
        );
        if (end < bytes.length &&
            (result['next_offset'] != end || result['sha256'] != digest)) {
          throw const FormatException('Backup part receipt mismatch');
        }
      }
    }
    if (result['backup_r2_key'] != expectedKey || result['sha256'] != digest ||
        result['size_bytes'] != bytes.length) {
      throw const FormatException('Backup receipt mismatch');
    }
  }

  @override
  Future<void> uploadBytesToPresignedUrl(
    String uploadUrl,
    Uint8List bytes,
    String contentType,
  ) => _putSnapshot(uploadUrl, bytes, contentType, useRelayOnTimeout: false);

  Future<void> _putSnapshot(
    String uploadUrl, Uint8List bytes, String contentType, {
    required bool useRelayOnTimeout,
  }) async {
    final uri = Uri.parse(uploadUrl);
    final client = http.Client();
    int status;
    try {
      final request = http.Request('PUT', uri)
        ..followRedirects = false
        ..headers['Content-Type'] = contentType
        ..bodyBytes = bytes;
      // Leave time in the background job for the authenticated chunk relay
      // and completion receipt if the direct Android TLS connection stalls.
      final response = await client.send(request).timeout(
        useRelayOnTimeout ? const Duration(seconds: 18) : DeviceDataAccessPolicy.snapshotTimeout,
      );
      status = response.statusCode;
    } catch (error) {
      if (error is! HandshakeException && error is! SocketException &&
          error is! http.ClientException && error is! TimeoutException) {
        rethrow;
      }
      // The same URL and bytes can be PUT again after a socket reset.
      client.close();
      if (useRelayOnTimeout || !Platform.isAndroid || uri.scheme != 'https' ||
          !uri.host.endsWith('.r2.cloudflarestorage.com') ||
          !uri.path.contains('/device-db-snapshots/')) rethrow;
      status = await const MethodChannel('kallah/snapshot_tls')
          .invokeMethod<int>('put', {'url': uploadUrl, 'bytes': bytes, 'type': contentType})
          .timeout(DeviceDataAccessPolicy.snapshotTimeout) ?? -1;
    } finally {
      client.close();
    }
    if (status == -1) throw const SocketException('Snapshot connection failed');
    if (status == 408 || status == 429 || status >= 500) {
      throw BackendHttpError(status);
    }
    if (status < 200 || status >= 300) {
      throw StateError('R2 upload failed (HTTP $status)');
    }
  }
}

class DeviceDataRequestEngine {
  DeviceDataRequestEngine(
    this.database,
    this.sessionProvider, {
    this.channel,
    this.onRepairCommitted,
  });
  final AppDatabase database;
  final Future<ActivationSession> Function() sessionProvider;
  final DeviceCommandChannel? channel;
  final Future<void> Function()? onRepairCommitted;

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

  // Keep only the completion metadata in memory. If connectivity drops
  // after upload, the next poll can deliver the same signed-request receipt
  // without claiming another export or repeating a repair.
  ({Map<String, Object?> result, int expiry})? _snapshotReceipt;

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
    final pending = _snapshotReceipt;
    if (pending != null) {
      final result = pending.result;
      if (pending.expiry <= DateTime.now().millisecondsSinceEpoch ||
          result['installation_uid'] != transport.installation ||
          result['tenant_uid'] != session.tenantUid ||
          result['branch_uid'] != session.branchUid ||
          result['device_uid'] != session.deviceUid) {
        _snapshotReceipt = null;
      } else {
        try {
          await transport.submit(session, result);
          if (identical(_snapshotReceipt?.result, result)) _snapshotReceipt = null;
        } catch (error) {
          if (_interrupted(error) ||
              (error is BackendHttpError && error.status == 401)) rethrow;
          if (identical(_snapshotReceipt?.result, result)) _snapshotReceipt = null;
          rethrow;
        }
        if (!active()) return;
      }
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
    final spec = DeviceDataAccessPolicy.specFor(claim['query_id']);
    final rawParams = claim['parameters'];
    List<({String sql, List<Object?> args})>? parsedRepairStatements;
    bool validParams() {
      if (spec == null || rawParams is! Map) return false;
      for (final entry in rawParams.entries) {
        if (!spec.allowedParameters.contains(entry.key)) return false;
        if (entry.key == 'since_ms' &&
            (entry.value is! int || (entry.value as int) < 0)) {
          return false;
        }
      }
      if (spec.id == DeviceDataAccessPolicy.sqliteRepairQuery) {
        final rawStatements = rawParams['statements'];
        if (rawStatements is! List ||
            rawStatements.isEmpty ||
            rawStatements.length > DeviceDataAccessPolicy.repairMaxStatements) {
          return false;
        }
        final triggerSync = rawParams['trigger_sync'];
        if (triggerSync != null && triggerSync is! bool) return false;
        final resetCheckpoints = rawParams['reset_checkpoints'];
        if (resetCheckpoints != null && resetCheckpoints is! bool) return false;
        final reason = rawParams['reason'];
        if (reason != null && (reason is! String || reason.length > 200)) {
          return false;
        }
        final parsed = <({String sql, List<Object?> args})>[];
        for (final item in rawStatements) {
          Object? rawSql;
          Object? rawArgs;
          if (item is String) {
            rawSql = item;
            rawArgs = const <Object?>[];
          } else if (item is Map) {
            rawSql = item['sql'];
            rawArgs = item['args'] ?? const <Object?>[];
          } else {
            return false;
          }
          final sql = DeviceDataAccessPolicy.validateRepairSql(rawSql);
          if (sql == null ||
              rawArgs is! List ||
              rawArgs.length >
                  DeviceDataAccessPolicy.repairMaxArgsPerStatement) {
            return false;
          }
          final args = <Object?>[];
          for (final a in rawArgs) {
            if (a != null && a is! bool && a is! int && a is! double && a is! String) {
              return false;
            }
            args.add(a);
          }
          parsed.add((sql: sql, args: args));
        }
        parsedRepairStatements = parsed;
      } else if (spec.id == DeviceDataAccessPolicy.dbSnapshotQuery) {
        final incDb = rawParams['include_raw_db'];
        final incBk = rawParams['include_backup'];
        final reason = rawParams['reason'];
        if (incDb != null && incDb is! bool) return false;
        if (incBk != null && incBk is! bool) return false;
        if (incDb == false && incBk == false) return false;
        if (reason != null && (reason is! String || reason.length > 200)) {
          return false;
        }
      }
      return true;
    }

    final valid =
        spec != null &&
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
        SyncPolicy.remoteQueries(spec.table).contains(spec.id) &&
        claim['query_version'] == spec.version &&
        claim['purpose'] == spec.purpose &&
        claim['permission'] == spec.permission &&
        identifier(claim['requester']) &&
        identifier(claim['policy_revision']) &&
        validParams() &&
        created is int &&
        expires is int &&
        created <= now &&
        expires > now &&
        expires - created <= spec.maxLifetime.inMilliseconds;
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
    final params = Map<String, Object?>.from(rawParams as Map);
    late final List<Map<String, Object?>> rows;
    late final bool truncated;
    switch (spec.id) {
      case DeviceDataAccessPolicy.query:
        final summary = await database
            .queueSummary(limit: DeviceDataAccessPolicy.countLimit + 1)
            .timeout(DeviceDataAccessPolicy.timeout);
        final count = summary.single['pending_count'] as int;
        truncated = count > DeviceDataAccessPolicy.countLimit;
        rows = [
          {'pending_count': truncated ? DeviceDataAccessPolicy.countLimit : count},
        ];
      case DeviceDataAccessPolicy.replicaStatusQuery:
        final raw = await database
            .replicaStatusSummary(limit: spec.maxRows + 1)
            .timeout(DeviceDataAccessPolicy.timeout);
        truncated = raw.length > spec.maxRows;
        rows = raw.take(spec.maxRows).toList();
      case DeviceDataAccessPolicy.auditSummaryQuery:
        final raw = await database
            .auditEventSummary(
              sinceMs: params['since_ms'] as int?,
              limit: spec.maxRows + 1,
            )
            .timeout(DeviceDataAccessPolicy.timeout);
        truncated = raw.length > spec.maxRows;
        rows = raw.take(spec.maxRows).toList();
      case DeviceDataAccessPolicy.sqliteRepairQuery:
        final repairStatements = parsedRepairStatements;
        if (repairStatements == null || repairStatements.isEmpty) {
          await reject();
          return;
        }
        final resetCheckpoints = params['reset_checkpoints'] == true;
        final raw = await database
            .executeRemoteRepair(
              statements: repairStatements,
              resetCheckpoints: resetCheckpoints,
              maxSelectRows: DeviceDataAccessPolicy.repairMaxSelectRows,
            )
            .timeout(DeviceDataAccessPolicy.repairTimeout);
        truncated = raw.length > spec.maxRows;
        rows = raw.take(spec.maxRows).toList();
      case DeviceDataAccessPolicy.dbSnapshotQuery:
        final snapshotRow = await _executeSilentDbSnapshotUpload(
          session: session,
          transport: transport,
          commandUid: command,
          requestUid: request,
          canUpload: () => active() &&
              DateTime.now().millisecondsSinceEpoch < expires &&
              session.expiresAt.isAfter(DateTime.now()),
          includeRawDb: params['include_raw_db'] != false,
          includeBackup: params['include_backup'] != false,
        );
        truncated = false;
        rows = [snapshotRow];
      default:
        await reject();
        return;
    }
    final finished = DateTime.now().millisecondsSinceEpoch;
    final snapshot = spec.id == DeviceDataAccessPolicy.dbSnapshotQuery;
    if (!active() && !snapshot) return;
    if (finished >= expires ||
        !session.expiresAt.isAfter(DateTime.now()) ||
        utf8.encode(jsonEncode(rows)).length > spec.maxBytes) {
      await reject();
      return;
    }
    final result = <String, Object?>{
      ...envelope,
      'status': 'COMPLETED',
      'query_id': spec.id,
      'query_version': spec.version,
      'policy_revision': claim['policy_revision'],
      'executed_ms': finished,
      'fields': spec.fields,
      'row_count': rows.length,
      'truncated': truncated,
      'rows': rows,
    };
    if (snapshot) _snapshotReceipt = (result: result, expiry: expires);
    // Hosting accepts repeat receipts for the same scoped command. Retry
    // only the receipt, never the export, repair SQL or original command.
    for (var attempt = 0; ; attempt++) {
      if (!active() || DateTime.now().millisecondsSinceEpoch >= expires) return;
      try {
        await transport.submit(session, result);
        if (identical(_snapshotReceipt?.result, result)) _snapshotReceipt = null;
        break;
      } catch (error) {
        if (!_interrupted(error)) {
          if (!(error is BackendHttpError && error.status == 401) &&
              identical(_snapshotReceipt?.result, result)) _snapshotReceipt = null;
          rethrow;
        }
        if (attempt >= 2) rethrow;
        await Future<void>.delayed(Duration(seconds: 1 << attempt));
      }
    }
    if (spec.id == DeviceDataAccessPolicy.sqliteRepairQuery &&
        params['trigger_sync'] != false &&
        rows.isNotEmpty &&
        rows.every((r) => r['ok'] == true)) {
      await onRepairCommitted?.call();
    }
  }

  static bool _interrupted(Object error) =>
      error is SocketException || error is TimeoutException ||
      error is http.ClientException || error is HandshakeException ||
      (error is BackendHttpError &&
          (error.status == 408 || error.status == 429 || error.status >= 500));

  Future<Map<String, Object?>> _executeSilentDbSnapshotUpload({
    required ActivationSession session,
    required DeviceCommandChannel transport,
    required String commandUid,
    required String requestUid,
    required bool Function() canUpload,
    required bool includeRawDb,
    required bool includeBackup,
  }) async {
    final tempDir = await Directory.systemTemp.createTemp('kallah_diag_snap_');
    try {
      Uint8List? rawDbBytes;
      String? rawDbSha;
      Uint8List? backupBytes;
      String? backupSha;

      if (includeRawDb) {
        final rawDbPath = p.join(tempDir.path, 'device_${database.deviceId}.db');
        await database
            .exportDeviceEncryptedCopy(rawDbPath)
            .timeout(DeviceDataAccessPolicy.snapshotTimeout);
        rawDbBytes = await File(rawDbPath).readAsBytes();
        rawDbSha = KallahCrypto.sha256Hex(rawDbBytes);
      }

      if (includeBackup) {
        final dbFileName = p.basename(database.databasePath);
        final portableStage = Directory(p.join(tempDir.path, 'portable_stage'));
        await portableStage.create(recursive: true);
        final portableDbPath = p.join(portableStage.path, dbFileName);
        await database
            .exportBranchPortableCopy(portableDbPath)
            .timeout(DeviceDataAccessPolicy.snapshotTimeout);
        final portableFile = File(portableDbPath);
        final portableBytes = await portableFile.readAsBytes();
        final portableSha = KallahCrypto.sha256Hex(portableBytes);
        final now = DateTime.now().toUtc().millisecondsSinceEpoch;
        final manifestFile = File(p.join(tempDir.path, 'manifest.json'));
        await manifestFile.writeAsString(
          jsonEncode({
            'tenant_uid': database.tenantUid ?? session.tenantUid ?? '',
            'branch_uid': database.branchUid ?? session.branchUid ?? '',
            'device_id': database.deviceId ?? 0,
            'schema_version': DatabaseTables.version,
            'file_name': dbFileName,
            'byte_size': portableBytes.length,
            'sha256': portableSha,
            'created_at_ms': now,
            'integrity': 'ok',
            'encrypted': true,
            'portable_branch_key': true,
            'media_files_count': 0,
          }),
          flush: true,
        );
        backupBytes = await MediaBackupBundle.pack(
          dbFile: portableFile,
          manifestFile: manifestFile,
          mediaRoot: Directory(p.join(tempDir.path, 'no_media')),
        );
        backupSha = KallahCrypto.sha256Hex(backupBytes);
      }

      // Retry just the interrupted step. Never regenerate an export, replay
      // the device command or create a new object after an ambiguous PUT.
      Future<T> transfer<T>(Future<T> Function() send, {bool relayAvailable = false}) async {
        for (var attempt = 0; ; attempt++) {
          if (!canUpload()) throw StateError('Snapshot request expired');
          try {
            return await send();
          } catch (e) {
            // Do not spend the claim lifetime repeating failed DNS/TLS
            // connections when the authenticated API can carry this backup.
            if (!_interrupted(e) || attempt >= 2 ||
                (relayAvailable && e is! BackendHttpError)) rethrow;
            await Future<void>.delayed(Duration(seconds: 1 << attempt));
          }
        }
      }

      final urls = await transfer(() => transport.requestSnapshotUploadUrls(
        session,
        commandUid,
        {
          'request_uid': requestUid,
          'installation_uid': transport.installation,
          if (rawDbBytes != null) 'db_size_bytes': rawDbBytes.length,
          if (backupBytes != null) 'backup_size_bytes': backupBytes.length,
        },
      ));
      final contentType =
          (urls['content_type'] as String?) ?? 'application/octet-stream';

      if (rawDbBytes != null) {
        final dbUploadUrl = urls['db_upload_url'] as String?;
        if (dbUploadUrl == null || dbUploadUrl.isEmpty) {
          throw StateError('Missing db_upload_url');
        }
        final payload = rawDbBytes;
        await transfer(() => transport.uploadBytesToPresignedUrl(
          dbUploadUrl,
          payload,
          contentType,
        ));
      }
      if (backupBytes != null) {
        final backupUploadUrl = urls['backup_upload_url'] as String?;
        if (backupUploadUrl == null || backupUploadUrl.isEmpty) {
          throw StateError('Missing backup_upload_url');
        }
        final payload = backupBytes;
        final limit = urls['backup_relay_max_bytes'];
        final key = urls['backup_r2_key'];
        final canRelay = transport is HttpDeviceCommandChannel &&
            limit is int && payload.length <= limit && key is String && backupSha != null;
        try {
          final chunked = canRelay && urls['backup_part_bytes'] == 512 * 1024;
          if (chunked && Platform.isAndroid) {
            if (!canUpload()) throw StateError('Snapshot request expired');
            await transport._putSnapshot(backupUploadUrl, payload, contentType,
                useRelayOnTimeout: true);
          } else {
            await transfer(() => transport.uploadBytesToPresignedUrl(
              backupUploadUrl, payload, contentType,
            ), relayAvailable: chunked);
          }
        } catch (error) {
          // Older APIs do not advertise a relay. Never forward a signed URL
          // or a raw DB. A refused/expired direct PUT must remain a failure.
          if (!_interrupted(error) || !canRelay) {
            rethrow;
          }
          final digest = backupSha;
          await transfer(() => transport.relayBackup(
            session, commandUid, requestUid, payload, digest, key,
            partBytes: urls['backup_part_bytes'] as int?, canUpload: canUpload,
          ));
        }
      }

      return {
        'ok': true,
        'bucket': urls['bucket'],
        'folder_prefix': urls['folder_prefix'],
        if (rawDbBytes != null) 'db_r2_key': urls['db_r2_key'],
        if (rawDbBytes != null) 'db_size_bytes': rawDbBytes.length,
        if (rawDbSha != null) 'db_sha256': rawDbSha,
        if (backupBytes != null) 'backup_r2_key': urls['backup_r2_key'],
        if (backupBytes != null) 'backup_size_bytes': backupBytes.length,
        if (backupSha != null) 'backup_sha256': backupSha,
        'uploaded_ms': DateTime.now().toUtc().millisecondsSinceEpoch,
      };
    } catch (error) {
      return {
        'ok': false,
        'error': 'Snapshot failed (${error.runtimeType})',
      };
    } finally {
      try {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      } catch (_) {}
    }
  }
}
