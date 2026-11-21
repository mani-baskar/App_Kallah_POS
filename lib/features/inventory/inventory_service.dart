import 'package:sqflite_common/sqlite_api.dart';

import '../../core/database/app_database.dart';
import '../administration/data_import_service.dart';

/// One branch-scoped SQLite snapshot shared by the seven Inventory tabs.
class InventorySnapshot {
  const InventorySnapshot({
    required this.products,
    required this.categories,
    required this.units,
    required this.movements,
  });

  final List<Map<String, Object?>> products;
  final List<Map<String, Object?>> categories;
  final List<Map<String, Object?>> units;
  final List<Map<String, Object?>> movements;

  List<Map<String, Object?>> get stocked => products
      .where((item) => item['branch_item_id'] != null)
      .toList(growable: false);

  List<Map<String, Object?>> get lowStock => stocked
      .where((item) {
        final qty = InventoryService.number(item['qty_milli']);
        final level = InventoryService.number(item['reorder_level_milli']);
        return qty <= 0 || (level > 0 && qty <= level);
      }).toList(growable: false);

  int get totalValuePaise => stocked.fold<int>(0, (total, item) {
    final qty = InventoryService.number(item['qty_milli']);
    final cost = InventoryService.number(item['cost_price_paise']);
    return total + (qty * cost ~/ 1000);
  });
}

/// Product/category/unit/price writes reuse the approved Administration import
/// path, including plan limits, local role verification and sync triggers.
class InventoryService {
  const InventoryService(this.database);

  final AppDatabase database;

  static int number(Object? value) =>
      value is int ? value : value is num ? value.toInt() : 0;

  static String quantity(int milli) {
    final sign = milli < 0 ? '-' : '';
    final abs = milli.abs();
    final whole = abs ~/ 1000;
    final rest = abs % 1000;
    if (rest == 0) return '$sign$whole';
    final fraction = rest.toString().padLeft(3, '0')
        .replaceFirst(RegExp(r'0+
  }

  static String rupees(int paise) =>
      '₹${(paise / 100).toStringAsFixed(2)}';

  /// Quantities use SQLite's existing fixed 3-decimal milli units, never doubles.
  static int parseMilli(String input) {
    final value = input.trim();
    if (!RegExp(r'^\d{1,9}(\.\d{1,3})?$').hasMatch(value)) {
      throw const FormatException('Enter a quantity with up to 3 decimals.');
    }
    final parts = value.split('.');
    return int.parse(parts.first) * 1000 +
        (parts.length == 1
            ? 0
            : int.parse(parts.last.padRight(3, '0')));
  }

  Future<InventorySnapshot> load() async {
    final tenant = database.tenantUid;
    final branch = database.branchUid;
    if (tenant == null || tenant.isEmpty ||
        branch == null || branch.isEmpty) {
      throw StateError('Activate a tenant and branch to view Inventory.');
    }
    return database.transaction((Transaction txn) async {
      final branches = await txn.query('org_branches',
        columns: ['branch_id'],
        where: 'tenant_uid=? AND branch_uid=? AND is_active=1 '
            'AND deleted_at_ms IS NULL',
        whereArgs: [tenant, branch], limit: 1);
      if (branches.length != 1) {
        throw StateError('Active branch missing from local SQLite.');
      }
      final branchId = branches.single['branch_id'] as int;
      final products = await txn.rawQuery('''
SELECT i.item_id, i.item_code, i.item_name, i.barcode, i.item_type,
       u.unit_code, u.unit_name, c.category_code, c.name AS category_name,
       bi.branch_item_id, bi.selling_price_paise, bi.cost_price_paise,
       bi.reorder_level_milli, bi.is_available,
       COALESCE(SUM(m.qty_delta_milli), 0) AS qty_milli
FROM mst_items i
JOIN mst_units u ON u.unit_id=i.unit_id AND u.deleted_at_ms IS NULL
LEFT JOIN mst_categories c ON c.category_id=i.category_id
  AND c.tenant_uid=i.tenant_uid AND c.deleted_at_ms IS NULL
LEFT JOIN mst_branch_items bi ON bi.item_id=i.item_id
  AND bi.branch_id=? AND bi.deleted_at_ms IS NULL
LEFT JOIN inv_stock_movements m ON m.item_id=i.item_id
  AND m.branch_id=? AND m.deleted_at_ms IS NULL
WHERE i.tenant_uid=? AND i.deleted_at_ms IS NULL
  AND i.is_active=1 AND i.item_type='PRODUCT'
GROUP BY i.item_id
ORDER BY i.item_name COLLATE NOCASE
''', [branchId, branchId, tenant]);
      final categories = await txn.query('mst_categories',
        columns: ['category_code', 'name', 'parent_category_id'],
        where: 'tenant_uid=? AND is_active=1 AND deleted_at_ms IS NULL',
        whereArgs: [tenant], orderBy: 'sort_order, name COLLATE NOCASE');
      final units = await txn.query('mst_units',
        columns: ['unit_code', 'unit_name', 'decimal_precision'],
        where: 'is_active=1 AND deleted_at_ms IS NULL',
        orderBy: 'unit_name COLLATE NOCASE');
      final movements = await txn.rawQuery('''
SELECT m.movement_uid, m.item_id, m.reason, m.qty_delta_milli,
       m.movement_at_ms, m.notes, i.item_name, i.item_code, u.unit_code
FROM inv_stock_movements m
JOIN mst_items i ON i.item_id=m.item_id AND i.tenant_uid=?
JOIN mst_units u ON u.unit_id=i.unit_id
WHERE m.branch_id=? AND m.deleted_at_ms IS NULL
ORDER BY m.movement_at_ms DESC, m.movement_id DESC LIMIT 200
''', [tenant, branchId]);
      return InventorySnapshot(
        products: products, categories: categories,
        units: units, movements: movements,
      );
    });
  }

  Future<void> saveMaster(ImportType type, Map<String, String> fields) async {
    if (!const {
      ImportType.products, ImportType.categories, ImportType.units,
      ImportType.prices,
    }.contains(type)) {
      throw ArgumentError('Not an Inventory master import type.');
    }
    for (final key in type.headers) {
      if (!fields.containsKey(key)) {
        throw FormatException('Missing required field: $key');
      }
    }
    if (fields[type.keyColumn]!.trim().isEmpty) {
      throw const FormatException('A code is required.');
    }
    if (type == ImportType.products &&
        (fields['item_name']!.trim().isEmpty ||
         fields['unit_code']!.trim().isEmpty)) {
      throw const FormatException('Product name and unit are required.');
    }
    if (type == ImportType.categories &&
        fields['category_name']!.trim().isEmpty) {
      throw const FormatException('Category name is required.');
    }
    if (type == ImportType.units &&
        fields['unit_name']!.trim().isEmpty) {
      throw const FormatException('Unit name is required.');
    }
    final record = ImportRecord(type, 1, fields);
    await DataImportService(database).commit(ImportDraft(
      'Inventory single-record save', [record], const [],
    ));
  }

  /// A physical count posts only the difference: previous movements remain
  /// immutable. This requires an existing branch-item price record.
  Future<int> countAndAdjust({
    required int itemId,
    required int countedMilli,
    required String reason,
  }) async {
    if (countedMilli < 0 || reason.trim().length < 4 ||
        reason.trim().length > 300) {
      throw const FormatException('Count must be nonnegative and a reason (4–300 characters) is required.');
    }
    // Reuse the existing fail-closed, locally synced Owner/Manager verification.
    final denied = await DataImportService(database).accessError();
    if (denied != null) throw StateError(denied);

    final tenant = database.tenantUid;
    final branch = database.branchUid;
    if (tenant == null || branch == null) {
      throw StateError('Activated branch is required.');
    }
    return database.transaction((txn) async {
      final rows = await txn.rawQuery('''
SELECT bi.branch_id FROM mst_branch_items bi
JOIN org_branches b ON b.branch_id=bi.branch_id
JOIN mst_items i ON i.item_id=bi.item_id
WHERE bi.item_id=? AND b.branch_uid=? AND b.tenant_uid=?
 AND i.tenant_uid=? AND i.item_type='PRODUCT' AND i.is_active=1
 AND b.is_active=1 AND bi.deleted_at_ms IS NULL
 AND i.deleted_at_ms IS NULL AND b.deleted_at_ms IS NULL
LIMIT 1
''', [itemId, branch, tenant, tenant]);
      if (rows.length != 1) {
        throw StateError('Set this product\'s branch price before adjusting stock.');
      }
      final branchId = rows.single['branch_id'] as int;
      final balanceRows = await txn.rawQuery(
        'SELECT COALESCE(SUM(qty_delta_milli),0) AS balance '
        'FROM inv_stock_movements WHERE branch_id=? AND item_id=? '
        'AND deleted_at_ms IS NULL', [branchId, itemId]);
      final balance = number(balanceRows.single['balance']);
      final delta = countedMilli - balance;
      if (delta == 0) return 0;
      final uid = (await txn.rawQuery(
        'SELECT lower(hex(randomblob(16))) AS uid',
      )).single['uid'] as String;
      await txn.insert('inv_stock_movements', {
        'movement_uid': uid,
        'branch_id': branchId,
        'item_id': itemId,
        'reason': 'ADJUSTMENT',
        'qty_delta_milli': delta,
        'movement_at_ms': DateTime.now().millisecondsSinceEpoch,
        'notes': 'Physical count: ${reason.trim()}',
      });
      return delta;
    });
  }
}
), '');
    return '$sign$whole.$fraction';
  }

  static String rupees(int paise) =>
      '₹${(paise / 100).toStringAsFixed(2)}';

  /// Quantities use SQLite's existing fixed 3-decimal milli units, never doubles.
  static int parseMilli(String input) {
    final value = input.trim();
    if (!RegExp(r'^\d{1,9}(\.\d{1,3})?$').hasMatch(value)) {
      throw const FormatException('Enter a quantity with up to 3 decimals.');
    }
    final parts = value.split('.');
    return int.parse(parts.first) * 1000 +
        (parts.length == 1
            ? 0
            : int.parse(parts.last.padRight(3, '0')));
  }

  Future<InventorySnapshot> load() async {
    final tenant = database.tenantUid;
    final branch = database.branchUid;
    if (tenant == null || tenant.isEmpty ||
        branch == null || branch.isEmpty) {
      throw StateError('Activate a tenant and branch to view Inventory.');
    }
    return database.transaction((Transaction txn) async {
      final branches = await txn.query('org_branches',
        columns: ['branch_id'],
        where: 'tenant_uid=? AND branch_uid=? AND is_active=1 '
            'AND deleted_at_ms IS NULL',
        whereArgs: [tenant, branch], limit: 1);
      if (branches.length != 1) {
        throw StateError('Active branch missing from local SQLite.');
      }
      final branchId = branches.single['branch_id'] as int;
      final products = await txn.rawQuery('''
SELECT i.item_id, i.item_code, i.item_name, i.barcode, i.item_type,
       u.unit_code, u.unit_name, c.category_code, c.name AS category_name,
       bi.branch_item_id, bi.selling_price_paise, bi.cost_price_paise,
       bi.reorder_level_milli, bi.is_available,
       COALESCE(SUM(m.qty_delta_milli), 0) AS qty_milli
FROM mst_items i
JOIN mst_units u ON u.unit_id=i.unit_id AND u.deleted_at_ms IS NULL
LEFT JOIN mst_categories c ON c.category_id=i.category_id
  AND c.tenant_uid=i.tenant_uid AND c.deleted_at_ms IS NULL
LEFT JOIN mst_branch_items bi ON bi.item_id=i.item_id
  AND bi.branch_id=? AND bi.deleted_at_ms IS NULL
LEFT JOIN inv_stock_movements m ON m.item_id=i.item_id
  AND m.branch_id=? AND m.deleted_at_ms IS NULL
WHERE i.tenant_uid=? AND i.deleted_at_ms IS NULL
  AND i.is_active=1 AND i.item_type='PRODUCT'
GROUP BY i.item_id
ORDER BY i.item_name COLLATE NOCASE
''', [branchId, branchId, tenant]);
      final categories = await txn.query('mst_categories',
        columns: ['category_code', 'name', 'parent_category_id'],
        where: 'tenant_uid=? AND is_active=1 AND deleted_at_ms IS NULL',
        whereArgs: [tenant], orderBy: 'sort_order, name COLLATE NOCASE');
      final units = await txn.query('mst_units',
        columns: ['unit_code', 'unit_name', 'decimal_precision'],
        where: 'is_active=1 AND deleted_at_ms IS NULL',
        orderBy: 'unit_name COLLATE NOCASE');
      final movements = await txn.rawQuery('''
SELECT m.movement_uid, m.item_id, m.reason, m.qty_delta_milli,
       m.movement_at_ms, m.notes, i.item_name, i.item_code, u.unit_code
FROM inv_stock_movements m
JOIN mst_items i ON i.item_id=m.item_id AND i.tenant_uid=?
JOIN mst_units u ON u.unit_id=i.unit_id
WHERE m.branch_id=? AND m.deleted_at_ms IS NULL
ORDER BY m.movement_at_ms DESC, m.movement_id DESC LIMIT 200
''', [tenant, branchId]);
      return InventorySnapshot(
        products: products, categories: categories,
        units: units, movements: movements,
      );
    });
  }

  Future<void> saveMaster(ImportType type, Map<String, String> fields) async {
    if (!const {
      ImportType.products, ImportType.categories, ImportType.units,
      ImportType.prices,
    }.contains(type)) {
      throw ArgumentError('Not an Inventory master import type.');
    }
    for (final key in type.headers) {
      if (!fields.containsKey(key)) {
        throw FormatException('Missing required field: $key');
      }
    }
    if (fields[type.keyColumn]!.trim().isEmpty) {
      throw const FormatException('A code is required.');
    }
    if (type == ImportType.products &&
        (fields['item_name']!.trim().isEmpty ||
         fields['unit_code']!.trim().isEmpty)) {
      throw const FormatException('Product name and unit are required.');
    }
    if (type == ImportType.categories &&
        fields['category_name']!.trim().isEmpty) {
      throw const FormatException('Category name is required.');
    }
    if (type == ImportType.units &&
        fields['unit_name']!.trim().isEmpty) {
      throw const FormatException('Unit name is required.');
    }
    final record = ImportRecord(type, 1, fields);
    await DataImportService(database).commit(ImportDraft(
      'Inventory single-record save', [record], const [],
    ));
  }

  /// A physical count posts only the difference: previous movements remain
  /// immutable. This requires an existing branch-item price record.
  Future<int> countAndAdjust({
    required int itemId,
    required int countedMilli,
    required String reason,
  }) async {
    if (countedMilli < 0 || reason.trim().length < 4 ||
        reason.trim().length > 300) {
      throw const FormatException('Count must be nonnegative and a reason (4–300 characters) is required.');
    }
    // Reuse the existing fail-closed, locally synced Owner/Manager verification.
    final denied = await DataImportService(database).accessError();
    if (denied != null) throw StateError(denied);

    final tenant = database.tenantUid;
    final branch = database.branchUid;
    if (tenant == null || branch == null) {
      throw StateError('Activated branch is required.');
    }
    return database.transaction((txn) async {
      final rows = await txn.rawQuery('''
SELECT bi.branch_id FROM mst_branch_items bi
JOIN org_branches b ON b.branch_id=bi.branch_id
JOIN mst_items i ON i.item_id=bi.item_id
WHERE bi.item_id=? AND b.branch_uid=? AND b.tenant_uid=?
 AND i.tenant_uid=? AND i.item_type='PRODUCT' AND i.is_active=1
 AND b.is_active=1 AND bi.deleted_at_ms IS NULL
 AND i.deleted_at_ms IS NULL AND b.deleted_at_ms IS NULL
LIMIT 1
''', [itemId, branch, tenant, tenant]);
      if (rows.length != 1) {
        throw StateError('Set this product\'s branch price before adjusting stock.');
      }
      final branchId = rows.single['branch_id'] as int;
      final balanceRows = await txn.rawQuery(
        'SELECT COALESCE(SUM(qty_delta_milli),0) AS balance '
        'FROM inv_stock_movements WHERE branch_id=? AND item_id=? '
        'AND deleted_at_ms IS NULL', [branchId, itemId]);
      final balance = number(balanceRows.single['balance']);
      final delta = countedMilli - balance;
      if (delta == 0) return 0;
      final uid = (await txn.rawQuery(
        'SELECT lower(hex(randomblob(16))) AS uid',
      )).single['uid'] as String;
      await txn.insert('inv_stock_movements', {
        'movement_uid': uid,
        'branch_id': branchId,
        'item_id': itemId,
        'reason': 'ADJUSTMENT',
        'qty_delta_milli': delta,
        'movement_at_ms': DateTime.now().millisecondsSinceEpoch,
        'notes': 'Physical count: ${reason.trim()}',
      });
      return delta;
    });
  }
}
