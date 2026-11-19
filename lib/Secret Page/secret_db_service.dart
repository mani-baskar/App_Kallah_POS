import 'dart:convert';
import 'dart:math';

import 'package:sqflite_common/sqlite_api.dart';

import '../core/database/app_database.dart';
import '../core/database/database_tables.dart';

/// Inspect and safely mutate the already-open, SQLCipher-backed POS database.
/// Never opens an independent connection, reads an encryption key, or changes schema.
class SecretDbService {
  SecretDbService(this.database, {required this.isActive});

  final AppDatabase database;
  final bool Function() isActive;

  static const editableTables = <String>{
    'mst_categories', 'mst_units', 'mst_items', 'mst_branch_items',
    'mst_parties', 'biz_resources', 'app_settings', 'app_modules',
    'app_features',
  };
  static const reservedColumns = <String>{
    'sync_status', 'row_version', 'last_updated', 'deleted_at_ms',
  };

  void _check() {
    if (!isActive()) {
      throw StateError('Secret access expired. Verify Admin OTP again.');
    }
  }

  static String quote(String name) {
    if (name.isEmpty || name.contains('\x00')) throw ArgumentError('Invalid SQLite identifier');
    return '"${name.replaceAll('"', '""')}"';
  }

  Future<List<Map<String, Object?>>> query(String sql, [List<Object?> args = const []]) async {
    _check();
    return (await (await database.open()).rawQuery(sql, args))
        .map((row) => Map<String, Object?>.from(row)).toList();
  }

  Future<List<String>> tableNames() async {
    final rows = await query(
      "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name COLLATE NOCASE",
    );
    return rows.map((e) => e['name'] as String).toList();
  }

  Future<SecretTable> table(String name) async {
    if (!(await tableNames()).contains(name)) throw StateError('Unknown SQLite table');
    final cols = await query('PRAGMA table_info(${quote(name)})');
    final count = await query('SELECT COUNT(*) AS n FROM ${quote(name)}');
    final def = await query('SELECT sql FROM sqlite_master WHERE type=? AND name=?', ['table', name]);
    final virtual = (def.first['sql'] ?? '').toString().toUpperCase().contains('VIRTUAL TABLE');
    final columns = cols.map((c) => SecretColumn(
      name: c['name'] as String,
      type: (c['type'] ?? '').toString(),
      notNull: (c['notnull'] as num? ?? 0) != 0,
      pkOrder: (c['pk'] as num? ?? 0).toInt(),
      defaultValue: c['dflt_value'],
    )).toList();
    return SecretTable(name, columns, (count.first['n'] as num).toInt(),
        virtual, editableTables.contains(name));
  }

  Future<List<SecretTable>> summary() async {
    final result = <SecretTable>[];
    for (final name in await tableNames()) {
      _check();
      result.add(await table(name));
    }
    return result;
  }

  Future<SecretPageRows> browse(String name, {
    int page = 0, int limit = 40, String search = '',
  }) async {
    if (page < 0 || limit < 1 || limit > 250) throw ArgumentError('Invalid page');
    final info = await table(name);
    final args = <Object?>[];
    var where = '';
    if (search.trim().isNotEmpty) {
      where = ' WHERE ${info.columns.map((c) => 'CAST(${quote(c.name)} AS TEXT) LIKE ?').join(' OR ')}';
      args.addAll(List.filled(info.columns.length, '%${search.trim()}%'));
    }
    final total = await query('SELECT COUNT(*) AS n FROM ${quote(name)}$where', args);
    final keys = info.primaryKeys;
    final order = keys.isEmpty ? 'rowid'
        : keys.map((e) => quote(e.name)).join(',');
    final rows = await query(
      'SELECT * FROM ${quote(name)}$where ORDER BY $order LIMIT ? OFFSET ?',
      [...args, limit, limit * page],
    );
    return SecretPageRows(rows, (total.first['n'] as num).toInt(), page, limit);
  }

  void _writeAllowed(SecretTable table) {
    _check();
    if (!table.canEdit || !DatabaseTables.tableNames.contains(table.name)) {
      throw StateError('Protected / read-only table. Financial, authentication, '
          'stock ledgers, audit and other system rows cannot be directly edited.');
    }
    if (database.deviceId == null || database.deviceId! <= 0) {
      throw StateError('A verified POS device ID is required to audit edits.');
    }
  }

  void _checkColumns(SecretTable table, Iterable<String> names, {bool insert = false}) {
    final allowed = table.columns.map((e) => e.name).toSet();
    final keys = table.primaryKeys.map((e) => e.name).toSet();
    for (final name in names) {
      if (!allowed.contains(name) || reservedColumns.contains(name) ||
          (!insert && (keys.contains(name) || name.endsWith('_uid')))) {
        throw ArgumentError('Field $name is read-only or unknown.');
      }
    }
  }

  Future<int> insert(String name, Map<String, Object?> data) async {
    final info = await table(name);
    _writeAllowed(info);
    _checkColumns(info, data.keys, insert: true);
    if (data.isEmpty) throw ArgumentError('Enter values before inserting.');
    return database.transaction((txn) async {
      _check();
      final id = await txn.rawInsert(
        'INSERT INTO ${quote(name)} (${data.keys.map(quote).join(',')}) '
        'VALUES (${List.filled(data.length, '?').join(',')})',
        data.values.toList(),
      );
      await _audit(txn, name, id.toString(), 'SECRET_INSERT', data.keys);
      _check(); // revoke the transaction if access expired during the write
      return id;
    });
  }

  Future<int> update(String name, Map<String, Object?> old,
      Map<String, Object?> changed) async {
    final info = await table(name);
    _writeAllowed(info);
    _checkColumns(info, changed.keys);
    if (changed.isEmpty) throw ArgumentError('Nothing changed.');
    final clause = _pkWhere(info, old);
    return database.transaction((txn) async {
      _check();
      final affected = await txn.rawUpdate(
        'UPDATE ${quote(name)} SET ${changed.keys.map((key) => '${quote(key)}=?').join(',')} '
        'WHERE ${clause.sql} AND row_version=? AND deleted_at_ms IS NULL',
        [...changed.values, ...clause.args, old['row_version']],
      );
      if (affected != 1) throw StateError('Record changed since it was loaded. Refresh.');
      await _audit(txn, name, clause.args.join(':'), 'SECRET_UPDATE', changed.keys);
      _check();
      return affected;
    });
  }

  /// Soft-delete: the existing database triggers forbid SQL DELETE
  /// and mark modified business rows NOT_SYNCED for eventual synchronization.
  Future<int> delete(String name, Map<String, Object?> old) async {
    final info = await table(name);
    _writeAllowed(info);
    final clause = _pkWhere(info, old);
    return database.transaction((txn) async {
      _check();
      final affected = await txn.rawUpdate(
        'UPDATE ${quote(name)} SET deleted_at_ms=? '
        'WHERE ${clause.sql} AND row_version=? AND deleted_at_ms IS NULL',
        [DateTime.now().toUtc().millisecondsSinceEpoch, ...clause.args, old['row_version']],
      );
      if (affected != 1) throw StateError('Record changed since it was loaded. Refresh.');
      await _audit(txn, name, clause.args.join(':'), 'SECRET_SOFT_DELETE',
          const ['deleted_at_ms']);
      _check();
      return affected;
    });
  }

  ({String sql, List<Object?> args}) _pkWhere(
      SecretTable info, Map<String, Object?> row) {
    final keys = info.primaryKeys;
    if (keys.isEmpty || row['row_version'] is! int ||
        keys.any((key) => !row.containsKey(key.name) || row[key.name] == null)) {
      throw StateError('Original PK and row_version are required.');
    }
    return (
      sql: keys.map((e) => '${quote(e.name)}=?').join(' AND '),
      args: keys.map((e) => row[e.name]).toList(),
    );
  }

  Future<void> _audit(Transaction txn, String entity, String id, String action,
      Iterable<String> changedColumns) async {
    final rand = Random.secure();
    final unique = List<int>.generate(12, (_) => rand.nextInt(256));
    final uid = '${DateTime.now().microsecondsSinceEpoch}-${base64UrlEncode(unique)}';
    await txn.insert('sys_audit_events', {
      'audit_uid': uid,
      'device_id': database.deviceId,
      'entity_type': entity,
      'entity_uid': id,
      'action': action,
      'event_at_ms': DateTime.now().toUtc().millisecondsSinceEpoch,
      'details_json': jsonEncode({'columns': changedColumns.toList()}),
    });
  }

  static String display(Object? value) =>
      value == null ? 'NULL' : value is List<int> ? 'BLOB ${value.length} bytes' : '$value';
}

class SecretColumn {
  const SecretColumn({
    required this.name, required this.type, required this.notNull,
    required this.pkOrder, this.defaultValue,
  });
  final String name;
  final String type;
  final bool notNull;
  final int pkOrder;
  final Object? defaultValue;
  bool get primary => pkOrder > 0;
  bool get integer => type.toUpperCase().contains('INT');
  bool get numeric => RegExp('REAL|FLOAT|DOUBLE|DECIMAL|NUMERIC')
      .hasMatch(type.toUpperCase());
  bool get blob => type.toUpperCase().contains('BLOB');
}

class SecretTable {
  const SecretTable(this.name, this.columns, this.count, this.virtual, this.writable);
  final String name;
  final List<SecretColumn> columns;
  final int count;
  final bool virtual;
  final bool writable;
  List<SecretColumn> get primaryKeys =>
      (columns.where((c) => c.primary).toList()
        ..sort((a, b) => a.pkOrder.compareTo(b.pkOrder)));
  bool get canEdit => writable && !virtual && primaryKeys.isNotEmpty;
}

class SecretPageRows {
  const SecretPageRows(this.rows, this.total, this.page, this.limit);
  final List<Map<String, Object?>> rows;
  final int total;
  final int page;
  final int limit;
  bool get hasNext => (page + 1) * limit < total;
}
