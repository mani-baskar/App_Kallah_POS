part of '../business_transaction_engine.dart';

const _operationalTables = <String, Set<String>>{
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

const _operationalLegacyTables = <String>{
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

const _operationalChildLineTables = <String>{
  'pos_sale_lines',
  'pos_purchase_lines',
  'pos_return_lines',
};

const _operationalUidColumn = <String, String>{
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

const _operationalWorkItemSources = <String, Set<String>>{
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

const _operationalStepKinds = <String, Set<String>>{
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

const _operationalReferenceKeys = <String, Set<String>>{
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

const _forbiddenLocalFkKeys = <String>{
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
Future<void> _applyOperational(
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
    // Replaying an edit must preserve the source retirement time.
    row['deleted_at_ms'] ??= now;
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
