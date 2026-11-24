import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';

/// All 23 canonical `reports.*` function keys.
abstract final class ReportsFunctionKeys {
  static const overviewOpen = 'reports.overview.open';
  static const salesProfit = 'reports.sales_profit.invoice_profit_detail';
  static const inventoryPurchase =
      'reports.inventory_purchase.stock_valuation_bridge';
  static const financialTax = 'reports.financial_tax.branch_profit_loss';
  static const customersReport =
      'reports.customers.customer_retention_analysis';
  static const ordersReport = 'reports.orders.fulfillment_analysis';
  static const studioManage = 'reports.report_studio.open';
  static const studioExport = 'reports.report_studio.export_pdf';
}

class ReportsSnapshot {
  const ReportsSnapshot({
    required this.policy,
    required this.salesTotalPaise,
    required this.salesCount,
    required this.taxTotalPaise,
    required this.purchaseTotalPaise,
    required this.expenseTotalPaise,
    required this.stockValuePaise,
    required this.customerCount,
    required this.savedReports,
  });

  final ModulePolicySnapshot policy;
  final int salesTotalPaise;
  final int salesCount;
  final int taxTotalPaise;
  final int purchaseTotalPaise;
  final int expenseTotalPaise;
  final int stockValuePaise;
  final int customerCount;
  final List<Map<String, Object?>> savedReports;

  int get netProfitPaise =>
      salesTotalPaise - purchaseTotalPaise - expenseTotalPaise;
}

class ReportsService {
  ReportsService(this.database, {this.controller})
    : foundation = ModuleFoundation(
        database,
        moduleCode: 'reports',
        controller: controller,
      );

  final AppDatabase database;
  final ControllingEngine? controller;
  final ModuleFoundation foundation;

  Future<ReportsSnapshot> load() => database.transaction((db) async {
    final policy = await foundation.loadPolicyInTransaction(db);
    final salesRow = !policy.can(ReportsFunctionKeys.salesProfit)
        ? <String, Object?>{}
        : (await db.rawQuery(
            "SELECT COUNT(1) AS cnt, COALESCE(SUM(total_paise),0) AS tot, COALESCE(SUM(tax_paise),0) AS tax "
            "FROM pos_sales WHERE branch_id=? AND status='POSTED' AND deleted_at_ms IS NULL",
            [policy.branchId],
          )).single;
    final purRow = !policy.can(ReportsFunctionKeys.inventoryPurchase)
        ? <String, Object?>{}
        : (await db.rawQuery(
            "SELECT COALESCE(SUM(total_paise),0) AS tot FROM pos_purchases "
            "WHERE branch_id=? AND status='POSTED' AND deleted_at_ms IS NULL",
            [policy.branchId],
          )).single;
    final expRow = !policy.can(ReportsFunctionKeys.financialTax)
        ? <String, Object?>{}
        : (await db.rawQuery(
            "SELECT COALESCE(SUM(amount_paise),0) AS tot FROM fin_expenses "
            "WHERE branch_id=? AND status='POSTED' AND deleted_at_ms IS NULL",
            [policy.branchId],
          )).single;
    final custRow = !policy.can(ReportsFunctionKeys.customersReport)
        ? <String, Object?>{}
        : (await db.rawQuery(
            "SELECT COUNT(1) AS cnt FROM mst_parties "
            "WHERE tenant_uid=? AND (branch_id=? OR branch_id IS NULL) "
            "AND party_type IN ('CUSTOMER','BOTH') AND deleted_at_ms IS NULL",
            [policy.tenantUid, policy.branchId],
          )).single;
    final stockRow = !policy.can(ReportsFunctionKeys.inventoryPurchase)
        ? <String, Object?>{}
        : (await db.rawQuery(
            'SELECT COALESCE(SUM(bi.cost_price_paise * COALESCE(('
            '  SELECT SUM(m.qty_delta_milli) FROM inv_stock_movements m '
            '  WHERE m.branch_id=bi.branch_id AND m.item_id=bi.item_id AND m.deleted_at_ms IS NULL'
            '), 0) / 1000), 0) AS val '
            'FROM mst_branch_items bi WHERE bi.branch_id=? AND bi.deleted_at_ms IS NULL',
            [policy.branchId],
          )).single;
    final savedReports = !policy.can(ReportsFunctionKeys.studioManage)
        ? <Map<String, Object?>>[]
        : await db.query(
            'rpt_definitions',
            where: 'branch_id=? AND deleted_at_ms IS NULL',
            whereArgs: [policy.branchId],
            orderBy: 'modified_at_ms DESC',
          );
    return ReportsSnapshot(
      policy: policy,
      salesTotalPaise: ModuleFoundation.number(salesRow['tot']),
      salesCount: ModuleFoundation.number(salesRow['cnt']),
      taxTotalPaise: ModuleFoundation.number(salesRow['tax']),
      purchaseTotalPaise: ModuleFoundation.number(purRow['tot']),
      expenseTotalPaise: ModuleFoundation.number(expRow['tot']),
      stockValuePaise: ModuleFoundation.number(stockRow['val']),
      customerCount: ModuleFoundation.number(custRow['cnt']),
      savedReports: savedReports,
    );
  });

  Future<void> saveReportDefinition({
    required String title,
    required String reportKind,
  }) async {
    final clean = title.trim();
    if (clean.isEmpty) throw const FormatException('Report title is required.');
    final db = await database.open();
    final uid = await foundation.newUid(db, 'rpt');
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: 'reports.report_studio.pivot_table',
      domain: 'report_def',
      aggregateUid: uid,
      auditAction: 'SAVE_REPORT_DEF',
      commandBody: {
        'action': 'upsert',
        'fields': {
          'table': 'rpt_definitions',
          'uid_col': 'record_uid',
          'uid_val': uid,
          'row': {
            'record_uid': uid,
            'report_kind': reportKind.toUpperCase(),
            'title': clean,
            'config_json': '{}',
            'state': 'ACTIVE',
            'modified_at_ms': nowMs,
          },
        },
      },
      writeLocal: (txn, p) async {
        await txn.insert('rpt_definitions', {
          'branch_id': p.branchId,
          'record_uid': uid,
          'report_kind': reportKind.toUpperCase(),
          'title': clean,
          'config_json': '{}',
          'state': 'ACTIVE',
          'record_version': 1,
          'modified_at_ms': nowMs,
        });
      },
    );
  }

  Future<String> exportSummaryCsv(ReportsSnapshot snap) async {
    final policy = await foundation.loadPolicy();
    if (!policy.can(ReportsFunctionKeys.studioExport)) {
      throw StateError(
        'Permission denied for ${ReportsFunctionKeys.studioExport}.',
      );
    }
    snap = await load();
    return ModuleFoundation.exportCsv(
      filePrefix: 'kallah_summary_report',
      headers: const ['Metric', 'Value'],
      rows: [
        ['Branch', snap.policy.branchName],
        if (policy.can(ReportsFunctionKeys.salesProfit))
          ['Sales Revenue', ModuleFoundation.rupees(snap.salesTotalPaise)],
        if (policy.can(ReportsFunctionKeys.salesProfit))
          ['Sales Bills', snap.salesCount],
        if (policy.can(ReportsFunctionKeys.salesProfit))
          ['Tax Collected', ModuleFoundation.rupees(snap.taxTotalPaise)],
        if (policy.can(ReportsFunctionKeys.inventoryPurchase))
          ['Purchase Spend', ModuleFoundation.rupees(snap.purchaseTotalPaise)],
        if (policy.can(ReportsFunctionKeys.financialTax))
          [
            'Operating Expenses',
            ModuleFoundation.rupees(snap.expenseTotalPaise),
          ],
        if (policy.can(ReportsFunctionKeys.salesProfit) &&
            policy.can(ReportsFunctionKeys.inventoryPurchase) &&
            policy.can(ReportsFunctionKeys.financialTax))
          [
            'Sales less purchases and expenses',
            ModuleFoundation.rupees(snap.netProfitPaise),
          ],
        if (policy.can(ReportsFunctionKeys.inventoryPurchase))
          ['Inventory Value', ModuleFoundation.rupees(snap.stockValuePaise)],
        if (policy.can(ReportsFunctionKeys.customersReport))
          ['Customers', snap.customerCount],
      ],
    );
  }
}
