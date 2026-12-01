import 'dart:convert';
import 'dart:math';

import 'package:sqflite_common/sqlite_api.dart';

import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';
import '../sales/sales_service.dart';

/// Canonical `orders.*` function keys enforced strictly (including on Primary Owner).
abstract final class OrdersFunctionKeys {
  static const overviewOpen = 'orders.overview.active_orders_count';
  static const newOrderCreate = 'orders.new_order.save_open_order';
  static const liveOrdersList = 'orders.live_orders.running_order_list';
  static const liveOrdersHandoff = 'orders.live_orders.send_to_billing';
  static const tablesList = 'orders.tables.table_directory';
  static const tablesManage = 'orders.tables.create_table';
  static const kitchenList = 'orders.kitchen.ticket_queue_preview';
  static const kitchenStage = 'orders.kitchen.preparation_status';
  static const mgmtTransfer = 'orders.management.table_transfer';
  static const mgmtMerge = 'orders.management.merge_orders';
  static const mgmtCancel = 'orders.management.cancel_open_order';
  static const historyList = 'orders.history.order_list';

  static const all = <String>[
    overviewOpen,
    newOrderCreate,
    liveOrdersList,
    liveOrdersHandoff,
    tablesList,
    tablesManage,
    kitchenList,
    kitchenStage,
    mgmtTransfer,
    mgmtMerge,
    mgmtCancel,
    historyList,
  ];
}

/// Orders use the existing branch-scoped POS header/lines. OPEN orders NEVER
/// deduct stock or collect payments; Sales & Billing alone posts an invoice.
class OrderItemInput {
  const OrderItemInput({required this.itemId, required this.quantityMilli});
  final int itemId;
  final int quantityMilli;
}

class OrdersSnapshot {
  const OrdersSnapshot({
    required this.policy,
    required this.products,
    required this.tables,
    required this.orders,
    this.kotBySaleUid = const {},
  });

  final ModulePolicySnapshot policy;
  final List<Map<String, Object?>> products;
  final List<Map<String, Object?>> tables;
  final List<Map<String, Object?>> orders;
  final Map<String, Map<String, Object?>> kotBySaleUid;

  List<Map<String, Object?>> get open =>
      orders.where((row) => row['status'] == 'OPEN').toList(growable: false);
  List<Map<String, Object?>> get history =>
      orders.where((row) => row['status'] != 'OPEN').toList(growable: false);
  int get occupiedTables =>
      tables.where((t) => t['open_sale_id'] != null).length;
  int get activeTables => tables.where((t) => t['status'] == 'ACTIVE').length;

  String kotStageFor(Map<String, Object?> order) {
    final saleUid = '${order['sale_uid'] ?? ''}';
    final step = kotBySaleUid[saleUid];
    return '${step?['state'] ?? 'NEW'}';
  }

  String kotStationFor(Map<String, Object?> order) {
    final saleUid = '${order['sale_uid'] ?? ''}';
    final step = kotBySaleUid[saleUid];
    final station = '${step?['counterparty_ref'] ?? ''}'.trim();
    return station.isEmpty ? 'Kitchen' : station;
  }
}

class OrdersService {
  OrdersService(this.database, {this.controller})
    : foundation = ModuleFoundation(
        database,
        moduleCode: 'orders',
        controller: controller,
      );

  final AppDatabase database;
  final ControllingEngine? controller;
  final ModuleFoundation foundation;
  final Random _random = Random.secure();

  static int number(Object? value) => SalesService.integer(value);
  static String money(int paise) => SalesService.money(paise);
  static String quantity(int milli) => SalesService.qty(milli);

  /// Formats a memorable max-5-character display code for an order (e.g.
  /// `O0001`) while keeping the full unique `sale_no` / `sale_uid` in DB/sync.
  static String shortOrderCode(Map<String, Object?> row) {
    final saleId = number(row['sale_id']);
    if (saleId > 0) {
      if (saleId <= 9999) {
        return 'O${saleId.toString().padLeft(4, '0')}';
      }
      final s = saleId.toString();
      return s.length <= 5 ? s : s.substring(s.length - 5);
    }
    final raw = (row['sale_no']?.toString() ?? '').trim().toUpperCase();
    final alnum = raw.replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (alnum.isEmpty) return 'O0000';
    final tail = alnum.length <= 4 ? alnum.padLeft(4, '0') : alnum.substring(alnum.length - 4);
    return 'O$tail';
  }

  String _uid() => List<int>.generate(
    16,
    (_) => _random.nextInt(256),
  ).map((v) => v.toRadixString(16).padLeft(2, '0')).join();

  String _orderNumber() =>
      'ORD-${DateTime.now().toUtc().microsecondsSinceEpoch}-${_uid().substring(0, 6)}';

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
    if (tenant == null ||
        tenant.isEmpty ||
        branch == null ||
        branch.isEmpty ||
        device == null ||
        device <= 0) {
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
    final module = await txn.query(
      'app_modules',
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
    Transaction txn,
    int branchId,
    int orderId,
  ) async {
    final rows = await txn.query(
      'pos_sales',
      where:
          "sale_id=? AND branch_id=? AND sale_no LIKE 'ORD-%' "
          'AND deleted_at_ms IS NULL',
      whereArgs: [orderId, branchId],
      limit: 1,
    );
    if (rows.length != 1) {
      throw StateError('Order does not belong to your active branch.');
    }
    return rows.single;
  }

  Future<void> _validateTable(
    Transaction txn,
    int branchId,
    int? tableId, {
    int? excludingOrderId,
  }) async {
    if (tableId == null) return;
    final rows = await txn.query(
      'biz_resources',
      columns: ['resource_id'],
      where:
          "resource_id=? AND branch_id=? AND resource_type='TABLE' "
          "AND status='ACTIVE' AND deleted_at_ms IS NULL",
      whereArgs: [tableId, branchId],
      limit: 1,
    );
    if (rows.length != 1) {
      throw StateError('Selected table is inactive or outside the branch.');
    }
    final used = await txn.rawQuery(
      "SELECT sale_id FROM pos_sales WHERE branch_id=? AND resource_id=? "
      "AND status='OPEN' AND deleted_at_ms IS NULL "
      '${excludingOrderId == null ? '' : 'AND sale_id<>? '}'
      'LIMIT 1',
      excludingOrderId == null
          ? [branchId, tableId]
          : [branchId, tableId, excludingOrderId],
    );
    if (used.isNotEmpty) {
      throw StateError('This table already has an open order.');
    }
  }

  Future<OrdersSnapshot> load() async {
    final policy = await foundation.loadPolicy();
    if (policy.deviceLocked ||
        !policy.moduleEnabled ||
        policy.accessError != null) {
      return OrdersSnapshot(
        policy: policy,
        products: const [],
        tables: const [],
        orders: const [],
      );
    }
    return database.transaction((txn) async {
      final branchId = policy.branchId;
      final tables = await txn.rawQuery(
        'SELECT r.resource_id, r.resource_uid, r.resource_code, '
        'r.resource_name, r.status, r.details_json, '
        "(SELECT s.sale_id FROM pos_sales s WHERE s.branch_id=r.branch_id "
        "AND s.resource_id=r.resource_id AND s.status='OPEN' "
        'AND s.deleted_at_ms IS NULL ORDER BY s.created_at_ms DESC LIMIT 1) '
        'AS open_sale_id FROM biz_resources r '
        "WHERE r.branch_id=? AND r.resource_type='TABLE' "
        'AND r.deleted_at_ms IS NULL '
        'ORDER BY r.resource_name COLLATE NOCASE',
        [branchId],
      );
      final products = await txn.rawQuery(
        'SELECT i.item_id, i.item_uid, i.item_code, i.item_name, i.item_type, '
        'c.name AS category_name, '
        'u.unit_code, bi.selling_price_paise '
        'FROM mst_items i JOIN mst_units u ON u.unit_id=i.unit_id '
        'AND u.deleted_at_ms IS NULL '
        'JOIN mst_branch_items bi ON bi.item_id=i.item_id '
        'AND bi.branch_id=? AND bi.is_available=1 '
        'AND bi.deleted_at_ms IS NULL '
        'LEFT JOIN mst_categories c ON c.category_id=i.category_id AND c.deleted_at_ms IS NULL '
        'WHERE i.tenant_uid=? AND i.is_active=1 '
        'AND i.deleted_at_ms IS NULL '
        'ORDER BY i.item_name COLLATE NOCASE',
        [branchId, policy.tenantUid],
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
        's.created_at_ms DESC LIMIT 500',
        [branchId],
      );
      final kotRows = await txn.query(
        'ops_document_steps',
        where: "branch_id=? AND step_kind='KOT' AND deleted_at_ms IS NULL",
        whereArgs: [branchId],
        orderBy: 'modified_at_ms DESC',
      );
      final kotMap = <String, Map<String, Object?>>{};
      for (final row in kotRows) {
        final src = '${row['source_uid'] ?? ''}';
        if (src.isNotEmpty && !kotMap.containsKey(src)) {
          kotMap[src] = row;
        }
      }
      return OrdersSnapshot(
        policy: policy,
        products: products,
        tables: tables,
        orders: orders,
        kotBySaleUid: kotMap,
      );
    });
  }

  Future<List<Map<String, Object?>>> orderLines(int orderId) =>
      database.transaction((txn) async {
        final branchId = await _branchId(txn);
        await _order(txn, branchId, orderId);
        return txn.query(
          'pos_sale_lines',
          where: 'sale_id=? AND deleted_at_ms IS NULL',
          whereArgs: [orderId],
          orderBy: 'line_no',
        );
      });

  /// Saves a running restaurant order atomically with Control-First policy & Sync v2.
  Future<int> saveOrder({
    required List<OrderItemInput> items,
    int? tableId,
    int? orderId,
    int? expectedVersion,
  }) async {
    if (items.isEmpty ||
        items.length > 500 ||
        items.any((e) => e.itemId <= 0 || e.quantityMilli <= 0)) {
      throw StateError('Choose 1–500 valid order lines.');
    }
    if (orderId != null && expectedVersion == null) {
      throw StateError('An order version is required when editing.');
    }
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final newUid = _uid();
    final newOrderNo = _orderNumber();

    return foundation.commitEnvelope<int>(
      canonicalKey: OrdersFunctionKeys.newOrderCreate,
      domain: 'order_document',
      aggregateUid: newUid,
      auditAction: orderId == null ? 'CREATE_ORDER' : 'UPDATE_ORDER',
      commandBody: {
        'action': 'upsert',
        'fields': {
          'table': 'pos_sales',
          'uid_col': 'sale_uid',
          'uid_val': newUid,
          'row': {
            'sale_uid': newUid,
            'sale_no': newOrderNo,
            'status': 'OPEN',
            'created_at_ms': now,
            'modified_at_ms': now,
          },
        },
      },
      writeLocal: (txn, policy) async {
        final branchId = policy.branchId;
        await _validateTable(txn, branchId, tableId, excludingOrderId: orderId);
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
            [branchId, item.itemId, policy.tenantUid],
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
        late final int id;
        var nextLine = 1;
        if (previous == null) {
          id = await txn.insert('pos_sales', {
            'sale_uid': newUid,
            'branch_id': branchId,
            'resource_id': tableId,
            'sale_no': newOrderNo,
            'status': 'OPEN',
            'sub_total_paise': subtotal,
            'discount_paise': 0,
            'tax_paise': 0,
            'total_paise': subtotal,
            'created_at_ms': now,
          });
          // Seed initial persistent KOT step ('NEW')
          final initKotUid = _uid();
          await txn.insert('ops_document_steps', {
            'branch_id': branchId,
            'record_uid': initKotUid,
            'request_key': 'req-$initKotUid',
            'step_kind': 'KOT',
            'source_uid': newUid,
            'counterparty_ref': 'Kitchen',
            'state': 'NEW',
            'document_no': newOrderNo,
            'occurred_at_ms': now,
            'record_version': 1,
            'modified_at_ms': now,
          });
        } else {
          id = orderId!;
          final count = await txn.update(
            'pos_sales',
            {
              'resource_id': tableId,
              'sub_total_paise': subtotal,
              'discount_paise': 0,
              'tax_paise': 0,
              'total_paise': subtotal,
            },
            where: "sale_id=? AND status='OPEN' AND row_version=?",
            whereArgs: [id, expectedVersion],
          );
          if (count != 1) {
            throw StateError('Order was changed; refresh before saving.');
          }
          final maxLine = await txn.rawQuery(
            'SELECT COALESCE(MAX(line_no),0) AS number '
            'FROM pos_sale_lines WHERE sale_id=?',
            [id],
          );
          nextLine = number(maxLine.single['number']) + 1;
          await txn.update(
            'pos_sale_lines',
            {'deleted_at_ms': now},
            where: 'sale_id=? AND deleted_at_ms IS NULL',
            whereArgs: [id],
          );
        }
        for (final line in resolved) {
          await txn.insert('pos_sale_lines', {
            ...line,
            'sale_line_uid': _uid(),
            'sale_id': id,
            'line_no': nextLine++,
          });
        }
        return id;
      },
    );
  }

  /// Persists Kitchen / KOT preparation stage (`NEW`, `PREPARING`, `READY`, `SERVED`)
  /// and station (`Kitchen`, `Bakery`, `Beverage`) in `ops_document_steps` + v2 sync.
  Future<void> updateKotStage({
    required String saleUid,
    required String saleNo,
    required String stage,
    String station = 'Kitchen',
  }) async {
    final cleanStage = stage.toUpperCase();
    final cleanStation = station.trim().isEmpty ? 'Kitchen' : station.trim();
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final kotUid = _uid();
    await foundation.commitEnvelope<void>(
      canonicalKey: OrdersFunctionKeys.kitchenStage,
      domain: 'order_document',
      aggregateUid: kotUid,
      auditAction: 'KOT_STAGE_$cleanStage',
      commandBody: {
        'action': 'upsert',
        'fields': {
          'table': 'ops_document_steps',
          'uid_col': 'record_uid',
          'uid_val': kotUid,
          'row': {
            'record_uid': kotUid,
            'step_kind': 'KOT',
            'source_uid': saleUid,
            'counterparty_ref': cleanStation,
            'state': cleanStage,
            'document_no': saleNo,
            'occurred_at_ms': now,
            'completed_at_ms': (cleanStage == 'READY' || cleanStage == 'SERVED')
                ? now
                : null,
            'modified_at_ms': now,
          },
        },
      },
      writeLocal: (txn, policy) async {
        final existing = await txn.query(
          'ops_document_steps',
          where: "branch_id=? AND step_kind='KOT' AND source_uid=? AND deleted_at_ms IS NULL",
          whereArgs: [policy.branchId, saleUid],
          limit: 1,
        );
        if (existing.isEmpty) {
          await txn.insert('ops_document_steps', {
            'branch_id': policy.branchId,
            'record_uid': kotUid,
            'request_key': 'req-$kotUid',
            'step_kind': 'KOT',
            'source_uid': saleUid,
            'counterparty_ref': cleanStation,
            'state': cleanStage,
            'document_no': saleNo,
            'occurred_at_ms': now,
            'completed_at_ms': (cleanStage == 'READY' || cleanStage == 'SERVED')
                ? now
                : null,
            'record_version': 1,
            'modified_at_ms': now,
          });
        } else {
          await txn.update(
            'ops_document_steps',
            {
              'counterparty_ref': cleanStation,
              'state': cleanStage,
              'completed_at_ms':
                  (cleanStage == 'READY' || cleanStage == 'SERVED')
                  ? now
                  : null,
              'modified_at_ms': now,
            },
            where: 'branch_id=? AND record_uid=?',
            whereArgs: [policy.branchId, existing.single['record_uid']],
          );
        }
      },
    );
  }

  Future<void> transferOrder({
    required int orderId,
    required int expectedVersion,
    required int? tableId,
  }) async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final stepUid = _uid();
    await foundation.commitEnvelope<void>(
      canonicalKey: OrdersFunctionKeys.mgmtTransfer,
      domain: 'order_document',
      aggregateUid: stepUid,
      auditAction: 'TRANSFER_ORDER_TABLE',
      commandBody: {
        'action': 'upsert',
        'fields': {
          'table': 'ops_document_steps',
          'uid_col': 'record_uid',
          'uid_val': stepUid,
          'row': {
            'record_uid': stepUid,
            'step_kind': 'ORDER_TRANSFER',
            'source_uid': '$orderId',
            'state': 'DONE',
            'occurred_at_ms': now,
            'modified_at_ms': now,
          },
        },
      },
      writeLocal: (txn, policy) async {
        final branchId = policy.branchId;
        final order = await _order(txn, branchId, orderId);
        if (order['status'] != 'OPEN' ||
            number(order['row_version']) != expectedVersion) {
          throw StateError('Refresh the order before transferring it.');
        }
        await _validateTable(txn, branchId, tableId, excludingOrderId: orderId);
        final changed = await txn.update(
          'pos_sales',
          {'resource_id': tableId},
          where:
              "sale_id=? AND branch_id=? AND status='OPEN' AND row_version=?",
          whereArgs: [orderId, branchId, expectedVersion],
        );
        if (changed != 1) throw StateError('Order transfer conflict.');
      },
    );
  }

  /// Merges all active lines from [sourceOrderId] into [targetOrderId] atomically,
  /// recalculates target totals, and voids the merged source order with audit trail.
  Future<void> mergeOrders({
    required int sourceOrderId,
    required int targetOrderId,
  }) async {
    if (sourceOrderId == targetOrderId) {
      throw const FormatException('Choose two different open orders to merge.');
    }
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final stepUid = _uid();
    await foundation.commitEnvelope<void>(
      canonicalKey: OrdersFunctionKeys.mgmtMerge,
      domain: 'order_document',
      aggregateUid: stepUid,
      auditAction: 'MERGE_ORDERS',
      commandBody: {
        'action': 'upsert',
        'fields': {
          'table': 'ops_document_steps',
          'uid_col': 'record_uid',
          'uid_val': stepUid,
          'row': {
            'record_uid': stepUid,
            'step_kind': 'ORDER_MERGE',
            'source_uid': '$sourceOrderId',
            'previous_uid': '$targetOrderId',
            'state': 'DONE',
            'occurred_at_ms': now,
            'modified_at_ms': now,
          },
        },
      },
      writeLocal: (txn, policy) async {
        final branchId = policy.branchId;
        final src = await _order(txn, branchId, sourceOrderId);
        final dst = await _order(txn, branchId, targetOrderId);
        if (src['status'] != 'OPEN' || dst['status'] != 'OPEN') {
          throw StateError('Both orders must be OPEN to merge.');
        }
        final srcLines = await txn.query(
          'pos_sale_lines',
          where: 'sale_id=? AND deleted_at_ms IS NULL',
          whereArgs: [sourceOrderId],
          orderBy: 'line_no',
        );
        final maxRow = await txn.rawQuery(
          'SELECT COALESCE(MAX(line_no),0) AS n FROM pos_sale_lines WHERE sale_id=?',
          [targetOrderId],
        );
        var nextLine = number(maxRow.single['n']) + 1;
        var addedPaise = 0;
        for (final l in srcLines) {
          final lineTotal = number(l['line_total_paise']);
          addedPaise += lineTotal;
          await txn.insert('pos_sale_lines', {
            'sale_line_uid': _uid(),
            'sale_id': targetOrderId,
            'line_no': nextLine++,
            'item_id': l['item_id'],
            'item_name_snapshot': l['item_name_snapshot'],
            'unit_code_snapshot': l['unit_code_snapshot'],
            'qty_milli': l['qty_milli'],
            'unit_price_paise': l['unit_price_paise'],
            'discount_paise': l['discount_paise'],
            'tax_paise': l['tax_paise'],
            'line_total_paise': lineTotal,
          });
        }
        final newSub = number(dst['sub_total_paise']) + addedPaise;
        final newTot = number(dst['total_paise']) + addedPaise;
        await txn.update(
          'pos_sales',
          {'sub_total_paise': newSub, 'total_paise': newTot},
          where: 'sale_id=?',
          whereArgs: [targetOrderId],
        );
        await txn.update(
          'pos_sales',
          {'status': 'VOID'},
          where: 'sale_id=?',
          whereArgs: [sourceOrderId],
        );
        await txn.insert('ops_document_steps', {
          'branch_id': branchId,
          'record_uid': stepUid,
          'request_key': 'req-$stepUid',
          'step_kind': 'ORDER_MERGE',
          'source_uid': '${src['sale_uid']}',
          'previous_uid': '${dst['sale_uid']}',
          'state': 'DONE',
          'document_no': '${src['sale_no']} -> ${dst['sale_no']}',
          'occurred_at_ms': now,
          'note': 'Merged ${srcLines.length} lines into ${dst['sale_no']}',
          'record_version': 1,
          'modified_at_ms': now,
        });
      },
    );
  }

  /// Cancels an OPEN order with a mandatory audit reason (persisted in `ops_document_steps`).
  Future<void> cancelOrder({
    required int orderId,
    required String reason,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw const FormatException('Cancellation reason is required.');
    }
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final stepUid = _uid();
    await foundation.commitEnvelope<void>(
      canonicalKey: OrdersFunctionKeys.mgmtCancel,
      domain: 'order_document',
      aggregateUid: stepUid,
      auditAction: 'CANCEL_ORDER',
      commandBody: {
        'action': 'void',
        'fields': {
          'table': 'ops_document_steps',
          'uid_col': 'record_uid',
          'uid_val': stepUid,
          'row': {
            'record_uid': stepUid,
            'step_kind': 'ORDER_CANCEL',
            'source_uid': '$orderId',
            'state': 'VOID',
            'note': cleanReason,
            'occurred_at_ms': now,
            'modified_at_ms': now,
          },
        },
      },
      writeLocal: (txn, policy) async {
        final branchId = policy.branchId;
        final order = await _order(txn, branchId, orderId);
        if (order['status'] != 'OPEN') {
          throw StateError('Only OPEN orders can be cancelled here.');
        }
        await txn.update(
          'pos_sales',
          {'status': 'VOID'},
          where: 'sale_id=?',
          whereArgs: [orderId],
        );
        await txn.insert('ops_document_steps', {
          'branch_id': branchId,
          'record_uid': stepUid,
          'request_key': 'req-$stepUid',
          'step_kind': 'ORDER_CANCEL',
          'source_uid': '${order['sale_uid']}',
          'state': 'VOID',
          'document_no': '${order['sale_no']}',
          'occurred_at_ms': now,
          'note': cleanReason,
          'record_version': 1,
          'modified_at_ms': now,
        });
      },
    );
  }

  /// Hand off into the Sales module's existing resumable DRAFT bill workflow.
  /// No stock movement or payment is created here.
  Future<void> sendToBilling(int orderId, int expectedVersion) async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final stepUid = _uid();
    await foundation.commitEnvelope<void>(
      canonicalKey: OrdersFunctionKeys.liveOrdersHandoff,
      domain: 'order_document',
      aggregateUid: stepUid,
      auditAction: 'ORDER_SEND_TO_BILLING',
      commandBody: {
        'action': 'upsert',
        'fields': {
          'table': 'ops_document_steps',
          'uid_col': 'record_uid',
          'uid_val': stepUid,
          'row': {
            'record_uid': stepUid,
            'step_kind': 'ORDER_HANDOFF',
            'source_uid': '$orderId',
            'state': 'SENT_TO_BILLING',
            'occurred_at_ms': now,
            'modified_at_ms': now,
          },
        },
      },
      writeLocal: (txn, policy) async {
        final branchId = policy.branchId;
        final order = await _order(txn, branchId, orderId);
        if (order['status'] != 'OPEN' ||
            number(order['row_version']) != expectedVersion) {
          throw StateError('Refresh the order before billing.');
        }
        final lines = await txn.rawQuery(
          'SELECT COUNT(*) AS total FROM pos_sale_lines '
          'WHERE sale_id=? AND deleted_at_ms IS NULL',
          [orderId],
        );
        if (number(lines.single['total']) == 0) {
          throw StateError('Cannot bill an order with no items.');
        }
        final count = await txn.update(
          'pos_sales',
          {'status': 'DRAFT'},
          where:
              "sale_id=? AND branch_id=? AND status='OPEN' AND row_version=?",
          whereArgs: [orderId, branchId, expectedVersion],
        );
        if (count != 1) throw StateError('Order handoff conflict.');
      },
    );
  }

  Future<void> saveTable({
    int? tableId,
    String code = '',
    required String name,
    required int capacity,
    required String area,
    required bool active,
  }) async {
    final db = await database.open();
    final policy = await foundation.loadPolicy();
    var trimmedCode = code.trim().toUpperCase();
    if (trimmedCode.isEmpty && tableId == null) {
      trimmedCode = await foundation.nextCode(
        db,
        table: 'biz_resources',
        column: 'resource_code',
        prefix: 'TBL',
        branchId: policy.branchId,
      );
    }
    final trimmedName = name.trim();
    final trimmedArea = area.trim();
    if (trimmedCode.isEmpty ||
        trimmedCode.length > 32 ||
        trimmedName.isEmpty ||
        trimmedName.length > 80 ||
        trimmedArea.length > 60 ||
        capacity < 1 ||
        capacity > 100) {
      throw const FormatException('Check table code, name, area and capacity.');
    }
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final resUid = _uid();

    await foundation.commitEnvelope<void>(
      canonicalKey: OrdersFunctionKeys.tablesManage,
      domain: 'order_document',
      aggregateUid: resUid,
      auditAction: tableId == null ? 'CREATE_TABLE' : 'UPDATE_TABLE',
      commandBody: {
        'action': 'upsert',
        'fields': {
          'table': 'biz_resources',
          'uid_col': 'resource_uid',
          'uid_val': resUid,
          'row': {
            'resource_uid': resUid,
            'resource_type': 'TABLE',
            'resource_code': trimmedCode,
            'resource_name': trimmedName,
            'status': active ? 'ACTIVE' : 'INACTIVE',
            'details_json': jsonEncode({
              'capacity': capacity,
              'area': trimmedArea.isEmpty ? 'Main' : trimmedArea,
            }),
            'modified_at_ms': now,
          },
        },
      },
      writeLocal: (txn, p) async {
        final branchId = p.branchId;
        final duplicate = await txn.rawQuery(
          "SELECT resource_id FROM biz_resources WHERE branch_id=? "
          "AND resource_type='TABLE' AND resource_code=? "
          'AND deleted_at_ms IS NULL',
          [branchId, trimmedCode],
        );
        if (duplicate.any((row) => row['resource_id'] != tableId)) {
          throw StateError('Table code already exists in this branch.');
        }
        if (tableId != null && !active) {
          final occupied = await txn.query(
            'pos_sales',
            columns: ['sale_id'],
            where:
                "branch_id=? AND resource_id=? "
                "AND status='OPEN' AND deleted_at_ms IS NULL",
            whereArgs: [branchId, tableId],
            limit: 1,
          );
          if (occupied.isNotEmpty) {
            throw StateError('Close/transfer its running order first.');
          }
        }
        final currentDetails = <String, dynamic>{};
        if (tableId != null) {
          final current = await txn.query(
            'biz_resources',
            columns: ['details_json'],
            where:
                "resource_id=? AND branch_id=? AND resource_type='TABLE' "
                'AND deleted_at_ms IS NULL',
            whereArgs: [tableId, branchId],
            limit: 1,
          );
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
            ...data,
            'resource_uid': resUid,
            'branch_id': branchId,
            'resource_type': 'TABLE',
          });
        } else {
          await txn.update(
            'biz_resources',
            data,
            where: 'resource_id=? AND branch_id=?',
            whereArgs: [tableId, branchId],
          );
        }
      },
    );
  }
}
