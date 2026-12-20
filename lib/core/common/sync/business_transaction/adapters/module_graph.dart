part of '../business_transaction_engine.dart';

const _graphReferences = <String, (String, String, String)>{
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

/// Generic v2 domain adapter for the 14 business modules (Customers CRM,
/// Suppliers, Sales, Orders, Purchase, Returns, Cash, Credit & Dues, Expenses,
/// Employees, Branches, Assets, Reports, Dashboard).
///
/// Applies canonical aggregate payloads straight into their physical SQLite
/// tables idempotently during Device B pull or snapshot recovery.
abstract final class ModuleDomainAdapter {
  /// Restore absent peer history and correct retirement timestamps
  /// only for retired rows. Never overwrite live lines or money.
  static Future<bool> restoreRetirementTimes(
    Transaction txn, int branch, String saleUid, Object? aggregate,
  ) async {
    if (aggregate is! Map) return false;
    final graph = aggregate['canonical_graph'];
    if (graph is! Map || graph['rows'] is! List) return false;
    final entries = (graph['rows'] as List).whereType<Map>();
    final roots = entries.where((e) => e['table'] == 'pos_sales');
    if (roots.length != 1 || roots.single['uid_val'] != saleUid) return false;
    // Admin rebase can ACK our edit at the peer revision before the pull.
    // Import only absent tombstones, never an active line or a payment.
    if (entries.length > maxGraphRows) return false;
    final scope = (await txn.rawQuery(
      "SELECT s.sale_id,b.tenant_uid,b.branch_uid FROM pos_sales s "
      "JOIN org_branches b ON b.branch_id=s.branch_id "
      "WHERE s.branch_id=? AND s.sale_uid=? AND s.status='POSTED' "
      "AND s.deleted_at_ms IS NULL",
      [branch, saleUid],
    )).firstOrNull;
    var changed = 0;
    for (final e in entries) {
      if (e['table'] != 'pos_sale_lines' || e['deleted'] != true) continue;
      final row = e['row'];
      if (row is! Map || row['sale_uid'] != saleUid ||
          row['sale_line_uid'] != e['uid_val'] || e['uid_val'] is! String) continue;
      final stamp = row['deleted_at_ms'];
      if (stamp is! int || stamp <= 0) continue;
      if (scope != null && graph['version'] == 1 &&
          e['uid_col'] == 'sale_line_uid' && row['line_no'] is int &&
          (e['uid_val'] as String).isNotEmpty) {
        final lineUid = e['uid_val'] as String;
        final blocked = await txn.rawQuery(
          "SELECT 1 FROM pos_sale_lines WHERE sale_line_uid=? OR (sale_id=? AND line_no=?) "
          "UNION ALL SELECT 1 FROM syn_queue WHERE branch_uid=? AND direction='PUSH' "
          "AND status!='SYNCED' AND record_uid=? "
          "UNION ALL SELECT 1 FROM syn_replica_commands WHERE branch_id=? "
          "AND state!='APPLIED' AND deleted_at_ms IS NULL "
          "AND (aggregate_uid=? OR instr(command_body,?)>0) LIMIT 1",
          [lineUid, scope['sale_id'], row['line_no'], scope['branch_uid'],
            lineUid, branch, saleUid, lineUid],
        );
        if (blocked.isEmpty) {
          await _applyOperational(txn, branch, (
            sequence: 0, domain: 'sales_document', aggregateUid: lineUid,
            tenantUid: scope['tenant_uid'] as String,
            branchUid: scope['branch_uid'] as String,
            baseRevision: 0, revision: 1,
            aggregate: Map<String, Object?>.from(e),
          ));
          changed++;
          continue;
        }
      }
      changed += await txn.rawUpdate(
        'UPDATE pos_sale_lines SET deleted_at_ms=? WHERE sale_line_uid=? '
        'AND deleted_at_ms IS NOT NULL AND deleted_at_ms<>? '
        'AND sale_id IN (SELECT sale_id FROM pos_sales WHERE branch_id=? AND sale_uid=?)',
        [stamp, e['uid_val'], stamp, branch, saleUid],
      );
    }
    return changed > 0;
  }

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
    // local PK. Compare local facts to the abandoned proposal, not the
    // winning edit. Only unreferenced lines can be replaced in this transaction.
    final existing = await txn.rawQuery(
      'SELECT l.*,i.item_uid FROM pos_sale_lines l LEFT JOIN mst_items i ON i.item_id=l.item_id '
      'WHERE l.sale_id=? AND l.deleted_at_ms IS NULL', [sale['sale_id']],
    );
    Map<String, Map>? discarded;
    var verifiedArchive = false;
    for (final old in existing) {
      final line = lines[old['line_no']];
      if (line == null) throw const ReplicaHold('incomplete_invoice_projection');
      final uid = old['sale_line_uid'];
      if (uid == line['sale_line_uid']) continue;
      if (discarded == null) {
        discarded = <String, Map>{};
        final archived = await txn.query('syn_replica_commands',
          columns: ['command_body', 'request_hash'],
          where: "branch_id=? AND aggregate_kind='sales_document' AND aggregate_uid=? "
              "AND state='CONFLICT' AND deleted_at_ms IS NOT NULL AND base_revision<?",
          whereArgs: [branch, change.aggregateUid, change.revision],
          orderBy: 'local_seq DESC', limit: 1,
        );
        if (archived.isNotEmpty) {
          final encoded = archived.single['command_body'] as String;
          verifiedArchive = KallahCrypto.sha256Hex(utf8.encode(encoded)) ==
              archived.single['request_hash'];
          final body = jsonDecode(encoded);
          if (body['action'] == 'EDIT_POSTED_BILL') {
            for (final e in body['canonical_graph']['rows'] as List) {
              if (e['table'] == 'pos_sale_lines' && e['deleted'] == false &&
                  e['row']['sale_uid'] == change.aggregateUid) {
                discarded[e['uid_val'] as String] = e['row'] as Map;
              }
            }
          }
        }
      }
      final proposal = discarded[uid];
      const facts = ['item_uid', 'qty_milli', 'unit_price_paise', 'discount_paise',
        'tax_paise', 'line_total_paise', 'tax_rate_milli_pct'];
      if (proposal == null || proposal['sale_line_uid'] != uid ||
          proposal['line_no'] != old['line_no'] ||
          line['item_uid'] != old['item_uid'] ||
          localRows.contains('pos_sale_lines:$uid') ||
          line['deleted_at_ms'] != null || old['sync_status'] != 'NOT_SYNCED' ||
          facts.any((k) => old[k] != proposal[k]) ||
          (!verifiedArchive && facts.any((k) => old[k] != line[k]))) {
        throw const ReplicaHold('sale_line_conflict');
      }
      final count = await txn.rawUpdate(
        'UPDATE pos_sale_lines SET sale_line_uid=?, qty_milli=?, unit_price_paise=?, '
        'discount_paise=?, tax_paise=?, line_total_paise=?, tax_rate_milli_pct=? '
        'WHERE sale_line_id=? AND sale_line_uid=? '
        'AND NOT EXISTS (SELECT 1 FROM inv_stock_movements WHERE sale_line_id=?) '
        'AND NOT EXISTS (SELECT 1 FROM pos_return_lines WHERE sale_line_id=?)',
        [line['sale_line_uid'], line['qty_milli'], line['unit_price_paise'],
         line['discount_paise'], line['tax_paise'], line['line_total_paise'],
         line['tax_rate_milli_pct'], old['sale_line_id'], uid,
         old['sale_line_id'], old['sale_line_id']],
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
