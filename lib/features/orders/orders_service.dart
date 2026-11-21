import 'dart:convert';
import 'dart:math';

import 'package:sqflite_common/sqlite_api.dart';

import '../../core/database/app_database.dart';
import '../sales/sales_service.dart';

/// Orders use the existing branch-scoped POS header/lines. OPEN orders NEVER
/// deduct stock or collect payments; Sales & Billing alone posts an invoice.
class OrderItemInput {
  const OrderItemInput({required this.itemId, required this.quantityMilli});
  final int itemId;
  final int quantityMilli;
}

class OrdersSnapshot {
  const OrdersSnapshot({
    required this.products,
    required this.tables,
    required this.orders,
  });

  final List<Map<String, Object?>> products;
  final List<Map<String, Object?>> tables;
  final List<Map<String, Object?>> orders;

  List<Map<String, Object?>> get open => orders
      .where((row) => row['status'] == 'OPEN')
      .toList(growable: false);
  List<Map<String, Object?>> get history => orders
      .where((row) => row['status'] != 'OPEN')
      .toList(growable: false);
  int get occupiedTables => tables.where((t) =>
      t['open_sale_id'] != null).length;
  int get activeTables => tables.where((t) => t['status'] == 'ACTIVE').length;
}

class OrdersService {
  OrdersService(this.database);

  final AppDatabase database;
  final Random _random = Random.secure();

  static int number(Object? value) => SalesService.integer(value);
  static String money(int paise) => SalesService.money(paise);
  static String quantity(int milli) => SalesService.qty(milli);

  String _uid() => List<int>.generate(16, (_) => _random.nextInt(256))
      .map((v) => v.toRadixString(16).padLeft(2, '0')).join();

  String _orderNumber() => 'ORD-' +
      DateTime.now().toUtc().microsecondsSinceEpoch.toString() +
      '-' + _uid().substring(0, 6);

  static Map<String, dynamic> tableDetails(Map<String, Object?> row) {
    final json = row['details_json'];
    if (json is! String || json.isEmpty) return <String, dynamic>{};
    try {
      final value = jsonDecode(json);
      return value is Map<String, dynamic> ? value : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  static String tableArea(Map<String, Object?> row) =>
      tableDetails(row)['area']?.toString() ?? 'Main';
  static int tableCapacity(Map<String, Object?> row) {
    final value = tableDetails(row)['capacity'];
    return value is int && value > 0 ? value : 1;
  }

  Future<int> _branchId(Transaction txn) async {
    final tenant = database.tenantUid;
    final branch = database.branchUid;
    final device = database.deviceId;
    if (tenant == null || tenant.isEmpty || branch == null ||
        branch.isEmpty || device == null || device <= 0) {
      throw StateError('Activate your branch and device to use Orders.');
    }
    final identity = await txn.rawQuery(
      'SELECT b.branch_id FROM org_branches b '
      'JOIN org_devices d ON d.branch_id=b.branch_id '
      'WHERE b.tenant_uid=? AND b.branch_uid=? AND b.is_active=1 '
      "AND b.deleted_at_ms IS NULL AND d.device_id=? AND d.status='active' "
      'LIMIT 1',
      [tenant, branch, device],
    );
    if (identity.length != 1) {
      throw StateError('Your device is not active in this branch.');
    }
    final module = await txn.query('app_modules',
      columns: ['module_id'],
      where: "module_key='orders' AND enabled=1 AND deleted_at_ms IS NULL",
      limit: 1,
    );
    if (module.length != 1) {
      throw StateError('Orders & Tables module is disabled.');
    }
    return identity.single['branch_id'] as int;
  }

  Future<Map<String, Object?>> _order(
      Transaction txn, int branchId, int orderId) async {
    final rows = await txn.query('pos_sales',
      where: "sale_id=? AND branch_id=? AND sale_no LIKE 'ORD-%' "
          'AND deleted_at_ms IS NULL',
      whereArgs: [orderId, branchId], limit: 1);
    if (rows.length != 1) {
      throw StateError('Order does not belong to your active branch.');
    }
    return rows.single;
  }

  Future<void> _validateTable(
      Transaction txn, int branchId, int? tableId,
      {int? excludingOrderId}) async {
    if (tableId == null) return;
    final rows = await txn.query('biz_resources',
      columns: ['resource_id'],
      where: "resource_id=? AND branch_id=? AND resource_type='TABLE' "
          "AND status='ACTIVE' AND deleted_at_ms IS NULL",
      whereArgs: [tableId, branchId], limit: 1);
    if (rows.length != 1) {
      throw StateError('Selected table is inactive or outside the branch.');
    }
    final used = await txn.rawQuery(
      "SELECT sale_id FROM pos_sales WHERE branch_id=? AND resource_id=? "
      "AND status='OPEN' AND deleted_at_ms IS NULL "
      + (excludingOrderId == null ? '' : 'AND sale_id<>? ') +
      'LIMIT 1',
      excludingOrderId == null ? [branchId, tableId] :
          [branchId, tableId, excludingOrderId],
    );
    if (used.isNotEmpty) {
      throw StateError('This table already has an open order.');
    }
  }

  Future<OrdersSnapshot> load() => database.transaction((txn) async {
    final branchId = await _branchId(txn);
    final tables = await txn.rawQuery(
      'SELECT r.resource_id, r.resource_uid, r.resource_code, '
      'r.resource_name, r.status, r.details_json, '
      "(SELECT s.sale_id FROM pos_sales s WHERE s.branch_id=r.branch_id "
      "AND s.resource_id=r.resource_id AND s.status='OPEN' "
      'AND s.deleted_at_ms IS NULL ORDER BY s.created_at_ms DESC LIMIT 1) '
      'AS open_sale_id FROM biz_resources r '
      "WHERE r.branch_id=? AND r.resource_type='TABLE' "
      'AND r.deleted_at_ms IS NULL '
      'ORDER BY r.resource_name COLLATE NOCASE', [branchId],
    );
    final products = await txn.rawQuery(
      'SELECT i.item_id, i.item_code, i.item_name, i.item_type, '
      'u.unit_code, bi.selling_price_paise '
      'FROM mst_items i JOIN mst_units u ON u.unit_id=i.unit_id '
      'AND u.deleted_at_ms IS NULL '
      'JOIN mst_branch_items bi ON bi.item_id=i.item_id '
      'AND bi.branch_id=? AND bi.is_available=1 '
      'AND bi.deleted_at_ms IS NULL '
      'WHERE i.tenant_uid=? AND i.is_active=1 '
      'AND i.deleted_at_ms IS NULL '
      'ORDER BY i.item_name COLLATE NOCASE',
      [branchId, database.tenantUid],
    );
    final orders = await txn.rawQuery(
      'SELECT s.sale_id, s.sale_uid, s.sale_no, s.status, s.customer_id, '
      's.resource_id, s.created_at_ms, s.posted_at_ms, s.total_paise, '
      's.sub_total_paise, s.row_version, s.last_updated, '
      'r.resource_name AS table_name, '
      '(SELECT COUNT(*) FROM pos_sale_lines l WHERE l.sale_id=s.sale_id '
      'AND l.deleted_at_ms IS NULL) AS line_count '
      'FROM pos_sales s LEFT JOIN biz_resources r '
      'ON r.resource_id=s.resource_id AND r.branch_id=s.branch_id '
      "AND r.resource_type='TABLE' "
      "WHERE s.branch_id=? AND s.sale_no LIKE 'ORD-%' "
      'AND s.deleted_at_ms IS NULL '
      "ORDER BY CASE WHEN s.status='OPEN' THEN 0 ELSE 1 END, "
      's.created_at_ms DESC LIMIT 500', [branchId],
    );
    return OrdersSnapshot(
      products: products, tables: tables, orders: orders);
  });

  Future<List<Map<String, Object?>>> orderLines(int orderId) =>
      database.transaction((txn) async {
    final branchId = await _branchId(txn);
    await _order(txn, branchId, orderId);
    return txn.query('pos_sale_lines',
      where: 'sale_id=? AND deleted_at_ms IS NULL',
      whereArgs: [orderId], orderBy: 'line_no');
  });

  /// Saves a running restaurant order atomically. Optimistic row_version
  /// prevents two local editors from overwriting one another.
  Future<int> saveOrder({
    required List<OrderItemInput> items,
    int? tableId,
    int? orderId,
    int? expectedVersion,
  }) async {
    if (items.isEmpty || items.length > 500 ||
        items.any((e) => e.itemId <= 0 || e.quantityMilli <= 0)) {
      throw StateError('Choose 1–500 valid order lines.');
    }
    if (orderId != null && expectedVersion == null) {
      throw StateError('An order version is required when editing.');
    }
    return database.transaction((txn) async {
      final branchId = await _branchId(txn);
      await _validateTable(txn, branchId, tableId,
          excludingOrderId: orderId);
      Map<String, Object?>? previous;
      if (orderId != null) {
        previous = await _order(txn, branchId, orderId);
        if (previous['status'] != 'OPEN' ||
            number(previous['row_version']) != expectedVersion) {
          throw StateError('Order changed on another screen. Refresh first.');
        }
      }
      var subtotal = 0;
      final resolved = <Map<String, Object?>>[];
      for (final item in items) {
        final rows = await txn.rawQuery(
          'SELECT i.item_name, u.unit_code, bi.selling_price_paise '
          'FROM mst_items i JOIN mst_units u ON u.unit_id=i.unit_id '
          'AND u.deleted_at_ms IS NULL '
          'JOIN mst_branch_items bi ON bi.item_id=i.item_id '
          'AND bi.branch_id=? AND bi.is_available=1 '
          'AND bi.deleted_at_ms IS NULL '
          'WHERE i.item_id=? AND i.tenant_uid=? '
          'AND i.is_active=1 AND i.deleted_at_ms IS NULL LIMIT 1',
          [branchId, item.itemId, database.tenantUid],
        );
        if (rows.length != 1) {
          throw StateError('An item is unavailable in this branch.');
        }
        final row = rows.single;
        final price = number(row['selling_price_paise']);
        final total = SalesService.lineBase(item.quantityMilli, price);
        subtotal += total;
        resolved.add({
          'item_id': item.itemId,
          'item_name_snapshot': row['item_name'],
          'unit_code_snapshot': row['unit_code'],
          'qty_milli': item.quantityMilli,
          'unit_price_paise': price,
          'discount_paise': 0,
          'tax_paise': 0,
          'line_total_paise': total,
        });
      }
      final now = DateTime.now().toUtc().millisecondsSinceEpoch;
      late final int id;
      var nextLine = 1;
      if (previous == null) {
        id = await txn.insert('pos_sales', {
          'sale_uid': _uid(),
          'branch_id': branchId,
          'resource_id': tableId,
          'sale_no': _orderNumber(),
          'status': 'OPEN',
          'sub_total_paise': subtotal,
          'discount_paise': 0,
          'tax_paise': 0,
          'total_paise': subtotal,
          'created_at_ms': now,
        });
      } else {
        id = orderId!;
        final count = await txn.update('pos_sales', {
          'resource_id': tableId,
          'sub_total_paise': subtotal,
          'discount_paise': 0,
          'tax_paise': 0,
          'total_paise': subtotal,
        }, where: "sale_id=? AND status='OPEN' AND row_version=?",
          whereArgs: [id, expectedVersion]);
        if (count != 1) {
          throw StateError('Order was changed; refresh before saving.');
        }
        final maxLine = await txn.rawQuery(
          'SELECT COALESCE(MAX(line_no),0) AS number '
          'FROM pos_sale_lines WHERE sale_id=?', [id]);
        nextLine = number(maxLine.single['number']) + 1;
        await txn.update('pos_sale_lines', {'deleted_at_ms': now},
            where: 'sale_id=? AND deleted_at_ms IS NULL',
            whereArgs: [id]);
      }
      for (final line in resolved) {
        await txn.insert('pos_sale_lines', {
          ...line, 'sale_line_uid': _uid(),
          'sale_id': id, 'line_no': nextLine++,
        });
      }
      return id;
    });
  }

  Future<void> transferOrder({
    required int orderId,
    required int expectedVersion,
    required int? tableId,
  }) => database.transaction((txn) async {
    final branchId = await _branchId(txn);
    final order = await _order(txn, branchId, orderId);
    if (order['status'] != 'OPEN' ||
        number(order['row_version']) != expectedVersion) {
      throw StateError('Refresh the order before transferring it.');
    }
    await _validateTable(txn, branchId, tableId,
        excludingOrderId: orderId);
    final changed = await txn.update('pos_sales',
      {'resource_id': tableId},
      where: "sale_id=? AND branch_id=? AND status='OPEN' AND row_version=?",
      whereArgs: [orderId, branchId, expectedVersion]);
    if (changed != 1) throw StateError('Order transfer conflict.');
  });

  /// Hand off into the Sales module's existing resumable DRAFT bill workflow.
  /// No stock movement or payment is created here.
  Future<void> sendToBilling(int orderId, int expectedVersion) =>
      database.transaction((txn) async {
    final branchId = await _branchId(txn);
    final order = await _order(txn, branchId, orderId);
    if (order['status'] != 'OPEN' ||
        number(order['row_version']) != expectedVersion) {
      throw StateError('Refresh the order before billing.');
    }
    final lines = await txn.rawQuery(
      'SELECT COUNT(*) AS total FROM pos_sale_lines '
      'WHERE sale_id=? AND deleted_at_ms IS NULL', [orderId]);
    if (number(lines.single['total']) == 0) {
      throw StateError('Cannot bill an order with no items.');
    }
    final count = await txn.update('pos_sales', {'status': 'DRAFT'},
      where: "sale_id=? AND branch_id=? AND status='OPEN' AND row_version=?",
      whereArgs: [orderId, branchId, expectedVersion]);
    if (count != 1) throw StateError('Order handoff conflict.');
  });

  Future<void> _requireTableManager(Transaction txn, int branchId) async {
    final device = database.deviceId;
    final allowed = await txn.rawQuery(
      'SELECT d.device_id FROM org_devices d '
      'JOIN org_user_branches ub ON ub.user_id=d.assigned_user_id '
      'AND ub.branch_id=d.branch_id AND ub.deleted_at_ms IS NULL '
      'JOIN org_users u ON u.user_id=ub.user_id '
      'AND u.tenant_uid=? AND u.status=? AND u.deleted_at_ms IS NULL '
      "WHERE d.device_id=? AND d.branch_id=? AND d.status='active' "
      "AND ub.role_code IN ('OWNER','MANAGER') LIMIT 1",
      [database.tenantUid, 'ACTIVE', device, branchId],
    );
    if (allowed.length != 1) {
      throw StateError('Only a verified Owner/Manager device can edit table master.');
    }
  }

  Future<void> saveTable({
    int? tableId,
    required String code,
    required String name,
    required int capacity,
    required String area,
    required bool active,
  }) => database.transaction((txn) async {
    final branchId = await _branchId(txn);
    await _requireTableManager(txn, branchId);
    final trimmedCode = code.trim().toUpperCase();
    final trimmedName = name.trim();
    final trimmedArea = area.trim();
    if (trimmedCode.isEmpty || trimmedCode.length > 32 ||
        trimmedName.isEmpty || trimmedName.length > 80 ||
        trimmedArea.length > 60 || capacity < 1 || capacity > 100) {
      throw const FormatException('Check table code, name, area and capacity.');
    }
    final duplicate = await txn.rawQuery(
      "SELECT resource_id FROM biz_resources WHERE branch_id=? "
      "AND resource_type='TABLE' AND resource_code=? "
      'AND deleted_at_ms IS NULL', [branchId, trimmedCode]);
    if (duplicate.any((row) => row['resource_id'] != tableId)) {
      throw StateError('Table code already exists in this branch.');
    }
    if (tableId != null && !active) {
      final occupied = await txn.query('pos_sales',
        columns: ['sale_id'], where: "branch_id=? AND resource_id=? "
            "AND status='OPEN' AND deleted_at_ms IS NULL",
        whereArgs: [branchId, tableId], limit: 1);
      if (occupied.isNotEmpty) {
        throw StateError('Close/transfer its running order first.');
      }
    }
    final currentDetails = <String, dynamic>{};
    if (tableId != null) {
      final current = await txn.query('biz_resources',
        columns: ['details_json'],
        where: "resource_id=? AND branch_id=? AND resource_type='TABLE' "
            'AND deleted_at_ms IS NULL',
        whereArgs: [tableId, branchId], limit: 1);
      if (current.length != 1) {
        throw StateError('Table not found in this branch.');
      }
      currentDetails.addAll(tableDetails(current.single));
    }
    final data = <String, Object?>{
      'resource_code': trimmedCode,
      'resource_name': trimmedName,
      'status': active ? 'ACTIVE' : 'INACTIVE',
      'details_json': jsonEncode({
        ...currentDetails,
        'capacity': capacity,
        'area': trimmedArea.isEmpty ? 'Main' : trimmedArea,
      }),
    };
    if (tableId == null) {
      await txn.insert('biz_resources', {
        ...data, 'resource_uid': _uid(), 'branch_id': branchId,
        'resource_type': 'TABLE',
      });
    } else {
      final current = await txn.query('biz_resources',
        columns: ['resource_id'],
        where: "resource_id=? AND branch_id=? AND resource_type='TABLE' "
            'AND deleted_at_ms IS NULL', whereArgs: [tableId], limit: 1);
      if (current.length != 1) {
        throw StateError('Table not found in this branch.');
      }
      await txn.update('biz_resources', data,
        where: 'resource_id=? AND branch_id=?',
        whereArgs: [tableId, branchId]);
    }
  });
}
