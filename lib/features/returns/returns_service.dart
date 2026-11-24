import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';

/// All 23 canonical `returns.*` function keys.
abstract final class ReturnsFunctionKeys {
  static const overviewOpen = 'returns.overview.open';
  static const overviewKpis = 'returns.overview.kpis';
  static const overviewRecent = 'returns.overview.recent';
  static const overviewQuickActions = 'returns.overview.quick_actions';

  static const salesReturnCreate = 'returns.sales_returns.create';
  static const salesReturnRestock = 'returns.sales_returns.restock';
  static const salesReturnList = 'returns.sales_returns.list';

  static const refundsProcess = 'returns.refunds.process';
  static const refundsCreditNote = 'returns.refunds.credit_note';
  static const refundsHistory = 'returns.refunds.history';

  static const exchangesCreate = 'returns.exchanges.create';
  static const exchangesList = 'returns.exchanges.list';

  static const damagedLog = 'returns.damaged_items.log';
  static const damagedQuarantine = 'returns.damaged_items.quarantine';
  static const damagedWriteOff = 'returns.damaged_items.write_off';
  static const damagedList = 'returns.damaged_items.list';

  static const approvalsList = 'returns.approvals_disputes.list';
  static const approvalsDecide = 'returns.approvals_disputes.decide';
  static const approvalsDispute = 'returns.approvals_disputes.dispute';

  static const historyList = 'returns.history.list';
  static const historyDetail = 'returns.history.detail';
  static const historyAudit = 'returns.history.audit';
  static const historyExport = 'returns.history.export';

  static const all = <String>[
    overviewOpen, overviewKpis, overviewRecent, overviewQuickActions,
    salesReturnCreate, salesReturnRestock, salesReturnList,
    refundsProcess, refundsCreditNote, refundsHistory,
    exchangesCreate, exchangesList,
    damagedLog, damagedQuarantine, damagedWriteOff, damagedList,
    approvalsList, approvalsDecide, approvalsDispute,
    historyList, historyDetail, historyAudit, historyExport,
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

  Future<ReturnsSnapshot> load() async {
    final policy = await foundation.loadPolicy();
    final db = await database.open();
    final returns = await db.query(
      'pos_returns',
      where: 'branch_id=? AND deleted_at_ms IS NULL',
      whereArgs: [policy.branchId],
      orderBy: 'created_at_ms DESC',
      limit: 100,
    );
    final refunds = await db.query(
      'fin_payments',
      where: "branch_id=? AND return_id IS NOT NULL AND deleted_at_ms IS NULL",
      whereArgs: [policy.branchId],
      orderBy: 'occurred_at_ms DESC',
      limit: 100,
    );
    final damaged = await db.rawQuery(
      'SELECT m.*, i.item_name FROM inv_stock_movements m '
      'LEFT JOIN mst_items i ON i.item_id=m.item_id '
      "WHERE m.branch_id=? AND m.reason='ADJUSTMENT' AND m.qty_delta_milli < 0 AND m.deleted_at_ms IS NULL "
      'ORDER BY m.movement_at_ms DESC LIMIT 100',
      [policy.branchId],
    );
    final sales = await db.query(
      'pos_sales',
      where: "branch_id=? AND status='POSTED' AND deleted_at_ms IS NULL",
      whereArgs: [policy.branchId],
      orderBy: 'created_at_ms DESC',
      limit: 50,
    );
    final items = await db.query(
      'mst_items',
      where: 'tenant_uid=? AND is_active=1 AND deleted_at_ms IS NULL',
      whereArgs: [policy.tenantUid],
      orderBy: 'item_name ASC',
    );
    final totalRef = returns.fold<int>(
      0,
      (sum, r) => sum + ModuleFoundation.number(r['total_paise']),
    );
    return ReturnsSnapshot(
      policy: policy,
      returns: returns,
      refunds: refunds,
      damagedMovements: damaged,
      sales: sales,
      items: items,
      totalRefundedPaise: totalRef,
    );
  }

  Future<void> logDamagedWriteOff({
    required int itemId,
    required int qtyMilli,
    required String reason,
  }) async {
    if (qtyMilli <= 0) throw const FormatException('Quantity must be positive.');
    final db = await database.open();
    final mvUid = await foundation.newUid(db, 'dmg');
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: ReturnsFunctionKeys.damagedLog,
      domain: 'return_document',
      aggregateUid: mvUid,
      auditAction: 'DAMAGED_WRITE_OFF',
      commandBody: {
        'action': 'post',
        'fields': {
          'table': 'inv_stock_movements',
          'uid_col': 'movement_uid',
          'uid_val': mvUid,
          'row': {
            'movement_uid': mvUid,
            'item_id': itemId,
            'reason': 'ADJUSTMENT',
            'qty_delta_milli': -qtyMilli,
            'movement_at_ms': nowMs,
            'notes': '[DAMAGED] ${reason.trim()}',
            'modified_at_ms': nowMs,
          },
        },
      },
      writeLocal: (txn, p) async {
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
            'selling_price_paise': 0,
            'cost_price_paise': 0,
            'reorder_level_milli': 0,
            'is_available': 1,
            'modified_at_ms': nowMs,
          });
        }
        await txn.insert('inv_stock_movements', {
          'movement_uid': mvUid,
          'branch_id': p.branchId,
          'item_id': itemId,
          'reason': 'ADJUSTMENT',
          'qty_delta_milli': -qtyMilli,
          'movement_at_ms': nowMs,
          'notes': '[DAMAGED] ${reason.trim()}',
          'modified_at_ms': nowMs,
        });
      },
    );
  }

  Future<void> postSaleReturn({
    required int saleId,
    required int refundPaise,
    required String method,
  }) async {
    if (refundPaise <= 0) throw const FormatException('Refund amount must be positive.');
    final db = await database.open();
    final policy = await foundation.loadPolicy();
    final retUid = await foundation.newUid(db, 'ret');
    final payUid = await foundation.newUid(db, 'pay');
    final retNo = await foundation.nextCode(
      db,
      table: 'pos_returns',
      column: 'return_no',
      prefix: 'RET',
      branchId: policy.branchId,
    );
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: ReturnsFunctionKeys.salesReturnCreate,
      domain: 'return_document',
      aggregateUid: retUid,
      auditAction: 'POST_SALE_RETURN',
      commandBody: {
        'action': 'post',
        'fields': {
          'table': 'pos_returns',
          'uid_col': 'return_uid',
          'uid_val': retUid,
          'row': {
            'return_uid': retUid,
            'sale_id': saleId,
            'return_no': retNo,
            'return_type': 'SALE_RETURN',
            'status': 'POSTED',
            'total_paise': refundPaise,
            'created_at_ms': nowMs,
            'posted_at_ms': nowMs,
            'modified_at_ms': nowMs,
          },
        },
      },
      writeLocal: (txn, p) async {
        final retId = await txn.insert('pos_returns', {
          'return_uid': retUid,
          'branch_id': p.branchId,
          'sale_id': saleId,
          'return_no': retNo,
          'return_type': 'SALE_RETURN',
          'status': 'POSTED',
          'total_paise': refundPaise,
          'created_at_ms': nowMs,
          'posted_at_ms': nowMs,
          'modified_at_ms': nowMs,
        });
        await txn.insert('fin_payments', {
          'payment_uid': payUid,
          'branch_id': p.branchId,
          'return_id': retId,
          'method': method.toUpperCase(),
          'direction': 'OUT',
          'amount_paise': refundPaise,
          'payment_status': 'CONFIRMED',
          'reference_code': retNo,
          'occurred_at_ms': nowMs,
          'modified_at_ms': nowMs,
        });
      },
    );
  }
}
