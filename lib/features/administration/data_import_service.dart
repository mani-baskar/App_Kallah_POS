import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:excel/excel.dart';
import 'package:sqflite_common/sqlite_api.dart';

import '../../core/database/app_database.dart';

// No HTTP here: all checks and all writes use the activated SQLCipher DB.
// Existing SQLite triggers capture changes for the existing sync_queue.
enum ImportType {
  units, categories, products, prices, customers, suppliers, employees, staff;

  String get title => switch (this) {
    units => 'Units',
    categories => 'Categories',
    products => 'Products',
    prices => 'Stock & Prices',
    customers => 'Customers',
    suppliers => 'Suppliers',
    employees => 'Employees',
    staff => 'Staff',
  };

  List<String> get headers => switch (this) {
    units => const ['unit_code', 'unit_name'],
    categories => const ['category_code', 'category_name'],
    products => const ['item_code', 'item_name', 'unit_code', 'category_code', 'barcode'],
    prices => const ['item_code', 'selling_price', 'cost_price', 'reorder_level', 'opening_qty'],
    customers || suppliers => const ['name', 'phone', 'tax_number'],
    employees => const ['employee_code', 'name'],
    staff => const ['staff_code', 'name'],
  };

  String get keyColumn => switch (this) {
    units => 'unit_code',
    categories => 'category_code',
    products || prices => 'item_code',
    customers || suppliers => 'phone',
    employees => 'employee_code',
    staff => 'staff_code',
  };

  List<String> get example => switch (this) {
    units => const ['SAMPLE_UNIT', 'Piece'],
    categories => const ['SAMPLE_CATEGORY', 'General'],
    products => const ['SAMPLE_PRODUCT', 'Sample product', 'SAMPLE_UNIT', 'SAMPLE_CATEGORY', ''],
    prices => const ['SAMPLE_PRODUCT', '45.00', '32.00', '5', '10'],
    customers => const ['Sample customer', 'SAMPLE_PHONE', ''],
    suppliers => const ['Sample supplier', 'SAMPLE_PHONE', ''],
    employees => const ['SAMPLE_EMPLOYEE', 'Sample employee'],
    staff => const ['SAMPLE_STAFF', 'Sample staff'],
  };
}

class ImportRecord {
  const ImportRecord(this.type, this.line, this.data);
  final ImportType type;
  final int line;
  final Map<String, String> data;
  String get key => data[type.keyColumn]!.trim();
}

class ImportDraft {
  const ImportDraft(this.name, this.rows, this.errors);
  final String name;
  final List<ImportRecord> rows;
  final List<String> errors;
  bool get valid => errors.isEmpty && rows.isNotEmpty;
}

class ImportSaved {
  const ImportSaved(this.added, this.updated);
  final int added;
  final int updated;
}

class DataImportService {
  DataImportService(this.database);

  final AppDatabase database;
  final Random _random = Random.secure();

  static const maxBytes = 12 * 1024 * 1024;
  static const maxRows = 10000;

  // Hourly system-sync may place these authoritative snapshots into
  // app_settings. If absent or NOT_SYNCED, operations FAIL CLOSED.
  static const devicePolicy = 'security.import_device_users';
  static const planPolicy = 'plan.import_limits';

  String _newUid() => List<int>.generate(16, (_) => _random.nextInt(256))
      .map((v) => v.toRadixString(16).padLeft(2, '0')).join();

  Future<String?> accessError() async {
    try {
      await database.transaction((txn) => _requireAccess(txn));
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  Future<void> _requireAccess(Transaction txn) async {
    final tenant = database.tenantUid;
    final branch = database.branchUid;
    final device = database.deviceId;
    if (tenant == null || branch == null || device == null) {
      throw StateError('Activated local identity missing.');
    }
    final activeDevice = await txn.rawQuery(
      'SELECT d.device_id FROM org_devices d JOIN org_branches b '
      'ON d.branch_id=b.branch_id WHERE d.device_id=? '
      "AND d.status='active' AND b.branch_uid=? AND b.tenant_uid=? "
      'AND b.is_active=1', [device, branch, tenant]);
    if (activeDevice.length != 1) {
      throw StateError('This device is not active in local branch roster.');
    }
    final admin = await txn.query('app_modules', columns: ['module_id'],
        where: 'module_key=? AND enabled=1 AND deleted_at_ms IS NULL',
        whereArgs: ['administration'], limit: 1);
    if (admin.isEmpty) throw StateError('Administration module disabled.');

    final policy = await txn.query('app_settings', columns: ['value_json'],
      where: 'scope_type=? AND scope_uid=? AND setting_key=? '
          'AND sync_status=? AND deleted_at_ms IS NULL',
      whereArgs: ['BRANCH', branch, devicePolicy, 'SYNCED'], limit: 1);
    if (policy.length != 1) {
      throw StateError('Hourly synced device-to-user permission is not cached locally.');
    }
    final decoded = jsonDecode(policy.single['value_json'] as String);
    if (decoded is! Map || decoded['device_users'] is! Map) {
      throw StateError('Invalid local device permission.');
    }
    final user = (decoded['device_users'] as Map)[device.toString()];
    if (user is! int || user <= 0) {
      throw StateError('Only Owner/Manager linked devices can import.');
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final eligible = await txn.rawQuery(
      'SELECT ub.role_code FROM org_user_branches ub '
      'JOIN org_users u ON u.user_id=ub.user_id '
      'JOIN org_branches b ON b.branch_id=ub.branch_id '
      'WHERE u.user_id=? AND u.tenant_uid=? AND u.status=? '
      'AND u.user_uid LIKE ? AND u.deleted_at_ms IS NULL '
      'AND ub.deleted_at_ms IS NULL AND b.branch_uid=? AND b.tenant_uid=? '
      'AND (ub.valid_from_ms IS NULL OR ub.valid_from_ms<=?) '
      'AND (ub.valid_to_ms IS NULL OR ub.valid_to_ms>=?)',
      [user, tenant, 'ACTIVE', 'system:user:%', branch, tenant, now, now]);
    if (eligible.length != 1 ||
        !const {'OWNER', 'MANAGER'}.contains(eligible.single['role_code'])) {
      throw StateError('This device has no locally verified Owner/Manager role.');
    }
  }

  Future<Map<String, int>> _readLimits(Transaction txn) async {
    final branch = database.branchUid, tenant = database.tenantUid;
    for (final scope in [
      ['BRANCH', branch],
      ['TENANT', tenant],
    ]) {
      final rows = await txn.query('app_settings', columns: ['value_json'],
        where: 'scope_type=? AND scope_uid=? AND setting_key=? '
            'AND sync_status=? AND deleted_at_ms IS NULL',
        whereArgs: [scope.first, scope.last, planPolicy, 'SYNCED'], limit: 1);
      if (rows.isEmpty) continue;
      final json = jsonDecode(rows.single['value_json'] as String);
      if (json is! Map) break;
      return {
        for (final entry in json.entries)
          if (entry.key is String && entry.value is int && entry.value >= 0)
            entry.key as String: entry.value as int,
      };
    }
    throw StateError('Hourly synced plan limits not available in local SQLite.');
  }

  Uint8List csvSample(ImportType type) => Uint8List.fromList([
    0xEF, 0xBB, 0xBF,
    ...utf8.encode(const ListToCsvConverter().convert(
        [type.headers, type.example])),
  ]);

  Uint8List excelSample() {
    final book = Excel.createExcel();
    for (final type in ImportType.values) {
      final sheet = book[type.title];
      sheet.appendRow(type.headers.map(TextCellValue.new).toList());
      sheet.appendRow(type.example.map(TextCellValue.new).toList());
    }
    if (book.tables.containsKey('Sheet1')) book.delete('Sheet1');
    final result = book.save();
    if (result == null || result.isEmpty) {
      throw StateError('Excel sample could not be created.');
    }
    return Uint8List.fromList(result);
  }

  ImportDraft inspect(String filename, Uint8List bytes, {ImportType? csvType}) {
    final errors = <String>[], records = <ImportRecord>[];
    if (bytes.isEmpty || bytes.length > maxBytes) {
      return ImportDraft(filename, const [], const ['File exceeds 12 MB or is empty.']);
    }
    try {
      if (filename.toLowerCase().endsWith('.csv') && csvType != null) {
        final csv = utf8.decode(bytes).replaceFirst('\uFEFF', '');
        final parsed = const CsvToListConverter(shouldParseNumbers: false)
            .convert(csv);
        _append(csvType, parsed, records, errors);
      } else if (filename.toLowerCase().endsWith('.xlsx') && csvType == null) {
        final book = Excel.decodeBytes(bytes);
        for (final title in book.tables.keys) {
          if (title == 'Sheet1' && book.tables[title]!.rows.isEmpty) continue;
          final matches = ImportType.values.where((e) => e.title == title);
          if (matches.isEmpty) {
            errors.add('Unsupported Excel sheet: ' + title);
            continue;
          }
          final rows = <List<dynamic>>[];
          for (final line in book.tables[title]!.rows) {
            if (line.any((cell) => cell?.value is FormulaCellValue)) {
              errors.add(title + ': formula cells are not supported.');
            }
            rows.add(line.map((cell) => cell?.value?.toString() ?? '').toList());
          }
          _append(matches.first, rows, records, errors);
        }
      } else {
        errors.add('Only .xlsx bulk or selected-module .csv is supported.');
      }
    } catch (error) {
      errors.add('File read failed: ' + error.toString());
    }
    if (records.length > maxRows) errors.add('Maximum 10,000 data rows.');
    if (records.isEmpty && errors.isEmpty) errors.add('No importable data rows.');
    return ImportDraft(filename, List.unmodifiable(records), List.unmodifiable(errors));
  }

  void _append(ImportType type, List<List<dynamic>> data,
      List<ImportRecord> out, List<String> errors) {
    if (data.isEmpty) return;
    final header = data.first.map((e) => e.toString().trim().toLowerCase()).toList();
    if (header.toSet().length != header.length ||
        header.length != type.headers.length ||
        !type.headers.every(header.contains)) {
      errors.add(type.title + ': wrong CSV/Excel columns. Download the sample.');
      return;
    }
    final seen = <String>{};
    for (var i = 1; i < data.length; i++) {
      final raw = data[i].map((e) => (e?.toString() ?? '').trim()).toList();
      if (raw.every((v) => v.isEmpty)) continue;
      if (raw.length > header.length &&
          raw.skip(header.length).any((e) => e.isNotEmpty)) {
        errors.add(type.title + ' row ' + (i + 1).toString() + ': too many fields.');
        continue;
      }
      final values = <String, String>{};
      for (var j = 0; j < header.length; j++) {
        values[header[j]] = j < raw.length ? raw[j] : '';
      }
      final row = ImportRecord(type, i + 1, values);
      final key = row.key.toLowerCase();
      final label = type.title + ' row ' + row.line.toString();
      if (key.isEmpty || key.startsWith('sample_')) {
        errors.add(label + ': fill required key and replace sample values.');
      } else if (!seen.add(key)) {
        errors.add(label + ': duplicate key in this sheet.');
      } else if (values.values.any((v) => v.length > 250)) {
        errors.add(label + ': value too long (250 maximum).');
      } else if (type == ImportType.products &&
          (values['item_name']!.isEmpty || values['unit_code']!.isEmpty)) {
        errors.add(label + ': item_name and unit_code are required.');
      } else if (type == ImportType.categories && values['category_name']!.isEmpty ||
          type == ImportType.units && values['unit_name']!.isEmpty ||
          type == ImportType.employees && values['name']!.isEmpty ||
          type == ImportType.staff && values['name']!.isEmpty) {
        errors.add(label + ': name required.');
      } else if ((type == ImportType.customers ||
          type == ImportType.suppliers) &&
          (values['name']!.isEmpty ||
           !RegExp(r'^\+?[0-9]{7,15}$').hasMatch(key))) {
        errors.add(label + ': valid name and phone required.');
      } else {
        out.add(row);
      }
    }
  }

  Future<Map<String, Object?>?> _get(Transaction txn, String table,
      String clause, List<Object?> args) async {
    final rows = await txn.query(table, where: clause, whereArgs: args, limit: 2);
    if (rows.length > 1) throw StateError('Ambiguous duplicate in ' + table);
    return rows.isEmpty ? null : rows.single;
  }

  Future<int> _branchId(Transaction txn) async {
    final row = await _get(txn, 'org_branches',
        'tenant_uid=? AND branch_uid=? AND is_active=1',
        [database.tenantUid, database.branchUid]);
    if (row == null) throw StateError('Branch not available in local SQLite.');
    return row['branch_id'] as int;
  }

  int _fixed(String raw, int digits, String field) {
    if (!RegExp(r'^[0-9]{1,12}(\.[0-9]{1,3})?$').hasMatch(raw)) {
      throw FormatException(field + ': nonnegative number expected.');
    }
    final split = raw.split('.');
    if (split.length > 1 && split[1].length > digits) {
      throw FormatException(field + ': too many decimal places.');
    }
    final scale = digits == 2 ? 100 : 1000;
    return int.parse(split[0]) * scale +
        (split.length == 1 ? 0 : int.parse(split[1].padRight(digits, '0')));
  }

  Future<int> _activeCount(Transaction txn, String quota) async {
    final tenant = database.tenantUid;
    final branchId = await _branchId(txn);
    late final String sql;
    late final List<Object?> args;
    switch (quota) {
      case 'units':
        sql = 'SELECT COUNT(*) AS n FROM mst_units WHERE is_active=1 AND deleted_at_ms IS NULL';
        args = [];
      case 'categories':
        sql = 'SELECT COUNT(*) AS n FROM mst_categories WHERE tenant_uid=? AND is_active=1 AND deleted_at_ms IS NULL';
        args = [tenant];
      case 'products':
        sql = 'SELECT COUNT(*) AS n FROM mst_items WHERE tenant_uid=? AND is_active=1 AND deleted_at_ms IS NULL';
        args = [tenant];
      case 'customers':
        sql = "SELECT COUNT(*) AS n FROM mst_parties WHERE tenant_uid=? AND is_active=1 AND deleted_at_ms IS NULL AND party_type IN ('CUSTOMER','BOTH')";
        args = [tenant];
      case 'suppliers':
        sql = "SELECT COUNT(*) AS n FROM mst_parties WHERE tenant_uid=? AND is_active=1 AND deleted_at_ms IS NULL AND party_type IN ('SUPPLIER','BOTH')";
        args = [tenant];
      case 'employees':
        sql = 'SELECT COUNT(*) AS n FROM org_user_branches ub JOIN org_users u ON u.user_id=ub.user_id WHERE ub.branch_id=? AND ub.deleted_at_ms IS NULL AND u.deleted_at_ms IS NULL AND u.status=?';
        args = [branchId, 'ACTIVE'];
      default:
        throw StateError('Unknown plan quota.');
    }
    final result = await txn.rawQuery(sql, args);
    return result.single['n'] as int;
  }

  String _quotaFor(ImportType type) =>
      type == ImportType.staff ? 'employees' : type.name;

  Future<bool> _isExisting(Transaction txn, ImportRecord row) async {
    final tenant = database.tenantUid, value = row.key;
    switch (row.type) {
      case ImportType.units:
        return await _get(txn, 'mst_units', 'unit_code=? AND deleted_at_ms IS NULL', [value]) != null;
      case ImportType.categories:
        return await _get(txn, 'mst_categories',
            'tenant_uid=? AND category_code=? AND deleted_at_ms IS NULL',
            [tenant, value]) != null;
      case ImportType.products:
        return await _get(txn, 'mst_items',
            'tenant_uid=? AND item_code=? AND deleted_at_ms IS NULL',
            [tenant, value]) != null;
      case ImportType.prices:
        final item = await _get(txn, 'mst_items',
            'tenant_uid=? AND item_code=? AND deleted_at_ms IS NULL',
            [tenant, value]);
        if (item == null) throw StateError('Unknown product: ' + value);
        final currentPrice = await _get(txn, 'mst_branch_items',
            'branch_id=? AND item_id=? AND deleted_at_ms IS NULL',
            [await _branchId(txn), item['item_id']]);
        return currentPrice != null;
      case ImportType.customers:
      case ImportType.suppliers:
        final old = await _get(txn, 'mst_parties',
            'tenant_uid=? AND phone=? AND deleted_at_ms IS NULL',
            [tenant, value]);
        return old != null && (old['party_type'] == 'BOTH' ||
            old['party_type'] ==
                (row.type == ImportType.customers ? 'CUSTOMER' : 'SUPPLIER'));
      case ImportType.employees:
      case ImportType.staff:
        return await _get(txn, 'org_users',
            'tenant_uid=? AND user_uid=? AND deleted_at_ms IS NULL',
            [tenant, _profileUid(row)]) != null;
    }
  }

  String _profileUid(ImportRecord row) =>
      'import:' + row.type.name + ':' + database.tenantUid! + ':' + row.key;

  Future<ImportSaved> commit(ImportDraft draft) async {
    if (!draft.valid) throw StateError('Resolve file errors before importing.');
    return database.transaction((txn) async {
      await _requireAccess(txn);
      final limits = await _readLimits(txn);
      final counts = <String, int>{};
      var added = 0, updated = 0;
      final sorted = List<ImportRecord>.from(draft.rows)
        ..sort((a, b) => a.type.index.compareTo(b.type.index));
      for (final row in sorted) {
        final quota = _quotaFor(row.type);
        final existed = await _isExisting(txn, row);
        if (row.type != ImportType.prices) {
          counts[quota] ??= await _activeCount(txn, quota);
          if (!existed) {
            final max = limits[quota];
            if (max == null) {
              throw StateError('No locally synced plan limit for ' + quota);
            }
            if (counts[quota]! >= max) {
              throw StateError('Local plan limit reached: ' + quota +
                  ' (' + counts[quota].toString() + '/' + max.toString() + ').');
            }
            counts[quota] = counts[quota]! + 1;
          }
        }
        await _saveRow(txn, row);
        if (existed) { updated++; } else { added++; }
      }
      return ImportSaved(added, updated);
    });
  }

  Future<void> _saveRow(Transaction txn, ImportRecord row) async {
    final d = row.data, tenant = database.tenantUid!;
    switch (row.type) {
      case ImportType.units:
        final old = await _get(txn, 'mst_units', 'unit_code=? AND deleted_at_ms IS NULL', [row.key]);
        if (old == null) {
          await txn.insert('mst_units', {
            'unit_uid': _newUid(), 'unit_code': row.key,
            'unit_name': d['unit_name'], 'is_active': 1,
          });
        } else {
          await txn.update('mst_units', {'unit_name': d['unit_name']},
              where: 'unit_id=?', whereArgs: [old['unit_id']]);
        }
      case ImportType.categories:
        final old = await _get(txn, 'mst_categories',
            'tenant_uid=? AND category_code=? AND deleted_at_ms IS NULL',
            [tenant, row.key]);
        if (old == null) {
          await txn.insert('mst_categories', {
            'category_uid': _newUid(), 'tenant_uid': tenant,
            'category_code': row.key, 'name': d['category_name'],
          });
        } else {
          await txn.update('mst_categories', {'name': d['category_name']},
              where: 'category_id=?', whereArgs: [old['category_id']]);
        }
      case ImportType.products:
        final unit = await _get(txn, 'mst_units',
            'unit_code=? AND is_active=1 AND deleted_at_ms IS NULL',
            [d['unit_code']]);
        if (unit == null) throw StateError('Unknown unit: ' + d['unit_code']!);
        Map<String, Object?>? category;
        final cat = d['category_code']!;
        if (cat.isNotEmpty) {
          category = await _get(txn, 'mst_categories',
              'tenant_uid=? AND category_code=? AND deleted_at_ms IS NULL',
              [tenant, cat]);
          if (category == null) throw StateError('Unknown category: ' + cat);
        }
        final barcode = d['barcode']!;
        if (barcode.isNotEmpty) {
          final clash = await txn.query('mst_items', columns: ['item_id'],
              where: 'tenant_uid=? AND barcode=? AND item_code!=? '
                  'AND deleted_at_ms IS NULL',
              whereArgs: [tenant, barcode, row.key], limit: 1);
          if (clash.isNotEmpty) throw StateError('Barcode conflict: ' + barcode);
        }
        final values = <String, Object?>{
          'item_name': d['item_name'], 'unit_id': unit['unit_id'],
          'category_id': category?['category_id'],
          'barcode': barcode.isEmpty ? null : barcode,
        };
        final old = await _get(txn, 'mst_items',
            'tenant_uid=? AND item_code=? AND deleted_at_ms IS NULL',
            [tenant, row.key]);
        if (old == null) {
          await txn.insert('mst_items', {
            ...values, 'item_uid': _newUid(), 'tenant_uid': tenant,
            'item_code': row.key, 'item_type': 'PRODUCT',
          });
        } else {
          if (old['item_type'] != 'PRODUCT') {
            throw StateError('Cannot replace service with product: ' + row.key);
          }
          await txn.update('mst_items', values,
              where: 'item_id=?', whereArgs: [old['item_id']]);
        }
      case ImportType.prices:
        final item = await _get(txn, 'mst_items',
            'tenant_uid=? AND item_code=? AND deleted_at_ms IS NULL',
            [tenant, row.key]);
        if (item == null) throw StateError('Unknown product in prices: ' + row.key);
        final branch = await _branchId(txn);
        final old = await _get(txn, 'mst_branch_items',
            'branch_id=? AND item_id=? AND deleted_at_ms IS NULL',
            [branch, item['item_id']]);
        final values = <String, Object?>{
          'selling_price_paise': _fixed(d['selling_price']!, 2, 'selling_price'),
          'cost_price_paise': _fixed(d['cost_price']!, 2, 'cost_price'),
          'reorder_level_milli': _fixed(d['reorder_level']!, 3, 'reorder_level'),
        };
        if (old == null) {
          await txn.insert('mst_branch_items', {
            ...values, 'branch_item_uid': _newUid(),
            'branch_id': branch, 'item_id': item['item_id'],
          });
        } else {
          await txn.update('mst_branch_items', values,
              where: 'branch_item_id=?', whereArgs: [old['branch_item_id']]);
        }
        final opening = d['opening_qty']!;
        if (opening.isNotEmpty) {
          final qty = _fixed(opening, 3, 'opening_qty');
          if (qty > 0) {
            final prior = await txn.query('inv_stock_movements',
                columns: ['movement_id'],
                where: 'branch_id=? AND item_id=? AND deleted_at_ms IS NULL',
                whereArgs: [branch, item['item_id']], limit: 1);
            if (prior.isNotEmpty) {
              throw StateError('Opening stock already exists for ' + row.key +
                  '. Remove opening_qty when updating prices.');
            }
            await txn.insert('inv_stock_movements', {
              'movement_uid': _newUid(), 'branch_id': branch,
              'item_id': item['item_id'], 'reason': 'OPENING',
              'qty_delta_milli': qty,
              'movement_at_ms': DateTime.now().millisecondsSinceEpoch,
              'notes': 'Imported opening stock',
            });
          }
        }
      case ImportType.customers:
      case ImportType.suppliers:
        final old = await _get(txn, 'mst_parties',
            'tenant_uid=? AND phone=? AND deleted_at_ms IS NULL',
            [tenant, row.key]);
        final wanted = row.type == ImportType.customers ? 'CUSTOMER' : 'SUPPLIER';
        final partyType = old != null && old['party_type'] != wanted
            ? 'BOTH' : wanted;
        final values = <String, Object?>{
          'party_name': d['name'], 'phone': row.key,
          'tax_number': d['tax_number']!.isEmpty ? null : d['tax_number'],
          'party_type': partyType,
        };
        if (old == null) {
          await txn.insert('mst_parties', {
            ...values, 'party_uid': _newUid(), 'tenant_uid': tenant,
            'branch_id': await _branchId(txn),
          });
        } else {
          await txn.update('mst_parties', values,
              where: 'party_id=?', whereArgs: [old['party_id']]);
        }
      case ImportType.employees:
      case ImportType.staff:
        // Profile import is not login provisioning or a role-granting API.
        final uid = _profileUid(row);
        final old = await _get(txn, 'org_users',
            'user_uid=? AND tenant_uid=? AND deleted_at_ms IS NULL',
            [uid, tenant]);
        late final int userId;
        if (old == null) {
          // Keep local profiles in a negative ID range. Hosting roster
          // reserves positive user IDs; a later system sync must not collide.
          final minima = await txn.rawQuery(
              'SELECT COALESCE(MIN(user_id),0) AS minimum FROM org_users');
          final smallest = minima.single['minimum'] as int;
          userId = smallest <= 0 ? smallest - 1 : -1;
          await txn.insert('org_users', {
            'user_id': userId,
            'user_uid': uid, 'tenant_uid': tenant,
            'display_name': d['name'], 'status': 'ACTIVE',
          });
        } else {
          userId = old['user_id'] as int;
          await txn.update('org_users', {'display_name': d['name']},
              where: 'user_id=?', whereArgs: [userId]);
        }
        final branch = await _branchId(txn);
        final membership = await _get(txn, 'org_user_branches',
            'user_id=? AND branch_id=? AND deleted_at_ms IS NULL',
            [userId, branch]);
        if (membership == null) {
          await txn.insert('org_user_branches', {
            'user_branch_uid': _newUid(),
            'user_id': userId, 'branch_id': branch, 'role_code': 'EMPLOYEE',
          });
        }
    }
  }
}


// Sales-only import contract. The existing Administration ImportType catalogue,
// shop-setup workbook and commit flow are deliberately unchanged.
class SalesHistoryDraft {
  const SalesHistoryDraft(this.filename, this.rows, this.errors);
  final String filename;
  final List<Map<String, String>> rows;
  final List<String> errors;
  bool get valid => rows.isNotEmpty && errors.isEmpty;
}

extension SalesHistoryImport on DataImportService {
  static const _headers = <String>[
    'sale_no', 'posted_date', 'item_code', 'qty', 'unit_price',
    'discount', 'tax', 'customer_phone', 'payment_method', 'paid_amount',
  ];

  Uint8List salesHistoryCsvSample() => Uint8List.fromList([
    0xEF, 0xBB, 0xBF,
    ...utf8.encode(const ListToCsvConverter().convert([
      _headers,
      ['BILL-001', '2026-01-10', 'SAMPLE_PRODUCT', '2', '15.00',
       '0', '0', '', 'CASH', '30.00'],
    ])),
  ]);

  /// No database writes. A user must review errors and explicitly confirm.
  /// Historical invoices have no stock movement on import.
  SalesHistoryDraft inspectSalesHistory(String filename, Uint8List bytes) {
    final errors = <String>[];
    final output = <Map<String, String>>[];
    if (bytes.isEmpty || bytes.length > DataImportService.maxBytes) {
      return SalesHistoryDraft(filename, const [], const [
        'File must be nonempty and at most 12 MB.',
      ]);
    }
    try {
      List<List<String>> table;
      if (filename.toLowerCase().endsWith('.csv')) {
        final csv = utf8.decode(bytes).replaceFirst('\uFEFF', '');
        table = const CsvToListConverter(shouldParseNumbers: false)
            .convert(csv)
            .map((row) => row.map((cell) => cell.toString()).toList())
            .toList();
      } else if (filename.toLowerCase().endsWith('.xlsx')) {
        final workbook = Excel.decodeBytes(bytes);
        final sheet = workbook.tables['Sales History'];
        if (sheet == null) {
          return SalesHistoryDraft(filename, const [], const [
            'Excel requires a sheet named Sales History.',
          ]);
        }
        table = [];
        for (final row in sheet.rows) {
          if (row.any((cell) => cell?.value is FormulaCellValue)) {
            errors.add('Formula cells are not supported.');
          }
          table.add(row.map((cell) => cell?.value?.toString() ?? '').toList());
        }
      } else {
        errors.add('Only .csv and .xlsx files are supported.');
        return SalesHistoryDraft(filename, const [], errors);
      }
      if (table.isEmpty) {
        errors.add('The selected file has no rows.');
        return SalesHistoryDraft(filename, const [], errors);
      }
      final columns = table.first.map((value) =>
          value.trim().toLowerCase()).toList();
      if (columns.length != _headers.length ||
          columns.toSet().length != _headers.length ||
          !_headers.every(columns.contains)) {
        errors.add('Incorrect Sales History header. Download the CSV sample.');
        return SalesHistoryDraft(filename, const [], errors);
      }
      final amount = RegExp(r'^\d{1,10}(\.\d{1,2})?$');
      final qty = RegExp(r'^\d{1,9}(\.\d{1,3})?$');
      for (var i = 1; i < table.length; i++) {
        if (output.length >= DataImportService.maxRows) {
          errors.add('Maximum 10,000 sales lines per upload.');
          break;
        }
        final values = table[i].map((value) => value.trim()).toList();
        if (values.every((v) => v.isEmpty)) continue;
        if (values.length > columns.length &&
            values.skip(columns.length).any((v) => v.isNotEmpty)) {
          errors.add('Row '+(i+1).toString()+': too many fields.');
          continue;
        }
        final row = <String, String>{
          for (var j = 0; j < columns.length; j++)
            columns[j]: j < values.length ? values[j] : '',
        };
        final prefix = 'Row '+(i+1).toString()+': ';
        if (row['sale_no']!.isEmpty || row['sale_no']!.length > 90 ||
            row['item_code']!.isEmpty || row['item_code']!.length > 100) {
          errors.add(prefix+'sale_no and item_code are required.');
        } else if (!RegExp(r'^\d{4}-\d{2}-\d{2}$')
            .hasMatch(row['posted_date']!)) {
          errors.add(prefix+'posted_date must be YYYY-MM-DD.');
        } else if (!qty.hasMatch(row['qty']!) ||
            double.parse(row['qty']!) <= 0 ||
            !amount.hasMatch(row['unit_price']!) ||
            (row['discount']!.isNotEmpty &&
                !amount.hasMatch(row['discount']!)) ||
            (row['tax']!.isNotEmpty && !amount.hasMatch(row['tax']!))) {
          errors.add(prefix+'invalid quantity, price, discount or tax.');
        } else if (row['customer_phone']!.length > 30) {
          errors.add(prefix+'customer phone is too long.');
        } else if (row['payment_method']!.isNotEmpty &&
            row['payment_method']!.toUpperCase() != 'CASH') {
          errors.add(prefix+'only CASH can be imported as confirmed; '
              'leave non-cash collection blank and reconcile separately.');
        } else if ((row['payment_method']!.isEmpty) !=
            (row['paid_amount']!.isEmpty) ||
            (row['paid_amount']!.isNotEmpty &&
              (!amount.hasMatch(row['paid_amount']!) ||
               double.parse(row['paid_amount']!) <= 0))) {
          errors.add(prefix+'payment method/amount must both be filled '
              'or both blank.');
        } else {
          output.add(row);
        }
      }
    } catch (error) {
      errors.add('Cannot read sales import: '+error.toString());
    }
    if (output.isEmpty && errors.isEmpty) errors.add('No sales lines found.');
    return SalesHistoryDraft(filename, List.unmodifiable(output),
        List.unmodifiable(errors));
  }
}
