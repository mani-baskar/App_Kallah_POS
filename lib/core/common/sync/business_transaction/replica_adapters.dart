part of 'business_transaction_engine.dart';

/// Validated `customer` domain adapter (`mst_parties` with `party_type='CUSTOMER'`).
/// All other business domains remain disabled until their adapters are approved.
abstract final class CustomerDomainAdapter {
  static Future<void> applyChange(
    Transaction txn,
    int branch,
    ReplicaChange change,
  ) async {
    if (change.aggregate.containsKey('canonical_graph')) {
      return ModuleDomainAdapter.apply(txn, branch, change);
    }
    await _upsertParty(
      txn,
      branch: branch,
      tenantUid: change.tenantUid,
      partyUid: change.aggregateUid,
      aggregate: change.aggregate,
    );
  }

  static Future<void> _upsertParty(
    Transaction txn, {
    required int branch,
    required String tenantUid,
    required String partyUid,
    required Map<String, Object?> aggregate,
  }) async {
    final scope = await txn.query(
      'org_branches',
      columns: ['branch_id'],
      where: 'branch_id=? AND tenant_uid=?',
      whereArgs: [branch, tenantUid],
    );
    if (scope.length != 1) throw StateError('Customer tenant/branch mismatch.');
    final name = aggregate['customer_name']?.toString().trim() ?? '';
    if (name.isEmpty) {
      throw const FormatException('Customer aggregate missing customer_name');
    }
    final status = aggregate['status']?.toString() ?? 'active';
    final deleted = aggregate['deleted'] == true || status == 'deleted';
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final addressPayload = <String, Object?>{
      if (aggregate['customer_code'] != null)
        'customer_code': aggregate['customer_code'],
      if (aggregate['contact_name'] != null)
        'contact_name': aggregate['contact_name'],
      if (aggregate['email'] != null) 'email': aggregate['email'],
      if (aggregate['address_line'] != null)
        'address_line': aggregate['address_line'],
    };
    final values = <String, Object?>{
      'tenant_uid': tenantUid,
      'branch_id': branch,
      'party_type': 'CUSTOMER',
      'party_name': name,
      'phone': aggregate['phone_e164']?.toString(),
      'tax_number': aggregate['gstin']?.toString(),
      'address_json': addressPayload.isEmpty
          ? null
          : jsonEncode(addressPayload),
      'is_active': !deleted && status == 'active' ? 1 : 0,
      'deleted_at_ms': deleted ? nowMs : null,
      'sync_status': 'SYNCED',
    };
    final existing = await txn.query(
      'mst_parties',
      columns: [
        'party_id',
        'branch_id',
        'tenant_uid',
        'party_type',
        'row_version',
      ],
      where: 'party_uid=?',
      whereArgs: [partyUid],
      limit: 1,
    );
    values['last_updated'] = nowMs;
    values['row_version'] = existing.isEmpty
        ? 1
        : (existing.single['row_version'] as int) + 1;
    if (existing.isEmpty) {
      await txn.insert('mst_parties', {'party_uid': partyUid, ...values});
    } else {
      if (existing.single['tenant_uid'] != tenantUid ||
          existing.single['branch_id'] != branch) {
        throw StateError('Customer party belongs to another branch');
      }
      if (!{'CUSTOMER', 'BOTH'}.contains(existing.single['party_type'])) {
        throw StateError(
          'Customer replica cannot reclassify an existing supplier.',
        );
      }
      if (existing.single['party_type'] == 'BOTH') {
        values['party_type'] = 'BOTH';
      }
      await txn.update(
        'mst_parties',
        values,
        where: 'party_id=? AND tenant_uid=? AND branch_id=?',
        whereArgs: [existing.single['party_id'], tenantUid, branch],
      );
    }
  }

  static String _canonicalSnapshot(Object? value) {
    if (value is Map) {
      final keys = value.keys.cast<String>().toList()..sort();
      return '{${keys.map((k) => '${jsonEncode(k)}:${_canonicalSnapshot(value[k])}').join(',')}}';
    }
    if (value is List) return '[${value.map(_canonicalSnapshot).join(',')}]';
    return jsonEncode(value);
  }

  static Future<void> applySnapshotChange(
    Transaction txn,
    int branch,
    ReplicaChange change,
  ) {
    if (change.domain.startsWith('regional_name_')) return RegionalNameService.applyChange(txn, branch, change);
    if (change.domain == 'customer') return applyChange(txn, branch, change);
    if (change.domain == 'branch_settings')
      return BranchSettingsDomainAdapter.applyChange(txn, branch, change);
    if (change.domain == 'work_items')
      return WorkItemsDomainAdapter.applyChange(txn, branch, change);
    if (SyncPolicy.inventoryDomains.contains(change.domain))
      return InventoryDomainAdapter.applyAggregate(
        txn,
        kind: change.domain,
        branch: branch,
        tenantUid: change.tenantUid,
        aggregateUid: change.aggregateUid,
        aggregate: change.aggregate,
      );
    return ModuleDomainAdapter.apply(txn, branch, change);
  }

  static Future<VerifiedSnapshot> verifySnapshot(
    Map<String, Object?> manifest,
    ActivationSession session,
    String stream,
    SignedEnvelopeVerifier verifier,
  ) async {
    final token = manifest['signed_manifest'];
    if (token is! String || token.isEmpty)
      throw const FormatException('Snapshot missing signed_manifest');
    final claims = verifier.verify(token, expectedPrefix: 'snap1');
    final raw = manifest['items'];
    if (raw is! List || raw.length > 10000)
      throw const FormatException('Invalid snapshot items');
    final items = raw.map((e) => Map<String, Object?>.from(e as Map)).toList();
    for (final key in [
      'snapshot_uid',
      'installation_uid',
      'tenant_uid',
      'branch_uid',
      'device_uid',
      'epoch',
      'stream',
      'filter_version',
      'sequence',
      'domains',
      'digest_sha256',
    ]) {
      if (_canonicalSnapshot(claims[key]) !=
          _canonicalSnapshot(manifest[key])) {
        throw const FormatException('Signed snapshot manifest mismatch');
      }
    }
    if (claims['tenant_uid'] != session.tenantUid ||
        claims['branch_uid'] != session.branchUid ||
        claims['device_uid'] != session.deviceUid ||
        claims['stream'] != stream ||
        claims['item_count'] != items.length ||
        claims['digest_sha256'] !=
            KallahCrypto.sha256Hex(utf8.encode(_canonicalSnapshot(items)))) {
      throw const FormatException('Snapshot content or subject mismatch');
    }
    final domains = (claims['domains'] as List).cast<String>().toSet();
    final seen = <String>{};
    final changes = <ReplicaChange>[];
    for (final item in items) {
      final kind = item['aggregate_kind'],
          uid = item['aggregate_uid'],
          revision = item['revision'],
          aggregate = item['aggregate'];
      if (kind is! String ||
          !domains.contains(kind) ||
          uid is! String ||
          uid.isEmpty ||
          uid.length > 128 ||
          revision is! int ||
          revision < 1 ||
          aggregate is! Map ||
          !seen.add('$kind:$uid')) {
        throw const FormatException('Invalid or duplicate snapshot aggregate');
      }
      changes.add((
        sequence: 0,
        domain: kind,
        aggregateUid: uid,
        baseRevision: 0,
        revision: revision,
        tenantUid: session.tenantUid!,
        branchUid: session.branchUid!,
        aggregate: Map<String, Object?>.from(aggregate),
      ));
    }
    return VerifiedSnapshot(
      uid: claims['snapshot_uid'] as String,
      installation: claims['installation_uid'] as String,
      tenant: claims['tenant_uid'] as String,
      branch: claims['branch_uid'] as String,
      epoch: claims['epoch'] as String,
      stream: claims['stream'] as String,
      filterVersion: claims['filter_version'] as int,
      sequence: claims['sequence'] as int,
      domains: domains,
      changes: changes,
      apply: (txn, branch) async {
        for (final change in changes) {
          await applySnapshotChange(txn, branch, change);
        }
      },
    );
  }
}

/// Validated `branch_settings` domain adapter (`app_settings` `BRANCH` scope).
abstract final class BranchSettingsDomainAdapter {
  static const allowedKeys = <String>{
    'admin.business.tax_defaults',
    'admin.business.financial_period',
    'admin.business.invoice_numbering',
    'admin.business.receipt_template',
    'admin.business.locale_defaults',
    'admin.security.session_policy',
    'inventory.stock_policy',
    'inventory.print_categories',
    'inventory.product_print_rules',
    'ext.feature_config',
  };

  static Future<void> applyChange(
    Transaction txn,
    int branch,
    ReplicaChange change,
  ) async {
    await applyAggregate(
      txn,
      branchUid: change.branchUid,
      deviceUid: '0',
      aggregate: change.aggregate,
    );
    final code = change.aggregate['setting_code']?.toString().trim() ?? '';
    if (code.isNotEmpty) {
      final canonicalUid = 'bset:${change.branchUid}:$code';
      if (canonicalUid != change.aggregateUid) {
        final now = DateTime.now().toUtc().millisecondsSinceEpoch;
        await txn.rawInsert(
          'INSERT INTO syn_replica_identity '
          '(branch_id,record_uid,entity_kind,entity_uid,server_revision,modified_at_ms) '
          "VALUES (?,lower(hex(randomblob(16))),'branch_settings',?,?,?) "
          'ON CONFLICT(branch_id,entity_kind,entity_uid) '
          'DO UPDATE SET server_revision=max(server_revision,excluded.server_revision), '
          'modified_at_ms=excluded.modified_at_ms',
          [branch, canonicalUid, change.revision, now],
        );
      }
    }
  }

  static Future<void> applyAggregate(
    Transaction txn, {
    required String branchUid,
    required String deviceUid,
    required Map<String, Object?> aggregate,
  }) async {
    final code = aggregate['setting_code']?.toString().trim() ?? '';
    final value = aggregate['value'];
    if (!allowedKeys.contains(code) || value is! Map) {
      throw const FormatException('Invalid branch_settings aggregate');
    }
    final markerUid =
        (await txn.rawQuery('SELECT lower(hex(randomblob(16))) AS uid'))
                .single['uid']
            as String;
    await txn.insert('syn_queue', {
      'event_uid': markerUid,
      'direction': 'PULL',
      'table_name': 'app_settings',
      'record_uid': branchUid,
      'changes_json': '{}',
      'device_uid': deviceUid,
      'branch_uid': branchUid,
      'created_at': DateTime.now().toUtc().millisecondsSinceEpoch,
      'status': 'APPLYING',
    });
    final existing = await txn.query(
      'app_settings',
      columns: ['setting_id'],
      where: 'scope_type=? AND scope_uid=? AND setting_key=?',
      whereArgs: ['BRANCH', branchUid, code],
      limit: 1,
    );
    final payload = <String, Object?>{
      'value_json': jsonEncode(value),
      'sync_status': 'SYNCED',
      'deleted_at_ms': aggregate['deleted'] == true
          ? DateTime.now().toUtc().millisecondsSinceEpoch
          : null,
    };
    if (existing.isEmpty) {
      await txn.insert('app_settings', {
        ...payload,
        'setting_uid': 'system:branch:$branchUid:$code',
        'scope_type': 'BRANCH',
        'scope_uid': branchUid,
        'setting_key': code,
      });
    } else {
      await txn.update(
        'app_settings',
        payload,
        where: 'setting_id=?',
        whereArgs: [existing.single['setting_id']],
      );
    }
    await txn.delete('syn_queue', where: 'event_uid=?', whereArgs: [markerUid]);
  }
}

/// Validated `work_items` domain adapter (`ops_work_items`).
abstract final class WorkItemsDomainAdapter {
  static Future<void> applyChange(
    Transaction txn,
    int branch,
    ReplicaChange change,
  ) => applyAggregate(
    txn,
    branch: branch,
    recordUid: change.aggregateUid,
    aggregate: change.aggregate,
  );

  static Future<void> applyAggregate(
    Transaction txn, {
    required int branch,
    required String recordUid,
    required Map<String, Object?> aggregate,
  }) async {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final sourceKind = aggregate['source_kind']?.toString().trim() ?? '';
    final sourceUid = aggregate['source_uid']?.toString().trim() ?? '';
    final actionCode = aggregate['action_code']?.toString().trim() ?? '';
    final state = aggregate['state']?.toString().trim() ?? 'PENDING_REVIEW';
    final requestedBy =
        aggregate['requested_by']?.toString().trim() ?? 'system';
    final requestKey =
        aggregate['request_key']?.toString().trim() ?? 'wi:$recordUid';
    if (sourceKind.isEmpty || sourceUid.isEmpty || actionCode.isEmpty) {
      throw const FormatException('Invalid work_items aggregate');
    }
    final existing = await txn.query(
      'ops_work_items',
      columns: ['record_uid', 'record_version'],
      where: 'branch_id=? AND record_uid=?',
      whereArgs: [branch, recordUid],
      limit: 1,
    );
    if (existing.isEmpty) {
      await txn.insert('ops_work_items', {
        'branch_id': branch,
        'record_uid': recordUid,
        'source_kind': sourceKind,
        'source_uid': sourceUid,
        'action_code': actionCode,
        'state': state,
        'requested_by': requestedBy,
        'assignee_uid': aggregate['assignee_uid']?.toString(),
        'decided_by': aggregate['decided_by']?.toString(),
        'reason': aggregate['reason']?.toString(),
        'request_key': requestKey,
        'record_version': 1,
        'modified_at_ms': nowMs,
        'deleted_at_ms': aggregate['deleted'] == true ? nowMs : null,
      });
    } else {
      await txn.update(
        'ops_work_items',
        {
          'state': state,
          'assignee_uid': aggregate['assignee_uid']?.toString(),
          'decided_by': aggregate['decided_by']?.toString(),
          'reason': aggregate['reason']?.toString(),
          'record_version':
              ((existing.single['record_version'] as int?) ?? 1) + 1,
          'modified_at_ms': nowMs,
          'deleted_at_ms': aggregate['deleted'] == true ? nowMs : null,
        },
        where: 'branch_id=? AND record_uid=?',
        whereArgs: [branch, recordUid],
      );
    }
  }
}

/// Domain-owned local writer for a `customer` upsert/archive command.
class CustomerUpsertCommand implements LocalBusinessCommand {
  CustomerUpsertCommand({
    required this.operation,
    required this.aggregate,
    required this.installation,
    required this.actor,
    required this.policyRevision,
    required this.tenantUid,
    required this.deviceId,
    required this.baseRevision,
    required this.customerCode,
    required this.customerName,
    this.contactName,
    this.phoneE164,
    this.email,
    this.addressLine,
    this.gstin,
    this.status = 'active',
    this.archive = false,
  }) : canonicalBody = _buildCanonicalBody(
         archive: archive,
         customerCode: customerCode,
         customerName: customerName,
         contactName: contactName,
         phoneE164: phoneE164,
         email: email,
         addressLine: addressLine,
         gstin: gstin,
         status: status,
       );

  @override
  final String operation;
  @override
  String get domain => 'customer';
  @override
  final String aggregate;
  @override
  final String installation;
  @override
  final String actor;
  @override
  final String policyRevision;
  @override
  String get function => 'customer.manage';
  @override
  final String canonicalBody;
  @override
  String get sha256 => KallahCrypto.sha256Hex(utf8.encode(canonicalBody));
  @override
  final int baseRevision;

  final String tenantUid;
  final int deviceId;
  final String customerCode;
  final String customerName;
  final String? contactName;
  final String? phoneE164;
  final String? email;
  final String? addressLine;
  final String? gstin;
  final String status;
  final bool archive;

  static String _buildCanonicalBody({
    required bool archive,
    required String customerCode,
    required String customerName,
    String? contactName,
    String? phoneE164,
    String? email,
    String? addressLine,
    String? gstin,
    required String status,
  }) {
    if (archive) return jsonEncode({'action': 'archive'});
    return jsonEncode({
      'action': 'upsert',
      'fields': {
        'address_line': addressLine,
        'contact_name': contactName,
        'customer_code': customerCode,
        'customer_name': customerName,
        'email': email,
        'gstin': gstin,
        'phone_e164': phoneE164,
        'status': status,
      },
    });
  }

  @override
  Future<void> requirePermission(Transaction txn, int branch) async {
    final rows = await txn.query(
      'app_features',
      columns: ['enabled'],
      where: 'branch_id=? AND feature_key=?',
      whereArgs: [branch, function],
      limit: 1,
    );
    if (rows.isEmpty || rows.single['enabled'] != 1) {
      throw StateError(
        'Feature $function is not enabled in local branch policy',
      );
    }
  }

  @override
  Future<void> writeAggregateAndAudit(Transaction txn, int branch) async {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await CustomerDomainAdapter._upsertParty(
      txn,
      branch: branch,
      tenantUid: tenantUid,
      partyUid: aggregate,
      aggregate: {
        'customer_code': customerCode,
        'customer_name': customerName,
        'contact_name': contactName,
        'phone_e164': phoneE164,
        'email': email,
        'address_line': addressLine,
        'gstin': gstin,
        'status': archive ? 'deleted' : status,
        'deleted': archive,
      },
    );
    await txn.insert('sys_audit_events', {
      'audit_uid': 'cmd:$operation',
      'branch_id': branch,
      'actor_user_id': int.tryParse(actor),
      'device_id': deviceId,
      'entity_type': 'customer',
      'entity_uid': aggregate,
      'action': archive ? 'ARCHIVE' : 'UPSERT',
      'event_at_ms': nowMs,
      'details_json': jsonEncode({'operation_uid': operation}),
      'sync_status': 'SYNCED',
    });
  }
}

/// Validated Business Sync v2 inbound/snapshot adapters for all 8 Inventory & Stock
/// aggregate domains (`inv_unit`, `inv_category`, `inv_product`, `inv_branch_item`,
/// `inv_stock_movement`, `inv_unit_conversion`, `inv_stock_reservation`, `inv_stock_cost`).
abstract final class InventoryDomainAdapter {
  static int _asInt(Object? v, [int fallback = 0]) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v.trim()) ?? fallback;
    return fallback;
  }

  static Future<int?> _resolveUnitId(
    Transaction txn, {
    String? unitUid,
    String? unitCode,
  }) async {
    if (unitUid != null && unitUid.isNotEmpty) {
      final byUid = await txn.query(
        'mst_units',
        columns: ['unit_id'],
        where: 'unit_uid=?',
        whereArgs: [unitUid],
        limit: 1,
      );
      if (byUid.isNotEmpty) return byUid.single['unit_id'] as int;
    }
    if (unitCode != null && unitCode.isNotEmpty) {
      final byCode = await txn.query(
        'mst_units',
        columns: ['unit_id'],
        where: 'unit_code=?',
        whereArgs: [unitCode],
        limit: 1,
      );
      if (byCode.isNotEmpty) return byCode.single['unit_id'] as int;
    }
    return null;
  }

  static Future<String?> _resolveLocalUnitUid(
    Transaction txn, {
    String? unitUid,
    String? unitCode,
  }) async {
    if (unitUid != null && unitUid.isNotEmpty) {
      final byUid = await txn.query(
        'mst_units',
        columns: ['unit_uid'],
        where: 'unit_uid=?',
        whereArgs: [unitUid],
        limit: 1,
      );
      if (byUid.isNotEmpty) return byUid.single['unit_uid'] as String;
    }
    if (unitCode != null && unitCode.isNotEmpty) {
      final byCode = await txn.query(
        'mst_units',
        columns: ['unit_uid'],
        where: 'unit_code=?',
        whereArgs: [unitCode],
        limit: 1,
      );
      if (byCode.isNotEmpty) return byCode.single['unit_uid'] as String;
    }
    return null;
  }

  static Future<int?> _resolveCategoryId(
    Transaction txn, {
    required String tenantUid,
    String? categoryUid,
    String? categoryCode,
  }) async {
    if (categoryUid != null && categoryUid.isNotEmpty) {
      final byUid = await txn.query(
        'mst_categories',
        columns: ['category_id'],
        where: 'category_uid=? AND tenant_uid=?',
        whereArgs: [categoryUid, tenantUid],
        limit: 1,
      );
      if (byUid.isNotEmpty) return byUid.single['category_id'] as int;
    }
    if (categoryCode != null && categoryCode.isNotEmpty) {
      final byCode = await txn.query(
        'mst_categories',
        columns: ['category_id'],
        where: 'tenant_uid=? AND category_code=?',
        whereArgs: [tenantUid, categoryCode],
        limit: 1,
      );
      if (byCode.isNotEmpty) return byCode.single['category_id'] as int;
    }
    return null;
  }

  static Future<Map<String, Object?>?> _resolveLocalItem(
    Transaction txn, {
    required String tenantUid,
    String? itemUid,
    String? itemCode,
  }) async {
    if (itemUid != null && itemUid.isNotEmpty) {
      final byUid = await txn.query(
        'mst_items',
        columns: ['item_id', 'item_uid'],
        where: 'item_uid=? AND tenant_uid=?',
        whereArgs: [itemUid, tenantUid],
        limit: 1,
      );
      if (byUid.isNotEmpty) return byUid.single;
    }
    if (itemCode != null && itemCode.isNotEmpty) {
      final byCode = await txn.query(
        'mst_items',
        columns: ['item_id', 'item_uid'],
        where: 'tenant_uid=? AND item_code=?',
        whereArgs: [tenantUid, itemCode],
        limit: 1,
      );
      if (byCode.isNotEmpty) return byCode.single;
    }
    return null;
  }

  static Future<void> applyAggregate(
    Transaction txn, {
    required String kind,
    required int branch,
    required String tenantUid,
    required String aggregateUid,
    required Map<String, Object?> aggregate,
  }) async {
    switch (kind) {
      case 'inv_unit':
        await _upsertUnit(txn, unitUid: aggregateUid, aggregate: aggregate);
      case 'inv_category':
        await _upsertCategory(
          txn,
          tenantUid: tenantUid,
          categoryUid: aggregateUid,
          aggregate: aggregate,
        );
      case 'inv_product':
        await _upsertProduct(
          txn,
          tenantUid: tenantUid,
          itemUid: aggregateUid,
          aggregate: aggregate,
        );
      case 'inv_branch_item':
        await _upsertBranchItem(
          txn,
          branch: branch,
          tenantUid: tenantUid,
          branchItemUid: aggregateUid,
          aggregate: aggregate,
        );
      case 'inv_stock_movement':
        await _insertStockMovement(
          txn,
          branch: branch,
          tenantUid: tenantUid,
          movementUid: aggregateUid,
          aggregate: aggregate,
        );
      case 'inv_unit_conversion':
        await _upsertUnitConversion(
          txn,
          branch: branch,
          tenantUid: tenantUid,
          recordUid: aggregateUid,
          aggregate: aggregate,
        );
      case 'inv_stock_reservation':
        await _upsertStockReservation(
          txn,
          branch: branch,
          tenantUid: tenantUid,
          recordUid: aggregateUid,
          aggregate: aggregate,
        );
      case 'inv_stock_cost':
        await _insertStockCost(
          txn,
          branch: branch,
          tenantUid: tenantUid,
          recordUid: aggregateUid,
          aggregate: aggregate,
        );
      default:
        throw FormatException('Unsupported inventory aggregate kind: $kind');
    }
  }

  static Future<void> applyUnit(
    Transaction txn,
    int branch,
    ReplicaChange change,
  ) => _upsertUnit(
    txn,
    unitUid: change.aggregateUid,
    aggregate: change.aggregate,
  );

  static Future<void> applyCategory(
    Transaction txn,
    int branch,
    ReplicaChange change,
  ) => _upsertCategory(
    txn,
    tenantUid: change.tenantUid,
    categoryUid: change.aggregateUid,
    aggregate: change.aggregate,
  );

  static Future<void> applyProduct(
    Transaction txn,
    int branch,
    ReplicaChange change,
  ) => _upsertProduct(
    txn,
    tenantUid: change.tenantUid,
    itemUid: change.aggregateUid,
    aggregate: change.aggregate,
  );

  static Future<void> applyBranchItem(
    Transaction txn,
    int branch,
    ReplicaChange change,
  ) => _upsertBranchItem(
    txn,
    branch: branch,
    tenantUid: change.tenantUid,
    branchItemUid: change.aggregateUid,
    aggregate: change.aggregate,
  );

  static Future<void> applyStockMovement(
    Transaction txn,
    int branch,
    ReplicaChange change,
  ) => _insertStockMovement(
    txn,
    branch: branch,
    tenantUid: change.tenantUid,
    movementUid: change.aggregateUid,
    aggregate: change.aggregate,
  );

  static Future<void> applyUnitConversion(
    Transaction txn,
    int branch,
    ReplicaChange change,
  ) => _upsertUnitConversion(
    txn,
    branch: branch,
    tenantUid: change.tenantUid,
    recordUid: change.aggregateUid,
    aggregate: change.aggregate,
  );

  static Future<void> applyStockReservation(
    Transaction txn,
    int branch,
    ReplicaChange change,
  ) => _upsertStockReservation(
    txn,
    branch: branch,
    tenantUid: change.tenantUid,
    recordUid: change.aggregateUid,
    aggregate: change.aggregate,
  );

  static Future<void> applyStockCost(
    Transaction txn,
    int branch,
    ReplicaChange change,
  ) => _insertStockCost(
    txn,
    branch: branch,
    tenantUid: change.tenantUid,
    recordUid: change.aggregateUid,
    aggregate: change.aggregate,
  );

  static Future<void> _upsertUnit(
    Transaction txn, {
    required String unitUid,
    required Map<String, Object?> aggregate,
  }) async {
    final code = aggregate['unit_code']?.toString().trim() ?? '';
    final name = aggregate['unit_name']?.toString().trim() ?? '';
    final precision = _asInt(aggregate['decimal_precision'], 3).clamp(0, 3);
    final deleted = aggregate['deleted'] == true;
    final isActive = deleted
        ? 0
        : (_asInt(aggregate['is_active'], 1) == 0 ? 0 : 1);
    if (code.isEmpty || name.isEmpty) {
      throw const FormatException('Invalid inv_unit aggregate');
    }
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final existing = await txn.query(
      'mst_units',
      columns: ['unit_id'],
      where: 'unit_uid=? OR unit_code=?',
      whereArgs: [unitUid, code],
      limit: 1,
    );
    final values = <String, Object?>{
      'unit_code': code,
      'unit_name': name,
      'decimal_precision': precision,
      'is_active': isActive,
      'deleted_at_ms': deleted ? nowMs : null,
      'sync_status': 'SYNCED',
    };
    if (existing.isEmpty) {
      await txn.insert('mst_units', {'unit_uid': unitUid, ...values});
    } else {
      await txn.update(
        'mst_units',
        values,
        where: 'unit_id=?',
        whereArgs: [existing.single['unit_id']],
      );
    }
  }

  static Future<void> _upsertCategory(
    Transaction txn, {
    required String tenantUid,
    required String categoryUid,
    required Map<String, Object?> aggregate,
  }) async {
    final code = aggregate['category_code']?.toString().trim() ?? '';
    final name = aggregate['name']?.toString().trim() ?? '';
    final sortOrder = _asInt(aggregate['sort_order'], 0);
    final deleted = aggregate['deleted'] == true;
    final isActive = deleted
        ? 0
        : (_asInt(aggregate['is_active'], 1) == 0 ? 0 : 1);
    if (code.isEmpty || name.isEmpty) {
      throw const FormatException('Invalid inv_category aggregate');
    }
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final existing = await txn.query(
      'mst_categories',
      columns: ['category_id'],
      where: 'category_uid=? OR (tenant_uid=? AND category_code=?)',
      whereArgs: [categoryUid, tenantUid, code],
      limit: 1,
    );
    final selfId = existing.isEmpty
        ? null
        : existing.single['category_id'] as int;
    int? parentId = await _resolveCategoryId(
      txn,
      tenantUid: tenantUid,
      categoryUid: aggregate['parent_category_uid']?.toString().trim(),
      categoryCode: aggregate['parent_category_code']?.toString().trim(),
    );
    if (selfId != null && parentId == selfId) {
      parentId = null;
    }
    final values = <String, Object?>{
      'tenant_uid': tenantUid,
      'category_code': code,
      'name': name,
      'parent_category_id': parentId,
      'sort_order': sortOrder < 0 ? 0 : sortOrder,
      'is_active': isActive,
      'deleted_at_ms': deleted ? nowMs : null,
      'sync_status': 'SYNCED',
    };
    if (existing.isEmpty) {
      await txn.insert('mst_categories', {
        'category_uid': categoryUid,
        ...values,
      });
    } else {
      await txn.update(
        'mst_categories',
        values,
        where: 'category_id=?',
        whereArgs: [selfId],
      );
    }
  }

  static Future<void> _upsertProduct(
    Transaction txn, {
    required String tenantUid,
    required String itemUid,
    required Map<String, Object?> aggregate,
  }) async {
    final code = aggregate['item_code']?.toString().trim() ?? '';
    final name = aggregate['item_name']?.toString().trim() ?? '';
    final rawType = (aggregate['item_type']?.toString().trim() ?? 'PRODUCT')
        .toUpperCase();
    final itemType = rawType == 'SERVICE' ? 'SERVICE' : 'PRODUCT';
    final deleted = aggregate['deleted'] == true;
    final isActive = deleted
        ? 0
        : (_asInt(aggregate['is_active'], 1) == 0 ? 0 : 1);
    if (code.isEmpty || name.isEmpty) {
      throw const FormatException('Invalid inv_product aggregate');
    }
    final unitId = await _resolveUnitId(
      txn,
      unitUid: aggregate['unit_uid']?.toString().trim(),
      unitCode: aggregate['unit_code']?.toString().trim(),
    );
    if (unitId == null) {
      throw const ReplicaHold('missing_unit_parent');
    }
    final catCode = aggregate['category_code']?.toString().trim();
    final catUid = aggregate['category_uid']?.toString().trim();
    final categoryId =
        (catCode == 'UNCATEGORIZED' && (catUid == null || catUid.isEmpty))
        ? null
        : await _resolveCategoryId(
            txn,
            tenantUid: tenantUid,
            categoryUid: catUid,
            categoryCode: catCode,
          );
    final barcodeRaw = aggregate['barcode']?.toString().trim();
    final descriptionRaw = aggregate['description']?.toString().trim();
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final existing = await txn.query(
      'mst_items',
      columns: ['item_id'],
      where: 'item_uid=? OR (tenant_uid=? AND item_code=?)',
      whereArgs: [itemUid, tenantUid, code],
      limit: 1,
    );
    final values = <String, Object?>{
      'tenant_uid': tenantUid,
      'item_code': code,
      'item_type': itemType,
      'item_name': name,
      'category_id': categoryId,
      'unit_id': unitId,
      'barcode': (barcodeRaw == null || barcodeRaw.isEmpty) ? null : barcodeRaw,
      'description': (descriptionRaw == null || descriptionRaw.isEmpty)
          ? null
          : descriptionRaw,
      'is_active': isActive,
      'deleted_at_ms': deleted ? nowMs : null,
      'sync_status': 'SYNCED',
    };
    if (existing.isEmpty) {
      await txn.insert('mst_items', {'item_uid': itemUid, ...values});
    } else {
      await txn.update(
        'mst_items',
        values,
        where: 'item_id=?',
        whereArgs: [existing.single['item_id']],
      );
    }
  }

  static Future<void> _upsertBranchItem(
    Transaction txn, {
    required int branch,
    required String tenantUid,
    required String branchItemUid,
    required Map<String, Object?> aggregate,
  }) async {
    final item = await _resolveLocalItem(
      txn,
      tenantUid: tenantUid,
      itemUid: aggregate['item_uid']?.toString().trim(),
      itemCode: aggregate['item_code']?.toString().trim(),
    );
    if (item == null) {
      throw const ReplicaHold('missing_product_parent');
    }
    final itemId = item['item_id'] as int;
    final sell = _asInt(aggregate['selling_price_paise'], 0);
    final cost = _asInt(aggregate['cost_price_paise'], 0);
    final reorder = _asInt(aggregate['reorder_level_milli'], 0);
    final deleted = aggregate['deleted'] == true;
    final isAvail = deleted
        ? 0
        : (_asInt(aggregate['is_available'], 1) == 0 ? 0 : 1);
    if (sell < 0 || cost < 0 || reorder < 0) {
      throw const FormatException('Invalid inv_branch_item amounts');
    }
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final existing = await txn.query(
      'mst_branch_items',
      columns: ['branch_item_id'],
      where: 'branch_item_uid=? OR (branch_id=? AND item_id=?)',
      whereArgs: [branchItemUid, branch, itemId],
      limit: 1,
    );
    final values = <String, Object?>{
      'branch_id': branch,
      'item_id': itemId,
      'selling_price_paise': sell,
      'cost_price_paise': cost,
      'reorder_level_milli': reorder,
      'is_available': isAvail,
      'deleted_at_ms': deleted ? nowMs : null,
      'sync_status': 'SYNCED',
    };
    if (existing.isEmpty) {
      await txn.insert('mst_branch_items', {
        'branch_item_uid': branchItemUid,
        ...values,
      });
    } else {
      await txn.update(
        'mst_branch_items',
        values,
        where: 'branch_item_id=?',
        whereArgs: [existing.single['branch_item_id']],
      );
    }
  }

  static Future<void> _insertStockMovement(
    Transaction txn, {
    required int branch,
    required String tenantUid,
    required String movementUid,
    required Map<String, Object?> aggregate,
  }) async {
    final existing = await txn.query(
      'inv_stock_movements',
      columns: ['movement_id'],
      where: 'movement_uid=?',
      whereArgs: [movementUid],
      limit: 1,
    );
    if (existing.isNotEmpty) return; // Ledger rows are immutable & idempotent.

    final item = await _resolveLocalItem(
      txn,
      tenantUid: tenantUid,
      itemUid: aggregate['item_uid']?.toString().trim(),
      itemCode: aggregate['item_code']?.toString().trim(),
    );
    if (item == null) {
      throw const ReplicaHold('missing_product_parent');
    }
    final itemId = item['item_id'] as int;
    final bi = await txn.query(
      'mst_branch_items',
      columns: ['branch_item_id'],
      where: 'branch_id=? AND item_id=?',
      whereArgs: [branch, itemId],
      limit: 1,
    );
    if (bi.isEmpty) {
      throw const ReplicaHold('missing_branch_item_parent');
    }
    final delta = _asInt(aggregate['qty_delta_milli'], 0);
    if (delta == 0) {
      throw const FormatException('Invalid inv_stock_movement zero delta');
    }
    final rawReason = (aggregate['reason']?.toString().trim() ?? 'ADJUSTMENT')
        .toUpperCase();
    final sourceLineUid = aggregate['source_line_uid']?.toString().trim();
    var localReason = rawReason;
    int? saleLineId;
    int? purchaseLineId;
    int? returnLineId;
    var notes = aggregate['notes']?.toString().trim();

    if (rawReason == 'SALE' &&
        sourceLineUid != null &&
        sourceLineUid.isNotEmpty) {
      final rows = await txn.query(
        'pos_sale_lines',
        columns: ['sale_line_id'],
        where: 'sale_line_uid=?',
        whereArgs: [sourceLineUid],
        limit: 1,
      );
      if (rows.isNotEmpty) saleLineId = rows.single['sale_line_id'] as int;
    } else if (rawReason == 'PURCHASE' &&
        sourceLineUid != null &&
        sourceLineUid.isNotEmpty) {
      final rows = await txn.query(
        'pos_purchase_lines',
        columns: ['purchase_line_id'],
        where: 'purchase_line_uid=?',
        whereArgs: [sourceLineUid],
        limit: 1,
      );
      if (rows.isNotEmpty)
        purchaseLineId = rows.single['purchase_line_id'] as int;
    } else if ((rawReason == 'SALE_RETURN' || rawReason == 'PURCHASE_RETURN') &&
        sourceLineUid != null &&
        sourceLineUid.isNotEmpty) {
      final rows = await txn.query(
        'pos_return_lines',
        columns: ['return_line_id'],
        where: 'return_line_uid=?',
        whereArgs: [sourceLineUid],
        limit: 1,
      );
      if (rows.isNotEmpty) returnLineId = rows.single['return_line_id'] as int;
    }

    // Preserve SQLite inv_stock_movements CHECK constraint cleanly when
    // transfer or remote source document lines are not yet present locally.
    final needsAdjustmentFallback =
        (rawReason == 'SALE' && saleLineId == null) ||
        (rawReason == 'PURCHASE' && purchaseLineId == null) ||
        ((rawReason == 'SALE_RETURN' || rawReason == 'PURCHASE_RETURN') &&
            returnLineId == null) ||
        (rawReason == 'OPENING' && delta <= 0) ||
        !const {
          'SALE',
          'PURCHASE',
          'SALE_RETURN',
          'PURCHASE_RETURN',
          'ADJUSTMENT',
          'OPENING',
        }.contains(rawReason);

    if (needsAdjustmentFallback) {
      localReason = 'ADJUSTMENT';
      final tag = '[$rawReason]';
      if (notes == null || notes.isEmpty) {
        notes = tag;
      } else if (!notes.startsWith(tag)) {
        notes = '$tag $notes';
      }
    }

    final movedAt = _asInt(
      aggregate['movement_at_ms'],
      DateTime.now().toUtc().millisecondsSinceEpoch,
    );
    await txn.insert('inv_stock_movements', {
      'movement_uid': movementUid,
      'branch_id': branch,
      'item_id': itemId,
      'sale_line_id': saleLineId,
      'purchase_line_id': purchaseLineId,
      'return_line_id': returnLineId,
      'reason': localReason,
      'qty_delta_milli': delta,
      'movement_at_ms': movedAt,
      'notes': notes,
      'sync_status': 'SYNCED',
    });
  }

  static Future<void> _upsertUnitConversion(
    Transaction txn, {
    required int branch,
    required String tenantUid,
    required String recordUid,
    required Map<String, Object?> aggregate,
  }) async {
    final item = await _resolveLocalItem(
      txn,
      tenantUid: tenantUid,
      itemUid: aggregate['item_uid']?.toString().trim(),
      itemCode: aggregate['item_code']?.toString().trim(),
    );
    final fromUid = await _resolveLocalUnitUid(
      txn,
      unitUid: aggregate['from_unit_uid']?.toString().trim(),
      unitCode: aggregate['from_unit_code']?.toString().trim(),
    );
    final toUid = await _resolveLocalUnitUid(
      txn,
      unitUid: aggregate['to_unit_uid']?.toString().trim(),
      unitCode: aggregate['to_unit_code']?.toString().trim(),
    );
    if (item == null || fromUid == null || toUid == null) {
      throw const ReplicaHold('missing_conversion_parent');
    }
    final numVal = _asInt(aggregate['numerator'], 0);
    final denVal = _asInt(aggregate['denominator'], 0);
    final effMs = _asInt(
      aggregate['effective_ms'],
      DateTime.now().toUtc().millisecondsSinceEpoch,
    );
    if (fromUid == toUid || numVal <= 0 || denVal <= 0) {
      throw const FormatException('Invalid inv_unit_conversion aggregate');
    }
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final deleted = aggregate['deleted'] == true;
    final existing = await txn.query(
      'mst_unit_conversions',
      columns: ['record_uid', 'record_version'],
      where: 'branch_id=? AND record_uid=?',
      whereArgs: [branch, recordUid],
      limit: 1,
    );
    if (existing.isEmpty) {
      await txn.insert('mst_unit_conversions', {
        'branch_id': branch,
        'record_uid': recordUid,
        'item_uid': item['item_uid'],
        'from_unit_uid': fromUid,
        'to_unit_uid': toUid,
        'numerator': numVal,
        'denominator': denVal,
        'effective_ms': effMs,
        'record_version': 1,
        'modified_at_ms': nowMs,
        'deleted_at_ms': deleted ? nowMs : null,
      });
    } else {
      await txn.update(
        'mst_unit_conversions',
        {
          'numerator': numVal,
          'denominator': denVal,
          'effective_ms': effMs,
          'record_version':
              ((existing.single['record_version'] as int?) ?? 1) + 1,
          'modified_at_ms': nowMs,
          'deleted_at_ms': deleted ? nowMs : null,
        },
        where: 'branch_id=? AND record_uid=?',
        whereArgs: [branch, recordUid],
      );
    }
  }

  static Future<void> _upsertStockReservation(
    Transaction txn, {
    required int branch,
    required String tenantUid,
    required String recordUid,
    required Map<String, Object?> aggregate,
  }) async {
    final item = await _resolveLocalItem(
      txn,
      tenantUid: tenantUid,
      itemUid: aggregate['item_uid']?.toString().trim(),
      itemCode: aggregate['item_code']?.toString().trim(),
    );
    if (item == null) {
      throw const ReplicaHold('missing_product_parent');
    }
    final srcLine = aggregate['source_line_uid']?.toString().trim() ?? '';
    final bucket = (aggregate['bucket']?.toString().trim() ?? 'ORDER_HOLD')
        .toUpperCase();
    final qty = _asInt(aggregate['qty_milli'], 0);
    final state = (aggregate['state']?.toString().trim() ?? 'ACTIVE')
        .toUpperCase();
    final expiresRaw = aggregate['expires_ms'];
    final expiresMs = expiresRaw == null ? null : _asInt(expiresRaw, 0);
    if (srcLine.isEmpty || bucket.isEmpty || qty <= 0) {
      throw const FormatException('Invalid inv_stock_reservation aggregate');
    }
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final deleted = aggregate['deleted'] == true;
    final existing = await txn.query(
      'inv_stock_reservations',
      columns: ['record_uid', 'record_version'],
      where:
          'branch_id=? AND (record_uid=? OR (source_line_uid=? AND bucket=?))',
      whereArgs: [branch, recordUid, srcLine, bucket],
      limit: 1,
    );
    if (existing.isEmpty) {
      await txn.insert('inv_stock_reservations', {
        'branch_id': branch,
        'record_uid': recordUid,
        'item_uid': item['item_uid'],
        'source_line_uid': srcLine,
        'bucket': bucket,
        'qty_milli': qty,
        'state': state,
        'expires_ms': expiresMs,
        'record_version': 1,
        'modified_at_ms': nowMs,
        'deleted_at_ms': deleted ? nowMs : null,
      });
    } else {
      await txn.update(
        'inv_stock_reservations',
        {
          'qty_milli': qty,
          'state': state,
          'expires_ms': expiresMs,
          'record_version':
              ((existing.single['record_version'] as int?) ?? 1) + 1,
          'modified_at_ms': nowMs,
          'deleted_at_ms': deleted ? nowMs : null,
        },
        where: 'branch_id=? AND record_uid=?',
        whereArgs: [branch, existing.single['record_uid']],
      );
    }
  }

  static Future<void> _insertStockCost(
    Transaction txn, {
    required int branch,
    required String tenantUid,
    required String recordUid,
    required Map<String, Object?> aggregate,
  }) async {
    final existing = await txn.query(
      'inv_stock_cost_entries',
      columns: ['record_uid'],
      where: 'branch_id=? AND record_uid=?',
      whereArgs: [branch, recordUid],
      limit: 1,
    );
    if (existing.isNotEmpty) return;

    final item = await _resolveLocalItem(
      txn,
      tenantUid: tenantUid,
      itemUid: aggregate['item_uid']?.toString().trim(),
      itemCode: aggregate['item_code']?.toString().trim(),
    );
    final mvUid = aggregate['movement_uid']?.toString().trim() ?? '';
    final layerRef = aggregate['layer_ref']?.toString().trim() ?? '';
    final qty = _asInt(aggregate['qty_delta_milli'], 0);
    final valPaise = _asInt(aggregate['value_delta_paise'], 0);
    final eventMs = _asInt(
      aggregate['event_ms'],
      DateTime.now().toUtc().millisecondsSinceEpoch,
    );
    if (item == null || mvUid.isEmpty || layerRef.isEmpty || qty == 0) {
      throw const ReplicaHold('missing_cost_parent');
    }
    final mv = await txn.query(
      'inv_stock_movements',
      columns: ['movement_id'],
      where: 'branch_id=? AND movement_uid=?',
      whereArgs: [branch, mvUid],
      limit: 1,
    );
    if (mv.isEmpty) {
      throw const ReplicaHold('missing_movement_parent');
    }
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await txn.insert('inv_stock_cost_entries', {
      'branch_id': branch,
      'record_uid': recordUid,
      'movement_uid': mvUid,
      'layer_ref': layerRef,
      'item_uid': item['item_uid'],
      'qty_delta_milli': qty,
      'value_delta_paise': valPaise,
      'event_ms': eventMs,
      'record_version': 1,
      'modified_at_ms': nowMs,
      'deleted_at_ms': aggregate['deleted'] == true ? nowMs : null,
    });
  }
}

/// Generic composable `LocalBusinessCommand` for Inventory & Stock v2 writes
/// (`inv_*`, `work_items`, `branch_settings`), ensuring canonical SHA-256
/// command bodies, local SQLite transaction atomicity, and audit logging.
class InventoryBusinessCommand implements LocalBusinessCommand {
  InventoryBusinessCommand({
    required this.operation,
    required this.domain,
    required this.aggregate,
    required this.installation,
    required this.actor,
    required this.policyRevision,
    required this.function,
    required this.baseRevision,
    required String canonicalBody,
    required Future<void> Function(Transaction txn, int branch)
    onCheckPermission,
    required Future<void> Function(Transaction txn, int branch) onWrite,
    Future<List<Map<String, Object?>>> Function(Transaction txn, int branch)?
    onCapture,
  }) : _intentBody = canonicalBody,
       _canonicalBody = canonicalBody,
       _onCapture = onCapture,
       _onCheckPermission = onCheckPermission,
       _onWrite = onWrite;

  @override
  final String operation;
  @override
  final String domain;
  @override
  final String aggregate;
  @override
  final String installation;
  @override
  final String actor;
  @override
  final String policyRevision;
  @override
  final String function;
  @override
  String get canonicalBody => _canonicalBody;
  final String _intentBody;
  String _canonicalBody;
  @override
  String get sha256 => KallahCrypto.sha256Hex(utf8.encode(canonicalBody));
  @override
  final int baseRevision;

  final Future<void> Function(Transaction txn, int branch) _onCheckPermission;
  final Future<void> Function(Transaction txn, int branch) _onWrite;
  final Future<List<Map<String, Object?>>> Function(
    Transaction txn,
    int branch,
  )?
  _onCapture;

  /// A retry binds to the original persisted graph, never to today's rows.
  /// The intent and all command metadata still have to match exactly.
  void restoreCapturedBody(String storedBody, String storedHash) {
    final decoded = jsonDecode(storedBody);
    if (decoded is! Map<String, dynamic>) {
      throw StateError('Invalid persisted canonical command.');
    }
    final graph = decoded.remove('canonical_graph');
    decoded.remove('local_receipt_rows');
    final intent = jsonDecode(_intentBody) as Map<String, dynamic>;
    if (_onCapture == null && !_captureFinancialWrites) {
      if (jsonEncode(decoded) != jsonEncode(intent) ||
          KallahCrypto.sha256Hex(utf8.encode(storedBody)) != storedHash) {
        throw StateError('Operation UID already belongs to another command');
      }
      _canonicalBody = storedBody;
      return;
    }
    if (graph == null && _onCapture == null) {
      if (jsonEncode(decoded) != jsonEncode(intent) ||
          KallahCrypto.sha256Hex(utf8.encode(storedBody)) != storedHash) {
        throw StateError('Operation UID already belongs to another command');
      }
      _canonicalBody = storedBody;
      return;
    }
    if (graph is! Map ||
        graph['version'] != 1 ||
        graph['intent_hash'] !=
            KallahCrypto.sha256Hex(utf8.encode(_intentBody)) ||
        decoded.length != 1 ||
        decoded['action'] != intent['action'] ||
        KallahCrypto.sha256Hex(utf8.encode(storedBody)) != storedHash) {
      throw StateError('Operation UID already belongs to another command');
    }
    _canonicalBody = storedBody;
  }

  @override
  Future<void> requirePermission(Transaction txn, int branch) =>
      _onCheckPermission(txn, branch);

  @override
  Future<void> writeAggregateAndAudit(Transaction txn, int branch) async {
    final recorded = _captureFinancialWrites && _onCapture == null
        ? _FinancialWriteCapture(txn, domain)
        : null;
    await _onWrite(recorded ?? txn, branch);
    final capture = _onCapture ?? recorded?.capture;
    if (capture == null) {
      final root = ModuleDomainAdapter.typedReceiptRoots[domain];
      if (root != null) {
        final rows = await ModuleDomainAdapter.prepareReceiptRows(
          txn,
          branch: branch,
          rows: [
            {'table': root.$1, 'uid_col': root.$2, 'uid_val': aggregate},
          ],
        );
        if (rows.isNotEmpty) {
          _canonicalBody = jsonEncode({
            ...jsonDecode(_intentBody) as Map<String, dynamic>,
            'local_receipt_rows': rows,
          });
        }
      }
      return;
    }
    final capturedRows = await capture(txn, branch);
    if (capturedRows.isEmpty && recorded != null) {
      return;
    }
    // The v2 marker suppresses legacy INSERT/UPDATE capture and its dirty
    // trigger. Stamp the saved source explicitly before freezing its graph.
    await ModuleDomainAdapter.prepareReceiptRows(
      txn,
      branch: branch,
      rows: capturedRows,
    );
    _canonicalBody = capturedBody(_intentBody, await capture(txn, branch));
  }

  static const _alwaysCapturedGraphDomains = <String>{
    'cash_register',
    'credit_obligation',
    'order_document',
    'purchase_document',
    'return_document',
    'expense_entry',
    'staff_hr',
    'branch_ops',
    'asset_ops',
    'report_def',
    'supplier_catalog',
    'crm_engagement',
  };

  bool get _captureFinancialWrites {
    if (_alwaysCapturedGraphDomains.contains(domain)) return true;
    if (domain == 'customer' || domain == 'supplier' || domain == 'crm_group') {
      final decoded = jsonDecode(_intentBody);
      final action = decoded is Map ? decoded['action']?.toString() : null;
      if (domain == 'customer') {
        return action != null && action != 'upsert' && action != 'archive';
      }
      return action != null && action != 'upsert';
    }
    return false;
  }

  static String capturedBody(
    String intentBody,
    List<Map<String, Object?>> rows,
  ) {
    final intent = jsonDecode(intentBody);
    if (intent is! Map<String, dynamic> ||
        intent.containsKey('canonical_graph') ||
        intent['action'] is! String ||
        (intent['action'] as String).isEmpty ||
        rows.isEmpty ||
        rows.length > ModuleDomainAdapter.maxGraphRows) {
      throw const FormatException('Incomplete or oversized canonical graph.');
    }
    final seen = <String>{};
    for (final row in rows) {
      if (row['table'] is! String ||
          row['uid_val'] is! String ||
          row['row'] is! Map ||
          !seen.add('${row['table']}:${row['uid_val']}')) {
        throw const FormatException(
          'Invalid or duplicate canonical graph row.',
        );
      }
    }
    final body = jsonEncode({
      'action': intent['action'],
      'canonical_graph': {
        'version': 1,
        'intent_hash': KallahCrypto.sha256Hex(utf8.encode(intentBody)),
        'rows': rows,
      },
    });
    if (utf8.encode(body).length > ModuleDomainAdapter.maxGraphBytes) {
      throw const FormatException(
        'Canonical graph exceeds command byte limit.',
      );
    }
    return body;
  }
}

/// Captures the rows actually changed by cash/credit services in the same
/// transaction as their outbox command. Untracked SQL writes fail atomically.
class _FinancialWriteCapture implements Transaction {
  _FinancialWriteCapture(this.delegate, this.domain);
  final Transaction delegate;
  final String domain;
  final _changed = <String, Set<String>>{};

  void _record(String table, Object? uid) {
    if (table == 'sys_audit_events') return;
    if (!(ModuleDomainAdapter._operationalTables[domain]?.contains(table) ==
                true ||
            ModuleDomainAdapter._relationshipTables[domain]?.contains(table) ==
                true) ||
        uid is! String ||
        uid.isEmpty) {
      throw StateError('Unregistered $domain write: $table');
    }
    (_changed[table] ??= <String>{}).add(uid);
    if (_changed.values.fold<int>(0, (n, rows) => n + rows.length) >
        ModuleDomainAdapter.maxGraphRows) {
      throw StateError('Financial command exceeds the graph row limit.');
    }
  }

  Future<List<Map<String, Object?>>> capture(
    Transaction txn,
    int branch,
  ) async {
    final scope = await txn.query(
      'org_branches',
      columns: ['tenant_uid'],
      where: 'branch_id=?',
      whereArgs: [branch],
    );
    if (scope.length != 1)
      throw StateError('Financial command branch missing.');
    final sortedTables = _changed.entries.toList()
      ..sort(
        (a, b) => ModuleDomainAdapter.graphTableOrder(
          a.key,
        ).compareTo(ModuleDomainAdapter.graphTableOrder(b.key)),
      );
    final result = <Map<String, Object?>>[];
    for (final table in sortedTables) {
      for (final uid in table.value) {
        final rows = await ModuleDomainAdapter.captureRows(
          txn,
          branch: branch,
          tenantUid: scope.single['tenant_uid'] as String,
          domain: domain,
          table: table.key,
          where: '${ModuleDomainAdapter._uidColumn(table.key)}=?',
          whereArgs: [uid],
        );
        if (rows.length != 1) throw StateError('Financial source missing.');
        result.add(rows.single);
      }
    }
    return result;
  }

  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    _record(table, values[ModuleDomainAdapter._uidColumn(table)]);
    return delegate.insert(
      table,
      values,
      nullColumnHack: nullColumnHack,
      conflictAlgorithm: conflictAlgorithm,
    );
  }

  @override
  Future<int> update(
    String table,
    Map<String, Object?> values, {
    String? where,
    List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
  }) async {
    final uidColumn = ModuleDomainAdapter._uidColumn(table);
    final before = await delegate.query(
      table,
      columns: [uidColumn],
      where: where,
      whereArgs: whereArgs,
      limit: ModuleDomainAdapter.maxGraphRows + 1,
    );
    for (final row in before) {
      _record(table, row[uidColumn]);
    }
    return delegate.update(
      table,
      values,
      where: where,
      whereArgs: whereArgs,
      conflictAlgorithm: conflictAlgorithm,
    );
  }

  @override
  Future<List<Map<String, Object?>>> query(
    String table, {
    bool? distinct,
    List<String>? columns,
    String? where,
    List<Object?>? whereArgs,
    String? groupBy,
    String? having,
    String? orderBy,
    int? limit,
    int? offset,
  }) => delegate.query(
    table,
    distinct: distinct,
    columns: columns,
    where: where,
    whereArgs: whereArgs,
    groupBy: groupBy,
    having: having,
    orderBy: orderBy,
    limit: limit,
    offset: offset,
  );

  @override
  Future<List<Map<String, Object?>>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) {
    if (!RegExp(r'^\s*SELECT\b', caseSensitive: false).hasMatch(sql)) {
      throw StateError('Financial capture requires a tracked write.');
    }
    return delegate.rawQuery(sql, arguments);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('Untracked financial transaction operation.');
}

/// Generic v2 domain adapter for the 14 business modules (Customers CRM,
/// Suppliers, Sales, Orders, Purchase, Returns, Cash, Credit & Dues, Expenses,
/// Employees, Branches, Assets, Reports, Dashboard).
///
/// Applies canonical aggregate payloads straight into their physical SQLite
/// tables idempotently during Device B pull or snapshot recovery.
abstract final class ModuleDomainAdapter {
  static const maxGraphRows = 512;
  static const maxGraphBytes = 512 * 1024;

  static const typedReceiptRoots = <String, (String, String)>{
    'regional_name_product': ('mst_regional_names', 'record_uid'),
    'regional_name_category': ('mst_regional_names', 'record_uid'),
    'regional_name_customer': ('mst_regional_names', 'record_uid'),
    'regional_name_supplier': ('mst_regional_names', 'record_uid'),
    'inv_unit': ('mst_units', 'unit_uid'),
    'inv_category': ('mst_categories', 'category_uid'),
    'inv_product': ('mst_items', 'item_uid'),
    'inv_branch_item': ('mst_branch_items', 'branch_item_uid'),
    'inv_stock_movement': ('inv_stock_movements', 'movement_uid'),
    'inv_unit_conversion': ('mst_unit_conversions', 'record_uid'),
    'inv_stock_reservation': ('inv_stock_reservations', 'record_uid'),
    'inv_stock_cost': ('inv_stock_cost_entries', 'record_uid'),
    'customer': ('mst_parties', 'party_uid'),
    'work_items': ('ops_work_items', 'record_uid'),
  };

  static String _receiptDigest(Map<String, Object?> row) {
    final keys = row.keys.where((k) => k != 'sync_status').toList()..sort();
    return KallahCrypto.sha256Hex(
      utf8.encode(jsonEncode({for (final key in keys) key: row[key]})),
    );
  }

  /// Local receipt metadata is bound by the command hash. The API ignores
  /// these metadata fields; they do not authorize a write or advance a cursor.
  static Future<List<Map<String, Object?>>> prepareReceiptRows(
    Transaction txn, {
    required int branch,
    required List<Map<String, Object?>> rows,
  }) async {
    if (rows.length > maxGraphRows)
      throw const FormatException('Too many receipt rows');
    final tenant =
        (await txn.query(
              'org_branches',
              columns: ['tenant_uid'],
              where: 'branch_id=?',
              whereArgs: [branch],
            )).single['tenant_uid']
            as String;
    final result = <Map<String, Object?>>[];
    for (final entry in rows) {
      final table = entry['table'];
      final uidColumn = entry['uid_col'];
      final uid = entry['uid_val'];
      if (table is! String ||
          uidColumn is! String ||
          uid is! String ||
          SyncPolicy.tables[table]?.kind != TableClass.business ||
          !(_uidColumn(table) == uidColumn ||
              typedReceiptRoots.values.any(
                (root) => root.$1 == table && root.$2 == uidColumn,
              ))) {
        throw const FormatException('Unregistered local receipt source');
      }
      final source = await txn.query(
        table,
        where: '$uidColumn=?',
        whereArgs: [uid],
      );
      if (source.length != 1)
        throw StateError('Saved receipt source is missing');
      await _requireSourceScope(txn, table, source.single, branch, tenant);
      // v7 operational tables track record_version/modified_at_ms and derive
      // sync state from their command; only legacy tables have row metadata.
      if (source.single['sync_status'] is! String ||
          source.single['row_version'] is! int ||
          source.single['last_updated'] is! int)
        continue;
      final now = DateTime.now().millisecondsSinceEpoch;
      final previous = source.single['last_updated'] as int;
      await txn.update(
        table,
        {
          'sync_status': 'NOT_SYNCED',
          'row_version': (source.single['row_version'] as int) + 1,
          'last_updated': now > previous ? now : previous + 1,
        },
        where: '$uidColumn=?',
        whereArgs: [uid],
      );
      final saved = (await txn.query(
        table,
        where: '$uidColumn=?',
        whereArgs: [uid],
      )).single;
      result.add({
        'table': table,
        'uid_col': uidColumn,
        'uid_val': uid,
        'row_version': saved['row_version'],
        'digest': _receiptDigest(saved),
      });
    }
    return result;
  }

  /// A server receipt acknowledges only the immutable rows sent with that
  /// operation. Later local edits (including another root sharing a child)
  /// keep their dirty status. Receipt and row metadata commit atomically.
  static Future<void> acknowledgeCommand(
    Transaction txn, {
    required int branch,
    required String tenantUid,
    required Map<String, Object?> command,
  }) async {
    final body = jsonDecode(command['command_body'] as String);
    final graph = body is Map ? body['canonical_graph'] : null;
    final localRows = body is Map ? body['local_receipt_rows'] : null;
    final graphRows =
        graph is Map && graph['version'] == 1 && graph['rows'] is List
        ? graph['rows'] as List
        : const [];
    if (graphRows.isEmpty && localRows is! List) return;
    final branchUid = (await txn.query(
      'org_branches',
      columns: ['branch_uid'],
      where: 'branch_id=? AND tenant_uid=?',
      whereArgs: [branch, tenantUid],
    )).single['branch_uid'];
    final domain = command['aggregate_kind'] as String;
    final pending = await txn.query(
      'syn_replica_commands',
      columns: ['aggregate_kind', 'aggregate_uid', 'command_body'],
      where: "branch_id=? AND state!='APPLIED' AND deleted_at_ms IS NULL",
      whereArgs: [branch],
      limit: 10001,
    );
    if (pending.length > 10000) return;
    final blocked = <String>{};
    for (final other in pending) {
      final otherBody = jsonDecode(other['command_body'] as String);
      final otherGraph = otherBody is Map ? otherBody['canonical_graph'] : null;
      if (otherGraph is Map && otherGraph['rows'] is List) {
        for (final row in otherGraph['rows'] as List) {
          if (row is Map) blocked.add('${row['table']}:${row['uid_val']}');
        }
      }
      final otherRows = otherBody is Map
          ? otherBody['local_receipt_rows']
          : null;
      if (otherRows is List) {
        for (final row in otherRows) {
          if (row is Map) blocked.add('${row['table']}:${row['uid_val']}');
        }
      }
    }
    if (localRows is List) {
      final root = typedReceiptRoots[domain];
      for (final entry in localRows) {
        if (entry is! Map ||
            root == null ||
            entry['table'] != root.$1 ||
            entry['uid_col'] != root.$2 ||
            entry['uid_val'] != command['aggregate_uid'] ||
            blocked.contains('${root.$1}:${entry['uid_val']}') ||
            pending.any(
              (p) =>
                  p['aggregate_kind'] == domain &&
                  p['aggregate_uid'] == command['aggregate_uid'],
            ))
          continue;
        final source = await txn.query(
          root.$1,
          where: '${root.$2}=?',
          whereArgs: [entry['uid_val']],
        );
        if (source.length != 1 ||
            source.single['row_version'] != entry['row_version'] ||
            _receiptDigest(source.single) != entry['digest'])
          continue;
        await _requireSourceScope(
          txn,
          root.$1,
          source.single,
          branch,
          tenantUid,
        );
        final legacy = await txn.query(
          'syn_queue',
          columns: ['id'],
          where: "branch_uid=? AND direction='PUSH' AND status!='SYNCED' AND table_name=? AND record_uid=?",
          whereArgs: [branchUid, root.$1, entry['uid_val']],
          limit: 1,
        );
        if (legacy.isNotEmpty) continue;
        await txn.update(
          root.$1,
          {'sync_status': 'SYNCED'},
          where: '${root.$2}=? AND row_version=?',
          whereArgs: [entry['uid_val'], entry['row_version']],
        );
      }
    }
    for (final entry in graphRows) {
      if (entry is! Map) continue;
      final table = entry['table'];
      final uid = entry['uid_val'];
      if (table is! String ||
          uid is! String ||
          entry['uid_col'] != _uidColumn(table) ||
          entry['row'] is! Map ||
          blocked.contains('$table:$uid') ||
          !(_relationshipTables[domain]?.contains(table) == true ||
              _operationalTables[domain]?.contains(table) == true))
        continue;
      if (pending.any(
        (p) =>
            p['aggregate_kind'] == domain &&
            p['aggregate_uid'] == command['aggregate_uid'],
      ))
        continue;
      final legacy = await txn.query(
        'syn_queue',
        columns: ['id'],
        where: "branch_uid=? AND direction='PUSH' AND status!='SYNCED' AND table_name=? AND record_uid=?",
        whereArgs: [branchUid, table, uid],
        limit: 1,
      );
      if (legacy.isNotEmpty) continue;
      final current = await captureRows(
        txn,
        branch: branch,
        tenantUid: tenantUid,
        domain: domain,
        table: table,
        where: '${_uidColumn(table)}=?',
        whereArgs: [uid],
      );
      if (current.length != 1) continue;
      final sent = entry['row'] as Map;
      final saved = current.single['row'] as Map;
      if (saved['sync_status'] is! String || saved['row_version'] is! int)
        continue;
      // sync_status can already have changed through another successful ACK.
      if (sent.length != saved.length ||
          sent.entries.any(
            (e) => e.key != 'sync_status' && saved[e.key] != e.value,
          ))
        continue;
      await txn.update(
        table,
        {'sync_status': 'SYNCED'},
        where: '${_uidColumn(table)}=? AND row_version=?',
        whereArgs: [uid, saved['row_version']],
      );
    }
  }

  static const _graphReferences = <String, (String, String, String)>{
    'customer_id': ('mst_parties', 'party_uid', 'customer_uid'),
    'supplier_id': ('mst_parties', 'party_uid', 'supplier_uid'),
    'party_id': ('mst_parties', 'party_uid', 'party_uid'),
    'resource_id': ('biz_resources', 'resource_uid', 'resource_uid'),
    'item_id': ('mst_items', 'item_uid', 'item_uid'),
    'sale_id': ('pos_sales', 'sale_uid', 'sale_uid'),
    'sale_line_id': ('pos_sale_lines', 'sale_line_uid', 'sale_line_uid'),
    'purchase_id': ('pos_purchases', 'purchase_uid', 'purchase_uid'),
    'purchase_line_id': (
      'pos_purchase_lines',
      'purchase_line_uid',
      'purchase_line_uid',
    ),
    'return_id': ('pos_returns', 'return_uid', 'return_uid'),
    'return_line_id': (
      'pos_return_lines',
      'return_line_uid',
      'return_line_uid',
    ),
    'expense_id': ('fin_expenses', 'expense_uid', 'expense_uid'),
    'cash_session_id': (
      'fin_cash_sessions',
      'cash_session_uid',
      'cash_session_uid',
    ),
    'opened_by_user_id': ('org_users', 'user_uid', 'opened_by_user_uid'),
    'closed_by_user_id': ('org_users', 'user_uid', 'closed_by_user_uid'),
  };

  static String _uidColumn(String table) => switch (table) {
    'mst_parties' => 'party_uid',
    'fin_expenses' => 'expense_uid',
    'inv_stock_movements' => 'movement_uid',
    _ => _operationalUidColumn[table] ?? 'record_uid',
  };

  /// Reads saved source rows under the caller's writer transaction. Selectors
  /// belong to domain services; physical IDs never cross the replica boundary.
  static Future<List<Map<String, Object?>>> captureRows(
    Transaction txn, {
    required int branch,
    required String tenantUid,
    required String domain,
    required String table,
    required String where,
    required List<Object?> whereArgs,
  }) async {
    if (!(_relationshipTables[domain]?.contains(table) == true ||
        _operationalTables[domain]?.contains(table) == true)) {
      throw FormatException('Unregistered $domain graph source: $table');
    }
    final rows = await txn.query(
      table,
      where: where,
      whereArgs: whereArgs,
      limit: maxGraphRows + 1,
    );
    if (rows.length > maxGraphRows) {
      throw const FormatException('Canonical graph row limit exceeded.');
    }
    final columns = await txn.rawQuery('PRAGMA table_info($table)');
    final ids = columns
        .where((c) => c['pk'] == 1 && c['type'] == 'INTEGER')
        .map((c) => c['name'] as String)
        .toSet();
    final result = <Map<String, Object?>>[];
    for (final saved in rows) {
      await _requireSourceScope(txn, table, saved, branch, tenantUid);
      final portable = <String, Object?>{};
      for (final entry in saved.entries) {
        final key = entry.key;
        if (ids.contains(key) || key == 'branch_id' || key == 'tenant_uid') {
          continue;
        }
        final ref = _graphReferences[key];
        if (ref != null) {
          if (entry.value == null) {
            portable[ref.$3] = null;
            continue;
          }
          final idCol = key == 'customer_id' || key == 'supplier_id'
              ? 'party_id'
              : key == 'opened_by_user_id' || key == 'closed_by_user_id'
              ? 'user_id'
              : key;
          final parents = await txn.query(
            ref.$1,
            where: '$idCol=?',
            whereArgs: [entry.value],
            limit: 2,
          );
          if (parents.length != 1) {
            throw StateError('Missing canonical graph parent: ${ref.$1}');
          }
          await _requireSourceScope(
            txn,
            ref.$1,
            parents.single,
            branch,
            tenantUid,
          );
          portable[ref.$3] = parents.single[ref.$2];
        } else {
          if (key.endsWith('_id') && entry.value is num) {
            throw FormatException('Unregistered local graph reference: $key');
          }
          portable[key] = entry.value;
        }
      }
      final uidCol = _uidColumn(table);
      final uid = portable[uidCol];
      if (uid is! String || uid.isEmpty || uid.length > 128) {
        throw const FormatException('Canonical source has no stable UID.');
      }
      result.add({
        'table': table,
        'uid_col': uidCol,
        'uid_val': uid,
        'row': portable,
        'deleted': saved['deleted_at_ms'] != null,
      });
    }
    return result;
  }

  static Future<void> _requireSourceScope(
    Transaction txn,
    String table,
    Map<String, Object?> row,
    int branch,
    String tenantUid,
  ) async {
    if ((row['tenant_uid'] != null && row['tenant_uid'] != tenantUid) ||
        (row['branch_id'] != null && row['branch_id'] != branch)) {
      throw StateError('Canonical graph source is outside this branch.');
    }
    final parent = switch (table) {
      'pos_sale_lines' => ('pos_sales', 'sale_id'),
      'pos_purchase_lines' => ('pos_purchases', 'purchase_id'),
      'pos_return_lines' => ('pos_returns', 'return_id'),
      _ => null,
    };
    if (parent != null) {
      final roots = await txn.query(
        parent.$1,
        columns: ['branch_id'],
        where: '${parent.$2}=? AND branch_id=?',
        whereArgs: [row[parent.$2], branch],
        limit: 1,
      );
      if (roots.length != 1) {
        throw StateError('Canonical graph child is outside this branch.');
      }
    }
  }

  static int graphTableOrder(String table) => switch (table) {
    'mst_parties' => 10,
    'biz_resources' => 11,
    'crm_groups' => 12,
    'rpt_definitions' => 13,
    'fin_cash_sessions' => 14,
    'pos_sales' => 20,
    'pos_purchases' => 21,
    'pos_returns' => 22,
    'fin_expenses' => 23,
    'fin_budgets' => 24,
    'hrm_staff_profiles' => 25,
    'ops_document_steps' => 30,
    'ops_schedules' => 31,
    'crd_obligations' => 32,
    'ops_asset_agreements' => 33,
    'pos_sale_lines' => 40,
    'pos_purchase_lines' => 41,
    'pos_return_lines' => 42,
    'ops_step_lines' => 43,
    'ops_bookings' => 44,
    'crm_group_members' => 45,
    'crm_interactions' => 46,
    'crm_reward_entries' => 47,
    'mst_party_contacts' => 48,
    'mst_party_terms' => 49,
    'sup_catalog_lines' => 50,
    'mst_customer_item_prices' => 51,
    'fin_payments' => 60,
    'fin_cash_entries' => 61,
    'fin_standalone_settlements' => 62,
    'crd_allocations' => 63,
    'inv_stock_movements' => 64,
    'hrm_staff_shifts' => 65,
    'hrm_staff_punches' => 66,
    'hrm_staff_leave_entries' => 67,
    'hrm_staff_pay_lines' => 68,
    'ops_asset_jobs' => 69,
    'ops_asset_events' => 70,
    'ops_work_items' => 80,
    _ => 90,
  };

  static const _relationshipTables = <String, Set<String>>{
    'customer': {'mst_parties', 'ops_document_steps', 'crm_interactions', 'pos_sales'},
    'sales_document': {'mst_party_terms', 'mst_customer_item_prices'},
    'credit_obligation': {'mst_party_terms'},
    'supplier': {
      'mst_parties',
      'mst_party_contacts',
      'mst_party_terms',
      'ops_document_steps',
    },
    'supplier_catalog': {'sup_catalog_lines'},
    'crm_group': {'crm_groups', 'crm_group_members'},
    'crm_engagement': {
      'crm_interactions',
      'crm_reward_entries',
      'ops_document_steps',
    },
    'expense_entry': {
      'fin_expenses',
      'fin_budgets',
      'ops_schedules',
      'ops_work_items',
      'ops_document_steps',
    },
  };

  /// Apply these reviewed domains through their real v7 dialect and scope.
  /// Unknown tables/columns fail the page instead of silently advancing it.
  static Future<void> _applyRelationship(
    Transaction txn,
    int branch,
    ReplicaChange change,
  ) async {
    final scopes = await txn.query(
      'org_branches',
      columns: ['branch_id'],
      where: 'branch_id=? AND tenant_uid=? AND branch_uid=?',
      whereArgs: [branch, change.tenantUid, change.branchUid],
    );
    if (scopes.length != 1) {
      throw StateError('Replica branch subject mismatch.');
    }
    final agg = change.aggregate;
    final table = agg['table'];
    final raw = agg['row'];
    if (table is! String ||
        !_relationshipTables[change.domain]!.contains(table) ||
        raw is! Map) {
      throw const FormatException(
        'Unsupported relationship/expense aggregate.',
      );
    }
    final uidCol = table == 'mst_parties'
        ? 'party_uid'
        : table == 'fin_expenses'
        ? 'expense_uid'
        : 'record_uid';
    if ((agg['uid_col'] != null && agg['uid_col'] != uidCol) ||
        (agg['uid_val'] != null && agg['uid_val'] != change.aggregateUid)) {
      throw const FormatException('Replica identity mismatch.');
    }
    if (table == 'mst_customer_item_prices') {
      return _applyCustomerPrice(
        txn,
        branch,
        change,
        Map<String, Object?>.from(raw),
      );
    }
    final columns = await txn.rawQuery('PRAGMA table_info($table)');
    final names = columns.map((r) => r['name'] as String).toSet();
    final localIds = columns
        .where((r) => r['pk'] == 1 && r['type'] == 'INTEGER')
        .map((r) => r['name'] as String)
        .toSet();
    final row = <String, Object?>{};
    for (final e in raw.entries) {
      final key = e.key.toString();
      if (localIds.contains(key) ||
          key == 'party_id' ||
          key == 'branch_id' ||
          key == 'tenant_uid') {
        throw const FormatException(
          'Replica must use stable references, not local IDs.',
        );
      }
      if (!names.contains(key) &&
          !(table == 'fin_expenses' && key == 'party_uid')) {
        throw FormatException('Unsupported $table field: $key');
      }
      final value = e.value;
      if (value != null &&
          value is! String &&
          value is! num &&
          value is! bool) {
        throw FormatException('Unsupported value for $key');
      }
      row[key] = value is bool ? (value ? 1 : 0) : value;
    }
    if (row[uidCol] != null && row[uidCol] != change.aggregateUid) {
      throw const FormatException('Replica row UID mismatch.');
    }
    row[uidCol] = change.aggregateUid;
    final legacy = table == 'mst_parties' || table == 'fin_expenses';
    final existing = await txn.query(
      table,
      where: legacy ? '$uidCol=?' : 'branch_id=? AND $uidCol=?',
      whereArgs: legacy ? [change.aggregateUid] : [branch, change.aggregateUid],
      limit: 1,
    );
    if (existing.isNotEmpty &&
        (existing.single['branch_id'] != branch ||
            (table == 'mst_parties' &&
                existing.single['tenant_uid'] != change.tenantUid))) {
      throw StateError(
        'Replica cannot move a master between branches or tenants.',
      );
    }
    Future<Map<String, Object?>> party(String uid, {String? side}) async {
      final parties = await txn.rawQuery(
        'SELECT p.* FROM mst_parties p WHERE p.party_uid=? AND p.tenant_uid=? '
        'AND (p.branch_id=? OR (p.branch_id IS NULL AND EXISTS '
        '(SELECT 1 FROM mst_party_terms pt WHERE pt.party_uid=p.party_uid '
        "AND pt.branch_id=? AND pt.state='ACTIVE' AND pt.deleted_at_ms IS NULL "
        "AND pt.valid_from_ms<=? AND (? IS NULL OR pt.side=?))))",
        [
          uid,
          change.tenantUid,
          branch,
          branch,
          DateTime.now().millisecondsSinceEpoch,
          side,
          side,
        ],
      );
      if (parties.length != 1 ||
          (side != null &&
              !{side, 'BOTH'}.contains(parties.single['party_type']))) {
        throw StateError('Replica parent is outside this branch.');
      }
      return parties.single;
    }

    final parentUid = row['party_uid'] ?? existing.firstOrNull?['party_uid'];
    if (table != 'mst_parties' && parentUid != null) {
      final parent = await party(
        parentUid as String,
        side: change.domain == 'supplier_catalog' || change.domain == 'supplier'
            ? 'SUPPLIER'
            : change.domain.startsWith('crm_')
            ? 'CUSTOMER'
            : null,
      );
      if (table == 'fin_expenses') {
        row.remove('party_uid');
        row['party_id'] = parent['party_id'];
      }
    } else if (table == 'fin_expenses' && existing.isNotEmpty) {
      row['party_id'] = existing.single['party_id'];
    }
    if (table == 'mst_parties') {
      final defaultType = change.domain == 'customer' ? 'CUSTOMER' : 'SUPPLIER';
      final type =
          row['party_type'] ??
          existing.firstOrNull?['party_type'] ??
          defaultType;
      final allowed = change.domain == 'customer'
          ? const {'CUSTOMER', 'SUPPLIER', 'BOTH'}
          : const {'SUPPLIER', 'BOTH'};
      if (!allowed.contains(type)) {
        throw const FormatException('Invalid party type.');
      }
      row['party_type'] = existing.firstOrNull?['party_type'] == 'BOTH'
          ? 'BOTH'
          : type;
      row['tenant_uid'] = change.tenantUid;
    }
    if (table == 'sup_catalog_lines') {
      final items = await txn.rawQuery(
        'SELECT i.item_uid FROM mst_items i JOIN mst_branch_items bi USING(item_id) '
        'WHERE i.item_uid=? AND i.tenant_uid=? AND bi.branch_id=?',
        [
          row['item_uid'] ?? existing.firstOrNull?['item_uid'],
          change.tenantUid,
          branch,
        ],
      );
      if (items.length != 1) {
        throw StateError('Replica item is outside this branch.');
      }
    }
    if (table == 'crm_group_members') {
      final groups = await txn.query(
        'crm_groups',
        columns: ['record_uid'],
        where: 'branch_id=? AND record_uid=?',
        whereArgs: [
          branch,
          row['group_uid'] ?? existing.firstOrNull?['group_uid'],
        ],
      );
      if (groups.length != 1) {
        throw StateError('Replica group is outside this branch.');
      }
    }
    if (table == 'ops_schedules' || table == 'ops_work_items') {
      if ((row['source_kind'] ?? existing.firstOrNull?['source_kind']) !=
          'EXPENSE') {
        throw const FormatException(
          'Expense replica cannot mutate another source owner.',
        );
      }
    }
    if (table == 'crm_reward_entries' &&
        (agg['deleted'] == true || row['deleted_at_ms'] != null)) {
      throw StateError('Reward entries require a compensating event.');
    }
    if (table == 'fin_expenses' &&
        row['status'] == 'POSTED' &&
        row['deleted_at_ms'] != null) {
      throw StateError('Recognized costs cannot be tombstoned.');
    }
    if (table == 'crm_reward_entries' && existing.isNotEmpty) {
      for (final e in row.entries) {
        if (!{'record_version', 'modified_at_ms'}.contains(e.key) &&
            e.value != existing.single[e.key]) {
          throw StateError('Reward entries require a compensating event.');
        }
      }
      return;
    }
    if (table == 'fin_expenses' &&
        existing.firstOrNull?['status'] == 'POSTED') {
      for (final e in row.entries) {
        if (!{'row_version', 'last_updated', 'sync_status'}.contains(e.key) &&
            e.value != existing.single[e.key]) {
          throw StateError('Recognized costs require a compensating event.');
        }
      }
    }
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    if (agg['deleted'] == true) {
      if (table == 'crm_reward_entries' ||
          existing.firstOrNull?['status'] == 'POSTED') {
        throw StateError(
          'Posted entries cannot be deleted by a replica snapshot.',
        );
      }
      row['deleted_at_ms'] = now;
    }
    row['branch_id'] = branch;
    if (legacy) {
      row['last_updated'] = now;
      row['row_version'] = existing.isEmpty
          ? 1
          : (existing.single['row_version'] as int) + 1;
      row['sync_status'] = 'SYNCED';
    } else {
      row['modified_at_ms'] = now;
      row.putIfAbsent('record_version', () => change.revision);
    }
    if (existing.isEmpty) {
      await txn.insert(table, row);
    } else {
      await txn.update(
        table,
        row,
        where: 'branch_id=? AND $uidCol=?',
        whereArgs: [branch, change.aggregateUid],
      );
    }
  }

  /// Customer prices arrive after their posted sale/lines in the same graph.
  /// Check the actual agreement evidence before changing a reusable rate.
  static Future<void> _applyCustomerPrice(
    Transaction txn,
    int branch,
    ReplicaChange change,
    Map<String, Object?> row,
  ) async {
    const fields = {
      'record_uid',
      'party_uid',
      'item_uid',
      'unit_price_paise',
      'source_sale_uid',
      'actor_uid',
      'record_version',
      'modified_at_ms',
      'deleted_at_ms',
    };
    if (row.keys.any((k) => !fields.contains(k)) ||
        row['record_uid'] != change.aggregateUid ||
        row['unit_price_paise'] is! int ||
        (row['unit_price_paise'] as int) <= 0 ||
        (row['unit_price_paise'] as int) > 999999999999 ||
        row['record_version'] is! int ||
        (row['record_version'] as int) <= 0 ||
        row['modified_at_ms'] is! int ||
        (row['deleted_at_ms'] != null && row['deleted_at_ms'] is! int) ||
        ['party_uid', 'item_uid', 'source_sale_uid', 'actor_uid'].any(
          (k) =>
              row[k] is! String ||
              (row[k] as String).isEmpty ||
              (row[k] as String).length > 128,
        )) {
      throw const FormatException('Invalid customer product price replica.');
    }
    final expectedUid =
        'cprice:${KallahCrypto.sha256Hex(utf8.encode(jsonEncode([change.tenantUid, change.branchUid, row['party_uid'], row['item_uid']])))}';
    if (change.aggregateUid != expectedUid) {
      throw const FormatException('Customer price identity mismatch.');
    }
    final existing = await txn.query(
      'mst_customer_item_prices',
      where: 'branch_id=? AND record_uid=?',
      whereArgs: [branch, change.aggregateUid],
    );
    final tombstone = row['deleted_at_ms'] != null;
    if (existing.isNotEmpty &&
        (existing.single['record_version'] as int) >
            (row['record_version'] as int))
      return;
    if (tombstone && existing.isEmpty) return;
    if (tombstone &&
        (existing.length != 1 ||
            [
              'party_uid',
              'item_uid',
              'unit_price_paise',
              'source_sale_uid',
              'actor_uid',
            ].any((key) => existing.single[key] != row[key]))) {
      throw StateError(
        'Customer price tombstone has no matching verified source.',
      );
    }
    final evidence = tombstone
        ? existing
        : await txn.rawQuery(
            '''SELECT s.sale_uid FROM pos_sales s
      JOIN mst_parties p ON p.party_id=s.customer_id AND p.tenant_uid=?
        AND (p.branch_id=? OR p.branch_id IS NULL) AND p.party_type IN ('CUSTOMER','BOTH')
      JOIN pos_sale_lines l ON l.sale_id=s.sale_id AND l.deleted_at_ms IS NULL
      JOIN mst_items i ON i.item_id=l.item_id AND i.tenant_uid=?
      JOIN mst_branch_items bi ON bi.item_id=i.item_id AND bi.branch_id=s.branch_id
      WHERE s.branch_id=? AND s.sale_uid=? AND s.status='POSTED'
        AND s.deleted_at_ms IS NULL AND p.party_uid=? AND i.item_uid=?
        AND l.unit_price_paise=? AND (
          (l.customer_price_override=1 AND l.customer_price_version=?)
          OR l.customer_price_override=1
        ) LIMIT 1''',
            [
              change.tenantUid,
              branch,
              change.tenantUid,
              branch,
              row['source_sale_uid'],
              row['party_uid'],
              row['item_uid'],
              row['unit_price_paise'],
              (row['record_version'] as int) - 1,
            ],
          );
    if (evidence.isEmpty) {
      // Customer item price is a price-memory convenience hint. After a posted
      // bill is edited (line removed, price changed, or older edit without
      // customer_price_override=1) or voided, never abort/pause the snapshot:
      // if the source sale is still a posted sale for this customer, accept
      // the price; otherwise skip gracefully.
      final postedSource = await txn.rawQuery(
        '''SELECT s.sale_uid FROM pos_sales s
      JOIN mst_parties p ON p.party_id=s.customer_id AND p.tenant_uid=? AND p.branch_id=?
      WHERE s.branch_id=? AND s.sale_uid=? AND s.status='POSTED'
        AND s.deleted_at_ms IS NULL AND p.party_uid=? LIMIT 1''',
        [change.tenantUid, branch, branch, row['source_sale_uid'], row['party_uid']],
      );
      if (postedSource.isEmpty) return;
    }
    if (existing.isNotEmpty) {
      final prior = existing.single;
      if ((prior['record_version'] as int) > (row['record_version'] as int))
        return;
      if (prior['record_version'] == row['record_version']) {
        const materialFields = {
          'record_uid',
          'party_uid',
          'item_uid',
          'unit_price_paise',
          'source_sale_uid',
          'actor_uid',
          'record_version',
          'deleted_at_ms',
        };
        if (materialFields.every((f) => prior[f] == row[f])) return;
        // Independent devices can remember the same rate with different
        // source bills or actors. A different amount still needs resolution.
        if (tombstone || prior['deleted_at_ms'] != null || evidence.isEmpty ||
            prior['party_uid'] != row['party_uid'] || prior['item_uid'] != row['item_uid'] ||
            prior['unit_price_paise'] != row['unit_price_paise']) {
          throw const ReplicaHold('customer_price_version_conflict');
        }
        if ((prior['modified_at_ms'] as int) >= (row['modified_at_ms'] as int)) return;
      }
    }
    final value = {...row, 'branch_id': branch};
    if (existing.isEmpty) {
      await txn.insert('mst_customer_item_prices', value);
    } else {
      await txn.update(
        'mst_customer_item_prices',
        value,
        where: 'branch_id=? AND record_uid=?',
        whereArgs: [branch, change.aggregateUid],
      );
    }
  }

  static const Set<String> allowedTables = {
    'mst_customer_item_prices',
    'mst_parties',
    'mst_party_terms',
    'mst_party_contacts',
    'sup_catalog_lines',
    'crm_groups',
    'crm_group_members',
    'crm_interactions',
    'crm_reward_entries',
    'pos_sales',
    'pos_sale_lines',
    'pos_purchases',
    'pos_purchase_lines',
    'pos_returns',
    'pos_return_lines',
    'biz_resources',
    'ops_document_steps',
    'ops_step_lines',
    'ops_bookings',
    'ops_schedules',
    'fin_cash_sessions',
    'fin_cash_entries',
    'fin_payments',
    'fin_expenses',
    'fin_budgets',
    'fin_standalone_settlements',
    'crd_obligations',
    'crd_allocations',
    'hrm_staff_profiles',
    'hrm_staff_shifts',
    'hrm_staff_punches',
    'hrm_staff_leave_entries',
    'hrm_staff_pay_lines',
    'ops_asset_jobs',
    'ops_asset_agreements',
    'ops_asset_events',
    'rpt_definitions',
  };

  static const _operationalTables = <String, Set<String>>{
    'sales_document': {
      'pos_sales',
      'pos_sale_lines',
      'fin_cash_sessions',
      'fin_cash_entries',
      'fin_payments',
      'ops_document_steps',
      'ops_step_lines',
      'ops_schedules',
      'ops_work_items',
      'inv_stock_movements',
      'crd_obligations',
      'crd_allocations',
    },
    'order_document': {
      'pos_sales',
      'pos_sale_lines',
      'biz_resources',
      'ops_document_steps',
      'ops_step_lines',
      'ops_bookings',
    },
    'asset_ops': {
      'biz_resources',
      'ops_asset_jobs',
      'ops_asset_agreements',
      'ops_asset_events',
      'ops_work_items',
    },
    'report_def': {'rpt_definitions', 'ops_schedules'},
    'branch_ops': {'ops_document_steps', 'ops_work_items'},
    'cash_register': {
      'fin_cash_sessions',
      'fin_cash_entries',
      'fin_payments',
      'ops_work_items',
      'ops_document_steps',
    },
    'staff_hr': {
      'hrm_staff_profiles',
      'hrm_staff_shifts',
      'hrm_staff_punches',
      'hrm_staff_leave_entries',
      'hrm_staff_pay_lines',
      'ops_work_items',
      'ops_document_steps',
    },
    'purchase_document': {
      'pos_purchases',
      'pos_purchase_lines',
      'inv_stock_movements',
      'ops_document_steps',
      'ops_step_lines',
      'ops_work_items',
    },
    'return_document': {
      'pos_returns',
      'pos_return_lines',
      'fin_payments',
      'inv_stock_movements',
      'ops_document_steps',
      'ops_work_items',
    },
    'credit_obligation': {
      'crd_obligations',
      'crd_allocations',
      'fin_standalone_settlements',
      'fin_payments',
      'ops_work_items',
      'ops_document_steps',
    },
  };

  static const _operationalLegacyTables = <String>{
    'pos_sales',
    'pos_sale_lines',
    'biz_resources',
    'fin_cash_sessions',
    'fin_payments',
    'inv_stock_movements',
    'pos_purchases',
    'pos_purchase_lines',
    'pos_returns',
    'pos_return_lines',
  };

  static const _operationalChildLineTables = <String>{
    'pos_sale_lines',
    'pos_purchase_lines',
    'pos_return_lines',
  };

  static const _operationalUidColumn = <String, String>{
    'pos_sales': 'sale_uid',
    'pos_sale_lines': 'sale_line_uid',
    'biz_resources': 'resource_uid',
    'fin_cash_sessions': 'cash_session_uid',
    'fin_payments': 'payment_uid',
    'pos_purchases': 'purchase_uid',
    'pos_purchase_lines': 'purchase_line_uid',
    'pos_returns': 'return_uid',
    'pos_return_lines': 'return_line_uid',
    'inv_stock_movements': 'movement_uid',
  };

  static const _operationalWorkItemSources = <String, Set<String>>{
    'cash_register': {'CASH_SESSION'},
    'staff_hr': {'LEAVE', 'PAYROLL', 'SALARY_ADVANCE'},
    'purchase_document': {'PR', 'GRN', 'PURCHASE_INVOICE'},
    'return_document': {'RETURN', 'SALE_RETURN'},
    'branch_ops': {'STAFF_TEMP_TRANSFER', 'TRANSFER_DISCREPANCY'},
    'expense_entry': {'EXPENSE'},
    'asset_ops': {
      'ASSET',
      'ASSET_TRANSFER',
      'ASSET_REPLACEMENT',
      'ASSET_RETIREMENT',
    },
    'credit_obligation': {
      'CREDIT_COLLECTION',
      'CREDIT_LIMIT_CHANGE',
      'CREDIT_WRITE_OFF',
      'DUE_DATE_EXTENSION',
    },
  };

  static const _operationalStepKinds = <String, Set<String>>{
    'cash_register': {
      'CASH_DRAWER',
      'CASH_DRAWER_ASSIGN',
      'CASH_TRANSFER',
      'BANK_DEPOSIT',
      'INTERBRANCH_CASH',
      'SHIFT_HANDOVER',
      'EMERGENCY_REASSIGN',
    },
    'credit_obligation': {
      'CRD_CREDIT_LIMIT',
      'CRD_SUPPLIER_CLAIM',
      'CRD_REMINDER',
      'CRD_PROMISE',
      'CRD_DISPUTE',
      'CRD_AUTO_REMINDER',
    },
    'branch_ops': {'TRANSFER', 'BR_CONTACT', 'BR_CONFIG'},
    'purchase_document': {'PR', 'PO', 'GRN', 'SUPPLIER_INVOICE'},
    'sales_document': {
      'QUOTATION',
      'PROFORMA',
      'PAYMENT_RECONCILIATION',
      'SALE_HISTORY_IMPORT',
    },
    'order_document': {
      'ORDER',
      'KOT',
      'ORDER_TRANSFER',
      'ORDER_MERGE',
      'ORDER_CANCEL',
      'ORDER_HANDOFF',
      'WAITER_ASSIGN',
      'TABLE_RESERVATION',
    },
    'return_document': {
      'RETURN_INSPECTION',
      'STORE_CREDIT',
      'CREDIT_ADJUSTMENT',
      'EXCHANGE',
      'SUPPLIER_RETURN',
    },
    'staff_hr': {
      'HRM_COMMISSION',
      'HRM_COMM_ADJUST',
      'HRM_TARGET',
      'HRM_DOCUMENT',
      'HRM_OFFBOARDING',
      'HRM_EXIT_CLEARANCE',
      'HRM_FNF_SETTLEMENT',
    },
    'supplier': {
      'SUPPLIER_TERMS',
      'SUPPLIER_INBOUND_CATALOG',
      'SUPPLIER_RFQ',
      'SUPPLIER_SELECTED_OFFER',
      'SUPPLIER_PO_COORD',
      'SUPPLIER_QUALITY_SCORE',
      'SUPPLIER_CONNECTION',
      'SUPPLIER_SHIPMENT_PROP',
    },
    'expense_entry': {
      'EXPENSE_SCHEDULE_META',
      'EXPENSE_BILL',
      'STAFF_REIMBURSEMENT',
    },
    'customer': {'CUSTOMER_PREFERENCE', 'CUSTOMER_PROFILE_MERGE'},
    'crm_engagement': {'LOYALTY_RULE', 'GREETING_TEMPLATE'},
  };

  static const _operationalReferenceKeys = <String, Set<String>>{
    'pos_sales': {'customer_uid', 'resource_uid'},
    'pos_sale_lines': {'sale_uid', 'item_uid'},
    'fin_cash_sessions': {'opened_by_user_uid', 'closed_by_user_uid'},
    'fin_payments': {
      'sale_uid',
      'purchase_uid',
      'return_uid',
      'expense_uid',
      'cash_session_uid',
    },
    'pos_purchases': {'supplier_uid'},
    'pos_purchase_lines': {'purchase_uid', 'item_uid'},
    'pos_returns': {'sale_uid', 'purchase_uid'},
    'pos_return_lines': {
      'return_uid',
      'item_uid',
      'sale_line_uid',
      'purchase_line_uid',
    },
    'inv_stock_movements': {
      'item_uid',
      'sale_line_uid',
      'purchase_line_uid',
      'return_line_uid',
    },
  };

  static const _forbiddenLocalFkKeys = <String>{
    'branch_id',
    'tenant_uid',
    'party_id',
    'resource_id',
    'supplier_id',
    'customer_id',
    'item_id',
    'sale_id',
    'sale_line_id',
    'purchase_id',
    'purchase_line_id',
    'return_id',
    'return_line_id',
    'expense_id',
    'cash_session_id',
    'opened_by_user_id',
    'closed_by_user_id',
    'movement_id',
  };

  /// Scoped v7 replica handler for Branches, Cash, Employees, Purchase,
  /// Returns and Credit & Dues. Enforces tenant/branch isolation, real v7
  /// column dialects, stable UID resolution and posted-ledger immutability.
  static Future<void> _applyOperational(
    Transaction txn,
    int branch,
    ReplicaChange change, {
    bool allowDraftLineEdits = false,
    bool saleRevision = false,
  }) async {
    final scopes = await txn.query(
      'org_branches',
      columns: ['branch_id'],
      where: 'branch_id=? AND tenant_uid=? AND branch_uid=?',
      whereArgs: [branch, change.tenantUid, change.branchUid],
    );
    if (scopes.length != 1) {
      throw StateError('Replica branch subject mismatch.');
    }
    final agg = change.aggregate;
    final table = agg['table'];
    final raw = agg['row'];
    if (table is! String ||
        !(_operationalTables[change.domain]?.contains(table) == true ||
            _relationshipTables[change.domain]?.contains(table) == true) ||
        raw is! Map) {
      throw FormatException('Unsupported ${change.domain} aggregate.');
    }
    final uidCol = _operationalUidColumn[table] ?? 'record_uid';
    if ((agg['uid_col'] != null && agg['uid_col'] != uidCol) ||
        (agg['uid_val'] != null && agg['uid_val'] != change.aggregateUid)) {
      throw const FormatException('Replica identity mismatch.');
    }
    final columns = await txn.rawQuery('PRAGMA table_info($table)');
    final names = columns.map((r) => r['name'] as String).toSet();
    final localIds = columns
        .where((r) => r['pk'] == 1 && r['type'] == 'INTEGER')
        .map((r) => r['name'] as String)
        .toSet();
    final allowedRefs = _operationalReferenceKeys[table] ?? const <String>{};
    final row = <String, Object?>{};
    final refs = <String, String?>{};
    for (final e in raw.entries) {
      final key = e.key.toString();
      if (localIds.contains(key) || _forbiddenLocalFkKeys.contains(key)) {
        throw const FormatException(
          'Replica must use stable references, not local IDs.',
        );
      }
      final value = e.value;
      if (value != null &&
          value is! String &&
          value is! num &&
          value is! bool) {
        throw FormatException('Unsupported value for $key');
      }
      if (allowedRefs.contains(key) && !names.contains(key)) {
        refs[key] = value?.toString().trim();
        continue;
      }
      // Earlier row envelopes used the extension timestamp on legacy tables.
      if (key == 'modified_at_ms' && _operationalLegacyTables.contains(table))
        continue;
      if (!names.contains(key)) {
        throw FormatException('Unsupported $table field: $key');
      }
      row[key] = value is bool ? (value ? 1 : 0) : value;
    }
    if (row[uidCol] != null && row[uidCol] != change.aggregateUid) {
      throw const FormatException('Replica row UID mismatch.');
    }
    row[uidCol] = change.aggregateUid;

    final legacy = _operationalLegacyTables.contains(table);
    for (final entry in _graphReferences.entries) {
      final wireKey = entry.value.$3;
      if (allowedRefs.contains(wireKey) &&
          refs.containsKey(wireKey) &&
          refs[wireKey] == null &&
          names.contains(entry.key)) {
        row[entry.key] = null;
      }
    }
    final isChildLine = _operationalChildLineTables.contains(table);
    final existing = await txn.query(
      table,
      where: (legacy || isChildLine)
          ? '$uidCol=?'
          : 'branch_id=? AND $uidCol=?',
      whereArgs: (legacy || isChildLine)
          ? [change.aggregateUid]
          : [branch, change.aggregateUid],
      limit: 1,
    );
    if (existing.isNotEmpty &&
        !isChildLine &&
        existing.single['branch_id'] != branch) {
      throw StateError('Replica cannot move a record between branches.');
    }

    Future<int> resolveUser(String userUid) async {
      final clean = userUid.trim();
      final numericId = RegExp(r'^\d+$').hasMatch(clean)
          ? int.tryParse(clean)
          : null;
      final rows = await txn.rawQuery(
        numericId != null
            ? 'SELECT u.user_id FROM org_users u '
                  'JOIN org_user_branches ub ON ub.user_id=u.user_id AND ub.branch_id=? '
                  'AND ub.deleted_at_ms IS NULL '
                  'WHERE (u.user_uid=? OR u.user_id=?) AND u.tenant_uid=? AND u.deleted_at_ms IS NULL LIMIT 1'
            : 'SELECT u.user_id FROM org_users u '
                  'JOIN org_user_branches ub ON ub.user_id=u.user_id AND ub.branch_id=? '
                  'AND ub.deleted_at_ms IS NULL '
                  'WHERE u.user_uid=? AND u.tenant_uid=? AND u.deleted_at_ms IS NULL LIMIT 1',
        numericId != null
            ? [branch, clean, numericId, change.tenantUid]
            : [branch, clean, change.tenantUid],
      );
      if (rows.length != 1) {
        throw StateError('Replica staff user is outside this branch.');
      }
      return rows.single['user_id'] as int;
    }

    Future<int> resolveParty(String partyUid, {String? side}) async {
      final rows = await txn.rawQuery(
        'SELECT p.party_id, p.party_type FROM mst_parties p '
        'WHERE p.party_uid=? AND p.tenant_uid=? '
        'AND (p.branch_id=? OR (p.branch_id IS NULL AND EXISTS '
        '(SELECT 1 FROM mst_party_terms pt WHERE pt.party_uid=p.party_uid '
        "AND pt.branch_id=? AND pt.state='ACTIVE' AND pt.deleted_at_ms IS NULL)))",
        [partyUid, change.tenantUid, branch, branch],
      );
      if (rows.length != 1 ||
          (side != null &&
              !{side, 'BOTH'}.contains(rows.single['party_type']))) {
        throw StateError('Replica party is outside this branch.');
      }
      return rows.single['party_id'] as int;
    }

    Future<int> resolveItem(String itemUid) async {
      final rows = await txn.rawQuery(
        'SELECT i.item_id FROM mst_items i '
        'JOIN mst_branch_items bi ON bi.item_id=i.item_id AND bi.branch_id=? '
        'WHERE i.item_uid=? AND i.tenant_uid=? LIMIT 1',
        [branch, itemUid, change.tenantUid],
      );
      if (rows.length != 1) {
        throw StateError('Replica item is outside this branch.');
      }
      return rows.single['item_id'] as int;
    }

    Future<int> resolveByBranchUid(
      String parentTable,
      String idCol,
      String parentUidCol,
      String uid,
    ) async {
      final rows = await txn.query(
        parentTable,
        columns: [idCol],
        where: 'branch_id=? AND $parentUidCol=?',
        whereArgs: [branch, uid],
        limit: 1,
      );
      if (rows.length != 1) {
        throw StateError('Replica parent $parentTable is outside this branch.');
      }
      return rows.single[idCol] as int;
    }

    if (table == 'pos_sales') {
      // Never turn an old header-only command into a zero-value invoice.
      if (existing.isEmpty &&
          (!row.containsKey('total_paise') ||
              !row.containsKey('sub_total_paise'))) {
        throw const ReplicaHold('incomplete_invoice_projection');
      }
      if ((refs['customer_uid'] ?? '').isNotEmpty)
        row['customer_id'] = await resolveParty(
          refs['customer_uid']!,
          side: 'CUSTOMER',
        );
      if ((refs['resource_uid'] ?? '').isNotEmpty)
        row['resource_id'] = await resolveByBranchUid(
          'biz_resources',
          'resource_id',
          'resource_uid',
          refs['resource_uid']!,
        );
    } else if (table == 'pos_sale_lines') {
      final uid = refs['sale_uid'];
      if (uid == null || uid.isEmpty)
        throw const FormatException('Sale line requires sale_uid');
      row['sale_id'] = await resolveByBranchUid(
        'pos_sales',
        'sale_id',
        'sale_uid',
        uid,
      );
      if ((refs['item_uid'] ?? '').isNotEmpty)
        row['item_id'] = await resolveItem(refs['item_uid']!);
    } else if (table == 'inv_stock_movements') {
      final itemUid = refs['item_uid'];
      if (itemUid == null || itemUid.isEmpty) {
        throw const FormatException('Stock movement requires item_uid.');
      }
      row['item_id'] = await resolveItem(itemUid);
      final reason = row['reason'];
      final source = switch (reason) {
        'SALE' => (
          'pos_sale_lines',
          'sale_line_id',
          'sale_line_uid',
          'pos_sales',
          'sale_id',
        ),
        'PURCHASE' => (
          'pos_purchase_lines',
          'purchase_line_id',
          'purchase_line_uid',
          'pos_purchases',
          'purchase_id',
        ),
        'SALE_RETURN' || 'PURCHASE_RETURN' => (
          'pos_return_lines',
          'return_line_id',
          'return_line_uid',
          'pos_returns',
          'return_id',
        ),
        _ => null,
      };
      if (source == null) {
        throw const FormatException(
          'Document graph has an unrelated stock reason.',
        );
      }
      final sourceUid = refs[source.$3];
      final lines = await txn.rawQuery(
        'SELECT l.${source.$2},l.item_id FROM ${source.$1} l '
        'JOIN ${source.$4} p ON p.${source.$5}=l.${source.$5} '
        'WHERE p.branch_id=? AND l.${source.$3}=?',
        [branch, sourceUid],
      );
      if (lines.length != 1 || lines.single['item_id'] != row['item_id']) {
        throw StateError('Stock source line is outside this document branch.');
      }
      for (final id in ['sale_line_id', 'purchase_line_id', 'return_line_id']) {
        row[id] = id == source.$2 ? lines.single[source.$2] : null;
      }
    } else if (table == 'biz_resources') {
      final type =
          row['resource_type'] ?? existing.firstOrNull?['resource_type'];
      if (change.domain == 'order_document' && type != 'TABLE')
        throw const FormatException('Orders may only project tables');
      if (change.domain == 'asset_ops' &&
          !{'ASSET', 'EQUIPMENT'}.contains(type))
        throw const FormatException('Invalid asset resource type');
    } else if (table == 'fin_cash_sessions') {
      if ((refs['opened_by_user_uid'] ?? '').isNotEmpty) {
        row['opened_by_user_id'] = await resolveUser(
          refs['opened_by_user_uid']!,
        );
      }
      if ((refs['closed_by_user_uid'] ?? '').isNotEmpty) {
        row['closed_by_user_id'] = await resolveUser(
          refs['closed_by_user_uid']!,
        );
      }
    } else if (table == 'fin_cash_entries') {
      final sUid = (row['session_uid'] ?? existing.firstOrNull?['session_uid'])
          ?.toString();
      if (sUid == null || sUid.isEmpty) {
        throw const FormatException('Cash entry requires session_uid.');
      }
      await resolveByBranchUid(
        'fin_cash_sessions',
        'cash_session_id',
        'cash_session_uid',
        sUid,
      );
      final actor = row['actor_uid'] ?? existing.firstOrNull?['actor_uid'];
      if (actor is! String || actor.isEmpty) {
        throw const FormatException('Cash entry requires a branch actor.');
      }
      await resolveUser(actor);
    } else if (table == 'fin_payments') {
      if ((refs['sale_uid'] ?? '').isNotEmpty) {
        row['sale_id'] = await resolveByBranchUid(
          'pos_sales',
          'sale_id',
          'sale_uid',
          refs['sale_uid']!,
        );
      }
      if ((refs['purchase_uid'] ?? '').isNotEmpty) {
        row['purchase_id'] = await resolveByBranchUid(
          'pos_purchases',
          'purchase_id',
          'purchase_uid',
          refs['purchase_uid']!,
        );
      }
      if ((refs['return_uid'] ?? '').isNotEmpty) {
        row['return_id'] = await resolveByBranchUid(
          'pos_returns',
          'return_id',
          'return_uid',
          refs['return_uid']!,
        );
      }
      if ((refs['expense_uid'] ?? '').isNotEmpty) {
        row['expense_id'] = await resolveByBranchUid(
          'fin_expenses',
          'expense_id',
          'expense_uid',
          refs['expense_uid']!,
        );
      }
      if ((refs['cash_session_uid'] ?? '').isNotEmpty) {
        row['cash_session_id'] = await resolveByBranchUid(
          'fin_cash_sessions',
          'cash_session_id',
          'cash_session_uid',
          refs['cash_session_uid']!,
        );
      }
    } else if (table == 'pos_purchases') {
      if ((refs['supplier_uid'] ?? '').isNotEmpty) {
        row['supplier_id'] = await resolveParty(
          refs['supplier_uid']!,
          side: 'SUPPLIER',
        );
      }
    } else if (table == 'pos_purchase_lines') {
      final pUid = refs['purchase_uid'];
      if ((pUid ?? '').isNotEmpty) {
        row['purchase_id'] = await resolveByBranchUid(
          'pos_purchases',
          'purchase_id',
          'purchase_uid',
          pUid!,
        );
      } else if (existing.isEmpty) {
        throw const FormatException('Purchase line requires purchase_uid.');
      } else {
        final parent = await txn.query(
          'pos_purchases',
          columns: ['branch_id'],
          where: 'purchase_id=?',
          whereArgs: [existing.single['purchase_id']],
          limit: 1,
        );
        if (parent.length != 1 || parent.single['branch_id'] != branch) {
          throw StateError('Purchase line parent is outside this branch.');
        }
      }
      if ((refs['item_uid'] ?? '').isNotEmpty) {
        row['item_id'] = await resolveItem(refs['item_uid']!);
      }
    } else if (table == 'pos_returns') {
      if ((refs['sale_uid'] ?? '').isNotEmpty) {
        row['sale_id'] = await resolveByBranchUid(
          'pos_sales',
          'sale_id',
          'sale_uid',
          refs['sale_uid']!,
        );
      }
      if ((refs['purchase_uid'] ?? '').isNotEmpty) {
        row['purchase_id'] = await resolveByBranchUid(
          'pos_purchases',
          'purchase_id',
          'purchase_uid',
          refs['purchase_uid']!,
        );
      }
    } else if (table == 'pos_return_lines') {
      final rUid = refs['return_uid'];
      if ((rUid ?? '').isNotEmpty) {
        row['return_id'] = await resolveByBranchUid(
          'pos_returns',
          'return_id',
          'return_uid',
          rUid!,
        );
      } else if (existing.isEmpty) {
        throw const FormatException('Return line requires return_uid.');
      } else {
        final parent = await txn.query(
          'pos_returns',
          columns: ['branch_id'],
          where: 'return_id=?',
          whereArgs: [existing.single['return_id']],
          limit: 1,
        );
        if (parent.length != 1 || parent.single['branch_id'] != branch) {
          throw StateError('Return line parent is outside this branch.');
        }
      }
      if ((refs['item_uid'] ?? '').isNotEmpty) {
        row['item_id'] = await resolveItem(refs['item_uid']!);
      }
      if ((refs['sale_line_uid'] ?? '').isNotEmpty) {
        final lines = await txn.rawQuery(
          'SELECT l.sale_line_id FROM pos_sale_lines l '
          'JOIN pos_sales s ON s.sale_id=l.sale_id '
          'WHERE s.branch_id=? AND l.sale_line_uid=? LIMIT 1',
          [branch, refs['sale_line_uid']],
        );
        if (lines.length != 1) {
          throw StateError('Replica sale line is outside this branch.');
        }
        row['sale_line_id'] = lines.single['sale_line_id'];
      }
      if ((refs['purchase_line_uid'] ?? '').isNotEmpty) {
        final lines = await txn.rawQuery(
          'SELECT l.purchase_line_id FROM pos_purchase_lines l '
          'JOIN pos_purchases p ON p.purchase_id=l.purchase_id '
          'WHERE p.branch_id=? AND l.purchase_line_uid=? LIMIT 1',
          [branch, refs['purchase_line_uid']],
        );
        if (lines.length != 1) {
          throw StateError('Replica purchase line is outside this branch.');
        }
        row['purchase_line_id'] = lines.single['purchase_line_id'];
      }
    } else if (table == 'ops_work_items') {
      final allowedSources = _operationalWorkItemSources[change.domain];
      final sourceKind =
          (row['source_kind'] ?? existing.firstOrNull?['source_kind'])
              ?.toString();
      if (allowedSources == null || !allowedSources.contains(sourceKind)) {
        throw FormatException(
          '${change.domain} replica cannot mutate ops_work_items($sourceKind).',
        );
      }
    } else if (table == 'ops_document_steps') {
      final allowedSteps = _operationalStepKinds[change.domain];
      final stepKind = (row['step_kind'] ?? existing.firstOrNull?['step_kind'])
          ?.toString();
      if (allowedSteps == null || !allowedSteps.contains(stepKind)) {
        throw FormatException(
          '${change.domain} replica cannot mutate ops_document_steps($stepKind).',
        );
      }
    } else if (table.startsWith('hrm_')) {
      final uUid = (row['user_uid'] ?? existing.firstOrNull?['user_uid'])
          ?.toString();
      if (uUid == null || uUid.isEmpty) {
        throw const FormatException('Staff HR record requires user_uid.');
      }
      await resolveUser(uUid);
    } else if (table == 'crd_obligations') {
      final pUid = (row['party_uid'] ?? existing.firstOrNull?['party_uid'])
          ?.toString();
      final side = (row['side'] ?? existing.firstOrNull?['side'])?.toString();
      if (pUid == null ||
          pUid.isEmpty ||
          !{'RECEIVABLE', 'PAYABLE'}.contains(side)) {
        throw const FormatException('Obligation requires party_uid and side.');
      }
      await resolveParty(
        pUid,
        side: side == 'RECEIVABLE' ? 'CUSTOMER' : 'SUPPLIER',
      );
      if (existing.isNotEmpty &&
          row.containsKey('principal_paise') &&
          row['principal_paise'] != existing.single['principal_paise'] &&
          change.domain != 'sales_document') {
        throw StateError(
          'Obligation original principal_paise cannot be overwritten.',
        );
      }
    } else if (table == 'crd_allocations') {
      final obUid =
          (row['obligation_uid'] ?? existing.firstOrNull?['obligation_uid'])
              ?.toString();
      if (obUid == null || obUid.isEmpty) {
        throw const FormatException('Allocation requires obligation_uid.');
      }
      final obs = await txn.query(
        'crd_obligations',
        columns: ['record_uid'],
        where: 'branch_id=? AND record_uid=?',
        whereArgs: [branch, obUid],
        limit: 1,
      );
      if (obs.length != 1) {
        throw StateError('Replica obligation is outside this branch.');
      }
    }

    // A sales_document graph only embeds fin_cash_sessions as a parent FK
    // context for fin_payments; cash_register owns drawer lifecycle updates.
    // Never overwrite or reject an already-existing (especially CLOSED) local
    // cash session when replaying a sales_document snapshot/change.
    if (change.domain == 'sales_document' &&
        table == 'fin_cash_sessions' &&
        existing.isNotEmpty) {
      return;
    }

    // Immutability & tombstone protection for posted / ledger / confirmed facts.
    final isAppendOnlyLedger =
        table == 'fin_cash_entries' ||
        table == 'crd_allocations' ||
        table == 'inv_stock_movements';
    var postedLine = false;
    if (isChildLine && existing.isNotEmpty && !allowDraftLineEdits) {
      final parent = switch (table) {
        'pos_sale_lines' => ('pos_sales', 'sale_id'),
        'pos_purchase_lines' => ('pos_purchases', 'purchase_id'),
        _ => ('pos_returns', 'return_id'),
      };
      final source = await txn.query(
        parent.$1,
        columns: ['status', 'branch_id'],
        where: '${parent.$2}=?',
        whereArgs: [existing.single[parent.$2]],
        limit: 1,
      );
      if (source.length != 1 || source.single['branch_id'] != branch) {
        throw StateError('Existing line parent is outside this branch.');
      }
      postedLine = source.single['status'] == 'POSTED';
    }
    final isPostedImmutable =
        postedLine ||
        (table == 'fin_cash_sessions' &&
            existing.firstOrNull?['status'] == 'CLOSED') ||
        (table == 'fin_payments' &&
            existing.firstOrNull?['payment_status'] == 'CONFIRMED') ||
        ((table == 'pos_sales' ||
                table == 'pos_purchases' ||
                table == 'pos_returns') &&
            existing.firstOrNull?['status'] == 'POSTED') ||
        (table == 'hrm_staff_pay_lines' &&
            existing.firstOrNull?['state'] == 'POSTED');

    final retiredLine = saleRevision && table == 'pos_sale_lines' &&
        existing.isNotEmpty && existing.single['sale_id'] == row['sale_id'] &&
        agg['deleted'] == true && row['deleted_at_ms'] != null;
    if ((isAppendOnlyLedger || isPostedImmutable) && !retiredLine &&
        (agg['deleted'] == true || row['deleted_at_ms'] != null)) {
      // A released bill can replay a line removed while it was still held.
      // Keep the existing deletion and continue applying the feed.
      if (postedLine &&
          table == 'pos_sale_lines' &&
          existing.single['deleted_at_ms'] != null &&
          existing.single['sale_id'] == row['sale_id']) {
        return;
      }
      throw StateError(
        'Posted/ledger $table facts require a compensating event, not deletion.',
      );
    }
    if ((isAppendOnlyLedger || isPostedImmutable) && existing.isNotEmpty) {
      // When InventoryDomainAdapter receives an inv_stock_movement before its
      // parent sales/purchase/return document arrives, it stores an unlinked
      // ADJUSTMENT placeholder tagged with '[SALE]'/'[PURCHASE]'/'[*_RETURN]'.
      // Once the owning document graph arrives with the resolved line FK and
      // identical item + qty_delta_milli, promote that placeholder to its real
      // linked movement row instead of rejecting it as a ledger mutation.
      final isPromotingStockPlaceholder =
          table == 'inv_stock_movements' &&
          existing.single['reason'] == 'ADJUSTMENT' &&
          existing.single['sale_line_id'] == null &&
          existing.single['purchase_line_id'] == null &&
          existing.single['return_line_id'] == null &&
          existing.single['item_id'] == row['item_id'] &&
          existing.single['qty_delta_milli'] == row['qty_delta_milli'] &&
          const {
            'SALE',
            'PURCHASE',
            'SALE_RETURN',
            'PURCHASE_RETURN',
          }.contains(row['reason']) &&
          (row['sale_line_id'] != null ||
              row['purchase_line_id'] != null ||
              row['return_line_id'] != null) &&
          '${existing.single['notes'] ?? ''}'.startsWith('[${row['reason']}]');
      if (!isPromotingStockPlaceholder) {
        const metaKeys = {
          'record_version',
          'modified_at_ms',
          'row_version',
          'last_updated',
          'sync_status',
        };
        // Allow overall bill discount adjustment or posted-bill VOID transition
        // synced inside a sales_document graph.
        final allowedMutableKeys =
            change.domain == 'sales_document' && table == 'pos_sales'
            ? {'discount_paise', 'total_paise', 'status', 'notes',
                if (saleRevision) ...{'customer_id', 'sub_total_paise', 'tax_paise', 'posted_at_ms'}}
            : saleRevision && table == 'pos_sale_lines'
            ? {'customer_price_override', 'customer_price_version',
                if (retiredLine) 'deleted_at_ms'}
            : change.domain == 'sales_document' && table == 'fin_payments'
            ? {'amount_paise', 'payment_status', 'reference_code', if (saleRevision) 'method'}
            : const <String>{};
        bool sameFactValue(String key, Object? incoming, Object? current) {
          if (incoming == current) return true;
          // MySQL DATETIME truncates sub-second milliseconds to .000 when
          // projecting historical timestamps back in snapshots.
          if (key.endsWith('_at_ms') && incoming is int && current is int) {
            return (incoming ~/ 1000) == (current ~/ 1000);
          }
          if ((key == 'reference_code' || key == 'notes') &&
              (incoming == null || '$incoming'.trim().isEmpty) &&
              (current == null || '$current'.trim().isEmpty)) {
            return true;
          }
          return false;
        }

        var hasAllowedAdjustment = false;
        for (final e in row.entries) {
          if (metaKeys.contains(e.key) ||
              sameFactValue(e.key, e.value, existing.single[e.key])) {
            continue;
          }
          if (allowedMutableKeys.contains(e.key)) {
            if (table == 'pos_sales' && e.key == 'status' && e.value != 'VOID') {
              throw StateError(
                'Posted/ledger $table facts require a compensating event (${e.key}).',
              );
            }
            hasAllowedAdjustment = true;
            continue;
          }
          throw StateError(
            'Posted/ledger $table facts require a compensating event (${e.key}).',
          );
        }
        if (!hasAllowedAdjustment &&
            !(saleRevision && existing.single['sync_status'] == 'NOT_SYNCED')) {
          return;
        }
      }
    }

    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    if (agg['deleted'] == true) {
      row['deleted_at_ms'] = now;
    }
    if (!isChildLine) {
      row['branch_id'] = branch;
    }
    if (legacy) {
      row['last_updated'] = now;
      row['row_version'] = existing.isEmpty
          ? 1
          : (existing.single['row_version'] as int) + 1;
      row['sync_status'] = 'SYNCED';
    } else {
      row['modified_at_ms'] = now;
      row.putIfAbsent('record_version', () => change.revision);
    }
    if (existing.isEmpty) {
      await txn.insert(table, row);
    } else {
      await txn.update(
        table,
        row,
        where: isChildLine ? '$uidCol=?' : 'branch_id=? AND $uidCol=?',
        whereArgs: isChildLine
            ? [change.aggregateUid]
            : [branch, change.aggregateUid],
      );
    }
  }

  static Future<void> apply(
    Transaction txn,
    int branch,
    ReplicaChange change,
  ) async {
    if (change.aggregate.containsKey('canonical_graph')) {
      return _applyGraph(txn, branch, change);
    }
    final table = change.aggregate['table'];
    if (_relationshipTables[change.domain]?.contains(table) == true) {
      return _applyRelationship(txn, branch, change);
    }
    if (_operationalTables.containsKey(change.domain)) {
      return _applyOperational(txn, branch, change);
    }
    throw ReplicaHold('unsupported_domain:' + change.domain);
  }

  // A hosted edit retires existing lines and appends replacements. Only a
  // complete, scoped revision can change an already-posted local bill.
  static Future<bool> _prepareSaleRevision(
    Transaction txn,
    int branch,
    ReplicaChange change,
    List<ReplicaChange> entries,
    Set<String> localRows,
  ) async {
    if (change.domain != 'sales_document' || change.revision < 2) return false;
    final headers = entries.where((e) => e.aggregate['table'] == 'pos_sales');
    if (headers.length != 1 || headers.single.aggregateUid != change.aggregateUid) {
      return false;
    }
    final header = headers.single.aggregate['row'] as Map;
    if (!{'POSTED', 'VOID'}.contains(header['status']) ||
        header['sale_uid'] != change.aggregateUid || header['deleted_at_ms'] != null) {
      return false;
    }
    final saved = await txn.query('pos_sales',
        where: "branch_id=? AND sale_uid=? AND status='POSTED' AND deleted_at_ms IS NULL",
        whereArgs: [branch, change.aggregateUid]);
    if (saved.isEmpty) return false;
    final sale = saved.single;
    final lines = <int, Map>{};
    var subtotal = 0, tax = 0, discounts = 0, active = 0;
    for (final entry in entries) {
      if (entry.aggregate['table'] != 'pos_sale_lines') continue;
      final line = entry.aggregate['row'] as Map;
      final number = line['line_no'];
      if (line['sale_uid'] != change.aggregateUid ||
          line['sale_line_uid'] != entry.aggregateUid ||
          number is! int || number < 1 || lines.containsKey(number) ||
          (entry.aggregate['deleted'] == true) != (line['deleted_at_ms'] != null)) {
        throw const ReplicaHold('invalid_sale_revision');
      }
      lines[number] = line;
      if (line['deleted_at_ms'] != null) continue;
      final qty = line['qty_milli'] as int, price = line['unit_price_paise'] as int;
      final gross = (qty * price + 500) ~/ 1000;
      final discount = line['discount_paise'] as int, vat = line['tax_paise'] as int;
      if (qty <= 0 || price < 0 || discount < 0 || discount > gross || vat < 0 ||
          gross - discount + vat != line['line_total_paise']) {
        throw const ReplicaHold('invalid_sale_revision');
      }
      active++;
      subtotal += gross;
      discounts += discount;
      tax += vat;
    }
    final discount = header['discount_paise'];
    if (active == 0 || discount is! int || discount < discounts || discount > subtotal ||
        subtotal != header['sub_total_paise'] || tax != header['tax_paise'] ||
        subtotal - discount + tax != header['total_paise']) {
      throw const ReplicaHold('incomplete_invoice_projection');
    }

    // "Use Hosting" can leave local replacement UIDs occupying the same
    // (sale_id,line_no) as the accepted edit. Keep the archived command and
    // local PK. Adopt a peer UID only for an identical unreferenced line.
    final existing = await txn.rawQuery(
      'SELECT l.*,i.item_uid FROM pos_sale_lines l LEFT JOIN mst_items i ON i.item_id=l.item_id '
      'WHERE l.sale_id=? AND l.deleted_at_ms IS NULL', [sale['sale_id']],
    );
    Set<String>? discarded;
    for (final old in existing) {
      final line = lines[old['line_no']];
      if (line == null) throw const ReplicaHold('incomplete_invoice_projection');
      final uid = old['sale_line_uid'];
      if (uid == line['sale_line_uid']) continue;
      if (discarded == null) {
        discarded = <String>{};
        final archived = await txn.query('syn_replica_commands',
          columns: ['command_body'],
          where: "branch_id=? AND aggregate_kind='sales_document' AND aggregate_uid=? "
              "AND state='CONFLICT' AND deleted_at_ms IS NOT NULL AND base_revision<?",
          whereArgs: [branch, change.aggregateUid, change.revision],
          orderBy: 'local_seq DESC', limit: 1,
        );
        if (archived.isNotEmpty) {
          final body = jsonDecode(archived.single['command_body'] as String);
          if (body['action'] == 'EDIT_POSTED_BILL') {
            for (final e in body['canonical_graph']['rows'] as List) {
              if (e['table'] == 'pos_sale_lines' && e['deleted'] == false &&
                  e['row']['sale_uid'] == change.aggregateUid) {
                discarded.add(e['uid_val'] as String);
              }
            }
          }
        }
      }
      if (!discarded.contains(uid) || localRows.contains('pos_sale_lines:$uid') ||
          line['deleted_at_ms'] != null || old['sync_status'] != 'NOT_SYNCED' ||
          const ['item_uid', 'qty_milli', 'unit_price_paise', 'discount_paise',
            'tax_paise', 'line_total_paise', 'tax_rate_milli_pct'].any((k) => old[k] != line[k])) {
        throw const ReplicaHold('sale_line_conflict');
      }
      final count = await txn.rawUpdate(
        'UPDATE pos_sale_lines SET sale_line_uid=? WHERE sale_line_id=? AND sale_line_uid=? '
        'AND NOT EXISTS (SELECT 1 FROM inv_stock_movements WHERE sale_line_id=?) '
        'AND NOT EXISTS (SELECT 1 FROM pos_return_lines WHERE sale_line_id=?)',
        [line['sale_line_uid'], old['sale_line_id'], uid, old['sale_line_id'], old['sale_line_id']],
      );
      if (count != 1) throw const ReplicaHold('sale_line_conflict');
    }
    return true;
  }

  static Future<void> _applyGraph(
    Transaction txn,
    int branch,
    ReplicaChange change,
  ) async {
    final graph = change.aggregate['canonical_graph'];
    if (graph is! Map ||
        graph['version'] != 1 ||
        graph['rows'] is! List ||
        utf8.encode(jsonEncode(graph)).length > maxGraphBytes) {
      throw const FormatException('Unsupported or oversized canonical graph.');
    }
    final rows = graph['rows'] as List;
    if (rows.isEmpty || rows.length > maxGraphRows) {
      throw const FormatException('Incomplete or oversized canonical graph.');
    }
    final seen = <String>{};
    final entries = <ReplicaChange>[];
    final draftLines = <String>{};
    // Read unresolved work once, including child rows owned by another
    // pending graph. A different root UID must not hide a local proposal.
    final pending = await txn.query(
      'syn_replica_commands',
      columns: ['aggregate_kind', 'aggregate_uid', 'command_body'],
      where: "branch_id=? AND state!='APPLIED' AND deleted_at_ms IS NULL",
      whereArgs: [branch],
      limit: 10001,
    );
    final legacy = await txn.query(
      'syn_queue',
      columns: ['table_name', 'record_uid'],
      where: "branch_uid=? AND direction='PUSH' AND status!='SYNCED'",
      whereArgs: [change.branchUid],
      limit: 10001,
    );
    if (pending.length > 10000 || legacy.length > 10000) {
      throw const ReplicaHold('graph_blocked_by_local_work');
    }
    final localRoots = pending.map((c) => c['aggregate_uid']).toSet();
    final localRows = legacy
        .map((c) => '${c['table_name']}:${c['record_uid']}')
        .toSet();
    for (final command in pending) {
      final cmdDomain = '${command['aggregate_kind'] ?? ''}';
      final body = jsonDecode(command['command_body'] as String);
      final graph = body is Map ? body['canonical_graph'] : null;
      if (graph is Map && graph['rows'] is List) {
        for (final row in graph['rows'] as List) {
          if (row is! Map) continue;
          final rowTable = '${row['table'] ?? ''}';
          // Read-only shared context rows (such as an open fin_cash_sessions
          // attached to a cash sale) must never block pulling independent bills
          // from other devices sharing the same register.
          if (cmdDomain == 'sales_document' && rowTable == 'fin_cash_sessions') {
            continue;
          }
          localRows.add('$rowTable:${row['uid_val']}');
        }
      }
    }
    for (final value in rows) {
      if (value is! Map) throw const FormatException('Invalid graph row.');
      final entry = Map<String, Object?>.from(value);
      final table = entry['table'];
      final uid = entry['uid_val'];
      if (table is! String ||
          uid is! String ||
          uid.isEmpty ||
          uid.length > 128 ||
          entry['uid_col'] != _uidColumn(table) ||
          entry['row'] is! Map ||
          entry.containsKey('canonical_graph') ||
          !seen.add('$table:$uid') ||
          !(_relationshipTables[change.domain]?.contains(table) == true ||
              _operationalTables[change.domain]?.contains(table) == true)) {
        throw const FormatException('Unregistered or duplicate graph row.');
      }
      entries.add((
        sequence: change.sequence,
        domain: change.domain,
        tenantUid: change.tenantUid,
        branchUid: change.branchUid,
        aggregateUid: uid,
        baseRevision: change.baseRevision,
        revision: change.revision,
        aggregate: entry,
      ));
      final isSharedReadOnlyContext =
          change.domain == 'sales_document' && table == 'fin_cash_sessions';
      if (!isSharedReadOnlyContext &&
          (localRoots.contains(uid) || localRows.contains('$table:$uid'))) {
        throw const ReplicaHold('graph_blocked_by_local_work');
      }
      if (isSharedReadOnlyContext &&
          (localRoots.contains(uid) || localRows.contains('$table:$uid'))) {
        // Keep local pending register state intact while still applying the
        // peer's independent sales_document rows.
        entries.removeLast();
        continue;
      }
      if (_operationalChildLineTables.contains(table)) {
        final parent = switch (table) {
          'pos_sale_lines' => ('pos_sales', 'sale_id'),
          'pos_purchase_lines' => ('pos_purchases', 'purchase_id'),
          _ => ('pos_returns', 'return_id'),
        };
        final old = await txn.rawQuery(
          'SELECT p.status,p.branch_id FROM $table l JOIN ${parent.$1} p '
          'ON p.${parent.$2}=l.${parent.$2} WHERE l.${_uidColumn(table)}=?',
          [uid],
        );
        if (old.isNotEmpty &&
            old.single['branch_id'] == branch &&
            {'DRAFT', 'OPEN'}.contains(old.single['status'])) {
          draftLines.add('$table:$uid');
        }
      }
    }
    final saleRevision = await _prepareSaleRevision(txn, branch, change, entries, localRows);
    // Domain producers supply dependency order. A missing parent fails the
    // enclosing page/snapshot transaction; no child advances a cursor alone.
    for (final entry in entries) {
      final t = entry.aggregate['table'];
      final useOperational = t == 'ops_document_steps' || t == 'pos_sales';
      if (!useOperational &&
          _relationshipTables[change.domain]?.contains(t) == true) {
        await _applyRelationship(txn, branch, entry);
      } else {
        await _applyOperational(
          txn,
          branch,
          entry,
          saleRevision: saleRevision && (t == 'pos_sales' ||
              (entry.aggregate['row'] as Map)['sale_uid'] == change.aggregateUid),
          allowDraftLineEdits: draftLines.contains(
            '${entry.aggregate['table']}:${entry.aggregateUid}',
          ),
        );
      }
    }
  }
}
