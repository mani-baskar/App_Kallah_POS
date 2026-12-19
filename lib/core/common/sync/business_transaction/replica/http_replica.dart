part of '../business_transaction_engine.dart';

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
