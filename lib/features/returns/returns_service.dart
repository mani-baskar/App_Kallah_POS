import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';

import 'package:sqflite_common/sqlite_api.dart';

import '../inventory/inventory_service.dart';

/// All 23 canonical `returns.*` function keys.
abstract final class ReturnsFunctionKeys {
  static const processRefund = 'returns.refunds.process_refund';
  static const overviewOpen = 'returns.overview.open';
  static const todayReturnCount = 'returns.overview.today_return_count';
  static const approvedReturnValue = 'returns.overview.approved_return_value';
  static const pendingRefundSummary = 'returns.overview.pending_refund_summary';
  static const lookupOriginalInvoice =
      'returns.sales_returns.lookup_original_invoice';
  static const calculateReturnValue =
      'returns.sales_returns.calculate_return_value';
  static const submitReturnRequest =
      'returns.sales_returns.submit_return_request';
  static const postSaleReturn = 'returns.sales_returns.post_sale_return';
  static const calculateRefundableBalance =
      'returns.refunds.calculate_refundable_balance';
  static const creditBalanceAdjustmentHandoff =
      'returns.refunds.credit_balance_adjustment_handoff';
  static const storeCreditHandoff = 'returns.refunds.store_credit_handoff';
  static const calculateExchangeDifference =
      'returns.exchanges.calculate_exchange_difference';
  static const postReplacement = 'returns.exchanges.post_replacement';
  static const approveSellableRestock =
      'returns.damaged_items.approve_sellable_restock';
  static const quarantineReturn = 'returns.damaged_items.quarantine_return';
  static const supplierReturnHandoff =
      'returns.damaged_items.supplier_return_handoff';
  static const supplierDispatchStockHandoff =
      'returns.damaged_items.supplier_dispatch_stock_handoff';
  static const supplierCreditAdjustment =
      'returns.damaged_items.supplier_credit_adjustment';
  static const evaluateApprovalAuthority =
      'returns.approvals_disputes.evaluate_approval_authority';
  static const decisionAuditTrail =
      'returns.approvals_disputes.decision_audit_trail';
  static const customerReturnHistory =
      'returns.history.customer_return_history';
  static const analyticsHandoff = 'returns.history.analytics_handoff';

  static const all = <String>[
    processRefund,
    overviewOpen,
    todayReturnCount,
    approvedReturnValue,
    pendingRefundSummary,
    lookupOriginalInvoice,
    calculateReturnValue,
    submitReturnRequest,
    postSaleReturn,
    calculateRefundableBalance,
    creditBalanceAdjustmentHandoff,
    storeCreditHandoff,
    calculateExchangeDifference,
    postReplacement,
    approveSellableRestock,
    quarantineReturn,
    supplierReturnHandoff,
    supplierDispatchStockHandoff,
    supplierCreditAdjustment,
    evaluateApprovalAuthority,
    decisionAuditTrail,
    customerReturnHistory,
    analyticsHandoff,
  ];
}

class ReturnsSnapshot {
  const ReturnsSnapshot({
    required this.policy,
    required this.returns,
    required this.refunds,
    required this.damagedMovements,
    required this.sales,
    required this.items,
    required this.totalRefundedPaise,
  });

  final ModulePolicySnapshot policy;
  final List<Map<String, Object?>> returns;
  final List<Map<String, Object?>> refunds;
  final List<Map<String, Object?>> damagedMovements;
  final List<Map<String, Object?>> sales;
  final List<Map<String, Object?>> items;
  final int totalRefundedPaise;
}

class ReturnsService {
  ReturnsService(this.database, {this.controller})
    : foundation = ModuleFoundation(
        database,
        moduleCode: 'returns',
        controller: controller,
      );

  final AppDatabase database;
  final ControllingEngine? controller;
  final ModuleFoundation foundation;

  Future<ReturnsSnapshot> load() => database.transaction((txn) async {
    final p = await foundation.loadPolicyInTransaction(txn);
    final canReturns = p.canAny([
      ReturnsFunctionKeys.submitReturnRequest,
      ReturnsFunctionKeys.customerReturnHistory,
      ReturnsFunctionKeys.evaluateApprovalAuthority,
      ReturnsFunctionKeys.approveSellableRestock,
      ReturnsFunctionKeys.quarantineReturn,
    ]);
    final returns = canReturns
        ? await txn.rawQuery(
            'SELECT r.*,w.requested_by,w.state AS approval_state FROM pos_returns r LEFT JOIN ops_work_items w '
            "ON w.branch_id=r.branch_id AND w.source_kind='RETURN' AND w.source_uid=r.return_uid "
            'WHERE r.branch_id=? AND r.deleted_at_ms IS NULL ORDER BY r.created_at_ms DESC LIMIT 100',
            [p.branchId],
          )
        : <Map<String, Object?>>[];
    final refunds = p.can(ReturnsFunctionKeys.calculateRefundableBalance)
        ? await txn.query(
            'fin_payments',
            where: "branch_id=? AND return_id IS NOT NULL AND direction='OUT' AND deleted_at_ms IS NULL",
            whereArgs: [p.branchId],
            orderBy: 'occurred_at_ms DESC',
            limit: 100,
          )
        : <Map<String, Object?>>[];
    final damaged =
        p.canAny([
          ReturnsFunctionKeys.approveSellableRestock,
          ReturnsFunctionKeys.quarantineReturn,
        ])
        ? await txn.query(
            'ops_document_steps',
            where: "branch_id=? AND step_kind='RETURN_INSPECTION' AND deleted_at_ms IS NULL",
            whereArgs: [p.branchId],
            orderBy: 'occurred_at_ms DESC',
            limit: 100,
          )
        : <Map<String, Object?>>[];
    final salesOwner = await ModuleFoundation(
      database,
      moduleCode: 'sales',
    ).loadPolicyInTransaction(txn);
    final sales =
        p.can(ReturnsFunctionKeys.lookupOriginalInvoice) &&
            salesOwner.can('sales.history.preserve_invoice_snapshot')
        ? await txn.query(
            'pos_sales',
            where: "branch_id=? AND status='POSTED' AND deleted_at_ms IS NULL",
            whereArgs: [p.branchId],
            orderBy: 'posted_at_ms DESC',
            limit: 100,
          )
        : <Map<String, Object?>>[];
    final paid = p.can(ReturnsFunctionKeys.calculateRefundableBalance)
        ? ModuleFoundation.number(
            (await txn.rawQuery(
              "SELECT COALESCE(SUM(py.amount_paise),0) AS n FROM fin_payments py JOIN pos_returns r USING(return_id) "
              "WHERE py.branch_id=? AND r.branch_id=py.branch_id AND r.status='POSTED' AND py.direction='OUT' "
              "AND py.payment_status='CONFIRMED' AND r.deleted_at_ms IS NULL AND py.deleted_at_ms IS NULL",
              [p.branchId],
            )).single['n'],
          )
        : 0;
    return ReturnsSnapshot(
      policy: p,
      returns: returns,
      refunds: refunds,
      damagedMovements: damaged,
      sales: sales,
      items: const [],
      totalRefundedPaise: paid,
    );
  });

  Future<List<Map<String, Object?>>> quoteSaleReturn(
    int saleId, {
    Map<int, int>? quantities,
  }) => database.transaction((txn) async {
    final p = await foundation.loadPolicyInTransaction(txn);
    return _quote(txn, p, saleId, quantities);
  });

  Future<List<Map<String, Object?>>> _quote(
    Transaction txn,
    ModulePolicySnapshot p,
    int saleId,
    Map<int, int>? quantities,
  ) async {
    foundation.requireFunctions(p, [
      ReturnsFunctionKeys.lookupOriginalInvoice,
      ReturnsFunctionKeys.calculateReturnValue,
    ], write: false);
    await foundation.requireOwner(txn, 'sales', [
      'sales.history.preserve_invoice_snapshot',
    ], write: false);
    final sales = await txn.query(
      'pos_sales',
      where: "branch_id=? AND sale_id=? AND status='POSTED' AND deleted_at_ms IS NULL",
      whereArgs: [p.branchId, saleId],
    );
    if (sales.length != 1)
      throw StateError('Posted original invoice required in this branch.');
    final sale = sales.single;
    final lines = await txn.query(
      'pos_sale_lines',
      where: 'sale_id=? AND deleted_at_ms IS NULL',
      whereArgs: [saleId],
      orderBy: 'line_no',
    );
    if (lines.isEmpty ||
        lines.fold<int>(
              0,
              (n, l) => n + ModuleFoundation.number(l['line_total_paise']),
            ) !=
            sale['total_paise']) {
      throw StateError(
        'Invoice line allocations need owner reconciliation before return valuation.',
      );
    }
    final legacy = await txn.rawQuery(
      "SELECT r.return_uid FROM pos_returns r WHERE r.branch_id=? AND r.sale_id=? AND r.status IN ('DRAFT','POSTED') "
      'AND r.deleted_at_ms IS NULL AND NOT EXISTS(SELECT 1 FROM pos_return_lines l WHERE l.return_id=r.return_id AND l.deleted_at_ms IS NULL)',
      [p.branchId, saleId],
    );
    if (legacy.isNotEmpty)
      throw StateError(
        'An older return lacks source lines. Reconcile it before another return.',
      );
    if (quantities != null &&
        quantities.keys.any(
          (id) => !lines.any((l) => l['sale_line_id'] == id),
        )) {
      throw const FormatException('Unknown original invoice line.');
    }
    final result = <Map<String, Object?>>[];
    for (final line in lines) {
      final id = line['sale_line_id'] as int;
      final prior = (await txn.rawQuery(
        'SELECT COALESCE(SUM(l.qty_milli),0) AS qty,COALESCE(SUM(l.line_total_paise),0) AS value '
        'FROM pos_return_lines l JOIN pos_returns r USING(return_id) WHERE r.branch_id=? '
        "AND r.sale_id=? AND l.sale_line_id=? AND r.status IN ('DRAFT','POSTED') "
        'AND r.deleted_at_ms IS NULL AND l.deleted_at_ms IS NULL',
        [p.branchId, saleId, id],
      )).single;
      final sold = ModuleFoundation.number(line['qty_milli']),
          used = ModuleFoundation.number(prior['qty']);
      final wanted = quantities == null ? sold - used : quantities[id] ?? 0;
      if (wanted < 0 || wanted + used > sold)
        throw const FormatException(
          'Return quantity exceeds unreserved original quantity.',
        );
      if (wanted == 0) continue;
      final unit = await txn.query(
        'mst_units',
        columns: ['decimal_precision'],
        where: 'unit_code=?',
        whereArgs: [line['unit_code_snapshot']],
        limit: 1,
      );
      if (unit.length != 1)
        throw StateError('Original unit precision is unavailable.');
      InventoryService.validateQtyForUnit(
        wanted,
        ModuleFoundation.number(unit.single['decimal_precision']),
      );
      final target =
          (BigInt.from(ModuleFoundation.number(line['line_total_paise'])) *
                  BigInt.from(used + wanted) ~/
                  BigInt.from(sold))
              .toInt();
      final value = target - ModuleFoundation.number(prior['value']);
      if (value < 0)
        throw StateError('Earlier return value needs reconciliation.');
      result.add({
        ...line,
        'sale_uid': sale['sale_uid'],
        'return_qty_milli': wanted,
        'return_value_paise': value,
      });
    }
    if (result.isEmpty)
      throw StateError('No unreserved quantity remains on this invoice.');
    return result;
  }

  Future<void> postSaleReturn({
    required int saleId,
    required int refundPaise,
    required String method,
    String reason = '',
    Map<int, int>? quantitiesBySaleLine,
    String? requestUid,
  }) async {
    ModuleFoundation.positiveAmount(refundPaise, allowZero: true);
    final note = ModuleFoundation.requiredNote(reason);
    if (!{'CASH', 'UPI', 'CARD', 'BANK', 'CREDIT'}.contains(method))
      throw const FormatException('Unsupported refund intent.');
    final quote = await quoteSaleReturn(
      saleId,
      quantities: quantitiesBySaleLine,
    );
    if (quote.fold<int>(
          0,
          (n, l) => n + ModuleFoundation.number(l['return_value_paise']),
        ) !=
        refundPaise) {
      throw StateError(
        'Requested amount must match the original line valuation.',
      );
    }
    final qty = {
      for (final l in quote)
        l['sale_line_id'] as int: ModuleFoundation.number(
          l['return_qty_milli'],
        ),
    };
    final uid =
        requestUid ?? await foundation.newUid(await database.open(), 'ret');
    final now = DateTime.now().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: ReturnsFunctionKeys.submitReturnRequest,
      domain: 'return_document',
      aggregateUid: uid,
      auditAction: 'REQUEST_SALE_RETURN',
      commandBody: {
        'action': 'request_return',
        'fields': {
          'return_uid': uid,
          'sale_uid': quote.first['sale_uid'],
          'reason': note,
          'refund_intent': method,
          'lines': [
            for (final l in quote)
              {
                'sale_line_uid': l['sale_line_uid'],
                'qty_milli': l['return_qty_milli'],
                'value_paise': l['return_value_paise'],
              },
          ],
        },
      },
      writeLocal: (txn, p) async {
        final current = await _quote(txn, p, saleId, qty);
        if (current.fold<int>(
              0,
              (n, l) => n + ModuleFoundation.number(l['return_value_paise']),
            ) !=
            refundPaise) {
          throw StateError(
            'Return availability changed. Reload the original invoice.',
          );
        }
        final no = await foundation.nextCode(
          txn,
          table: 'pos_returns',
          column: 'return_no',
          prefix: 'RET',
          branchId: p.branchId,
        );
        final id = await txn.insert('pos_returns', {
          'return_uid': uid,
          'branch_id': p.branchId,
          'sale_id': saleId,
          'return_no': no,
          'return_type': 'SALE_RETURN',
          'status': 'DRAFT',
          'total_paise': refundPaise,
          'created_at_ms': now,
          'last_updated': now,
          'row_version': 1,
          'sync_status': 'SYNCED',
        });
        var lineNo = 0;
        for (final l in current) {
          lineNo++;
          await txn.insert('pos_return_lines', {
            'return_line_uid': '$uid-$lineNo',
            'return_id': id,
            'line_no': lineNo,
            'item_id': l['item_id'],
            'sale_line_id': l['sale_line_id'],
            'qty_milli': l['return_qty_milli'],
            'unit_refund_paise': l['unit_price_paise'],
            'line_total_paise': l['return_value_paise'],
            'last_updated': now,
            'row_version': 1,
            'sync_status': 'SYNCED',
          });
        }
        await txn.insert('ops_work_items', {
          'branch_id': p.branchId,
          'record_uid': uid,
          'source_kind': 'RETURN',
          'source_uid': uid,
          'action_code': 'APPROVE_RETURN',
          'state': 'REQUESTED',
          'requested_by': '${p.actorUserId}',
          'amount_paise': refundPaise,
          'reason': note,
          'request_key': 'return:$uid',
          'record_version': 1,
          'modified_at_ms': now,
        });
      },
    );
  }

  Future<void> reviewReturn(
    String uid, {
    required bool approve,
    required int expectedVersion,
    required String reason,
  }) async {
    final note = ModuleFoundation.requiredNote(reason);
    final now = DateTime.now().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: approve
          ? ReturnsFunctionKeys.postSaleReturn
          : ReturnsFunctionKeys.evaluateApprovalAuthority,
      domain: 'return_document',
      aggregateUid: uid,
      auditAction: approve ? 'POST_APPROVED_RETURN' : 'REJECT_RETURN',
      commandBody: {
        'action': 'review_return',
        'fields': {
          'return_uid': uid,
          'approve': approve,
          'expected_version': expectedVersion,
          'reason': note,
        },
      },
      writeLocal: (txn, p) async {
        foundation.requireFunctions(p, [
          ReturnsFunctionKeys.evaluateApprovalAuthority,
        ]);
        if (!p.isSupervisor)
          throw StateError('Supervisor return review required.');
        final rows = await txn.rawQuery(
          'SELECT r.*,w.requested_by,w.state AS review_state,w.amount_paise AS review_amount '
          'FROM pos_returns r JOIN ops_work_items w ON w.branch_id=r.branch_id AND w.source_uid=r.return_uid '
          "WHERE r.branch_id=? AND r.return_uid=? AND r.status='DRAFT' AND r.row_version=? "
          "AND w.source_kind='RETURN' AND w.action_code='APPROVE_RETURN' "
          'AND r.deleted_at_ms IS NULL AND w.deleted_at_ms IS NULL',
          [p.branchId, uid, expectedVersion],
        );
        if (rows.length != 1 ||
            rows.single['requested_by'] == '${p.actorUserId}' ||
            rows.single['review_state'] != 'REQUESTED' ||
            rows.single['review_amount'] != rows.single['total_paise']) {
          throw StateError(
            'An independent reviewer and unchanged return request are required.',
          );
        }
        final row = rows.single;
        final source = await txn.query(
          'pos_sales',
          columns: ['sale_uid'],
          where: "branch_id=? AND sale_id=? AND status='POSTED' AND deleted_at_ms IS NULL",
          whereArgs: [p.branchId, row['sale_id']],
        );
        if (source.length != 1)
          throw StateError('Original invoice is no longer eligible.');
        if (approve) {
          final lines = await txn.rawQuery(
            'SELECT l.*,sl.qty_milli AS sold_qty,sl.line_total_paise AS sold_value,sl.item_id AS sold_item,sl.sale_id AS original_sale_id '
            'FROM pos_return_lines l LEFT JOIN pos_sale_lines sl ON sl.sale_line_id=l.sale_line_id AND sl.deleted_at_ms IS NULL '
            'WHERE l.return_id=? AND l.deleted_at_ms IS NULL',
            [row['return_id']],
          );
          if (lines.isEmpty ||
              lines.fold<int>(
                    0,
                    (n, l) =>
                        n + ModuleFoundation.number(l['line_total_paise']),
                  ) !=
                  row['total_paise'])
            throw StateError(
              'Return lines no longer match the reviewed value.',
            );
          for (final line in lines) {
            final sold = ModuleFoundation.number(line['sold_qty']);
            if (sold <= 0 ||
                line['original_sale_id'] != row['sale_id'] ||
                line['item_id'] != line['sold_item'])
              throw StateError('Return line source changed.');
            final totals = (await txn.rawQuery(
              'SELECT SUM(l.qty_milli) AS qty,SUM(l.line_total_paise) AS value FROM pos_return_lines l '
              'JOIN pos_returns r USING(return_id) WHERE r.branch_id=? AND l.sale_line_id=? '
              "AND r.status IN ('DRAFT','POSTED') AND r.deleted_at_ms IS NULL AND l.deleted_at_ms IS NULL",
              [p.branchId, line['sale_line_id']],
            )).single;
            final qty = ModuleFoundation.number(totals['qty']);
            final value = ModuleFoundation.number(totals['value']);
            final allowed =
                (BigInt.from(ModuleFoundation.number(line['sold_value'])) *
                        BigInt.from(qty) ~/
                        BigInt.from(sold))
                    .toInt();
            if (qty > sold || value > allowed)
              throw StateError(
                'Return quantity or value needs source reconciliation.',
              );
          }
        }
        await foundation.requireLegacyReady(txn, 'pos_returns', uid);
        await txn.update(
          'ops_work_items',
          {
            'state': approve ? 'APPROVED' : 'REJECTED',
            'decided_by': '${p.actorUserId}',
            'decided_at_ms': now,
            'reason': note,
            'record_version': 2,
            'modified_at_ms': now,
          },
          where: 'branch_id=? AND record_uid=?',
          whereArgs: [p.branchId, uid],
        );
        await txn.update(
          'pos_returns',
          {
            'status': approve ? 'POSTED' : 'VOID',
            'posted_at_ms': approve ? now : null,
            'row_version': expectedVersion + 1,
            'last_updated': now,
            'sync_status': 'SYNCED',
          },
          where: 'branch_id=? AND return_uid=?',
          whereArgs: [p.branchId, uid],
        );
      },
    );
  }

  Future<void> inspectReturn(
    String uid, {
    required String condition,
    required bool physicallyReceived,
    required String reason,
  }) async {
    final note = ModuleFoundation.requiredNote(reason);
    if (!physicallyReceived ||
        !{'SELLABLE', 'DAMAGED', 'EXPIRED'}.contains(condition)) {
      throw const FormatException(
        'Physical receipt and an inspected condition are required.',
      );
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final inspection = await foundation.newUid(
      await database.open(),
      'inspect',
    );
    await foundation.commitEnvelope<void>(
      canonicalKey: condition == 'SELLABLE'
          ? ReturnsFunctionKeys.approveSellableRestock
          : ReturnsFunctionKeys.quarantineReturn,
      domain: 'return_document',
      aggregateUid: uid,
      auditAction: 'INSPECT_RETURN_$condition',
      commandBody: {
        'action': 'inspect_return',
        'fields': {
          'return_uid': uid,
          'inspection_uid': inspection,
          'condition': condition,
          'physically_received': true,
          'reason': note,
        },
      },
      writeLocal: (txn, p) async {
        if (!p.isSupervisor)
          throw StateError('Supervisor physical inspection is required.');
        final rows = await txn.query(
          'pos_returns',
          where: "branch_id=? AND return_uid=? AND status='POSTED' AND deleted_at_ms IS NULL",
          whereArgs: [p.branchId, uid],
        );
        if (rows.length != 1)
          throw StateError('An approved posted return is required.');
        final lines = await txn.query(
          'pos_return_lines',
          where: 'return_id=? AND deleted_at_ms IS NULL',
          whereArgs: [rows.single['return_id']],
        );
        if (lines.isEmpty)
          throw StateError(
            'Original return lines are required for inspection.',
          );
        await txn.insert('ops_document_steps', {
          'branch_id': p.branchId,
          'record_uid': inspection,
          'step_kind': 'RETURN_INSPECTION',
          'source_uid': uid,
          'state': condition,
          'request_key': 'inspection:$uid',
          'occurred_at_ms': now,
          'note': note,
          'record_version': 1,
          'modified_at_ms': now,
        });
        if (condition == 'SELLABLE')
          for (final line in lines) {
            await InventoryService(
              database,
              controller: controller,
            ).recordReviewedSourceInTransaction(
              txn,
              p,
              sourceUid: uid,
              sourceLineUid: line['return_line_uid'] as String,
              saleReturn: true,
            );
          }
      },
    );
  }

  Future<void> logDamagedWriteOff({
    required int itemId,
    required int qtyMilli,
    required String reason,
  }) async {
    throw UnsupportedError(
      'Inspect an approved return here. Standalone damaged stock uses Inventory Count/Adjust review.',
    );
  }
}
