part of '../business_transaction_engine.dart';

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
    if (!(_operationalTables[domain]?.contains(table) ==
                true ||
            _relationshipTables[domain]?.contains(table) ==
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
