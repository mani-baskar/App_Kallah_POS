import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';

/// All 20 canonical `purchase.*` function keys.
abstract final class PurchaseFunctionKeys {
  static const overviewOpen = 'purchase.overview.open';
  static const overviewKpis = 'purchase.overview.kpis';
  static const overviewPending = 'purchase.overview.pending';
  static const overviewQuickActions = 'purchase.overview.quick_actions';

  static const planningSuggestions = 'purchase.planning.suggestions';
  static const planningDraft = 'purchase.planning.draft';
  static const planningApprove = 'purchase.planning.approve';

  static const ordersList = 'purchase.orders.list';
  static const ordersCreate = 'purchase.orders.create';
  static const ordersEdit = 'purchase.orders.edit';
  static const ordersCancel = 'purchase.orders.cancel';

  static const receiptsList = 'purchase.receipts.list';
  static const receiptsPost = 'purchase.receipts.post';
  static const receiptsCostLayer = 'purchase.receipts.cost_layer';

  static const invoicesList = 'purchase.invoices.list';
  static const invoicesPost = 'purchase.invoices.post';
  static const invoicesPayable = 'purchase.invoices.payable';

  static const historyList = 'purchase.history.list';
  static const historyDetail = 'purchase.history.detail';
  static const historyExport = 'purchase.history.export';

  static const all = <String>[
    overviewOpen, overviewKpis, overviewPending, overviewQuickActions,
    planningSuggestions, planningDraft, planningApprove,
    ordersList, ordersCreate, ordersEdit, ordersCancel,
    receiptsList, receiptsPost, receiptsCostLayer,
    invoicesList, invoicesPost, invoicesPayable,
    historyList, historyDetail, historyExport,
  ];
}

class PurchaseSnapshot {
  const PurchaseSnapshot({
    required this.policy,
    required this.purchases,
    required this.orders,
    required this.suppliers,
    required this.items,
    required this.lowStockItems,
    required this.totalSpendPaise,
  });

  final ModulePolicySnapshot policy;
  final List<Map<String, Object?>> purchases;
  final List<Map<String, Object?>> orders;
  final List<Map<String, Object?>> suppliers;
  final List<Map<String, Object?>> items;
  final List<Map<String, Object?>> lowStockItems;
  final int totalSpendPaise;
}

class PurchaseService {
  PurchaseService(this.database, {this.controller})
      : foundation = ModuleFoundation(
          database,
          moduleCode: 'purchase',
          controller: controller,
        );

  final AppDatabase database;
  final ControllingEngine? controller;
  final ModuleFoundation foundation;

  Future<PurchaseSnapshot> load() async {
    final policy = await foundation.loadPolicy();
    final db = await database.open();
    final purchases = await db.rawQuery(
      'SELECT p.*, s.party_name AS supplier_name '
      'FROM pos_purchases p '
      'LEFT JOIN mst_parties s ON s.party_id=p.supplier_id '
      'WHERE p.branch_id=? AND p.deleted_at_ms IS NULL '
      'ORDER BY p.created_at_ms DESC LIMIT 100',
      [policy.branchId],
    );
    final orders = await db.query(
      'ops_document_steps',
      where: "branch_id=? AND step_kind IN ('PO','RFQ','GRN') AND deleted_at_ms IS NULL",
      whereArgs: [policy.branchId],
      orderBy: 'modified_at_ms DESC',
      limit: 100,
    );
    final suppliers = await db.query(
      'mst_parties',
      where: "tenant_uid=? AND party_type IN ('SUPPLIER','BOTH') AND is_active=1 AND deleted_at_ms IS NULL",
      whereArgs: [policy.tenantUid],
      orderBy: 'party_name ASC',
    );
    final items = await db.rawQuery(
      'SELECT i.item_id, i.item_uid, i.item_code, i.item_name, '
      'COALESCE(bi.cost_price_paise, 0) AS cost_price_paise, '
      'COALESCE(bi.reorder_level_milli, 0) AS reorder_level_milli, '
      'COALESCE((SELECT SUM(m.qty_delta_milli) FROM inv_stock_movements m '
      '  WHERE m.branch_id=? AND m.item_id=i.item_id AND m.deleted_at_ms IS NULL), 0) AS qty_milli '
      'FROM mst_items i '
      'LEFT JOIN mst_branch_items bi ON bi.branch_id=? AND bi.item_id=i.item_id '
      'WHERE i.tenant_uid=? AND i.is_active=1 AND i.deleted_at_ms IS NULL '
      'ORDER BY i.item_name ASC',
      [policy.branchId, policy.branchId, policy.tenantUid],
    );
    final lowStock = items.where((i) {
      final reorder = ModuleFoundation.number(i['reorder_level_milli']);
      final qty = ModuleFoundation.number(i['qty_milli']);
      return reorder > 0 && qty <= reorder;
    }).toList();
    final totalSpend = purchases.fold<int>(
      0,
      (sum, r) => sum + ModuleFoundation.number(r['total_paise']),
    );
    return PurchaseSnapshot(
      policy: policy,
      purchases: purchases,
      orders: orders,
      suppliers: suppliers,
      items: items,
      lowStockItems: lowStock,
      totalSpendPaise: totalSpend,
    );
  }

  Future<void> createPurchaseOrder({
    required String supplierUid,
    required String notes,
  }) async {
    final db = await database.open();
    final uid = await foundation.newUid(db, 'po');
    final policy = await foundation.loadPolicy();
    final docNo = await foundation.nextCode(
      db,
      table: 'ops_document_steps',
      column: 'document_no',
      prefix: 'PO',
      branchId: policy.branchId,
    );
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: PurchaseFunctionKeys.ordersCreate,
      domain: 'purchase_document',
      aggregateUid: uid,
      auditAction: 'CREATE_PURCHASE_ORDER',
      commandBody: {
        'action': 'upsert',
        'fields': {
          'table': 'ops_document_steps',
          'uid_col': 'step_uid',
          'uid_val': uid,
          'row': {
            'step_uid': uid,
            'step_kind': 'PO',
            'document_no': docNo,
            'party_uid': supplierUid,
            'state': 'OPEN',
            'notes': notes.trim(),
            'event_ms': nowMs,
            'modified_at_ms': nowMs,
          },
        },
      },
      writeLocal: (txn, p) async {
        await txn.insert('ops_document_steps', {
          'branch_id': p.branchId,
          'step_uid': uid,
          'step_kind': 'PO',
          'document_no': docNo,
          'party_uid': supplierUid,
          'state': 'OPEN',
          'notes': notes.trim(),
          'event_ms': nowMs,
          'record_version': 1,
          'modified_at_ms': nowMs,
        });
      },
    );
  }

  Future<void> postPurchaseReceipt({
    required int supplierId,
    required int itemId,
    required int qtyMilli,
    required int unitCostPaise,
    bool createPayable = false,
  }) async {
    if (qtyMilli <= 0) throw const FormatException('Quantity must be positive.');
    if (unitCostPaise < 0) throw const FormatException('Cost must be non-negative.');
    final db = await database.open();
    final policy = await foundation.loadPolicy();
    final purchaseUid = await foundation.newUid(db, 'pur');
    final lineUid = await foundation.newUid(db, 'pline');
    final mvUid = await foundation.newUid(db, 'mv');
    final purchaseNo = await foundation.nextCode(
      db,
      table: 'pos_purchases',
      column: 'purchase_no',
      prefix: 'PUR',
      branchId: policy.branchId,
    );
    final lineTotal = (qtyMilli * unitCostPaise) ~/ 1000;
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: PurchaseFunctionKeys.receiptsPost,
      domain: 'purchase_document',
      aggregateUid: purchaseUid,
      auditAction: 'POST_PURCHASE_RECEIPT',
      commandBody: {
        'action': 'post',
        'fields': {
          'table': 'pos_purchases',
          'uid_col': 'purchase_uid',
          'uid_val': purchaseUid,
          'row': {
            'purchase_uid': purchaseUid,
            'supplier_id': supplierId,
            'purchase_no': purchaseNo,
            'status': 'POSTED',
            'total_paise': lineTotal,
            'created_at_ms': nowMs,
            'received_at_ms': nowMs,
            'modified_at_ms': nowMs,
          },
        },
      },
      writeLocal: (txn, p) async {
        // Ensure branch item exists so composite FK on inv_stock_movements succeeds
        final bi = await txn.query(
          'mst_branch_items',
          where: 'branch_id=? AND item_id=?',
          whereArgs: [p.branchId, itemId],
          limit: 1,
        );
        if (bi.isEmpty) {
          final biUid = await foundation.newUid(txn, 'bi');
          await txn.insert('mst_branch_items', {
            'branch_item_uid': biUid,
            'branch_id': p.branchId,
            'item_id': itemId,
            'selling_price_paise': unitCostPaise,
            'cost_price_paise': unitCostPaise,
            'reorder_level_milli': 0,
            'is_available': 1,
            'modified_at_ms': nowMs,
          });
        }
        final purId = await txn.insert('pos_purchases', {
          'purchase_uid': purchaseUid,
          'branch_id': p.branchId,
          'supplier_id': supplierId,
          'purchase_no': purchaseNo,
          'status': 'POSTED',
          'total_paise': lineTotal,
          'created_at_ms': nowMs,
          'received_at_ms': nowMs,
          'modified_at_ms': nowMs,
        });
        final lineId = await txn.insert('pos_purchase_lines', {
          'purchase_line_uid': lineUid,
          'purchase_id': purId,
          'line_no': 1,
          'item_id': itemId,
          'qty_milli': qtyMilli,
          'unit_cost_paise': unitCostPaise,
          'discount_paise': 0,
          'tax_paise': 0,
          'line_total_paise': lineTotal,
          'modified_at_ms': nowMs,
        });
        await txn.insert('inv_stock_movements', {
          'movement_uid': mvUid,
          'branch_id': p.branchId,
          'item_id': itemId,
          'purchase_line_id': lineId,
          'reason': 'PURCHASE',
          'qty_delta_milli': qtyMilli,
          'movement_at_ms': nowMs,
          'notes': 'GRN $purchaseNo',
          'modified_at_ms': nowMs,
        });
        if (createPayable && lineTotal > 0) {
          final obUid = await foundation.newUid(txn, 'ob');
          await txn.insert('crd_obligations', {
            'branch_id': p.branchId,
            'record_uid': obUid,
            'direction': 'PAYABLE',
            'party_uid': '$supplierId',
            'source_kind': 'PURCHASE',
            'source_uid': purchaseNo,
            'total_paise': lineTotal,
            'open_paise': lineTotal,
            'due_ms': nowMs + 7 * 86400000,
            'state': 'OPEN',
            'record_version': 1,
            'modified_at_ms': nowMs,
          });
        }
      },
    );
  }
}
