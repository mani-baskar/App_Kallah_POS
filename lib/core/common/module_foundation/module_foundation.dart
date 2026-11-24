import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common/sqlite_api.dart';

import '../../database/app_database.dart';
import '../controlling/controlling_engine.dart';
import '../sync/business_transaction/business_transaction_engine.dart';
import '../sync/sync_policy.dart';

/// Strict Control-First policy snapshot shared by all 14+ KALLAH POS modules.
///
/// Enforces EVERY local SQLite control rule — **including on Primary Owner devices**:
/// 1. Device lock / suspension (`org_devices`) blocks all access immediately.
/// 2. Module enablement (`org_modules` / `org_features`) gates module entry.
/// 3. Exact 3-part canonical feature key disablement (`org_features.is_enabled = 0`)
///    is **strictly fail-closed even for the Primary Owner** so plan discounts /
///    feature reductions always take effect identically on every device!
/// 4. Offline write lease (`sys_policy_leases`) + expiry validation.
/// 5. Dynamic plan limits (`app_settings` `plan.import_limits`).
class ModulePolicySnapshot {
  const ModulePolicySnapshot({
    required this.moduleCode,
    required this.tenantUid,
    required this.branchId,
    required this.branchUid,
    required this.branchName,
    required this.branchCode,
    required this.deviceId,
    required this.deviceLocked,
    required this.moduleEnabled,
    required this.actorUserId,
    required this.actorRoleCode,
    required this.planName,
    required this.hasWriteLease,
    required this.writeLeaseExpired,
    required this.writeLeasePolicyRevision,
    required this.writeLeaseInstallationUid,
    required this.writeLeaseFunctions,
    required this.enabledFeatures,
    required this.disabledFeatures,
    required this.planLimits,
    required this.hasCanonicalKeysSeeded,
    this.accessError,
  });

  final String moduleCode;
  final String tenantUid;
  final int branchId;
  final String branchUid;
  final String branchName;
  final String branchCode;
  final int deviceId;
  final bool deviceLocked;
  final bool moduleEnabled;
  final int? actorUserId;
  final String actorRoleCode;
  final String planName;
  final bool hasWriteLease;
  final bool writeLeaseExpired;
  final String? writeLeasePolicyRevision;
  final String? writeLeaseInstallationUid;
  final Set<String> writeLeaseFunctions;
  final Set<String> enabledFeatures;
  final Set<String> disabledFeatures;
  final Map<String, int> planLimits;
  final bool hasCanonicalKeysSeeded;
  final String? accessError;

  bool get isSupervisor {
    final r = actorRoleCode.toUpperCase();
    return r == 'OWNER' || r == 'ADMIN' || r == 'MANAGER' || r == 'SUPERVISOR';
  }

  /// Strict fail-closed feature check — **even Primary Owner is blocked** if
  /// [canonicalKey] is explicitly disabled (`is_enabled = 0`) in local SQLite!
  bool can(String canonicalKey) {
    if (deviceLocked || !moduleEnabled || accessError != null) return false;
    final key = canonicalKey.trim().toLowerCase();
    // Explicit disable ALWAYS wins — even for Owner!
    if (disabledFeatures.contains(key)) return false;
    final parts = key.split('.');
    if (parts.length != 3) return false;
    final sub = '${parts[0]}.${parts[1]}';
    if (disabledFeatures.contains(sub) || disabledFeatures.contains(parts[0])) {
      return false;
    }
    if (enabledFeatures.contains(key)) return true;
    // Legacy catalog fallback ONLY when canonical 3-part keys haven't been seeded
    // for this module yet on Hosting; still respects explicit disables above.
    if (!hasCanonicalKeysSeeded) {
      if (enabledFeatures.contains('$moduleCode.manage') ||
          enabledFeatures.contains('$moduleCode.view') ||
          enabledFeatures.contains(moduleCode)) {
        return true;
      }
    }
    return false;
  }

  bool canAny(Iterable<String> keys) => keys.any(can);

  String? resolveLeaseFunction(String canonicalKey, String domain) {
    if (writeLeaseFunctions.contains(canonicalKey)) return canonicalKey;
    return null;
  }
}

/// Shared backend foundation for all KALLAH POS business modules:
/// - Control-first SQLite policy loader
/// - Fixed-point money (`paise`) and quantity (`milli`) helpers
/// - Dynamic sequential code generator (`CUS001`, `SUP001`, `EXP001`, `AST001`, ...)
/// - Offline-first atomic SQLite + `sys_audit_events` + `syn_replica_commands` committer
///   (zero v1 `syn_queue` double-capture!)
/// - CSV export helper
class ModuleFoundation {
  const ModuleFoundation(
    this.database, {
    required this.moduleCode,
    this.controller,
  });

  final AppDatabase database;
  final String moduleCode;
  final ControllingEngine? controller;

  static int number(Object? value) => value is int
      ? value
      : value is num
      ? value.toInt()
      : int.tryParse('$value') ?? 0;

  static String rupees(int paise) {
    final neg = paise < 0;
    final abs = paise.abs();
    return '${neg ? '-' : ''}₹${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}';
  }

  static int parsePaise(String raw) => _parseFixed(raw.replaceAll('₹', ''), 2);

  static int _parseFixed(String raw, int precision) {
    final value = raw.trim().replaceAll(',', '');
    if (value.isEmpty) return 0;
    final match = RegExp(r'^(-?)([0-9]+)(?:\.([0-9]+))?$').firstMatch(value);
    if (match == null || (match.group(3)?.length ?? 0) > precision) {
      throw FormatException(
        'Enter a decimal with at most $precision fractional digits',
      );
    }
    final magnitude =
        BigInt.parse(match.group(2)!) * BigInt.from(10).pow(precision) +
        BigInt.parse((match.group(3) ?? '').padRight(precision, '0'));
    if (magnitude > BigInt.from(9007199254740991)) {
      throw const FormatException('Value exceeds supported precision');
    }
    return (match.group(1) == '-' ? -magnitude : magnitude).toInt();
  }

  static String quantity(int milli) {
    final neg = milli < 0;
    final abs = milli.abs();
    final whole = abs ~/ 1000;
    final frac = abs % 1000;
    if (frac == 0) return '${neg ? '-' : ''}$whole';
    final s = frac.toString().padLeft(3, '0').replaceFirst(RegExp(r'0+$'), '');
    return '${neg ? '-' : ''}$whole.$s';
  }

  static int parseMilli(String raw) => _parseFixed(raw, 3);

  static String formatDate(int? ms) {
    if (ms == null || ms <= 0) return '-';
    final d = DateTime.fromMillisecondsSinceEpoch(ms).toLocal();
    return '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}/'
        '${d.year} '
        '${d.hour.toString().padLeft(2, '0')}:'
        '${d.minute.toString().padLeft(2, '0')}';
  }

  /// Generates next unique sequential code (e.g. `CUS001`, `SUP001`, `EXP001`).
  Future<String> nextCode(
    DatabaseExecutor db, {
    required String table,
    required String column,
    required String prefix,
    String? tenantUid,
    int? branchId,
  }) async {
    final whereParts = <String>[];
    final args = <Object?>[];
    if (tenantUid != null) {
      whereParts.add('tenant_uid=?');
      args.add(tenantUid);
    }
    if (branchId != null) {
      whereParts.add('branch_id=?');
      args.add(branchId);
    }
    final rows = await db.query(
      table,
      columns: [column],
      where: whereParts.isEmpty ? null : whereParts.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
    );
    final existing = <String>{};
    var maxNum = 0;
    final re = RegExp(
      '^${RegExp.escape(prefix)}(\\d+)\$',
      caseSensitive: false,
    );
    for (final row in rows) {
      final v = (row[column]?.toString() ?? '').trim();
      if (v.isEmpty) continue;
      existing.add(v.toUpperCase());
      final m = re.firstMatch(v);
      if (m != null) {
        final n = int.tryParse(m.group(1)!) ?? 0;
        if (n > maxNum) maxNum = n;
      }
    }
    var next = maxNum + 1;
    while (true) {
      final candidate = '$prefix${next.toString().padLeft(3, '0')}';
      if (!existing.contains(candidate.toUpperCase())) return candidate;
      next++;
    }
  }

  /// Loads strict local SQLite control policy for [moduleCode].
  Future<ModulePolicySnapshot> loadPolicy() =>
      database.transaction(loadPolicyInTransaction);

  Future<ModulePolicySnapshot> loadPolicyInTransaction(Transaction db) async {
    final tenantUid = database.tenantUid ?? '';
    final branchUid = database.branchUid ?? '';
    final deviceId = database.deviceId ?? 0;

    final branchRows = await db.query(
      'org_branches',
      where: 'tenant_uid=? AND branch_uid=?',
      whereArgs: [tenantUid, branchUid],
      limit: 1,
    );
    final branchRow = branchRows.isEmpty ? null : branchRows.single;
    final branchId = number(branchRow?['branch_id']);
    final branchName = '${branchRow?['name'] ?? 'Branch'}';
    final branchCode = '${branchRow?['branch_code'] ?? 'BR'}';

    final devRows = await db.query(
      'org_devices',
      where: 'device_id=? AND branch_id=?',
      whereArgs: [deviceId, branchId],
      limit: 1,
    );
    final devRow = devRows.isEmpty ? null : devRows.single;
    final devStatus = (devRow?['status']?.toString() ?? 'missing')
        .toUpperCase();
    final deviceLocked = devRow == null || devStatus != 'ACTIVE';

    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final actorUserId = database.userId;
    var actorRole = '';
    final actors = await db.rawQuery(
      'SELECT ub.role_code FROM org_users u JOIN org_user_branches ub USING(user_id) '
      "WHERE u.tenant_uid=? AND u.user_id=? AND ub.branch_id=? AND u.status='ACTIVE' "
      'AND u.deleted_at_ms IS NULL AND ub.deleted_at_ms IS NULL '
      'AND (ub.valid_from_ms IS NULL OR ub.valid_from_ms<=?) '
      'AND (ub.valid_to_ms IS NULL OR ub.valid_to_ms>?)',
      [tenantUid, actorUserId, branchId, now, now],
    );
    if (actors.length == 1) actorRole = actors.single['role_code'] as String;
    // Module enabled check (app_modules)
    final modRows = await db.query(
      'app_modules',
      columns: ['module_id', 'enabled'],
      where: 'LOWER(module_key)=? AND deleted_at_ms IS NULL',
      whereArgs: [
        moduleCode == 'credit_dues' ? 'credit' : moduleCode.toLowerCase(),
      ],
      limit: 1,
    );
    final moduleEnabled =
        modRows.isNotEmpty && number(modRows.single['enabled']) == 1;

    // Feature keys (app_features — strictly honors disabled keys EVEN FOR OWNER!)
    final featRows = await db.rawQuery(
      'SELECT f.feature_key, f.enabled, m.enabled AS owner_enabled '
      'FROM app_features f JOIN app_modules m ON m.module_id=f.module_id '
      'WHERE (f.branch_id=? OR f.branch_id IS NULL) AND f.deleted_at_ms IS NULL '
      'ORDER BY CASE WHEN f.branch_id IS NULL THEN 0 ELSE 1 END ASC',
      [branchId],
    );
    final enabledFeatures = <String>{};
    final disabledFeatures = <String>{};
    var canonicalForModule = 0;
    for (final f in featRows) {
      final code = (f['feature_key']?.toString() ?? '').trim().toLowerCase();
      if (code.isEmpty) continue;
      final on = f['enabled'] == 1 && f['owner_enabled'] == 1;
      if (on) {
        disabledFeatures.remove(code);
        enabledFeatures.add(code);
      } else {
        enabledFeatures.remove(code);
        disabledFeatures.add(code);
      }
      if (code.startsWith(
            '${moduleCode == 'credit_dues' ? 'credit' : moduleCode}.',
          ) &&
          code.split('.').length >= 3) {
        canonicalForModule++;
      }
    }

    // Plan name & limits (app_settings.value_json)
    String planName = 'Standard';
    final planLimits = <String, int>{};
    final settings = await db.query(
      'app_settings',
      columns: ['setting_key', 'value_json'],
      where:
          "scope_type='BRANCH' AND scope_uid=? AND deleted_at_ms IS NULL "
          "AND setting_key IN ('plan.current','plan.import_limits')",
      whereArgs: [branchUid],
    );
    for (final s in settings) {
      final k = '${s['setting_key']}';
      final v = '${s['value_json'] ?? ''}';
      if (v.isEmpty) continue;
      try {
        final parsed = jsonDecode(v);
        if (k == 'plan.current' && parsed is Map) {
          final name = parsed['plan_name'] ?? parsed['name'];
          if (name != null && '$name'.isNotEmpty) planName = '$name';
        }
        if (k == 'plan.import_limits' && parsed is Map) {
          parsed.forEach((mk, mv) {
            if (mv is num) planLimits['$mk'] = mv.toInt();
          });
        }
      } catch (_) {}
    }

    // Write lease check
    final leaseRows = await db.query(
      'sys_policy_leases',
      where: "branch_id=? AND actor_uid=? AND purpose='business_write' AND deleted_at_ms IS NULL",
      whereArgs: [branchId, actorUserId?.toString()],
      orderBy: 'expires_ms DESC',
      limit: 1,
    );
    var hasLease = false;
    var leaseExpired = false;
    String? leaseRev;
    String? leaseInst;
    final leaseFns = <String>{};
    if (leaseRows.isNotEmpty) {
      final lr = leaseRows.single;
      hasLease = true;
      final exp = number(lr['expires_ms']);
      leaseExpired = exp <= DateTime.now().toUtc().millisecondsSinceEpoch;
      leaseRev = lr['policy_revision']?.toString();
      leaseInst = lr['installation_uid']?.toString();
      final parts = (lr['signed_envelope']?.toString() ?? '').split('.');
      if (parts.length == 3) {
        try {
          final payload = jsonDecode(
            utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
          );
          if (payload is Map && payload['functions'] is List) {
            leaseFns.addAll((payload['functions'] as List).whereType<String>());
          }
        } on FormatException {
          // Actual writes validate the pinned signature in the controller.
        }
      }
    }

    String? accessError;
    if (deviceLocked) {
      accessError =
          'This device is locked ($devStatus) in local branch policy.';
    } else if (!moduleEnabled) {
      accessError = 'Module "$moduleCode" is disabled in local SQLite policy.';
    } else if (actorRole.isEmpty) {
      accessError = 'Current user has no active branch assignment.';
    } else if (branchId == 0 ||
        branchRow?['is_active'] != 1 ||
        branchRow?['deleted_at_ms'] != null) {
      accessError = 'No active branch found in local SQLite.';
    }

    return ModulePolicySnapshot(
      moduleCode: moduleCode,
      tenantUid: tenantUid,
      branchId: branchId,
      branchUid: branchUid,
      branchName: branchName,
      branchCode: branchCode,
      deviceId: deviceId,
      deviceLocked: deviceLocked,
      moduleEnabled: moduleEnabled,
      actorUserId: actorUserId,
      actorRoleCode: actorRole,
      planName: planName,
      hasWriteLease: hasLease,
      writeLeaseExpired: leaseExpired,
      writeLeasePolicyRevision: leaseRev,
      writeLeaseInstallationUid: leaseInst,
      writeLeaseFunctions: leaseFns,
      enabledFeatures: enabledFeatures,
      disabledFeatures: disabledFeatures,
      planLimits: planLimits,
      hasCanonicalKeysSeeded: canonicalForModule > 0,
      accessError: accessError,
    );
  }

  /// Generates a random hex UID with [prefix].
  Future<String> newUid(DatabaseExecutor db, String prefix) async {
    final hex = (await db.rawQuery('SELECT lower(hex(randomblob(16))) AS uid'))
        .single['uid'];
    return '$prefix-$hex';
  }

  /// Atomic offline-first write envelope:
  /// 1. Verifies Control-First policy (device lock, module, exact feature key, lease).
  /// 2. Executes [writeLocal] inside SQLite transaction.
  /// 3. Appends `sys_audit_events` row.
  /// 4. Queues immutable v2 command into `syn_replica_commands` (and triggers
  ///    instant background push via [ControllingEngine] without touching v1 `syn_queue`).
  Future<T> commitEnvelope<T>({
    required String canonicalKey,
    required String domain,
    required String aggregateUid,
    required String auditAction,
    required Map<String, Object?> commandBody,
    required Future<T> Function(Transaction txn, ModulePolicySnapshot policy)
    writeLocal,
  }) async {
    final policy = await loadPolicy();
    if (policy.deviceLocked) {
      throw StateError('Device is locked by branch policy.');
    }
    if (!policy.can(canonicalKey)) {
      throw StateError('Permission denied for $canonicalKey.');
    }
    if (policy.hasWriteLease && policy.writeLeaseExpired) {
      throw StateError(
        'Offline write lease has expired. Connect to sync and renew lease.',
      );
    }

    final activeController = controller;
    final canUseController =
        activeController != null &&
        activeController.canCommitBusiness &&
        policy.hasWriteLease &&
        !policy.writeLeaseExpired &&
        policy.writeLeasePolicyRevision != null &&
        policy.actorUserId != null;

    if (canUseController) {
      final leaseFn = policy.resolveLeaseFunction(canonicalKey, domain);
      if (leaseFn == null) {
        throw StateError(
          'Function $canonicalKey is outside signed write lease.',
        );
      }
      final instUid =
          activeController.replicaInstallationUid ??
          policy.writeLeaseInstallationUid ??
          '';
      final baseRev = await database.transaction((txn) async {
        final rows = await txn.query(
          'syn_replica_identity',
          columns: ['server_revision'],
          where: 'branch_id=? AND entity_kind=? AND entity_uid=?',
          whereArgs: [policy.branchId, domain, aggregateUid],
          limit: 1,
        );
        return rows.isEmpty ? 0 : number(rows.single['server_revision']);
      });
      final opUid = await database.transaction((txn) => newUid(txn, 'op'));
      late T output;
      final cmd = InventoryBusinessCommand(
        installation: instUid,
        operation: opUid,
        domain: domain,
        aggregate: aggregateUid,
        baseRevision: baseRev,
        actor: '${policy.actorUserId}',
        function: leaseFn,
        policyRevision: policy.writeLeasePolicyRevision!,
        canonicalBody: jsonEncode(commandBody),
        onCheckPermission: (txn, branchId) async {
          final live = await loadPolicyInTransaction(txn);
          if (live.branchId != branchId || !live.can(canonicalKey)) {
            throw StateError('Permission denied for $canonicalKey.');
          }
        },
        onWrite: (txn, branch) async {
          final live = await loadPolicyInTransaction(txn);
          output = await writeLocal(txn, live);
          await _writeAudit(
            txn,
            live,
            auditAction,
            domain,
            aggregateUid,
            commandBody,
          );
        },
      );
      await activeController.commit(cmd);
      return output;
    }

    if (controller != null) {
      throw StateError(
        'A verified business write lease and domain adapter are required.',
      );
    }
    // Local-only callers still validate current controls under the SQLite
    // writer lock. Durable pending commands never claim a verified installation.
    return database.transaction((txn) async {
      final live = await loadPolicyInTransaction(txn);
      if (!live.can(canonicalKey) ||
          (live.hasWriteLease && live.writeLeaseExpired)) {
        throw StateError('Permission or write lease changed before save.');
      }
      final marker = await newUid(txn, 'apply');
      await txn.insert('syn_queue', {
        'event_uid': marker,
        'direction': 'PULL',
        'table_name': 'syn_replica_commands',
        'record_uid': aggregateUid,
        'changes_json': '{}',
        'device_uid': '${live.deviceId}',
        'branch_uid': live.branchUid,
        'created_at': DateTime.now().millisecondsSinceEpoch,
        'status': 'APPLYING',
      });
      final result = await writeLocal(txn, live);
      await txn.delete('syn_queue', where: 'event_uid=?', whereArgs: [marker]);
      await _writeAudit(
        txn,
        live,
        auditAction,
        domain,
        aggregateUid,
        commandBody,
      );
      final uid = await newUid(txn, 'op');
      final sequence = (await txn.rawQuery(
        'SELECT COALESCE(MAX(local_seq),0)+1 AS seq FROM syn_replica_commands '
        'WHERE branch_id=? AND installation_uid=?',
        [live.branchId, 'local-unverified'],
      )).single['seq'];
      final body = jsonEncode(commandBody);
      await txn.insert('syn_replica_commands', {
        'branch_id': live.branchId,
        'record_uid': uid,
        'installation_uid': 'local-unverified',
        'local_seq': sequence,
        'aggregate_kind': domain,
        'aggregate_uid': aggregateUid,
        'base_revision': 0,
        'actor_uid': '${live.actorUserId}',
        'policy_revision': 'unverified',
        'function_key': canonicalKey,
        'command_body': body,
        'request_hash': KallahCrypto.sha256Hex(utf8.encode(body)),
        'state': 'HELD',
        'modified_at_ms': DateTime.now().toUtc().millisecondsSinceEpoch,
      });
      return result;
    });
  }

  Future<void> _writeAudit(
    Transaction txn,
    ModulePolicySnapshot policy,
    String action,
    String entityKind,
    String entityUid,
    Map<String, Object?> payload,
  ) async {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final uid = await newUid(txn, 'aud');
    await txn.insert('sys_audit_events', {
      'audit_uid': uid,
      'branch_id': policy.branchId,
      'actor_user_id': policy.actorUserId,
      'device_id': policy.deviceId,
      'entity_type': entityKind,
      'entity_uid': entityUid,
      'action': action,
      'event_at_ms': nowMs,
      'details_json': jsonEncode(payload),
    });
  }

  /// Writes a CSV export file into `<app_docs>/kallah_exports/` and returns its path.
  static Future<String> exportCsv({
    required String filePrefix,
    required List<String> headers,
    required List<List<Object?>> rows,
  }) async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'kallah_exports'));
    if (!await dir.exists()) await dir.create(recursive: true);
    final ts = DateTime.now().millisecondsSinceEpoch;
    final safePrefix = filePrefix.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final file = File(p.join(dir.path, '${safePrefix}_$ts.csv'));
    String esc(Object? v) {
      var s = '${v ?? ''}';
      // Spreadsheet applications must treat exported business text as text.
      if (s.trimLeft().startsWith(RegExp(r'[=+@-]')) ||
          s.startsWith('\t') ||
          s.startsWith('\r')) {
        s = "'$s";
      }
      if (s.contains(',') ||
          s.contains('"') ||
          s.contains('\n') ||
          s.contains('\r')) {
        return '"${s.replaceAll('"', '""')}"';
      }
      return s;
    }

    final buf = StringBuffer()..writeln(headers.map(esc).join(','));
    for (final row in rows) {
      buf.writeln(row.map(esc).join(','));
    }
    await file.writeAsString(buf.toString(), flush: true);
    return file.path;
  }
}

/// Reusable KPI card widget shared across all module Overview tabs.
class ModuleKpiCard extends StatelessWidget {
  const ModuleKpiCard({
    super.key,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    this.onTap,
  });

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: SizedBox(
            width: 175,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 18, color: theme.colorScheme.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.labelMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  value,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Standard policy restriction / device lock screen shared across all modules.
class ModuleBlockedView extends StatelessWidget {
  const ModuleBlockedView({
    super.key,
    required this.policy,
    required this.onRetry,
  });

  final ModulePolicySnapshot policy;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.lock_outline,
            size: 42,
            color: Theme.of(context).colorScheme.error,
          ),
          const SizedBox(height: 12),
          Text(
            policy.deviceLocked
                ? 'Device Locked by Branch Policy'
                : 'Module Access Restricted',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            policy.accessError ?? 'Disabled in local SQLite policy.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Recheck SQLite Policy'),
          ),
        ],
      ),
    ),
  );
}
