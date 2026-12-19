import 'dart:convert';
import 'dart:developer' as developer;

import 'package:sqflite_common/sqlite_api.dart';

import '../../../../activation/secure_device_store.dart';
import '../../../../features/inventory/inventory_service.dart';
import '../../../database/app_database.dart';
import '../../../config/app_environment.dart';
import '../infrastructure/infrastructure_engine.dart';
import '../sync_health_models.dart';
import '../sync_policy.dart';
import '../../regional_name_service.dart';

export '../sync_health_models.dart';

part 'replica_adapters.dart';

/// Implemented by a negotiated domain adapter. It owns installation proof,
/// canonical hashes, field/parent validation, and domain-specific SQL. No
/// adapter is registered for the published probe-only v1 API.
abstract interface class BusinessReplica {
  String get installation;
  String get epoch;
  int get filterVersion;
  Set<String> get domains;
  Set<String> domainsForPage(String page);
  Future<CommandReceipt> push(
    ActivationSession session,
    Map<String, Object?> command,
  );
  Future<ChangePage> pull(ActivationSession session, String stream, int after);
  Future<void> apply(Transaction txn, int branch, ReplicaChange change);
  Future<void> acknowledge(
    ActivationSession session,
    String stream,
    int sequence,
  );
}

class ReplicaHold implements Exception {
  const ReplicaHold(this.reason);
  final String reason;

  @override
  String toString() => switch (reason) {
    'aggregate_reconciliation_required' => 'This record has unresolved sync changes. Reconcile them before editing again.',
    'aggregate_revision_changed_retry' =>
      'This record changed while saving. Please try again.',
    'canonical_graph_server_upgrade_required' =>
      'Saved on this device. The server needs a compatible sync update.',
    'graph_blocked_by_local_work' =>
      'This record has pending local changes that need to sync first.',
    _ => 'ReplicaHold($reason)',
  };
}

typedef AggregateApplier = Future<void> Function(
  Transaction txn,
  int branch,
  ReplicaChange change,
);

/// The signed snapshot format and trust key are negotiated separately.
abstract interface class SnapshotRecovery {
  Future<VerifiedSnapshot> loadSnapshot(
    ActivationSession session,
    String stream,
  );
}

class VerifiedSnapshot {
  const VerifiedSnapshot({
    required this.uid,
    required this.installation,
    required this.tenant,
    required this.branch,
    required this.epoch,
    required this.stream,
    required this.filterVersion,
    required this.sequence,
    required this.domains,
    required this.apply,
    this.changes,
  });
  final String uid, installation, tenant, branch, epoch, stream;
  final int filterVersion, sequence;
  final Set<String> domains;
  final Future<void> Function(Transaction txn, int branch) apply;
  final List<ReplicaChange>? changes;
}

/// Draft v2 wire adapter. Construct only with jointly negotiated domain
/// codecs, page dependencies, installation proof, epoch and filter revision.
class HttpBusinessReplica implements BusinessReplica, SnapshotRecovery {
  HttpBusinessReplica({
    required this.transport,
    required this.proof,
    required this.installation,
    required String epoch,
    required this.filterVersion,
    required this.appliers,
    required this.pages,
    required this.byteLimit,
    required this.verifySnapshot,
  }) : _epoch = epoch;

  /// Validated v2 replica for `customer`, `branch_settings`, `work_items`,
  /// and all 8 Inventory & Stock aggregate domains.
  factory HttpBusinessReplica.customerPilot({
    required BackendTransport transport,
    required String installation,
    String initialEpoch = '',
    SignedEnvelopeVerifier? verifier,
  }) {
    final envVerifier = verifier ?? SignedEnvelopeVerifier();
    return HttpBusinessReplica(
      transport: transport,
      proof: installationProof(installation),
      installation: installation,
      epoch: initialEpoch,
      filterVersion: 1,
      appliers: const {
        'regional_name_product': RegionalNameService.applyChange,
        'regional_name_category': RegionalNameService.applyChange,
        'regional_name_customer': RegionalNameService.applyChange,
        'regional_name_supplier': RegionalNameService.applyChange,
        'customer': CustomerDomainAdapter.applyChange,
        'branch_settings': BranchSettingsDomainAdapter.applyChange,
        'work_items': WorkItemsDomainAdapter.applyChange,
        'inv_unit': InventoryDomainAdapter.applyUnit,
        'inv_category': InventoryDomainAdapter.applyCategory,
        'inv_product': InventoryDomainAdapter.applyProduct,
        'inv_branch_item': InventoryDomainAdapter.applyBranchItem,
        'inv_stock_movement': InventoryDomainAdapter.applyStockMovement,
        'inv_unit_conversion': InventoryDomainAdapter.applyUnitConversion,
        'inv_stock_reservation': InventoryDomainAdapter.applyStockReservation,
        'inv_stock_cost': InventoryDomainAdapter.applyStockCost,
        'supplier': ModuleDomainAdapter.apply,
        'supplier_catalog': ModuleDomainAdapter.apply,
        'crm_group': ModuleDomainAdapter.apply,
        'crm_engagement': ModuleDomainAdapter.apply,
        'sales_document': ModuleDomainAdapter.apply,
        'order_document': ModuleDomainAdapter.apply,
        'purchase_document': ModuleDomainAdapter.apply,
        'return_document': ModuleDomainAdapter.apply,
        'cash_register': ModuleDomainAdapter.apply,
        'credit_obligation': ModuleDomainAdapter.apply,
        'expense_entry': ModuleDomainAdapter.apply,
        'staff_hr': ModuleDomainAdapter.apply,
        'branch_ops': ModuleDomainAdapter.apply,
        'asset_ops': ModuleDomainAdapter.apply,
        'report_def': ModuleDomainAdapter.apply,
      },
      pages: const {
        'customers': {
          'customer',
          'crm_group',
          'crm_engagement',
          'credit_obligation',
          'sales_document',
        },
        'people': {'customer', 'supplier', 'staff_hr'},
        'suppliers': {
          'supplier',
          'supplier_catalog',
          'purchase_document',
          'credit_obligation',
        },
        'sales': {
          'customer',
          'sales_document',
          'cash_register',
          'credit_obligation',
          'branch_settings',
          'inv_unit',
          'inv_category',
          'inv_product',
          'inv_branch_item',
          'inv_stock_movement',
          'inv_stock_reservation',
        },
        'orders': {
          'customer',
          'order_document',
          'branch_settings',
          'inv_unit',
          'inv_category',
          'inv_product',
          'inv_branch_item',
          'inv_stock_movement',
          'inv_stock_reservation',
        },
        'purchase': {
          'supplier',
          'supplier_catalog',
          'purchase_document',
          'work_items',
          'branch_settings',
          'inv_unit',
          'inv_category',
          'inv_product',
          'inv_branch_item',
          'inv_stock_movement',
          'inv_unit_conversion',
          'inv_stock_cost',
        },
        'returns': {
          'customer',
          'supplier',
          'return_document',
          'sales_document',
          'cash_register',
          'branch_settings',
          'work_items',
          'inv_unit',
          'inv_category',
          'inv_product',
          'inv_branch_item',
          'inv_stock_movement',
          'inv_stock_reservation',
          'inv_stock_cost',
        },
        'cash': {
          'cash_register',
          'sales_document',
          'expense_entry',
          'credit_obligation',
          'branch_settings',
        },
        'credit': {
          'customer',
          'supplier',
          'credit_obligation',
          'cash_register',
          'sales_document',
        },
        'credit_dues': {
          'customer',
          'supplier',
          'credit_obligation',
          'cash_register',
          'sales_document',
        },
        'expenses': {
          'expense_entry',
          'cash_register',
          'work_items',
          'branch_settings',
        },
        'employees': {'staff_hr', 'work_items', 'branch_settings'},
        'branches': {
          'branch_ops',
          'branch_settings',
          'work_items',
          'inv_stock_movement',
        },
        'assets': {'asset_ops', 'work_items', 'branch_settings'},
        'reports': {
          'report_def',
          'sales_document',
          'purchase_document',
          'expense_entry',
          'cash_register',
          'credit_obligation',
          'inv_product',
          'inv_branch_item',
          'inv_stock_movement',
          'inv_stock_cost',
        },
        'dashboard': {
          'customer',
          'supplier',
          'sales_document',
          'order_document',
          'purchase_document',
          'cash_register',
          'credit_obligation',
          'expense_entry',
          'branch_settings',
          'work_items',
          'inv_unit',
          'inv_category',
          'inv_product',
          'inv_branch_item',
          'inv_stock_movement',
          'inv_stock_cost',
        },
        'administration': {'branch_settings', 'work_items'},
        'inventory': {
          'inv_unit',
          'inv_category',
          'inv_product',
          'inv_branch_item',
          'inv_stock_movement',
          'inv_unit_conversion',
          'inv_stock_reservation',
          'inv_stock_cost',
          'branch_settings',
          'work_items',
        },
      },
      byteLimit: 1024 * 1024,
      verifySnapshot: (manifest, session, stream, _, _) =>
          CustomerDomainAdapter.verifySnapshot(
            manifest,
            session,
            stream,
            envVerifier,
          ),
    );
  }

  static InstallationProof installationProof(String installation) =>
      (method, uri, body) async => {
        'X-Kallah-Installation': installation,
        'X-Kallah-Timestamp': DateTime.now()
            .toUtc()
            .millisecondsSinceEpoch
            .toString(),
        'X-Kallah-Body-Sha256': KallahCrypto.sha256Hex(body),
      };

  // The verifier authenticates the manifest, lengths and digests of every
  // bounded part before returning a local apply callback. Only domain-owned
  // projections and explicit tombstones may be applied inside that callback.
  final Future<VerifiedSnapshot> Function(
    Map<String, Object?> manifest,
    ActivationSession session,
    String stream,
    BackendTransport transport,
    InstallationProof proof,
  )
  verifySnapshot;

  String _epoch;
  void adoptEpoch(String serverEpoch) {
    if (serverEpoch.isNotEmpty) _epoch = serverEpoch;
  }

  @override
  Future<VerifiedSnapshot> loadSnapshot(
    ActivationSession session,
    String stream,
  ) async {
    final manifest = await transport.exchange(
      session,
      'GET',
      '/api/v1/sync/v2/snapshot',
      query: {
        ..._scope(session),
        'stream': stream,
        'filter_version': '$filterVersion',
      },
      proof: proof,
      maxBytes: byteLimit,
    );
    _verifyScope(session, manifest);
    return verifySnapshot(manifest, session, stream, transport, proof);
  }

  final BackendTransport transport;
  final InstallationProof proof;
  final Map<String, AggregateApplier> appliers;
  final Map<String, Set<String>> pages;
  final int byteLimit;
  String? _graphCapabilityScope;
  DateTime? _graphCapabilityCheckedAt;

  Future<void> _requireGraphCapability(ActivationSession session) async {
    final subject = jsonEncode(_scope(session));
    final checked = _graphCapabilityCheckedAt;
    final elapsed = checked == null ? null : DateTime.now().difference(checked);
    if (_graphCapabilityScope == subject &&
        elapsed != null &&
        !elapsed.isNegative &&
        elapsed < const Duration(seconds: 30)) {
      return;
    }
    final data = await transport.exchange(
      session,
      'GET',
      '/api/v1/sync/v2/capabilities',
      proof: proof,
      maxBytes: byteLimit,
    );
    if (data['contract_version'] != 2 ||
        data['installation_uid'] != installation ||
        data['tenant_id'].toString() != session.tenantUid ||
        data['branch_id'].toString() != session.branchUid ||
        data['device_id'].toString() != session.deviceUid ||
        data['epoch'] != epoch) {
      throw const FormatException('Canonical graph capability scope mismatch.');
    }
    if (data['canonical_graph_version'] != 1) {
      throw const ReplicaHold('canonical_graph_server_upgrade_required');
    }
    _graphCapabilityScope = subject;
    _graphCapabilityCheckedAt = DateTime.now();
  }

  @override
  final String installation;
  @override
  String get epoch => _epoch;
  @override
  final int filterVersion;
  @override
  Set<String> get domains => appliers.keys.toSet();
  @override
  Set<String> domainsForPage(String page) {
    final normalized = page.startsWith('page:') ? page.substring(5) : page;
    final configured = pages[normalized] ?? pages[page];
    if (configured == null) return const {};
    final parents = {...configured, if (normalized == 'administration') ...{'inv_unit', 'inv_category', 'inv_product', 'customer', 'supplier'}};
    return {...parents, for (final entity in RegionalEntity.values) if (parents.contains(entity.parentDomain)) entity.domain};
  }

  Map<String, String> _scope(ActivationSession session) => {
    'installation_uid': installation,
    'tenant_uid': session.tenantUid!,
    'branch_uid': session.branchUid!,
    'device_uid': session.deviceUid!,
    'epoch': epoch,
  };
  void _verifyScope(ActivationSession session, Map<String, Object?> data) {
    if (_scope(session).entries
        .any((entry) => data[entry.key] != entry.value)) {
      throw const FormatException('Replica response scope mismatch');
    }
  }

  Future<Map<String, Object?>> reportIssue(
    ActivationSession session, {
    required String domain,
    required String uid,
    required String status,
    String? reason,
    Object? diff,
    String? label,
    required String message,
  }) async {
    return transport.exchange(
      session,
      'POST',
      '/api/v1/sync/v2/report-issue',
      payload: {
        'aggregate_kind': domain,
        'aggregate_uid': uid,
        'status': status,
        if (reason != null) 'reason': reason,
        if (diff is Map) 'diff': diff,
        if (label != null && label.isNotEmpty) 'label': label,
        'message': message,
      },
      proof: proof,
      maxBytes: 16 * 1024,
    );
  }

  Future<Map<String, Object?>> verifyRecord(
    ActivationSession session,
    String domain,
    String uid,
    Object local,
  ) => _exchangeRecord(session, domain, uid, local);

  Future<Map<String, Object?>> _exchangeRecord(
    ActivationSession session,
    String domain,
    String uid,
    Object local, {
    String? repair,
    String? repairToken,
  }) async {
    final data = await transport.exchange(
      session,
      'POST',
      '/api/v1/sync/v2/record-check',
      payload: {
        ..._scope(session),
        'aggregate_kind': domain,
        'aggregate_uid': uid,
        'local': local,
        if (repair != null) 'repair': repair,
        if (repairToken != null) 'repair_token': repairToken,
      },
      proof: proof,
      maxBytes: byteLimit,
    );
    _verifyScope(session, data);
    if (data['aggregate_kind'] != domain || data['aggregate_uid'] != uid) {
      throw const FormatException('Record verification scope mismatch');
    }
    return data;
  }

  static const _financialGraphDomains = <String>{
    'sales_document',
    'cash_register',
    'credit_obligation',
  };

  @override
  Future<CommandReceipt> push(
    ActivationSession session,
    Map<String, Object?> row,
  ) async {
    if (!appliers.containsKey(row['aggregate_kind']) ||
        row['installation_uid'] != installation) {
      throw StateError('Unregistered outbound aggregate');
    }
    final body = jsonDecode(row['command_body'] as String);
    if (body is Map &&
        body.containsKey('canonical_graph') &&
        _financialGraphDomains.contains(row['aggregate_kind'])) {
      // Older servers turn unknown shapes into terminal receipts. Retain the
      // immutable operation locally until explicit graph negotiation succeeds.
      await _requireGraphCapability(session);
    }
    final data = await transport.exchange(
      session,
      'POST',
      '/api/v1/sync/v2/commands',
      payload: {
        ..._scope(session),
        'commands': [
          {
            'operation_uid': row['record_uid'],
            'installation_sequence': row['local_seq'],
            for (final key in [
              'aggregate_kind',
              'aggregate_uid',
              'base_revision',
              'actor_uid',
              'function_key',
              'policy_revision',
              'command_body',
              'request_hash',
            ])
              key: row[key],
          },
        ],
      },
      proof: proof,
      maxBytes: byteLimit,
    );
    _verifyScope(session, data);
    final result = (data['receipts'] as List).single as Map;
    return (
      operation: result['operation_uid'] as String,
      hash: result['request_hash'] as String,
      status: result['status'] as String,
    );
  }

  /// Sends a batch of commands in one HTTP round-trip with `partial_receipts`
  /// enabled so one failing/held aggregate never aborts independent siblings.
  Future<List<BatchCommandReceipt>> pushBatch(
    ActivationSession session,
    List<Map<String, Object?>> rows,
  ) async {
    var needsFinancialGraph = false;
    for (final row in rows) {
      if (!appliers.containsKey(row['aggregate_kind']) ||
          row['installation_uid'] != installation) {
        throw StateError('Unregistered outbound aggregate');
      }
      if (!needsFinancialGraph &&
          _financialGraphDomains.contains(row['aggregate_kind'])) {
        final body = jsonDecode(row['command_body'] as String);
        if (body is Map && body.containsKey('canonical_graph')) {
          needsFinancialGraph = true;
        }
      }
    }
    if (needsFinancialGraph) {
      await _requireGraphCapability(session);
    }
    final data = await transport.exchange(
      session,
      'POST',
      '/api/v1/sync/v2/commands',
      payload: {
        ..._scope(session),
        'partial_receipts': true,
        'commands': [
          for (final row in rows)
            {
              'operation_uid': row['record_uid'],
              'installation_sequence': row['local_seq'],
              for (final key in [
                'aggregate_kind',
                'aggregate_uid',
                'base_revision',
                'actor_uid',
                'function_key',
                'policy_revision',
                'command_body',
                'request_hash',
              ])
                key: row[key],
            },
        ],
      },
      proof: proof,
      maxBytes: byteLimit,
    );
    _verifyScope(session, data);
    final rawList = data['receipts'];
    if (rawList is! List) {
      throw const FormatException('Missing batch command receipts');
    }
    return rawList.map<BatchCommandReceipt>((entry) {
      final map = entry as Map;
      final rev = map['server_revision'];
      final httpStatus = map['http_status'];
      return (
        operation: map['operation_uid'] as String,
        hash: map['request_hash'] as String,
        status: map['status'] as String,
        errorCode: map['error_code']?.toString(),
        errorMessage: map['error_message']?.toString(),
        httpStatus: httpStatus is int ? httpStatus : null,
        serverRevision: rev is int ? rev : null,
      );
    }).toList(growable: false);
  }

  int? lastScannedThrough;

  @override
  Future<ChangePage> pull(
    ActivationSession session,
    String stream,
    int after,
  ) async {
    final data = await transport.exchange(
      session,
      'GET',
      '/api/v1/sync/v2/changes',
      query: {
        ..._scope(session),
        'stream': stream,
        'filter_version': '$filterVersion',
        'after': '$after',
        'limit': '${BusinessTransactionEngine.maxChanges}',
      },
      proof: proof,
      maxBytes: byteLimit,
    );
    _verifyScope(session, data);
    if (data['filter_version'] != filterVersion ||
        data['changes'] is! List ||
        (data['changes'] as List).length >
            BusinessTransactionEngine.maxChanges) {
      throw const FormatException('Unsupported changes page');
    }
    final scanned = data['scanned_through'];
    lastScannedThrough = scanned is int ? scanned : null;
    return (
      epoch: data['epoch'] as String,
      stream: data['stream'] as String,
      after: data['after'] as int,
      more: data['more'] as bool,
      changes: [
        for (final item in data['changes'] as List)
          (
            sequence: item['sequence'] as int,
            domain: item['aggregate_kind'] as String,
            aggregateUid: item['aggregate_uid'] as String,
            baseRevision: item['base_revision'] as int,
            revision: item['revision'] as int,
            branchUid: item['branch_uid'] as String,
            tenantUid: item['tenant_uid'] as String,
            aggregate: Map<String, Object?>.from(item['aggregate'] as Map),
          ),
      ],
    );
  }

  @override
  Future<void> apply(Transaction txn, int branch, ReplicaChange change) =>
      appliers[change.domain]!(txn, branch, change);

  @override
  Future<void> acknowledge(
    ActivationSession session,
    String stream,
    int sequence,
  ) async {
    final data = await transport.exchange(
      session,
      'POST',
      '/api/v1/sync/v2/checkpoints',
      payload: {
        ..._scope(session),
        'stream': stream,
        'filter_version': filterVersion,
        'applied_seq': sequence,
      },
      proof: proof,
    );
    _verifyScope(session, data);
    if (data['stream'] != stream ||
        data['filter_version'] != filterVersion ||
        data['applied_seq'] != sequence) {
      throw const FormatException('Checkpoint acknowledgement mismatch');
    }
  }
}

/// Domain-owned local writer. Its canonical command includes parent UIDs,
/// ordered child edits and tombstones, actor, function, policy, and base
/// revision. The same operation UID and SHA-256 must survive every retry.
abstract interface class LocalBusinessCommand {
  String get operation;
  String get domain;
  String get aggregate;
  String get installation;
  String get actor;
  String get policyRevision;
  String get function;
  String get canonicalBody;
  String get sha256;
  int get baseRevision;
  Future<void> requirePermission(Transaction txn, int branch);
  Future<void> writeAggregateAndAudit(Transaction txn, int branch);
}

typedef CommandReceipt = ({String operation, String hash, String status});
typedef BatchCommandReceipt = ({
  String operation,
  String hash,
  String status,
  String? errorCode,
  String? errorMessage,
  int? httpStatus,
  int? serverRevision,
});
typedef ReplicaChange = ({
  int sequence,
  String domain,
  String branchUid,
  String tenantUid,
  String aggregateUid,
  int baseRevision,
  int revision,
  Map<String, Object?> aggregate,
});
typedef ChangePage = ({
  String epoch,
  String stream,
  int after,
  List<ReplicaChange> changes,
  bool more,
});

class BusinessTransactionEngine {
  BusinessTransactionEngine(
    this.database,
    this.sessionProvider, {
    this.replica,
    this.writeLeases,
    this.onDataApplied,
  });
  final AppDatabase database;
  final Future<ActivationSession> Function() sessionProvider;
  final BusinessReplica? replica;
  final WriteLeaseAuthority? writeLeases;
  final void Function()? onDataApplied;
  static const batch = 10;
  DateTime? _lastReport;
  Future<void> _reportHeld(ActivationSession session, String domain, String uid, String status) async {
    final adapter = replica;
    if (adapter is! HttpBusinessReplica || (_lastReport != null &&
        DateTime.now().difference(_lastReport!) < const Duration(minutes: 5))) return;
    _lastReport = DateTime.now();
    try {
      await adapter.reportIssue(session, domain: domain, uid: uid,
          status: status, reason: 'automatic', message: 'Record held during sync')
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      // The original record remains durable even when diagnostics are offline.
    }
  }
  static const maxChanges = 50;

  bool get compatible => replica?.domains.isNotEmpty == true;

  static const _diagScopeType = 'APP';
  static const _diagScopeUid = 'local:sync';
  static const _diagSettingKey = 'sync.command_diagnostics.v1';
  static const _diagSettingUid = 'local:sync:command_diagnostics.v1';
  static const _holdBackoffSeconds = <int>[15, 30, 60, 120, 300, 900];

  Future<Map<String, Map<String, Object?>>> _loadCommandDiagnostics(
    DatabaseExecutor db,
  ) async {
    try {
      final rows = await db.query(
        'app_settings',
        columns: ['value_json'],
        where:
            'scope_type=? AND scope_uid=? AND setting_key=? AND deleted_at_ms IS NULL',
        whereArgs: [_diagScopeType, _diagScopeUid, _diagSettingKey],
        limit: 1,
      );
      if (rows.isEmpty) return <String, Map<String, Object?>>{};
      final decoded = jsonDecode('${rows.single['value_json']}');
      if (decoded is! Map) return <String, Map<String, Object?>>{};
      final result = <String, Map<String, Object?>>{};
      for (final entry in decoded.entries) {
        if (entry.value is Map) {
          result['${entry.key}'] = Map<String, Object?>.from(
            entry.value as Map,
          );
        }
      }
      return result;
    } catch (_) {
      return <String, Map<String, Object?>>{};
    }
  }

  Future<void> _saveCommandDiagnostics(
    Database db,
    Map<String, Map<String, Object?>> map,
  ) async {
    try {
      final now = DateTime.now().toUtc().millisecondsSinceEpoch;
      final encoded = jsonEncode(map);
      await db.transaction((txn) async {
        final marker =
            (await txn.rawQuery('SELECT lower(hex(randomblob(16))) AS uid'))
                .single['uid'] as String;
        final branchUid = (database.branchUid ?? '').trim();
        final suppress = branchUid.isNotEmpty;
        if (suppress) {
          await txn.insert('syn_queue', {
            'event_uid': marker,
            'direction': 'PULL',
            'table_name': 'app_settings',
            'record_uid': _diagSettingUid,
            'changes_json': '{}',
            'device_uid': (database.deviceId ?? 0).toString(),
            'branch_uid': branchUid,
            'created_at': now,
            'status': 'APPLYING',
          });
        }
        final existing = await txn.query(
          'app_settings',
          columns: ['setting_id'],
          where: 'scope_type=? AND scope_uid=? AND setting_key=?',
          whereArgs: [_diagScopeType, _diagScopeUid, _diagSettingKey],
          limit: 1,
        );
        if (existing.isEmpty) {
          await txn.insert('app_settings', {
            'setting_uid': _diagSettingUid,
            'scope_type': _diagScopeType,
            'scope_uid': _diagScopeUid,
            'setting_key': _diagSettingKey,
            'value_json': encoded,
            'row_version': 1,
            'last_updated': now,
            'deleted_at_ms': null,
            'sync_status': 'SYNCED',
          });
        } else {
          await txn.update(
            'app_settings',
            {
              'value_json': encoded,
              'last_updated': now,
              'deleted_at_ms': null,
              'sync_status': 'SYNCED',
            },
            where: 'setting_id=?',
            whereArgs: [existing.single['setting_id']],
          );
        }
        if (suppress) {
          await txn.delete(
            'syn_queue',
            where: 'event_uid=?',
            whereArgs: [marker],
          );
        }
      });
    } catch (_) {
      // Diagnostic persistence must never break sync progress.
    }
  }

  Future<void> _recordCommandDiagnostic(
    Database db, {
    required String recordUid,
    required String code,
    required String message,
    int? branch,
    String? installation,
    bool scheduleBackoff = false,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final map = await _loadCommandDiagnostics(db);
    final prev = map[recordUid];
    final prevAttempts = (prev?['attempts'] is int)
        ? (prev!['attempts'] as int)
        : 0;
    final attempts = prevAttempts + 1;
    final backoffIdx = (attempts - 1).clamp(0, _holdBackoffSeconds.length - 1);
    final nextMs = scheduleBackoff
        ? now + (_holdBackoffSeconds[backoffIdx] * 1000)
        : null;
    map[recordUid] = {
      'code': code,
      'message': message,
      'attempts': attempts,
      'updated_ms': now,
    };
    if (scheduleBackoff && branch != null && installation != null) {
      await db.update(
        'syn_replica_commands',
        {'next_attempt_ms': nextMs},
        where:
            "branch_id=? AND installation_uid=? AND record_uid=? AND state='PENDING'",
        whereArgs: [branch, installation, recordUid],
      );
    }
    await _saveCommandDiagnostics(db, map);
  }

  Future<void> _clearCommandDiagnostics(
    Database db,
    Iterable<String> recordUids,
  ) async {
    final toRemove = recordUids.toSet();
    if (toRemove.isEmpty) return;
    final map = await _loadCommandDiagnostics(db);
    var changed = false;
    for (final uid in toRemove) {
      if (map.remove(uid) != null) changed = true;
    }
    if (changed) {
      await _saveCommandDiagnostics(db, map);
    }
  }

  static String _friendlyCommandLabel(
    String domain,
    String aggregateUid,
    String? bodyRaw,
  ) {
    try {
      if (bodyRaw != null && bodyRaw.isNotEmpty) {
        final decoded = jsonDecode(bodyRaw);
        if (decoded is Map) {
          final graph = decoded['canonical_graph'];
          if (graph is Map && graph['rows'] is List) {
            for (final entry in graph['rows'] as List) {
              if (entry is! Map) continue;
              final table = '${entry['table'] ?? ''}';
              final row = entry['row'];
              if (row is! Map) continue;
              if (table == 'pos_sales') {
                final saleNo = '${row['sale_no'] ?? ''}'.trim();
                if (saleNo.isNotEmpty) return 'Bill $saleNo';
              }
              if (table == 'fin_cash_sessions' && domain == 'cash_register') {
                final code = '${row['drawer_code'] ?? ''}'.trim();
                if (code.isNotEmpty) return 'Cash Register $code';
              }
              if (table == 'pos_purchases') {
                final no = '${row['purchase_no'] ?? ''}'.trim();
                if (no.isNotEmpty) return 'Purchase $no';
              }
              if (table == 'pos_returns') {
                final no = '${row['return_no'] ?? ''}'.trim();
                if (no.isNotEmpty) return 'Return $no';
              }
              if (table == 'fin_expenses') {
                final title = '${row['title'] ?? ''}'.trim();
                if (title.isNotEmpty) return 'Expense: $title';
              }
            }
          }
          final saleNo = '${decoded['sale_no'] ?? ''}'.trim();
          if (saleNo.isNotEmpty) return 'Bill $saleNo';
          final fields = decoded['fields'];
          if (fields is Map) {
            for (final key in [
              'customer_name',
              'product_name',
              'category_name',
              'supplier_name',
              'name',
            ]) {
              final v = '${fields[key] ?? ''}'.trim();
              if (v.isNotEmpty) return v;
            }
          }
          final settingCode = '${decoded['setting_code'] ?? ''}'.trim();
          if (settingCode.isNotEmpty) return 'Setting: $settingCode';
        }
      }
    } catch (_) {}
    final shortUid = aggregateUid.length > 14
        ? '${aggregateUid.substring(0, 14)}…'
        : aggregateUid;
    return '${domain.replaceAll('_', ' ')} ($shortUid)';
  }

  // A sequence collision may move an older revision behind its successor.
  // Use the same order as nextCommandRevision for wake-up and dispatch.
  // A held edit still blocks this record until explicitly reconciled.
  static const _priorRevision =
      "(prior.state!='PENDING' OR prior.base_revision<c.base_revision OR "
      '(prior.base_revision=c.base_revision AND prior.local_seq<c.local_seq))';

  /// Earliest scheduled `next_attempt_ms` for backed-off PENDING commands so
  /// [ControllingEngine] can wake and self-heal automatically.
  Future<int?> nextScheduledOutboxAttemptMs({Set<String>? enabledDomains}) async {
    final adapter = replica;
    if (adapter == null) return null;
    final allowed = enabledDomains == null
        ? adapter.domains
        : adapter.domains.intersection(enabledDomains);
    if (allowed.isEmpty) return null;
    try {
      final db = await database.open();
      final branch = await _branch(db);
      // A health refresh may run just after the deadline but before the
      // scheduled timer fires. Keep eligible overdue retries visible.
      final rows = await db.rawQuery(
        'SELECT MIN(c.next_attempt_ms) AS next_ms FROM syn_replica_commands c '
        "WHERE c.branch_id=? AND c.installation_uid=? AND c.state='PENDING' "
        'AND c.deleted_at_ms IS NULL AND c.next_attempt_ms IS NOT NULL '
        'AND c.aggregate_kind IN (${List.filled(allowed.length, '?').join(',')}) '
        'AND NOT EXISTS (SELECT 1 FROM syn_replica_commands prior WHERE '
        'prior.branch_id=c.branch_id AND prior.installation_uid=c.installation_uid '
        'AND prior.aggregate_kind=c.aggregate_kind AND prior.aggregate_uid=c.aggregate_uid '
        'AND $_priorRevision '
        "AND prior.state!='APPLIED' AND prior.deleted_at_ms IS NULL)",
        [branch, adapter.installation, ...allowed],
      );
      final raw = rows.firstOrNull?['next_ms'];
      return raw is int ? raw : null;
    } catch (_) {
      return null;
    }
  }

  /// Clears backoff timestamps on PENDING commands so a manual Retry tries now.
  Future<int> clearBackoffForRetry({String? recordUid}) async {
    final adapter = replica;
    if (adapter == null) return 0;
    final db = await database.open();
    final branch = await _branch(db);
    if (recordUid != null && recordUid.isNotEmpty) {
      return db.update(
        'syn_replica_commands',
        {'next_attempt_ms': null},
        where:
            "branch_id=? AND installation_uid=? AND record_uid=? AND state='PENDING' AND deleted_at_ms IS NULL",
        whereArgs: [branch, adapter.installation, recordUid],
      );
    }
    return db.update(
      'syn_replica_commands',
      {'next_attempt_ms': null},
      where:
          "branch_id=? AND installation_uid=? AND state='PENDING' AND deleted_at_ms IS NULL AND next_attempt_ms IS NOT NULL",
      whereArgs: [branch, adapter.installation],
    );
  }

  /// Returns all currently unsynced/held/conflicted local commands with friendly
  /// labels and saved diagnostic errors for the Sync Center UI.
  Future<List<SyncQueueItem>> inspectOutboxItems({int limit = 50}) async {
    final adapter = replica;
    try {
      final db = await database.open();
      final branch = await _branch(db);
      final diagnostics = await _loadCommandDiagnostics(db);
      final rows = await db.query(
        'syn_replica_commands',
        columns: [
          'record_uid',
          'aggregate_kind',
          'aggregate_uid',
          'command_body',
          'state',
          'local_seq',
          'modified_at_ms',
          'next_attempt_ms',
        ],
        where: adapter != null
            ? "branch_id=? AND installation_uid=? AND state!='APPLIED' AND deleted_at_ms IS NULL"
            : "branch_id=? AND state!='APPLIED' AND deleted_at_ms IS NULL",
        whereArgs: adapter != null ? [branch, adapter.installation] : [branch],
        orderBy: 'local_seq ASC',
        limit: limit,
      );
      return rows.map((row) {
        final uid = '${row['record_uid']}';
        final domain = '${row['aggregate_kind']}';
        final aggUid = '${row['aggregate_uid']}';
        final state = '${row['state']}';
        final diag = diagnostics[uid];
        final diagMsg = diag?['message']?.toString();
        final fallbackMsg = state == 'CONFLICT'
            ? 'Another device updated this record on hosting first. Choose "Use Hosting" to keep hosting\'s version or "Force Sync Mine" to push your change.'
            : state == 'REJECTED'
            ? 'Hosting rejected this update (validation or permission rule). Choose "Use Hosting" to clear it or send an error report.'
            : null;
        return SyncQueueItem(
          recordUid: uid,
          domain: domain,
          aggregateUid: aggUid,
          label: _friendlyCommandLabel(
            domain,
            aggUid,
            row['command_body'] as String?,
          ),
          state: state,
          localSeq: (row['local_seq'] as int?) ?? 0,
          modifiedAtMs: (row['modified_at_ms'] as int?) ?? 0,
          attempts: (diag?['attempts'] as int?) ?? 0,
          errorCode: diag?['code']?.toString(),
          errorMessage: state == 'CONFLICT' && domain == 'sales_document'
              ? 'Another device edited this bill. Review both versions before choosing Use Hosting. Other bills can still sync.'
              : (diagMsg != null && diagMsg.isNotEmpty)
              ? diagMsg
              : fallbackMsg,
          nextAttemptMs: row['next_attempt_ms'] as int?,
        );
      }).toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  /// Resolves a conflicted/rejected non-financial command by discarding this
  /// device's superseded local edit (`deleted_at_ms = now`) so Hosting's
  /// authoritative state can sync cleanly.
  Future<bool> resolveConflictUseHosting(String recordUid) async {
    final adapter = replica;
    if (adapter == null) return false;
    final db = await database.open();
    final branch = await _branch(db);
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final cleared = await db.transaction<bool>((txn) async {
      final rows = await txn.query(
        'syn_replica_commands',
        columns: ['aggregate_kind', 'aggregate_uid', 'state'],
        where:
            "branch_id=? AND installation_uid=? AND record_uid=? AND state!='APPLIED' AND deleted_at_ms IS NULL",
        whereArgs: [branch, adapter.installation, recordUid],
        limit: 1,
      );
      if (rows.isEmpty) return false;
      final kind = '${rows.single['aggregate_kind']}';
      final aggUid = '${rows.single['aggregate_uid']}';
      if (!SyncQueueItem.useHostingConflictDomains.contains(kind)) {
        return false;
      }
      await txn.update(
        'syn_replica_commands',
        {'deleted_at_ms': now, 'modified_at_ms': now},
        where:
            'branch_id=? AND installation_uid=? AND record_uid=? AND deleted_at_ms IS NULL',
        whereArgs: [branch, adapter.installation, recordUid],
      );
      if (kind == 'sales_document') {
        await txn.delete(
          'syn_replica_checkpoints',
          where:
              "branch_id=? AND installation_uid=? AND stream_key IN ('general','page:sales')",
          whereArgs: [branch, adapter.installation],
        );
      } else if (kind.startsWith('regional_name_')) {
        await txn.update(
          'mst_regional_names',
          {'sync_status': 'SYNCED'},
          where: 'branch_id=? AND record_uid=?',
          whereArgs: [branch, aggUid],
        );
      }
      return true;
    });
    if (cleared) {
      await _clearCommandDiagnostics(db, [recordUid]);
      onDataApplied?.call();
    }
    return cleared;
  }

  /// Resolves a conflicted non-financial command by soft-deleting the stale
  /// conflicted row and enqueuing a fresh `force_overwrite: true` command with
  /// a new operation UID & sequence so Hosting cleanly applies this device's
  /// version and broadcasts it to all peer devices.
  Future<bool> resolveConflictForceSyncMine(String recordUid) async {
    final adapter = replica;
    if (adapter == null) return false;
    final db = await database.open();
    final branch = await _branch(db);
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final requeued = await db.transaction<bool>((txn) async {
      final rows = await txn.query(
        'syn_replica_commands',
        where:
            "branch_id=? AND installation_uid=? AND record_uid=? AND state IN ('CONFLICT','REJECTED') AND deleted_at_ms IS NULL",
        whereArgs: [branch, adapter.installation, recordUid],
        limit: 1,
      );
      if (rows.isEmpty) return false;
      final old = rows.single;
      final kind = '${old['aggregate_kind']}';
      if (!SyncQueueItem.editableConflictDomains.contains(kind)) {
        return false;
      }
      final rawBody = '${old['command_body']}';
      final decoded = jsonDecode(rawBody);
      if (decoded is! Map) return false;
      final nextBodyMap = Map<String, Object?>.from(decoded);
      nextBodyMap['force_overwrite'] = true;
      final nextBody = jsonEncode(nextBodyMap);
      final nextHash = KallahCrypto.sha256Hex(utf8.encode(nextBody));
      final maxRow = (await txn.rawQuery(
        'SELECT COALESCE(MAX(local_seq),0)+1 AS seq FROM syn_replica_commands '
        'WHERE branch_id=? AND installation_uid=?',
        [branch, adapter.installation],
      )).single;
      final nextSeq = maxRow['seq'] as int;
      final newOpUid =
          'force-${(await txn.rawQuery('SELECT lower(hex(randomblob(16))) AS uid')).single['uid']}';
      await txn.update(
        'syn_replica_commands',
        {'deleted_at_ms': now, 'modified_at_ms': now},
        where: 'branch_id=? AND installation_uid=? AND record_uid=?',
        whereArgs: [branch, adapter.installation, recordUid],
      );
      var nextAggUid = '${old['aggregate_uid']}';
      if (kind == 'branch_settings' && nextAggUid.startsWith('setting:')) {
        nextAggUid = 'bset:${nextAggUid.substring('setting:'.length)}';
      }
      await txn.insert('syn_replica_commands', {
        'branch_id': branch,
        'record_uid': newOpUid,
        'installation_uid': adapter.installation,
        'local_seq': nextSeq,
        'aggregate_kind': old['aggregate_kind'],
        'aggregate_uid': nextAggUid,
        'base_revision': old['base_revision'],
        'actor_uid': old['actor_uid'],
        'policy_revision': old['policy_revision'],
        'function_key': old['function_key'],
        'command_body': nextBody,
        'request_hash': nextHash,
        'state': 'PENDING',
        'next_attempt_ms': null,
        'record_version': 1,
        'modified_at_ms': now,
        'deleted_at_ms': null,
      });
      return true;
    });
    if (requeued) {
      await _clearCommandDiagnostics(db, [recordUid]);
    }
    return requeued;
  }

  Future<Set<String>> pendingUnavailableDomains(Set<String> enabled) async {
    final db = await database.open();
    final rows = await db.rawQuery(
      'SELECT DISTINCT c.aggregate_kind FROM syn_replica_commands c '
      'JOIN org_branches b USING(branch_id) WHERE b.tenant_uid=? AND b.branch_uid=? '
      "AND c.installation_uid=? AND c.state='PENDING' AND c.deleted_at_ms IS NULL",
      [database.tenantUid, database.branchUid, replica?.installation],
    );
    return rows
        .map((r) => r['aggregate_kind'] as String)
        .toSet()
        .difference(enabled);
  }

  /// Reserve the next causal revision without advancing the applied pull cursor.
  /// An APPLIED command or an earlier offline command consumes one revision;
  /// a conflict needs reconciliation before another edit can be queued.
  static Future<int> nextCommandRevision(
    DatabaseExecutor db, {
    required int branch,
    required String installation,
    required String domain,
    required String aggregate,
  }) async {
    final identity = await db.query(
      'syn_replica_identity',
      columns: ['server_revision'],
      where: 'branch_id=? AND entity_kind=? AND entity_uid=?',
      whereArgs: [branch, domain, aggregate],
      limit: 1,
    );
    var revision = identity.firstOrNull?['server_revision'] as int? ?? 0;
    final commands = await db.query(
      'syn_replica_commands',
      columns: ['installation_uid', 'base_revision', 'state'],
      where:
          'branch_id=? AND aggregate_kind=? AND aggregate_uid=? '
          'AND deleted_at_ms IS NULL',
      whereArgs: [branch, domain, aggregate],
      orderBy: 'base_revision, local_seq',
    );
    for (final command in commands) {
      if (command['state'] != 'APPLIED' && command['state'] != 'PENDING') {
        throw const ReplicaHold('aggregate_reconciliation_required');
      }
      if (command['state'] == 'APPLIED') {
        final next = (command['base_revision'] as int) + 1;
        if (next > revision) revision = next;
      }
    }
    for (final command in commands.where((c) => c['state'] == 'PENDING')) {
      if (command['installation_uid'] != installation ||
          command['base_revision'] != revision) {
        throw const ReplicaHold('aggregate_reconciliation_required');
      }
      revision++;
    }
    return revision;
  }

  // A module with an approved command adapter can save while offline. The
  // domain checks its signed write lease and business invariants in this
  // transaction and uses the supplied branch for all parent resolution.
  Future<void> commit(LocalBusinessCommand command) async {
    await database.transaction((txn) => commitInTransaction(txn, command));
  }

  /// Reuses the verified command writer inside an owning bulk transaction.
  Future<void> commitInTransaction(
    Transaction txn,
    LocalBusinessCommand command,
  ) async {
    final adapter = replica;
    if (adapter == null ||
        !adapter.domains.contains(command.domain) ||
        adapter.installation != command.installation ||
        command.installation.isEmpty ||
        command.operation.isEmpty ||
        command.operation.length > 128 ||
        command.aggregate.isEmpty ||
        command.baseRevision < 0 ||
        command.actor.isEmpty ||
        command.function.isEmpty ||
        command.policyRevision.isEmpty ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(command.sha256)) {
      throw StateError('Unsupported or incomplete business command');
    }
    final branch = await _branch(txn);
    final authority = writeLeases;
    if (authority == null || authority.installation != command.installation) {
      throw StateError('Verified write lease required');
    }
    final storedRows = await txn.query(
      'sys_policy_leases',
      columns: ['signed_envelope'],
      where: "branch_id=? AND installation_uid=? AND actor_uid=? AND purpose='business_write' AND deleted_at_ms IS NULL",
      whereArgs: [branch, command.installation, command.actor],
    );
    if (storedRows.isEmpty) {
      throw StateError(
        'Device write lease is not loaded yet. Tap Sync once to refresh device access.',
      );
    }
    final stored = storedRows.first;
    final lease = await authority.validate(
      stored['signed_envelope'] as String,
      database.tenantUid!,
      database.branchUid!,
      database.deviceId!.toString(),
    );
    if (lease.actor != command.actor ||
        lease.revision != command.policyRevision ||
        !lease.functions.contains(command.function)) {
      throw StateError('Function outside verified write lease');
    }
    await command.requirePermission(txn, branch);
    final previous = (await txn.query(
      'syn_replica_commands',
      where: 'branch_id=? AND record_uid=?',
      whereArgs: [branch, command.operation],
    )).firstOrNull;
    if (previous != null) {
      if (command is InventoryBusinessCommand) {
        command.restoreCapturedBody(
          previous['command_body'] as String,
          previous['request_hash'] as String,
        );
      }
      if (previous['installation_uid'] != command.installation ||
          previous['request_hash'] != command.sha256 ||
          previous['command_body'] != command.canonicalBody ||
          previous['aggregate_kind'] != command.domain ||
          previous['aggregate_uid'] != command.aggregate ||
          previous['base_revision'] != command.baseRevision ||
          previous['actor_uid'] != command.actor ||
          previous['policy_revision'] != command.policyRevision ||
          previous['function_key'] != command.function) {
        throw StateError('Operation UID already belongs to another command');
      }
      return;
    }
    final expectedRevision = await nextCommandRevision(
      txn,
      branch: branch,
      installation: command.installation,
      domain: command.domain,
      aggregate: command.aggregate,
    );
    if (command.baseRevision != expectedRevision) {
      throw const ReplicaHold('aggregate_revision_changed_retry');
    }
    final next = (await txn.rawQuery(
      'SELECT COALESCE(MAX(local_seq),0)+1 AS seq FROM syn_replica_commands '
      'WHERE branch_id=? AND installation_uid=?',
      [branch, command.installation],
    )).single['seq'];
    // Suppress legacy v1 syn_queue capture during v2 aggregate writes so a
    // single business action emits only one immutable syn_replica_commands row.
    final suppressMarker =
        (await txn.rawQuery('SELECT lower(hex(randomblob(16))) AS uid'))
                .single['uid']
            as String;
    await txn.insert('syn_queue', {
      'event_uid': suppressMarker,
      'direction': 'PULL',
      'table_name': 'syn_replica_commands',
      'record_uid': command.operation,
      'changes_json': '{}',
      'device_uid': (database.deviceId ?? 0).toString(),
      'branch_uid': database.branchUid ?? '',
      'created_at': DateTime.now().toUtc().millisecondsSinceEpoch,
      'status': 'APPLYING',
    });
    await command.writeAggregateAndAudit(txn, branch);
    await txn.delete(
      'syn_queue',
      where: 'event_uid=?',
      whereArgs: [suppressMarker],
    );
    await txn.insert('syn_replica_commands', {
      'branch_id': branch,
      'record_uid': command.operation,
      'installation_uid': command.installation,
      'local_seq': next,
      'aggregate_kind': command.domain,
      'aggregate_uid': command.aggregate,
      'base_revision': command.baseRevision,
      'actor_uid': command.actor,
      'policy_revision': command.policyRevision,
      'function_key': command.function,
      'command_body': command.canonicalBody,
      'request_hash': command.sha256,
      'state': 'PENDING',
      'modified_at_ms': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<int> _branch(DatabaseExecutor db) async =>
      (await db.query(
            'org_branches',
            columns: ['branch_id'],
            where: 'tenant_uid=? AND branch_uid=? AND is_active=1',
            whereArgs: [database.tenantUid, database.branchUid],
          )).single['branch_id']
          as int;

  Future<Object?> _beginApply(
    Transaction txn,
    String stream,
    ActivationSession session,
  ) async {
    final marker = (await txn.rawQuery(
      'SELECT lower(hex(randomblob(16))) AS uid',
    )).single['uid'];
    await txn.insert('syn_queue', {
      'event_uid': marker,
      'direction': 'PULL',
      'table_name': 'syn_replica_identity',
      'record_uid': stream,
      'changes_json': '{}',
      'device_uid': session.deviceUid,
      'branch_uid': session.branchUid,
      'created_at': DateTime.now().millisecondsSinceEpoch,
      'status': 'APPLYING',
    });
    return marker;
  }

  Future<void> enqueueLegacyInventory(Set<String> enabledDomains) async {
    if (writeLeases == null || !enabledDomains.contains('inv_product')) return;
    await database.transaction((txn) {
      return InventoryService.forImport(
        database,
        txn,
        commitInTransaction,
      ).queueLegacyImport(enabledDomains);
    });
  }

  Map<String, Object?>? lastRecordSyncIssue;

  Future<String> reportLastRecordSyncIssue({String? overrideMessage}) async {
    final adapter = replica;
    final issue = lastRecordSyncIssue;
    if (adapter is! HttpBusinessReplica || issue == null) {
      return 'No sync error details available to send.';
    }
    final session = await sessionProvider();
    final res = await adapter.reportIssue(
      session,
      domain: '${issue['aggregate_kind'] ?? 'unknown'}',
      uid: '${issue['aggregate_uid'] ?? ''}',
      status: '${issue['status'] ?? 'error'}',
      reason: issue['reason'] as String?,
      diff: issue['diff'],
      label: issue['label'] as String?,
      message: overrideMessage ?? '${issue['message'] ?? ''}',
    );
    final reportId = '${res['report_id'] ?? ''}';
    return reportId.isEmpty
        ? 'Error report saved on hosting.'
        : 'Error report sent to hosting ($reportId).';
  }

  Future<({Object? hosting, Object device, Future<String> Function() apply})>
      previewRecordRepair({
    required String domain,
    required String uid,
    required Future<Object> Function(Transaction) capture,
    required Future<String> Function(Future<String> Function() apply) runApply,
  }) async {
    final adapter = replica;
    if (adapter is! HttpBusinessReplica) throw StateError('Hosting unavailable');
    final session = await sessionProvider();
    final db = await database.open();
    final branch = await _branch(db);
    final device = await db.transaction(capture);
    final saved = jsonEncode(device);
    final preview = await adapter._exchangeRecord(session, domain, uid, device,
        repair: 'preview');
    final token = preview['repair_token'];
    if (token is! String || token.isEmpty) {
      throw const FormatException('Hosting repair preview is unavailable');
    }

    Future<String> apply() async {
      final current = await sessionProvider();
      if (!AppEnvironment.sameRoute(current, session) ||
          current.tenantUid != session.tenantUid ||
          current.branchUid != session.branchUid ||
          current.deviceUid != session.deviceUid ||
          current.userId != session.userId ||
          current.databaseKey != session.databaseKey) {
        return 'Session changed. Open a fresh preview.';
      }
      if (jsonEncode(await db.transaction(capture)) != saved) {
        return 'This device changed the record. Open a fresh preview.';
      }
      final reply = await adapter._exchangeRecord(session, domain, uid, device,
          repair: 'apply', repairToken: token);
      final revision = reply['revision'];
      if (reply['status'] != 'repaired' || revision is! int || revision < 1) {
        throw const FormatException('Repair receipt is unavailable');
      }
      final checked = await adapter.verifyRecord(session, domain, uid, device);
      if (checked['status'] != 'match') {
        return 'Hosting saved the repair. The record still needs verification.';
      }
      final reconciled = await db.transaction((txn) async {
        if (jsonEncode(await capture(txn)) != saved) return false;
        final now = DateTime.now().millisecondsSinceEpoch;
        // Retain superseded command history. Other installations' work remains
        // available for review, and older feed revisions cannot undo this repair.
        await txn.update(
          'syn_replica_commands',
          {'deleted_at_ms': now, 'modified_at_ms': now},
          where: "branch_id=? AND installation_uid=? AND aggregate_kind=? "
              "AND aggregate_uid=? AND state!='APPLIED' AND deleted_at_ms IS NULL",
          whereArgs: [branch, adapter.installation, domain, uid],
        );
        if (domain == 'sales_document') {
          await ModuleDomainAdapter.acknowledgeCommand(
            txn,
            branch: branch,
            tenantUid: session.tenantUid!,
            command: {
              'aggregate_kind': domain,
              'aggregate_uid': uid,
              'command_body': jsonEncode({
                'canonical_graph': {'version': 1, 'rows': device},
              }),
            },
          );
        }
        final changed = await txn.rawUpdate(
          'UPDATE syn_replica_identity SET server_revision=max(server_revision,?), '
          'modified_at_ms=? WHERE branch_id=? AND entity_kind=? AND entity_uid=?',
          [revision, now, branch, domain, uid],
        );
        if (changed == 0) {
          await txn.rawInsert(
            'INSERT INTO syn_replica_identity '
            '(branch_id,record_uid,entity_kind,entity_uid,server_revision,modified_at_ms) '
            'VALUES (?,lower(hex(randomblob(16))),?,?,?,?)',
            [branch, domain, uid, revision, now],
          );
        }
        return true;
      });
      if (!reconciled) {
        return 'Hosting saved the repair. This device changed the record again.';
      }
      onDataApplied?.call();
      return 'Verified with hosting';
    }

    return (hosting: preview['hosting'], device: device,
        apply: () => runApply(apply));
  }

  Future<String> syncRecord({
    required String domain,
    required String uid,
    required Future<Object> Function(Transaction) capture,
    required bool Function() active,
    required Set<String> enabledDomains,
  }) async {
    final adapter = replica;
    if (adapter is! HttpBusinessReplica || !enabledDomains.contains(domain)) {
      return 'This record is waiting for server support or access.';
    }
    final db = await database.open();
    final branch = await _branch(db);
    final session = await sessionProvider();
    final args = [branch, domain, uid];
    var local = await db.transaction(capture);
    final linked = <String>{
      if (domain == 'sales_document' && local is List)
        for (final entry in local)
          if (entry is Map && entry['table'] == 'fin_payments' &&
              entry['uid_val'] is String)
            entry['uid_val'] as String,
    }..remove(uid);
    final roots = [uid, ...linked];
    final slots = List.filled(roots.length, '?').join(',');
    const identityWhere = 'branch_id=? AND entity_kind=? AND entity_uid=?';
    final commandWhere = 'branch_id=? AND aggregate_kind=? AND aggregate_uid IN ($slots)';
    Future<String?> hold(DatabaseExecutor txn) async {
      final unresolved = await txn.query(
        'syn_replica_commands',
        columns: ['state'],
        where: "$commandWhere AND state!='APPLIED' AND deleted_at_ms IS NULL",
        whereArgs: [branch, domain, ...roots],
      );
      if (unresolved.any((row) => row['state'] != 'PENDING')) {
        return 'This record has changes that need review. Your data is saved.';
      }
      if (unresolved.isNotEmpty) {
        return 'This record is saved and waiting to sync.';
      }
      final legacy = await txn.query(
        'syn_queue',
        columns: ['event_uid'],
        where: "branch_uid=? AND direction='PUSH' AND status!='SYNCED' AND record_uid IN ($slots)",
        whereArgs: [session.branchUid, ...roots],
        limit: 1,
      );
      return legacy.isEmpty ? null : 'An earlier sync entry for this record needs review.';
    }

    while (active() &&
        await run(
          active: active,
          push: true,
          enabledDomains: {domain},
          record: (domain: domain, uid: uid),
          relatedUids: linked,
        )) {}
    if (!active()) return 'Sync paused. Your data is saved.';
    final pending = await hold(db);
    if (pending != null) return pending;
    local = await db.transaction(capture);
    var reply = await adapter.verifyRecord(session, domain, uid, local);
    if (!active()) return 'Sync paused. Your data is saved.';
    final remoteRevision = reply['revision'];
    if (reply['status'] != 'match' && remoteRevision is int) {
      final replayed = await _replayMissingRecordCommands(
        db, adapter, session, args, remoteRevision, active,
      );
      if (replayed && active()) {
        reply = await adapter.verifyRecord(session, domain, uid, local);
      }
    }
    if (reply['status'] == 'different' && reply['aggregate'] is Map) {
      final revision = reply['revision'];
      final applied = await db.transaction((txn) async {
        if (!active() ||
            await hold(txn) != null ||
            jsonEncode(await capture(txn)) != jsonEncode(local)) {
          return false;
        }
        final known = await nextCommandRevision(
          txn,
          branch: branch,
          installation: adapter.installation,
          domain: domain,
          aggregate: uid,
        );
        if (revision is! int || revision <= known) return false;
        final marker = await _beginApply(txn, 'record:$domain', session);
        await adapter.apply(txn, branch, (
          domain: domain,
          aggregateUid: uid,
          revision: revision,
          baseRevision: known,
          sequence: 0,
          branchUid: session.branchUid!,
          tenantUid: session.tenantUid!,
          aggregate: Map<String, Object?>.from(reply['aggregate'] as Map),
        ));
        final updated = await txn.update(
          'syn_replica_identity',
          {
            'server_revision': revision,
            'modified_at_ms': DateTime.now().millisecondsSinceEpoch,
          },
          where: identityWhere,
          whereArgs: args,
        );
        if (updated == 0) {
          await txn.rawInsert(
            'INSERT INTO syn_replica_identity '
            '(branch_id,record_uid,entity_kind,entity_uid,server_revision,modified_at_ms) '
            'VALUES (?,lower(hex(randomblob(16))),?,?,?,?)',
            [...args, revision, DateTime.now().millisecondsSinceEpoch],
          );
        }
        await txn.delete(
          'syn_queue',
          where: 'event_uid=?',
          whereArgs: [marker],
        );
        if (!active()) throw const ReplicaHold('sync_paused');
        return true;
      });
      if (applied) {
        onDataApplied?.call();
        local = await db.transaction(capture);
        reply = await adapter.verifyRecord(session, domain, uid, local);
      }
    }
    if (!active()) return 'Sync paused. Your data is saved.';
    final after = await db.transaction((txn) async {
      final pending = await hold(txn);
      if (pending != null) return pending;
      if (jsonEncode(await capture(txn)) != jsonEncode(local)) {
        return 'This record changed during verification. Check it again.';
      }
      return null;
    });
    if (after != null) return after;
    final formatted = _formatRecordSyncMessage(reply);
    if (reply['status'] == 'match') {
      lastRecordSyncIssue = null;
    } else {
      lastRecordSyncIssue = {
        'aggregate_kind': domain,
        'aggregate_uid': uid,
        'status': '${reply['status'] ?? 'error'}',
        if (reply['reason'] != null) 'reason': '${reply['reason']}',
        if (reply['diff'] is Map) 'diff': reply['diff'],
        'message': formatted,
      };
    }
    return formatted;
  }

  String _formatRecordSyncMessage(Map<String, Object?> reply) {
    final status = reply['status'];
    if (status == 'match') return 'Verified with hosting';
    if (status == 'missing') {
      return 'This record is missing from hosting. Your device copy is saved and can be pushed again safely without duplicates.';
    }
    if (status == 'unverified') {
      final reason = switch (reply['reason']) {
        'missing_source_audit' => 'Hosting has no source audit snapshot for this bill yet.',
        'canonical_check_failed' => 'Hosting canonical rows could not be verified.',
        'comparison_error' => 'Hosting hit a comparison error for this record.',
        _ => 'Hosting could not complete verification.',
      };
      return 'Could not verify this record with hosting. $reason Your data is saved.';
    }
    final parts = <String>[];
    final diff = reply['diff'];
    if (diff is Map) {
      List<String> list(Object? value) => value is List
          ? value.map((e) => '$e').where((e) => e.isNotEmpty).toList()
          : const [];
      final missing = list(diff['missing']);
      final extra = list(diff['extra']);
      final diffs = list(diff['diffs']);
      final counts = list(diff['counts']);
      if (missing.isNotEmpty) {
        parts.add('Missing on device: ${missing.join(', ')}');
      }
      if (extra.isNotEmpty) {
        parts.add('Extra on device: ${extra.join(', ')}');
      }
      if (diffs.isNotEmpty) {
        parts.add('Different fields: ${diffs.join(', ')}');
      }
      if (counts.isNotEmpty) {
        parts.add('Row count mismatch: ${counts.join(', ')}');
      }
    }
    if (parts.isEmpty) {
      return 'Device and hosting differ. Your data is saved and needs review.';
    }
    return 'Device and hosting differ. Your data is saved and needs review.\n\n${parts.join('\n')}';
  }

  // If hosting has an earlier revision, send the same saved commands back
  // through its normal idempotency and authorization checks.
  Future<bool> _replayMissingRecordCommands(
    DatabaseExecutor db,
    HttpBusinessReplica adapter,
    ActivationSession session,
    List<Object> scope,
    int remoteRevision,
    bool Function() active,
  ) async {
    final rows = await db.query(
      'syn_replica_commands',
      where: 'branch_id=? AND aggregate_kind=? AND aggregate_uid=? '
          "AND installation_uid=? AND state='APPLIED' AND deleted_at_ms IS NULL "
          'AND base_revision>=?',
      whereArgs: [...scope, adapter.installation, remoteRevision],
      orderBy: 'base_revision, local_seq',
      limit: 21,
    );
    if (rows.isEmpty || rows.length > 20) return false;
    for (var i = 0; i < rows.length; i++) {
      if (rows[i]['base_revision'] != remoteRevision + i) return false;
    }
    for (final row in rows) {
      if (!active()) return false;
      final receipt = await adapter.push(session, row);
      if (receipt.operation != row['record_uid'] ||
          receipt.hash != row['request_hash'] ||
          receipt.status != 'APPLIED') {
        return false;
      }
    }
    return true;
  }

  Future<bool> run({
    required bool Function() active,
    String? stream,
    required bool push,
    Set<String>? enabledDomains,
    ({String domain, String uid})? record,
    Set<String> relatedUids = const {},
  }) async {
    if ((record == null && relatedUids.isNotEmpty) ||
        (record != null && (!push || stream != null))) {
      throw ArgumentError('Record scope is only supported for push');
    }
    final adapter = replica;
    if (!active() || adapter == null || !compatible) return false;
    final session = await sessionProvider();
    if (session.accessToken?.isNotEmpty != true ||
        session.deviceUid != database.deviceId?.toString() ||
        session.tenantUid != database.tenantUid ||
        session.branchUid != database.branchUid ||
        !session.expiresAt.isAfter(DateTime.now())) {
      throw const ReplicaHold('scope_denied');
    }
    final db = await database.open();
    final branch = await _branch(db);
    var pushed = false;
    final requestedDomains = stream == null || stream == 'general'
        ? adapter.domains
        : adapter.domainsForPage(stream);
    final pageDomains = enabledDomains == null
        ? requestedDomains
        : requestedDomains.intersection(enabledDomains);
    if (pageDomains.isEmpty || !adapter.domains.containsAll(pageDomains)) {
      return false;
    }
    if (push) {
      final roots = [if (record != null) record.uid, ...relatedUids];
      final rootSlots = List.filled(roots.length, '?').join(',');
      final rows = await db.rawQuery(
        'SELECT c.* FROM syn_replica_commands c WHERE c.branch_id=? AND c.installation_uid=? '
        "AND c.state='PENDING' AND c.deleted_at_ms IS NULL "
        'AND (c.next_attempt_ms IS NULL OR c.next_attempt_ms<=?) '
        'AND NOT EXISTS (SELECT 1 FROM syn_replica_commands prior WHERE '
        'prior.branch_id=c.branch_id AND prior.installation_uid=c.installation_uid '
        'AND prior.aggregate_kind=c.aggregate_kind AND prior.aggregate_uid=c.aggregate_uid '
        'AND $_priorRevision '
        "AND prior.state!='APPLIED' AND prior.deleted_at_ms IS NULL) "
        'AND c.aggregate_kind IN (${List.filled(pageDomains.length, '?').join(',')}) '
        '${record == null ? '' : 'AND c.aggregate_kind=? AND c.aggregate_uid IN ($rootSlots) '}'
        'ORDER BY c.local_seq LIMIT ?',
        [
          branch,
          adapter.installation,
          DateTime.now().millisecondsSinceEpoch,
          ...pageDomains,
          if (record != null) ...[record.domain, ...roots],
          batch,
        ],
      );

      // A page of only backed-off records must not starve the next page.
      var deferred = false;
      Future<void> applyReceipt(
        Map<String, Object?> row,
        String operation,
        String hash,
        String status, {
        int? serverRevision,
        String? errorMessage,
      }) async {
        if (operation != row['record_uid'] ||
            hash != row['request_hash'] ||
            !const {'APPLIED', 'CONFLICT', 'REJECTED'}.contains(status)) {
          throw const FormatException('Mismatched command receipt');
        }
        pushed = true;
        await db.transaction((txn) async {
          final updated = await txn.update(
            'syn_replica_commands',
            {'state': status, 'next_attempt_ms': null},
            where:
                "branch_id=? AND installation_uid=? AND record_uid=? "
                "AND request_hash=? AND state='PENDING'",
            whereArgs: [branch, adapter.installation, operation, hash],
          );
          if (updated == 1 && status == 'APPLIED') {
            if (operation.startsWith('legacy-import-')) {
              await txn.rawUpdate(
                "UPDATE syn_queue SET status='SYNCED' WHERE branch_uid=? "
                "AND device_uid=? AND direction='PUSH' AND status='PENDING' "
                "AND json_valid(changes_json) "
                "AND json_extract(changes_json,'\$.replica_operation_uid')=?",
                [session.branchUid, session.deviceUid, operation],
              );
            }
            final rev =
                serverRevision ?? (((row['base_revision'] as int?) ?? 0) + 1);
            await txn.rawInsert(
              'INSERT INTO syn_replica_identity '
              '(branch_id,record_uid,entity_kind,entity_uid,server_revision,modified_at_ms) '
              'VALUES (?,lower(hex(randomblob(16))),?,?,?,?) '
              'ON CONFLICT(branch_id,entity_kind,entity_uid) DO UPDATE SET '
              'server_revision=CASE WHEN excluded.server_revision>server_revision '
              'THEN excluded.server_revision ELSE server_revision END, '
              'modified_at_ms=excluded.modified_at_ms',
              [
                branch,
                row['aggregate_kind'],
                row['aggregate_uid'],
                rev,
                DateTime.now().millisecondsSinceEpoch,
              ],
            );
            await ModuleDomainAdapter.acknowledgeCommand(
              txn,
              branch: branch,
              tenantUid: session.tenantUid!,
              command: row,
            );
          }
        });
        if (status == 'APPLIED') {
          await _clearCommandDiagnostics(db, [operation]);
          onDataApplied?.call();
        } else {
          await _recordCommandDiagnostic(
            db,
            recordUid: operation,
            code: status,
            message: (errorMessage != null && errorMessage.trim().isNotEmpty)
                ? errorMessage.trim()
                : (status == 'CONFLICT'
                      ? 'Another device updated this record on hosting first. Choose "Use Hosting" or "Force Sync Mine".'
                      : 'Hosting rejected this update (validation or permission rule). Choose "Use Hosting" to clear it or send an error report.'),
          );
        }
      }

      Future<void> pushSingleRow(Map<String, Object?> row) async {
        var commandRow = row;
        late CommandReceipt receipt;
        const seqSteps = <int>[1, 2, 5, 10, 25, 100];
        var seqAttempt = 0;
        while (true) {
          try {
            receipt = await adapter.push(session, commandRow);
            break;
          } on BackendHttpError catch (error) {
            final isSeqCollision =
                error.status == 409 &&
                error.code == 'IDEMPOTENCY_CONFLICT' &&
                (error.message?.contains('Installation sequence reused') ??
                    false);
            if (isSeqCollision && seqAttempt < seqSteps.length && active()) {
              final step = seqSteps[seqAttempt++];
              final currentSeq = (commandRow['local_seq'] as int?) ?? 0;
              commandRow = await db.transaction((txn) async {
                final maxRow = (await txn.rawQuery(
                  'SELECT COALESCE(MAX(local_seq),0) AS m FROM syn_replica_commands '
                  'WHERE branch_id=? AND installation_uid=?',
                  [branch, adapter.installation],
                )).single;
                final maxSeq = (maxRow['m'] as int?) ?? 0;
                final nextSeq =
                    (maxSeq >= currentSeq ? maxSeq : currentSeq) + step;
                await txn.update(
                  'syn_replica_commands',
                  {'local_seq': nextSeq},
                  where:
                      "branch_id=? AND installation_uid=? AND record_uid=? AND state='PENDING'",
                  whereArgs: [branch, adapter.installation, row['record_uid']],
                );
                return <String, Object?>{...commandRow, 'local_seq': nextSeq};
              });
              continue;
            }
            // OneDrive-style non-blocking outbox: quarantine ONLY this command
            // with exponential backoff when a command-scoped 400/403/409 occurs,
            // so independent bills/customers/products continue syncing cleanly.
            final isCommandScopedError =
                record == null &&
                (error.status == 400 ||
                    error.status == 403 ||
                    error.status == 409 || error.status == 413 || error.status == 422);
            if (isCommandScopedError && active()) {
              deferred = true;
              await _recordCommandDiagnostic(
                db,
                recordUid: '${row['record_uid']}',
                code: error.code ?? 'HTTP_${error.status}',
                message: (error.message != null && error.message!.isNotEmpty)
                    ? error.message!
                    : 'Hosting declined this change (HTTP ${error.status}).',
                branch: branch,
                installation: adapter.installation,
                scheduleBackoff: true,
              );
              return;
            }
            rethrow;
          }
        }
        if (!active()) return;
        await applyReceipt(
          commandRow,
          receipt.operation,
          receipt.hash,
          receipt.status,
        );
      }

      if (adapter is HttpBusinessReplica &&
          record == null &&
          rows.length > 1) {
        // Fast batch push with partial_receipts: one HTTP round trip for all
        // queued commands; any failing command returns a HOLD receipt without
        // blocking independent siblings.
        try {
          final receipts = await adapter.pushBatch(session, rows);
          if (!active()) return false;
          final byOp = <String, Map<String, Object?>>{
            for (final r in rows) '${r['record_uid']}': r,
          };
          for (final rec in receipts) {
            if (!active()) return false;
            final row = byOp[rec.operation];
            if (row == null || rec.hash != row['request_hash']) {
              throw const FormatException('Unverified command receipt');
            }
            if (rec.status == 'HOLD') {
              deferred = true;
              final isSeqCollision =
                  rec.httpStatus == 409 &&
                  rec.errorCode == 'IDEMPOTENCY_CONFLICT' &&
                  (rec.errorMessage?.contains('Installation sequence reused') ??
                      false);
              if (isSeqCollision) {
                await pushSingleRow(row);
              } else {
                await _recordCommandDiagnostic(
                  db,
                  recordUid: rec.operation,
                  code: rec.errorCode ?? 'HTTP_${rec.httpStatus ?? 409}',
                  message:
                      (rec.errorMessage != null && rec.errorMessage!.isNotEmpty)
                      ? rec.errorMessage!
                      : 'Hosting could not apply this record right now.',
                  branch: branch,
                  installation: adapter.installation,
                  scheduleBackoff: true,
                );
              }
              continue;
            }
            await applyReceipt(
              row,
              rec.operation,
              rec.hash,
              rec.status,
              serverRevision: rec.serverRevision,
              errorMessage: rec.errorMessage,
            );
          }
        } on BackendHttpError catch (error) {
          // Older servers without partial_receipts support may reject the batch
          // with 400/403/409 — fall back gracefully to isolated per-row push.
          if (error.status == 400 ||
              error.status == 403 ||
              error.status == 409 || error.status == 413 || error.status == 422) {
            for (final row in rows) {
              if (!active()) return false;
              await pushSingleRow(row);
            }
          } else {
            rethrow;
          }
        }
      } else {
        for (final row in rows) {
          if (!active()) return false;
          await pushSingleRow(row);
        }
      }
      if (active() && adapter is HttpBusinessReplica &&
          (_lastReport == null || DateTime.now().difference(_lastReport!) >= const Duration(minutes: 5))) {
        final held = await db.query('syn_replica_commands',
          columns: ['aggregate_kind','aggregate_uid'],
          where: "branch_id=? AND installation_uid=? AND deleted_at_ms IS NULL AND "
              "(state IN ('CONFLICT','REJECTED') OR (state='PENDING' AND next_attempt_ms IS NOT NULL))",
          whereArgs: [branch,adapter.installation], orderBy: 'modified_at_ms DESC', limit: 1);
        if (held.isNotEmpty) {
          await _reportHeld(session, held.first['aggregate_kind'] as String,
              held.first['aggregate_uid'] as String, 'push_hold');
        }
      }
      if (deferred && rows.length == batch) pushed = true;
    }
    if (stream == null || !active()) return pushed && active();
    const where =
        'branch_id=? AND installation_uid=? AND stream_key=? AND filter_version=?';
    final keys = [branch, adapter.installation, stream, adapter.filterVersion];
    final stored = (await db.query(
      'syn_replica_checkpoints',
      where: where,
      whereArgs: keys,
    )).firstOrNull;
    var cursor = stored?['applied_seq'] as int? ?? 0;
    Future<void> confirm(int sequence) async {
      if (!active()) return;
      await adapter.acknowledge(session, stream, sequence);
      if (active()) {
        await db.update(
          'syn_replica_checkpoints',
          {'confirmed_ms': DateTime.now().millisecondsSinceEpoch},
          where: '$where AND epoch=? AND applied_seq=?',
          whereArgs: [...keys, adapter.epoch, sequence],
        );
      }
    }

    Future<bool> recover() async {
      if (adapter is! SnapshotRecovery) {
        throw const ReplicaHold('snapshot_required');
      }
      final snapshot = await (adapter as SnapshotRecovery).loadSnapshot(
        session,
        stream,
      );
      if (!active()) return false;
      if (snapshot.uid.isEmpty ||
          snapshot.installation != adapter.installation ||
          snapshot.tenant != session.tenantUid ||
          snapshot.branch != session.branchUid ||
          snapshot.epoch != adapter.epoch ||
          snapshot.stream != stream ||
          snapshot.filterVersion != adapter.filterVersion ||
          snapshot.sequence < 0 ||
          (stored?['epoch'] == adapter.epoch && snapshot.sequence < cursor) ||
          snapshot.domains.isEmpty ||
          !pageDomains.containsAll(snapshot.domains)) {
        throw const FormatException('Snapshot scope or sequence mismatch');
      }
      await db.transaction((txn) async {
        final unsettled = await txn.query(
          'syn_replica_commands',
          columns: ['record_uid'],
          where: "branch_id=? AND state!='APPLIED' AND deleted_at_ms IS NULL",
          whereArgs: [branch],
          limit: 1,
        );
        final legacy = await txn.query(
          'syn_queue',
          columns: ['id'],
          where: "branch_uid=? AND direction='PUSH' AND status!='SYNCED'",
          whereArgs: [session.branchUid],
          limit: 1,
        );
        if ((snapshot.changes == null && unsettled.isNotEmpty) ||
            legacy.isNotEmpty) {
          throw const ReplicaHold('snapshot_blocked_by_local_work');
        }
      });

      // Itemized recovery checks each proposal below. An unrelated offline
      // command must not stop fresh records from other devices being readable.
      // Never acknowledge a recovery image with gaps.
      final oldEpoch = await db.query(
        'syn_replica_checkpoints',
        columns: ['record_uid'],
        where: 'branch_id=? AND installation_uid=? AND epoch<>?',
        whereArgs: [branch, adapter.installation, snapshot.epoch],
        limit: 1,
      );
      final changes = snapshot.changes;
      if (changes != null) {
        var appliedAny = false;
        var remaining = List<ReplicaChange>.of(changes);
        final held = <String, String>{};
        var progress = true;
        var passes = 0;
        while (remaining.isNotEmpty && progress && active() && passes++ < 8) {
          progress = false;
          final deferred = <ReplicaChange>[];
          for (final change in remaining) {
            if (!active()) return false;
            try {
              final changed = await db.transaction<bool>((txn) async {
                final work = await txn.query(
                  'syn_replica_commands',
                  columns: ['record_uid'],
                  where: "branch_id=? AND aggregate_kind=? AND aggregate_uid=? AND state!='APPLIED' AND deleted_at_ms IS NULL",
                  whereArgs: [branch, change.domain, change.aggregateUid],
                  limit: 1,
                );
                final identity = (await txn.query(
                  'syn_replica_identity',
                  columns: ['server_revision'],
                  where: 'branch_id=? AND entity_kind=? AND entity_uid=?',
                  whereArgs: [branch, change.domain, change.aggregateUid],
                )).firstOrNull;
                if (oldEpoch.isEmpty &&
                    (identity?['server_revision'] as int? ?? 0) >=
                        change.revision)
                  return false;
                // A local edit only blocks a newer incoming version. The
                // already-applied base is safe to skip without touching it.
                if (work.isNotEmpty) {
                  throw const ReplicaHold('unresolved_proposal');
                }
                final marker = await _beginApply(txn, stream, session);
                await adapter.apply(txn, branch, change);
                if (!active()) throw StateError('Recovery paused');
                await txn.rawInsert(
                  'INSERT INTO syn_replica_identity (branch_id,record_uid,entity_kind,entity_uid,server_revision,modified_at_ms) '
                  'VALUES (?,lower(hex(randomblob(16))),?,?,?,?) ON CONFLICT(branch_id,entity_kind,entity_uid) '
                  'DO UPDATE SET server_revision=excluded.server_revision,modified_at_ms=excluded.modified_at_ms',
                  [
                    branch,
                    change.domain,
                    change.aggregateUid,
                    change.revision,
                    DateTime.now().millisecondsSinceEpoch,
                  ],
                );
                await txn.delete(
                  'syn_queue',
                  where: 'event_uid=?',
                  whereArgs: [marker],
                );
                return true;
              });
              appliedAny = appliedAny || changed;
              progress = true;
            } on DatabaseException {
              held[change.domain] = 'invalid_projection';
              deferred.add(change);
            } on TypeError {
              held[change.domain] = 'invalid_record_type';
              deferred.add(change);
            } on FormatException {
              held[change.domain] = 'unsupported_projection';
              deferred.add(change);
            } on ReplicaHold catch (error) {
              held[change.domain] = error.reason;
              deferred.add(change);
            } on StateError catch (error) {
              final detail = error.message.trim();
              developer.log(
                'Snapshot hold [${change.domain} ${change.aggregateUid}]: $detail',
                name: 'Kallah.SyncEngine',
              );
              final shortDetail = detail.length > 80
                  ? detail.substring(0, 80)
                  : detail;
              held[change.domain] = shortDetail.isEmpty
                  ? 'dependency_or_fact_conflict'
                  : 'dependency_or_fact_conflict($shortDetail)';
              deferred.add(change);
            }
          }
          remaining = deferred;
        }
        if (appliedAny) onDataApplied?.call();
        if (!active()) return false;
        if (remaining.isNotEmpty) {
          await _reportHeld(session, remaining.first.domain, remaining.first.aggregateUid, 'pull_hold');
          final domains = remaining.map((c) => c.domain).toSet().toList()
            ..sort();
          throw ReplicaHold(
            'snapshot_incomplete:${domains.map((d) => '$d=${held[d]}').join(',')}',
          );
        }
      }
      await db.transaction((txn) async {
        final unsettled = await txn.query(
          'syn_replica_commands',
          columns: ['record_uid'],
          where: "branch_id=? AND state!='APPLIED' AND deleted_at_ms IS NULL",
          whereArgs: [branch],
          limit: 1,
        );
        final legacy = await txn.query(
          'syn_queue',
          columns: ['id'],
          where: "branch_uid=? AND direction='PUSH' AND status!='SYNCED'",
          whereArgs: [session.branchUid],
          limit: 1,
        );
        if ((snapshot.changes == null && unsettled.isNotEmpty) ||
            legacy.isNotEmpty) {
          throw const ReplicaHold('snapshot_blocked_by_local_work');
        }
        final marker = await _beginApply(txn, stream, session);
        if (snapshot.changes == null) await snapshot.apply(txn, branch);
        if (!active()) throw StateError('Recovery paused');
        await txn.delete(
          'syn_queue',
          where: 'event_uid=?',
          whereArgs: [marker],
        );
        await txn.rawInsert(
          'INSERT INTO syn_replica_checkpoints '
          '(branch_id,record_uid,installation_uid,stream_key,filter_version,epoch,applied_seq,snapshot_uid,modified_at_ms) '
          'VALUES (?,lower(hex(randomblob(16))),?,?,?,?,?,?,?) ON CONFLICT(branch_id,installation_uid,stream_key,filter_version) '
          'DO UPDATE SET epoch=excluded.epoch,applied_seq=excluded.applied_seq,snapshot_uid=excluded.snapshot_uid,'
          'modified_at_ms=excluded.modified_at_ms,confirmed_ms=NULL',
          [
            ...keys,
            snapshot.epoch,
            snapshot.sequence,
            snapshot.uid,
            DateTime.now().millisecondsSinceEpoch,
          ],
        );
      });
      await confirm(snapshot.sequence);
      onDataApplied?.call();
      return active();
    }

    if ((stored?['snapshot_uid'] == null && adapter is SnapshotRecovery) ||
        (stored != null && stored['epoch'] != adapter.epoch))
      return recover();
    if (cursor > 0 && stored?['confirmed_ms'] == null) await confirm(cursor);
    if (active()) {
      late final ChangePage page;
      try {
        page = await adapter.pull(session, stream, cursor);
      } on BackendHttpError catch (error) {
        if (error.status == 410 && active()) return recover();
        rethrow;
      }
      if (!active()) return false;
      if (page.epoch != adapter.epoch ||
          page.stream != stream ||
          page.after != cursor ||
          page.changes.length > maxChanges ||
          (page.more && page.changes.isEmpty)) {
        throw const FormatException('Invalid replica page');
      }
      if (page.changes.isEmpty) {
        final scanned = adapter is HttpBusinessReplica
            ? adapter.lastScannedThrough
            : null;
        if (scanned != null && scanned > cursor && !page.more) {
          final now = DateTime.now().millisecondsSinceEpoch;
          await db.transaction((txn) async {
            if (cursor == 0 && stored == null) {
              await txn.rawInsert(
                'INSERT INTO syn_replica_checkpoints '
                '(branch_id, record_uid, installation_uid, stream_key, filter_version, epoch, applied_seq, modified_at_ms) '
                'VALUES (?,lower(hex(randomblob(16))),?,?,?,?,?,?)',
                [
                  branch,
                  adapter.installation,
                  stream,
                  adapter.filterVersion,
                  adapter.epoch,
                  scanned,
                  now,
                ],
              );
            } else {
              await txn.update(
                'syn_replica_checkpoints',
                {
                  'confirmed_ms': null,
                  'applied_seq': scanned,
                  'modified_at_ms': now,
                },
                where: '$where AND epoch=? AND applied_seq=?',
                whereArgs: [...keys, adapter.epoch, cursor],
              );
            }
          });
          cursor = scanned;
          if (active()) await confirm(cursor);
        }
        return pushed;
      }
      late final int next;
      try {
        next = await db.transaction((txn) async {
          var seq = cursor;
          final marker = await _beginApply(txn, stream, session);
          for (final change in page.changes) {
            if (change.sequence <= seq ||
                change.branchUid != session.branchUid ||
                change.tenantUid != session.tenantUid ||
                !pageDomains.contains(change.domain)) {
              throw const FormatException('Invalid scoped aggregate');
            }
            seq = change.sequence;
            if (change.aggregateUid.isEmpty ||
                change.aggregateUid.length > 128 ||
                change.baseRevision < 0 ||
                change.revision <= change.baseRevision) {
              throw const FormatException('Invalid aggregate revision');
            }
            const identityWhere =
                'branch_id=? AND entity_kind=? AND entity_uid=?';
            final identityArgs = [branch, change.domain, change.aggregateUid];
            final identity = (await txn.query(
              'syn_replica_identity',
              where: identityWhere,
              whereArgs: identityArgs,
            )).firstOrNull;
            final known = identity?['server_revision'] as int? ?? 0;
            if (change.revision <= known) {
              continue; // Already applied via another stream.
            }
            if (known != change.baseRevision) {
              throw const ReplicaHold('missing_predecessor');
            }
            final proposals = await txn.query(
              'syn_replica_commands',
              columns: ['record_uid'],
              where: "branch_id=? AND aggregate_kind=? AND aggregate_uid=? AND state!='APPLIED' AND deleted_at_ms IS NULL",
              whereArgs: identityArgs,
              limit: 1,
            );
            if (proposals.isNotEmpty) {
              throw const ReplicaHold('unresolved_proposal');
            }
            try {
              await adapter.apply(txn, branch, change);
            } on StateError {
              // Roll back this page and retry through the signed itemized
              // snapshot. A bad fact must not strand independent peer bills.
              if (adapter is SnapshotRecovery && active()) {
                throw const ReplicaHold('dependency_or_fact_conflict');
              }
              rethrow;
            }
            final modified = DateTime.now().millisecondsSinceEpoch;
            if (identity == null) {
              await txn.rawInsert(
                'INSERT INTO syn_replica_identity '
                '(branch_id,record_uid,entity_kind,entity_uid,server_revision,modified_at_ms) '
                'VALUES (?,lower(hex(randomblob(16))),?,?,?,?)',
                [...identityArgs, change.revision, modified],
              );
            } else {
              await txn.update(
                'syn_replica_identity',
                {
                  'server_revision': change.revision,
                  'modified_at_ms': modified,
                },
                where: identityWhere,
                whereArgs: identityArgs,
              );
            }
          }
          if (!active()) throw StateError('Replication paused');
          await txn.delete(
            'syn_queue',
            where: 'event_uid=?',
            whereArgs: [marker],
          );
          final values = {
            'confirmed_ms': null,
            'applied_seq': seq,
            'modified_at_ms': DateTime.now().millisecondsSinceEpoch,
          };
          if (cursor == 0 && stored == null) {
            await txn.rawInsert(
              'INSERT INTO syn_replica_checkpoints '
              '(branch_id, record_uid, installation_uid, stream_key, filter_version, epoch, applied_seq, modified_at_ms) '
              'VALUES (?,lower(hex(randomblob(16))),?,?,?,?,?,?)',
              [
                branch,
                adapter.installation,
                stream,
                adapter.filterVersion,
                adapter.epoch,
                seq,
                values['modified_at_ms'],
              ],
            );
          } else if (await txn.update(
                'syn_replica_checkpoints',
                values,
                where: '$where AND epoch=? AND applied_seq=?',
                whereArgs: [...keys, adapter.epoch, cursor],
              ) !=
              1) {
            throw StateError('Checkpoint changed during pull');
          }
          return seq;
        });
      } catch (error) {
        if (adapter is SnapshotRecovery &&
            (error is DatabaseException ||
                error is ReplicaHold ||
                error is TypeError || error is FormatException))
          return recover();
        rethrow;
      }
      cursor = next;
      if (!active()) return false;
      onDataApplied?.call();
      await confirm(cursor);
      return page.more || pushed;
    }
    return false;
  }
}
