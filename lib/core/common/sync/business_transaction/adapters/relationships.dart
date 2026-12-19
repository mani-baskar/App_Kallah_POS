part of '../business_transaction_engine.dart';

const _relationshipTables = <String, Set<String>>{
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
Future<void> _applyRelationship(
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
Future<void> _applyCustomerPrice(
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
