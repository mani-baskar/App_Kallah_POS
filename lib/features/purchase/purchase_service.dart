import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';
import '../inventory/inventory_service.dart';
import '../credit_dues/credit_dues_service.dart';

/// All 20 canonical `purchase.*` function keys.
abstract final class PurchaseFunctionKeys {
  static const overviewOpen = 'purchase.overview.open';
  static const branchPurchaseStatus =
      'purchase.overview.branch_purchase_status';
  static const openOrderCount = 'purchase.overview.open_order_count';
  static const expectedReceipts = 'purchase.overview.expected_receipts';
  static const invoiceExceptionCount =
      'purchase.overview.invoice_exception_count';
  static const createPurchaseRequest =
      'purchase.planning.create_purchase_request';
  static const approveOrRejectRequest =
      'purchase.planning.approve_or_reject_request';
  static const createPurchaseOrder = 'purchase.orders.create_purchase_order';
  static const purchaseOrderDetail = 'purchase.orders.purchase_order_detail';
  static const amendOrCancelOrder = 'purchase.orders.amend_or_cancel_order';
  static const pendingSupplierOrders =
      'purchase.orders.pending_supplier_orders';
  static const createGoodsReceipt = 'purchase.receipts.create_goods_receipt';
  static const partialReceiptStatus =
      'purchase.receipts.partial_receipt_status';
  static const approveOrRejectReceipt =
      'purchase.receipts.approve_or_reject_receipt';
  static const captureSupplierInvoice =
      'purchase.invoices.capture_supplier_invoice';
  static const supplierInvoiceHistory =
      'purchase.invoices.supplier_invoice_history';
  static const captureAdditionalCharges =
      'purchase.invoices.capture_additional_charges';
  static const approveAndPostInvoice =
      'purchase.invoices.approve_and_post_invoice';
  static const historyOpen = 'purchase.history.open';
  static const approvalHistory = 'purchase.history.approval_history';

  static const all = <String>[
    overviewOpen,
    branchPurchaseStatus,
    openOrderCount,
    expectedReceipts,
    invoiceExceptionCount,
    createPurchaseRequest,
    approveOrRejectRequest,
    createPurchaseOrder,
    purchaseOrderDetail,
    amendOrCancelOrder,
    pendingSupplierOrders,
    createGoodsReceipt,
    partialReceiptStatus,
    approveOrRejectReceipt,
    captureSupplierInvoice,
    supplierInvoiceHistory,
    captureAdditionalCharges,
    approveAndPostInvoice,
    historyOpen,
    approvalHistory,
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

  Future<PurchaseSnapshot> load() => database.transaction((txn) async {
    final p = await foundation.loadPolicyInTransaction(txn);
    final suppliersPolicy = await ModuleFoundation(
      database,
      moduleCode: 'suppliers',
    ).loadPolicyInTransaction(txn);
    final inv = await ModuleFoundation(
      database,
      moduleCode: 'inventory',
    ).loadPolicyInTransaction(txn);
    final purchases =
        p.canAny([
          PurchaseFunctionKeys.captureSupplierInvoice,
          PurchaseFunctionKeys.supplierInvoiceHistory,
          PurchaseFunctionKeys.historyOpen,
        ])
        ? await txn.rawQuery(
            'SELECT d.*,s.party_name AS supplier_name,w.requested_by,w.record_version AS review_version '
            'FROM pos_purchases d LEFT JOIN mst_parties s ON s.party_id=d.supplier_id AND s.tenant_uid=? '
            "LEFT JOIN ops_work_items w ON w.branch_id=d.branch_id AND w.source_kind='PURCHASE_INVOICE' AND w.source_uid=d.purchase_uid "
            'WHERE d.branch_id=? AND d.deleted_at_ms IS NULL ORDER BY d.created_at_ms DESC LIMIT 100',
            [p.tenantUid, p.branchId],
          )
        : <Map<String, Object?>>[];
    final orders = await txn.rawQuery(
      'SELECT d.*,w.requested_by,l.qty_milli,l.accepted_milli,l.unit_price_paise,i.item_name '
      'FROM ops_document_steps d LEFT JOIN ops_work_items w ON w.branch_id=d.branch_id AND w.record_uid=d.record_uid '
      'LEFT JOIN ops_step_lines l ON l.branch_id=d.branch_id AND l.step_uid=d.record_uid AND l.line_no=1 '
      'LEFT JOIN mst_items i ON i.item_uid=l.item_uid AND i.tenant_uid=? '
      'WHERE d.branch_id=? AND d.deleted_at_ms IS NULL AND '
      "((d.step_kind='PO' AND ?=1) OR (d.step_kind='GRN' AND ?=1)) "
      'ORDER BY d.occurred_at_ms DESC LIMIT 100',
      [
        p.tenantUid,
        p.branchId,
        p.canAny([
              PurchaseFunctionKeys.createPurchaseOrder,
              PurchaseFunctionKeys.purchaseOrderDetail,
              PurchaseFunctionKeys.pendingSupplierOrders,
            ])
            ? 1
            : 0,
        p.canAny([
              PurchaseFunctionKeys.createGoodsReceipt,
              PurchaseFunctionKeys.approveOrRejectReceipt,
            ])
            ? 1
            : 0,
      ],
    );
    final suppliers =
        suppliersPolicy.can('suppliers.supplier_directory.search_supplier') &&
            p.canAny([
              PurchaseFunctionKeys.createPurchaseOrder,
              PurchaseFunctionKeys.createGoodsReceipt,
            ])
        ? await txn.rawQuery(
            'SELECT p.party_id,p.party_uid,p.party_name FROM mst_parties p WHERE ' +
                ModuleFoundation.partyScope('SUPPLIER') +
                ' AND p.is_active=1 ORDER BY p.party_name',
            ModuleFoundation.partyScopeArgs(p),
          )
        : <Map<String, Object?>>[];
    final items =
        inv.can(InventoryFunctionKeys.productsLookup) &&
            p.canAny([
              PurchaseFunctionKeys.createGoodsReceipt,
              PurchaseFunctionKeys.createPurchaseRequest,
            ])
        ? await txn.rawQuery(
            'SELECT i.item_id,i.item_uid,i.item_name,bi.reorder_level_milli,' +
                (inv.can(InventoryFunctionKeys.productsCostPrice)
                    ? 'bi.cost_price_paise'
                    : '0') +
                ' AS cost_price_paise,'
                    '(SELECT COALESCE(SUM(m.qty_delta_milli),0) FROM inv_stock_movements m '
                    'WHERE m.branch_id=bi.branch_id AND m.item_id=i.item_id AND m.deleted_at_ms IS NULL) AS qty_milli '
                    'FROM mst_items i JOIN mst_branch_items bi USING(item_id) WHERE bi.branch_id=? '
                    'AND i.tenant_uid=? AND i.is_active=1 AND bi.is_available=1 AND i.deleted_at_ms IS NULL '
                    'AND bi.deleted_at_ms IS NULL ORDER BY i.item_name',
            [p.branchId, p.tenantUid],
          )
        : <Map<String, Object?>>[];
    final low =
        p.can(PurchaseFunctionKeys.createPurchaseRequest) &&
            inv.can(InventoryFunctionKeys.alertsLowStockSummary)
        ? items
              .where(
                (i) =>
                    ModuleFoundation.number(i['reorder_level_milli']) > 0 &&
                    ModuleFoundation.number(i['qty_milli']) <=
                        ModuleFoundation.number(i['reorder_level_milli']),
              )
              .toList()
        : <Map<String, Object?>>[];
    final total = p.can(PurchaseFunctionKeys.supplierInvoiceHistory)
        ? ModuleFoundation.number(
            (await txn.rawQuery(
              "SELECT COALESCE(SUM(total_paise),0) AS n FROM pos_purchases WHERE branch_id=? AND status='POSTED' AND deleted_at_ms IS NULL",
              [p.branchId],
            )).single['n'],
          )
        : 0;
    return PurchaseSnapshot(
      policy: p,
      purchases: purchases,
      orders: orders,
      suppliers: suppliers,
      items: items,
      lowStockItems: low,
      totalSpendPaise: total,
    );
  });

  Future<void> createPurchaseOrder({
    required String supplierUid,
    required String notes,
  }) async {
    final note = ModuleFoundation.requiredNote(
      notes,
      label: 'Procurement justification',
    );
    final uid = await foundation.newUid(await database.open(), 'po');
    final now = DateTime.now().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: PurchaseFunctionKeys.createPurchaseOrder,
      domain: 'purchase_document',
      aggregateUid: uid,
      auditAction: 'CREATE_PO_DRAFT',
      commandBody: {
        'action': 'create_po_draft',
        'fields': {'record_uid': uid, 'party_uid': supplierUid, 'note': note},
      },
      writeLocal: (txn, p) async {
        await foundation.requireOwner(txn, 'suppliers', [
          'suppliers.supplier_directory.branch_eligibility',
        ], write: false);
        await ModuleFoundation.requireParty(txn, p, supplierUid, 'SUPPLIER');
        final no = await foundation.nextCode(
          txn,
          table: 'ops_document_steps',
          column: 'document_no',
          prefix: 'PO',
          branchId: p.branchId,
        );
        await txn.insert('ops_document_steps', {
          'branch_id': p.branchId,
          'record_uid': uid,
          'step_kind': 'PO',
          'party_uid': supplierUid,
          'state': 'DRAFT',
          'document_no': no,
          'request_key': 'po:$uid',
          'occurred_at_ms': now,
          'note': note,
          'record_version': 1,
          'modified_at_ms': now,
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
    String? receiptUid,
  }) async {
    ModuleFoundation.positiveAmount(qtyMilli);
    ModuleFoundation.positiveAmount(unitCostPaise, allowZero: true);
    if (createPayable)
      throw StateError(
        'Payables originate from a separately reviewed supplier invoice.',
      );
    final p = await foundation.loadPolicy();
    final before = await database.transaction((txn) async {
      final parties = await txn.query(
        'mst_parties',
        columns: ['party_uid'],
        where: 'party_id=?',
        whereArgs: [supplierId],
      );
      if (parties.length != 1) throw StateError('Supplier unavailable.');
      final supplier = await ModuleFoundation.requireParty(
        txn,
        p,
        parties.single['party_uid'] as String,
        'SUPPLIER',
      );
      final item = await ModuleFoundation.requireItem(txn, p, itemId);
      InventoryService.validateQtyForUnit(
        qtyMilli,
        ModuleFoundation.number(item['decimal_precision']),
      );
      return (supplier: supplier, item: item);
    });
    final uid =
        receiptUid ?? await foundation.newUid(await database.open(), 'grn');
    final lineUid = 'line-$uid';
    final now = DateTime.now().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: PurchaseFunctionKeys.createGoodsReceipt,
      domain: 'purchase_document',
      aggregateUid: uid,
      auditAction: 'CREATE_GRN_DRAFT',
      commandBody: {
        'action': 'create_grn_draft',
        'fields': {
          'record_uid': uid,
          'line_uid': lineUid,
          'party_uid': before.supplier['party_uid'],
          'item_uid': before.item['item_uid'],
          'qty_milli': qtyMilli,
          'unit_price_paise': unitCostPaise,
        },
      },
      writeLocal: (txn, live) async {
        await foundation.requireOwner(txn, 'suppliers', [
          'suppliers.supplier_directory.branch_eligibility',
        ], write: false);
        await ModuleFoundation.requireParty(
          txn,
          live,
          before.supplier['party_uid'] as String,
          'SUPPLIER',
        );
        final item = await ModuleFoundation.requireItem(txn, live, itemId);
        if (item['item_uid'] != before.item['item_uid'])
          throw StateError('Product changed before receipt.');
        final no = await foundation.nextCode(
          txn,
          table: 'ops_document_steps',
          column: 'document_no',
          prefix: 'GRN',
          branchId: live.branchId,
        );
        await txn.insert('ops_document_steps', {
          'branch_id': live.branchId,
          'record_uid': uid,
          'step_kind': 'GRN',
          'party_uid': before.supplier['party_uid'],
          'state': 'DRAFT',
          'document_no': no,
          'request_key': 'grn:$uid',
          'occurred_at_ms': now,
          'record_version': 1,
          'modified_at_ms': now,
        });
        await txn.insert('ops_step_lines', {
          'branch_id': live.branchId,
          'record_uid': lineUid,
          'step_uid': uid,
          'line_no': 1,
          'item_uid': item['item_uid'],
          'qty_milli': qtyMilli,
          'unit_price_paise': unitCostPaise,
          'line_state': 'DRAFT',
          'record_version': 1,
          'modified_at_ms': now,
        });
        await txn.insert('ops_work_items', {
          'branch_id': live.branchId,
          'record_uid': uid,
          'source_kind': 'GRN',
          'source_uid': uid,
          'action_code': 'INSPECT_RECEIPT',
          'state': 'REQUESTED',
          'requested_by': '${live.actorUserId}',
          'request_key': 'grn-review:$uid',
          'record_version': 1,
          'modified_at_ms': now,
        });
      },
    );
  }

  Future<void> approveReceipt(
    String uid, {
    required int expectedVersion,
    required bool physicallyReceived,
    required String reason,
    bool accept = true,
    int? acceptedMilli,
  }) async {
    if (accept && !physicallyReceived)
      throw const FormatException('Physical receipt inspection is required.');
    final note = ModuleFoundation.requiredNote(reason);
    final now = DateTime.now().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: PurchaseFunctionKeys.approveOrRejectReceipt,
      domain: 'purchase_document',
      aggregateUid: uid,
      auditAction: accept ? 'ACCEPT_GRN' : 'REJECT_GRN',
      commandBody: {
        'action': 'inspect_grn',
        'fields': {
          'record_uid': uid,
          'expected_version': expectedVersion,
          'accept': accept,
          'physically_received': physicallyReceived,
          'accepted_milli': acceptedMilli,
          'reason': note,
        },
      },
      writeLocal: (txn, p) async {
        if (!p.isSupervisor)
          throw StateError('Supervisor receipt approval required.');
        final rows = await txn.rawQuery(
          'SELECT d.*,w.requested_by,w.state AS review_state '
          'FROM ops_document_steps d JOIN ops_work_items w ON w.branch_id=d.branch_id AND w.record_uid=d.record_uid '
          "WHERE d.branch_id=? AND d.record_uid=? AND d.step_kind='GRN' AND d.state='DRAFT' "
          'AND d.record_version=? AND d.deleted_at_ms IS NULL AND w.deleted_at_ms IS NULL',
          [p.branchId, uid, expectedVersion],
        );
        final isOwner = p.actorRoleCode.toUpperCase() == 'OWNER';
        if (rows.length != 1 ||
            (!isOwner && rows.single['requested_by'] == '${p.actorUserId}') ||
            rows.single['review_state'] != 'REQUESTED') {
          throw StateError(
            'Another reviewer and unchanged receipt are required.',
          );
        }
        await ModuleFoundation.requireParty(
          txn,
          p,
          rows.single['party_uid'] as String,
          'SUPPLIER',
        );
        final lines = await txn.query(
          'ops_step_lines',
          where: 'branch_id=? AND step_uid=? AND deleted_at_ms IS NULL',
          whereArgs: [p.branchId, uid],
        );
        if (lines.length != 1)
          throw StateError(
            'This receipt editor requires one inspectable line.',
          );
        final line = lines.single;
        final qty = ModuleFoundation.number(line['qty_milli']);
        final accepted = accept ? (acceptedMilli ?? qty) : 0;
        if (accepted < 0 || accepted > qty || (accept && accepted == 0))
          throw const FormatException('Check accepted quantity.');
        await txn.update(
          'ops_document_steps',
          {
            'state': accept ? 'ACCEPTED' : 'REJECTED',
            'completed_at_ms': now,
            'record_version': expectedVersion + 1,
            'modified_at_ms': now,
          },
          where: 'branch_id=? AND record_uid=?',
          whereArgs: [p.branchId, uid],
        );
        await txn.update(
          'ops_step_lines',
          {
            'accepted_milli': accepted,
            'rejected_milli': qty - accepted,
            'line_state': accept ? 'ACCEPTED' : 'REJECTED',
            'record_version':
                ModuleFoundation.number(line['record_version']) + 1,
            'modified_at_ms': now,
          },
          where: 'branch_id=? AND record_uid=?',
          whereArgs: [p.branchId, line['record_uid']],
        );
        final decidedBy =
            isOwner && rows.single['requested_by'] == '${p.actorUserId}'
            ? '${p.actorUserId}:owner_approved'
            : '${p.actorUserId}';
        await txn.update(
          'ops_work_items',
          {
            'state': accept ? 'APPROVED' : 'REJECTED',
            'decided_by': decidedBy,
            'decided_at_ms': now,
            'reason': note,
            'record_version': 2,
            'modified_at_ms': now,
          },
          where: 'branch_id=? AND record_uid=?',
          whereArgs: [p.branchId, uid],
        );
        if (accept)
          await InventoryService(
            database,
            controller: controller,
          ).recordReviewedSourceInTransaction(
            txn,
            p,
            sourceUid: uid,
            sourceLineUid: line['record_uid'] as String,
            saleReturn: false,
          );
      },
    );
  }

  Future<void> captureInvoice(
    String receiptUid, {
    required String supplierBillNumber,
  }) async {
    final bill = ModuleFoundation.requiredNote(
      supplierBillNumber,
      label: 'Supplier bill number',
      max: 100,
    );
    final uid = await foundation.newUid(await database.open(), 'pur');
    final now = DateTime.now().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: PurchaseFunctionKeys.captureSupplierInvoice,
      domain: 'purchase_document',
      aggregateUid: uid,
      auditAction: 'CAPTURE_SUPPLIER_INVOICE',
      commandBody: {
        'action': 'capture_invoice',
        'fields': {
          'purchase_uid': uid,
          'receipt_uid': receiptUid,
          'supplier_bill_number': bill,
        },
      },
      writeLocal: (txn, p) async {
        final receipts = await txn.query(
          'ops_document_steps',
          where: "branch_id=? AND record_uid=? AND step_kind='GRN' AND state='ACCEPTED' AND deleted_at_ms IS NULL",
          whereArgs: [p.branchId, receiptUid],
        );
        if (receipts.length != 1) throw StateError('Accepted GRN required.');
        final receipt = receipts.single;
        final party = await ModuleFoundation.requireParty(
          txn,
          p,
          receipt['party_uid'] as String,
          'SUPPLIER',
        );
        final duplicates = await txn.query(
          'ops_document_steps',
          columns: ['record_uid'],
          where:
              "branch_id=? AND step_kind='SUPPLIER_INVOICE' AND "
              '(previous_uid=? OR (party_uid=? AND LOWER(TRIM(document_no))=?))',
          whereArgs: [
            p.branchId,
            receiptUid,
            receipt['party_uid'],
            bill.toLowerCase(),
          ],
          limit: 1,
        );
        if (duplicates.isNotEmpty)
          throw StateError(
            'This receipt or supplier bill is already invoiced.',
          );
        final lines = await txn.rawQuery(
          'SELECT l.*,i.item_id FROM ops_step_lines l JOIN mst_items i USING(item_uid) '
          "WHERE l.branch_id=? AND l.step_uid=? AND l.line_state='ACCEPTED' AND l.deleted_at_ms IS NULL",
          [p.branchId, receiptUid],
        );
        if (lines.length != 1)
          throw StateError('An accepted matched source line is required.');
        final line = lines.single;
        final qty = ModuleFoundation.number(line['accepted_milli']);
        final total = ModuleFoundation.lineAmount(
          qty,
          ModuleFoundation.number(line['unit_price_paise']),
        );
        ModuleFoundation.positiveAmount(total);
        final no = await foundation.nextCode(
          txn,
          table: 'pos_purchases',
          column: 'purchase_no',
          prefix: 'PUR',
          branchId: p.branchId,
        );
        final id = await txn.insert('pos_purchases', {
          'purchase_uid': uid,
          'branch_id': p.branchId,
          'supplier_id': party['party_id'],
          'purchase_no': no,
          'status': 'DRAFT',
          'total_paise': total,
          'created_at_ms': now,
          'received_at_ms': receipt['completed_at_ms'],
          'last_updated': now,
          'row_version': 1,
          'sync_status': 'SYNCED',
        });
        await txn.insert('pos_purchase_lines', {
          'purchase_line_uid': 'line-$uid',
          'purchase_id': id,
          'line_no': 1,
          'item_id': line['item_id'],
          'qty_milli': qty,
          'unit_cost_paise': line['unit_price_paise'],
          'discount_paise': 0,
          'tax_paise': 0,
          'line_total_paise': total,
          'last_updated': now,
          'row_version': 1,
          'sync_status': 'SYNCED',
        });
        await txn.insert('ops_document_steps', {
          'branch_id': p.branchId,
          'record_uid': 'invoice-$uid',
          'step_kind': 'SUPPLIER_INVOICE',
          'source_uid': uid,
          'previous_uid': receiptUid,
          'party_uid': receipt['party_uid'],
          'state': 'DRAFT',
          'document_no': bill,
          'request_key': 'invoice:$uid',
          'occurred_at_ms': now,
          'record_version': 1,
          'modified_at_ms': now,
        });
        await txn.insert('ops_work_items', {
          'branch_id': p.branchId,
          'record_uid': uid,
          'source_kind': 'PURCHASE_INVOICE',
          'source_uid': uid,
          'action_code': 'POST_INVOICE',
          'state': 'REQUESTED',
          'requested_by': '${p.actorUserId}',
          'amount_paise': total,
          'request_key': 'invoice-review:$uid',
          'record_version': 1,
          'modified_at_ms': now,
        });
      },
    );
  }

  Future<void> approveInvoice(
    String uid, {
    required int expectedVersion,
    required String reason,
  }) async {
    final note = ModuleFoundation.requiredNote(reason);
    final now = DateTime.now().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: PurchaseFunctionKeys.approveAndPostInvoice,
      domain: 'purchase_document',
      aggregateUid: uid,
      auditAction: 'POST_SUPPLIER_INVOICE',
      commandBody: {
        'action': 'post_invoice',
        'fields': {
          'purchase_uid': uid,
          'expected_version': expectedVersion,
          'reason': note,
        },
      },
      writeLocal: (txn, p) async {
        if (!p.isSupervisor)
          throw StateError('Supervisor invoice approval required.');
        final rows = await txn.rawQuery(
          'SELECT d.*,w.requested_by,w.amount_paise AS review_amount,w.state AS review_state '
          'FROM pos_purchases d JOIN ops_work_items w ON w.branch_id=d.branch_id AND w.source_uid=d.purchase_uid '
          "WHERE d.branch_id=? AND d.purchase_uid=? AND d.status='DRAFT' AND d.row_version=? "
          "AND w.source_kind='PURCHASE_INVOICE' AND w.action_code='POST_INVOICE' "
          'AND d.deleted_at_ms IS NULL AND w.deleted_at_ms IS NULL',
          [p.branchId, uid, expectedVersion],
        );
        final isOwner = p.actorRoleCode.toUpperCase() == 'OWNER';
        if (rows.length != 1 ||
            (!isOwner && rows.single['requested_by'] == '${p.actorUserId}') ||
            rows.single['review_state'] != 'REQUESTED' ||
            rows.single['review_amount'] != rows.single['total_paise']) {
          throw StateError(
            'An independent reviewer and unchanged invoice are required.',
          );
        }
        final matched = await txn.rawQuery(
          "SELECT l.purchase_line_uid FROM pos_purchase_lines l "
          "JOIN ops_document_steps d ON d.branch_id=? AND d.source_uid=? AND d.step_kind=\'SUPPLIER_INVOICE\' AND d.state=\'DRAFT\' AND d.deleted_at_ms IS NULL "
          "JOIN ops_document_steps g ON g.branch_id=d.branch_id AND g.record_uid=d.previous_uid AND g.step_kind=\'GRN\' AND g.state=\'ACCEPTED\' AND g.deleted_at_ms IS NULL "
          "JOIN ops_step_lines gl ON gl.branch_id=g.branch_id AND gl.step_uid=g.record_uid AND gl.line_state=\'ACCEPTED\' AND gl.deleted_at_ms IS NULL "
          'JOIN mst_items i ON i.item_uid=gl.item_uid '
          'JOIN mst_parties supplier ON supplier.party_uid=g.party_uid '
          'WHERE l.purchase_id=? AND l.deleted_at_ms IS NULL AND l.item_id=i.item_id '
          'AND l.qty_milli=gl.accepted_milli AND l.unit_cost_paise=gl.unit_price_paise '
          'AND l.discount_paise=0 AND l.tax_paise=0 AND l.line_total_paise=? AND supplier.party_id=? AND d.party_uid=g.party_uid',
          [
            p.branchId,
            uid,
            rows.single['purchase_id'],
            rows.single['total_paise'],
            rows.single['supplier_id'],
          ],
        );
        final actualLines = await txn.query(
          'pos_purchase_lines',
          columns: ['purchase_line_uid'],
          where: 'purchase_id=? AND deleted_at_ms IS NULL',
          whereArgs: [rows.single['purchase_id']],
        );
        if (matched.length != 1 || actualLines.length != 1)
          throw StateError(
            'Invoice and accepted receipt changed; reconcile before posting.',
          );

        await foundation.requireLegacyReady(txn, 'pos_purchases', uid);
        await txn.update(
          'pos_purchases',
          {
            'status': 'POSTED',
            'row_version': expectedVersion + 1,
            'last_updated': now,
            'sync_status': 'SYNCED',
          },
          where: 'branch_id=? AND purchase_uid=?',
          whereArgs: [p.branchId, uid],
        );
        final decidedBy =
            isOwner && rows.single['requested_by'] == '${p.actorUserId}'
            ? '${p.actorUserId}:owner_approved'
            : '${p.actorUserId}';
        await txn.update(
          'ops_work_items',
          {
            'state': 'APPROVED',
            'decided_by': decidedBy,
            'decided_at_ms': now,
            'reason': note,
            'record_version': 2,
            'modified_at_ms': now,
          },
          where: 'branch_id=? AND record_uid=?',
          whereArgs: [p.branchId, uid],
        );
        await txn.update(
          'ops_document_steps',
          {'state': 'POSTED', 'record_version': 2, 'modified_at_ms': now},
          where:
              "branch_id=? AND step_kind='SUPPLIER_INVOICE' AND source_uid=?",
          whereArgs: [p.branchId, uid],
        );
        final creditPolicy = await ModuleFoundation(
          database,
          moduleCode: 'credit_dues',
          controller: controller,
        ).loadPolicyInTransaction(txn);
        if (creditPolicy.can(CreditDuesFunctionKeys.supplierDuesOpen)) {
          await CreditDuesService(
            database,
            controller: controller,
          ).originatePurchaseInTransaction(txn, p, uid);
        }
      },
    );
  }
}
