part of '../business_transaction_engine.dart';

/// Validated `customer` domain adapter (`mst_parties` with `party_type='CUSTOMER'`).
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
