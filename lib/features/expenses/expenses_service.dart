import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';

/// All 25 canonical `expenses.*` function keys.
abstract final class ExpensesFunctionKeys {
  static const overviewOpen = 'expenses.overview.open';
  static const overviewKpis = 'expenses.overview.kpis';
  static const overviewByCategory = 'expenses.overview.by_category';

  static const entryList = 'expenses.expense_entry.list';
  static const entryCreate = 'expenses.expense_entry.create';
  static const entryReceipt = 'expenses.expense_entry.receipt';

  static const recurringList = 'expenses.recurring_expenses.list';
  static const recurringCreate = 'expenses.recurring_expenses.create';

  static const billsDueList = 'expenses.bills_due_tracking.list';
  static const reimbursementsList = 'expenses.staff_reimbursements.list';
  static const approvalsList = 'expenses.approvals_controls.list';
  static const budgetsManage = 'expenses.budget_reports.budgets';
  static const budgetsExport = 'expenses.budget_reports.export';

  static const all = <String>[
    overviewOpen, overviewKpis, overviewByCategory,
    entryList, entryCreate, entryReceipt,
    recurringList, recurringCreate,
    billsDueList, reimbursementsList, approvalsList,
    budgetsManage, budgetsExport,
  ];
}

class ExpensesSnapshot {
  const ExpensesSnapshot({
    required this.policy,
    required this.expenses,
    required this.budgets,
    required this.schedules,
    required this.totalPaise,
  });

  final ModulePolicySnapshot policy;
  final List<Map<String, Object?>> expenses;
  final List<Map<String, Object?>> budgets;
  final List<Map<String, Object?>> schedules;
  final int totalPaise;
}

class ExpensesService {
  ExpensesService(this.database, {this.controller})
      : foundation = ModuleFoundation(
          database,
          moduleCode: 'expenses',
          controller: controller,
        );

  final AppDatabase database;
  final ControllingEngine? controller;
  final ModuleFoundation foundation;

  Future<ExpensesSnapshot> load() async {
    final policy = await foundation.loadPolicy();
    final db = await database.open();
    final expenses = await db.query(
      'fin_expenses',
      where: 'branch_id=? AND deleted_at_ms IS NULL',
      whereArgs: [policy.branchId],
      orderBy: 'occurred_at_ms DESC',
      limit: 100,
    );
    final budgets = await db.query(
      'fin_budgets',
      where: 'branch_id=? AND deleted_at_ms IS NULL',
      whereArgs: [policy.branchId],
      orderBy: 'modified_at_ms DESC',
    );
    final schedules = await db.query(
      'ops_schedules',
      where: "branch_id=? AND source_kind='EXPENSE' AND deleted_at_ms IS NULL",
      whereArgs: [policy.branchId],
      orderBy: 'next_due_ms ASC',
    );
    final total = expenses.fold<int>(
      0,
      (s, e) => s + ModuleFoundation.number(e['amount_paise']),
    );
    return ExpensesSnapshot(
      policy: policy,
      expenses: expenses,
      budgets: budgets,
      schedules: schedules,
      totalPaise: total,
    );
  }

  Future<void> saveExpense({
    required String categoryName,
    required int amountPaise,
    String? description,
    String method = 'CASH',
  }) async {
    final cat = categoryName.trim();
    if (cat.isEmpty) throw const FormatException('Expense category is required.');
    if (amountPaise <= 0) throw const FormatException('Amount must be positive.');
    final db = await database.open();
    final policy = await foundation.loadPolicy();
    final uid = await foundation.newUid(db, 'exp');
    final payUid = await foundation.newUid(db, 'pay');
    final expNo = await foundation.nextCode(
      db,
      table: 'fin_expenses',
      column: 'expense_no',
      prefix: 'EXP',
      branchId: policy.branchId,
    );
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: ExpensesFunctionKeys.entryCreate,
      domain: 'expense_entry',
      aggregateUid: uid,
      auditAction: 'CREATE_EXPENSE',
      commandBody: {
        'action': 'post',
        'fields': {
          'table': 'fin_expenses',
          'uid_col': 'expense_uid',
          'uid_val': uid,
          'row': {
            'expense_uid': uid,
            'expense_no': expNo,
            'category_name': cat,
            'description': (description ?? '').trim(),
            'amount_paise': amountPaise,
            'status': 'POSTED',
            'occurred_at_ms': nowMs,
            'modified_at_ms': nowMs,
          },
        },
      },
      writeLocal: (txn, p) async {
        final expId = await txn.insert('fin_expenses', {
          'expense_uid': uid,
          'branch_id': p.branchId,
          'expense_no': expNo,
          'category_name': cat,
          'description': (description ?? '').trim(),
          'amount_paise': amountPaise,
          'status': 'POSTED',
          'occurred_at_ms': nowMs,
          'modified_at_ms': nowMs,
        });
        await txn.insert('fin_payments', {
          'payment_uid': payUid,
          'branch_id': p.branchId,
          'expense_id': expId,
          'method': method.toUpperCase(),
          'direction': 'OUT',
          'amount_paise': amountPaise,
          'payment_status': 'CONFIRMED',
          'reference_code': expNo,
          'occurred_at_ms': nowMs,
          'modified_at_ms': nowMs,
        });
      },
    );
  }

  Future<void> saveBudget({
    required String categoryName,
    required int limitPaise,
  }) async {
    final cat = categoryName.trim();
    if (cat.isEmpty) throw const FormatException('Category is required.');
    final db = await database.open();
    final uid = await foundation.newUid(db, 'bdg');
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final endMs = nowMs + 30 * 86400000;
    await foundation.commitEnvelope<void>(
      canonicalKey: ExpensesFunctionKeys.budgetsManage,
      domain: 'expense_entry',
      aggregateUid: uid,
      auditAction: 'SET_EXPENSE_BUDGET',
      commandBody: {
        'action': 'upsert',
        'fields': {
          'table': 'fin_budgets',
          'uid_col': 'record_uid',
          'uid_val': uid,
          'row': {
            'record_uid': uid,
            'category_code': cat.toUpperCase(),
            'start_ms': nowMs,
            'end_ms': endMs,
            'amount_paise': limitPaise,
            'state': 'ACTIVE',
            'modified_at_ms': nowMs,
          },
        },
      },
      writeLocal: (txn, p) async {
        await txn.insert('fin_budgets', {
          'branch_id': p.branchId,
          'record_uid': uid,
          'category_code': cat.toUpperCase(),
          'start_ms': nowMs,
          'end_ms': endMs,
          'amount_paise': limitPaise,
          'state': 'ACTIVE',
          'record_version': 1,
          'modified_at_ms': nowMs,
        });
      },
    );
  }
}
