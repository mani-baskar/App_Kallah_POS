import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';

/// All 25 canonical `expenses.*` function keys.
abstract final class ExpensesFunctionKeys {
  static const sourceCostLink = 'expenses.expense_entry.source_cost_link';
  static const overviewOpen = 'expenses.overview.open';
  static const branchExpenseSummary =
      'expenses.overview.branch_expense_summary';
  static const dailyMonthlyTotals = 'expenses.overview.daily_monthly_totals';
  static const pendingApprovals = 'expenses.overview.pending_approvals';
  static const categoryPreview = 'expenses.overview.category_preview';
  static const createExpense = 'expenses.expense_entry.create_expense';
  static const ownershipClassification =
      'expenses.expense_entry.ownership_classification';
  static const attachReceipt = 'expenses.expense_entry.attach_receipt';
  static const recognizeCost = 'expenses.expense_entry.recognize_cost';
  static const bulkImportExpenses =
      'expenses.expense_entry.bulk_import_expenses';
  static const createSchedule = 'expenses.recurring_expenses.create_schedule';
  static const generateCycleDraft =
      'expenses.recurring_expenses.generate_cycle_draft';
  static const dueCalendar = 'expenses.recurring_expenses.due_calendar';
  static const registerBill = 'expenses.bills_due_tracking.register_bill';
  static const outstandingStatus =
      'expenses.bills_due_tracking.outstanding_status';
  static const paymentRequest = 'expenses.bills_due_tracking.payment_request';
  static const submitClaim = 'expenses.staff_reimbursements.submit_claim';
  static const recognizeClaimCost =
      'expenses.staff_reimbursements.recognize_claim_cost';
  static const approveExpense = 'expenses.approvals_controls.approve_expense';
  static const auditHistory = 'expenses.approvals_controls.audit_history';
  static const createCategoryBudget =
      'expenses.budget_reports.create_category_budget';
  static const actualVsBudget = 'expenses.budget_reports.actual_vs_budget';
  static const reportsHandoff = 'expenses.budget_reports.reports_handoff';
  static const operatingScope = 'expenses.budget_reports.operating_scope';

  static const all = <String>[
    sourceCostLink,
    overviewOpen,
    branchExpenseSummary,
    dailyMonthlyTotals,
    pendingApprovals,
    categoryPreview,
    createExpense,
    ownershipClassification,
    attachReceipt,
    recognizeCost,
    bulkImportExpenses,
    createSchedule,
    generateCycleDraft,
    dueCalendar,
    registerBill,
    outstandingStatus,
    paymentRequest,
    submitClaim,
    recognizeClaimCost,
    approveExpense,
    auditHistory,
    createCategoryBudget,
    actualVsBudget,
    reportsHandoff,
    operatingScope,
  ];
}

class ExpensesSnapshot {
  const ExpensesSnapshot({
    required this.policy,
    required this.expenses,
    required this.budgets,
    required this.schedules,
    required this.totalPaise,
    required this.approvals,
  });

  final ModulePolicySnapshot policy;
  final List<Map<String, Object?>> expenses;
  final List<Map<String, Object?>> budgets;
  final List<Map<String, Object?>> schedules;
  final int totalPaise;
  final List<Map<String, Object?>> approvals;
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

  Future<ExpensesSnapshot> load() => database.transaction((txn) async {
    final p = await foundation.loadPolicyInTransaction(txn);
    final expenses =
        p.canAny([
          ExpensesFunctionKeys.createExpense,
          ExpensesFunctionKeys.recognizeCost,
        ])
        ? await txn.rawQuery(
            'SELECT e.*,w.state AS approval_state,w.requested_by AS requested_by '
            'FROM fin_expenses e LEFT JOIN ops_work_items w ON w.branch_id=e.branch_id '
            "AND w.source_kind='EXPENSE' AND w.source_uid=e.expense_uid "
            "AND w.action_code='RECOGNIZE_COST' AND w.deleted_at_ms IS NULL "
            'WHERE e.branch_id=? AND e.deleted_at_ms IS NULL '
            'ORDER BY e.occurred_at_ms DESC,e.expense_uid LIMIT 100',
            [p.branchId],
          )
        : <Map<String, Object?>>[];
    final actualExpression = p.can(ExpensesFunctionKeys.actualVsBudget)
        ? "(SELECT COALESCE(SUM(e.amount_paise),0) FROM fin_expenses e "
              "WHERE e.branch_id=b.branch_id AND UPPER(TRIM(e.category_name))=b.category_code "
              "AND e.status='POSTED' AND e.deleted_at_ms IS NULL "
              "AND e.occurred_at_ms>=b.start_ms AND e.occurred_at_ms<b.end_ms)"
        : 'NULL';
    final budgets =
        p.canAny([
          ExpensesFunctionKeys.createCategoryBudget,
          ExpensesFunctionKeys.actualVsBudget,
        ])
        ? await txn.rawQuery(
            'SELECT b.*,$actualExpression AS actual_paise '
            'FROM fin_budgets b WHERE b.branch_id=? AND b.deleted_at_ms IS NULL '
            'ORDER BY b.start_ms DESC,b.category_code',
            [p.branchId],
          )
        : <Map<String, Object?>>[];
    final schedules =
        p.canAny([
          ExpensesFunctionKeys.createSchedule,
          ExpensesFunctionKeys.dueCalendar,
        ])
        ? await txn.query(
            'ops_schedules',
            where: "branch_id=? AND source_kind='EXPENSE' AND deleted_at_ms IS NULL",
            whereArgs: [p.branchId],
            orderBy: 'next_due_ms',
          )
        : <Map<String, Object?>>[];
    final total = p.can(ExpensesFunctionKeys.branchExpenseSummary)
        ? ModuleFoundation.number(
            (await txn.rawQuery(
              "SELECT COALESCE(SUM(amount_paise),0) AS n FROM fin_expenses "
              "WHERE branch_id=? AND status='POSTED' AND deleted_at_ms IS NULL",
              [p.branchId],
            )).single['n'],
          )
        : 0;
    final approvals = p.can(ExpensesFunctionKeys.approveExpense)
        ? await txn.rawQuery(
            'SELECT w.*,e.expense_no,e.category_name FROM ops_work_items w '
            'JOIN fin_expenses e ON e.branch_id=w.branch_id AND e.expense_uid=w.source_uid '
            "WHERE w.branch_id=? AND w.source_kind='EXPENSE' AND w.action_code='RECOGNIZE_COST' "
            "AND w.state='REQUESTED' AND e.status='DRAFT' "
            'AND w.deleted_at_ms IS NULL AND e.deleted_at_ms IS NULL ORDER BY w.modified_at_ms,w.record_uid',
            [p.branchId],
          )
        : <Map<String, Object?>>[];
    return ExpensesSnapshot(
      policy: p,
      expenses: expenses,
      budgets: budgets,
      schedules: schedules,
      totalPaise: total,
      approvals: approvals,
    );
  });

  static void _validateOperating(String category, String sourceKind) {
    final code = category.trim().toUpperCase();
    if (code.isEmpty || code.length > 100) {
      throw const FormatException('Category must contain 1–100 characters.');
    }
    if (sourceKind != 'OPERATING' ||
        {
          'STOCK',
          'STOCK PURCHASE',
          'STOCK_PURCHASE',
          'PAYROLL',
          'SALARY',
          'STAFF SALARY & WAGES',
          'REFUND',
          'OWNER DRAWING',
          'OWNER_DRAWING',
          'LOAN PRINCIPAL',
          'LOAN_PRINCIPAL',
          'ASSET ACQUISITION',
          'ASSET_ACQUISITION',
          'TRANSFER',
        }.contains(code)) {
      throw const FormatException(
        'Use the owning Purchase, Employees, Returns, Assets or Cash module for this cost.',
      );
    }
  }

  /// Capture an unposted source and approval request. Cash owns settlement.
  Future<String> saveExpense({
    required String categoryName,
    required int amountPaise,
    String? description,
    String method = 'CASH',
    String sourceKind = 'OPERATING',
    String? expenseUid,
  }) async {
    _validateOperating(categoryName, sourceKind);
    if (amountPaise <= 0 || amountPaise > 9007199254740991) {
      throw const FormatException(
        'Enter a positive amount within the supported range.',
      );
    }
    final route = method.trim().toUpperCase();
    if (!{'CASH', 'UPI', 'BANK'}.contains(route)) {
      throw const FormatException(
        'Select an available intended payment route.',
      );
    }
    final note = (description ?? '').trim();
    if (note.length > 2000) throw const FormatException('Notes are too long.');
    final db = await database.open();
    final uid = expenseUid ?? await foundation.newUid(db, 'exp');
    if (uid.isEmpty || uid.length > 128) {
      throw const FormatException('Invalid expense UID.');
    }
    final policy = await foundation.loadPolicy();
    final no = await foundation.nextCode(
      db,
      table: 'fin_expenses',
      column: 'expense_no',
      prefix: 'EXP',
      branchId: policy.branchId,
    );
    final request = await foundation.newUid(db, 'wrk');
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final row = <String, Object?>{
      'expense_uid': uid,
      'expense_no': no,
      'category_name': categoryName.trim(),
      'description': note,
      'amount_paise': amountPaise,
      'status': 'DRAFT',
      'occurred_at_ms': now,
      'last_updated': now,
      'sync_status': 'SYNCED',
    };
    await foundation.commitEnvelope<void>(
      canonicalKey: ExpensesFunctionKeys.createExpense,
      domain: 'expense_entry',
      aggregateUid: uid,
      auditAction: 'CREATE_EXPENSE_DRAFT',
      commandBody: {
        'action': 'create_draft',
        'fields': {
          'table': 'fin_expenses',
          'uid_col': 'expense_uid',
          'uid_val': uid,
          'row': row,
          'approval_request': {
            'record_uid': request,
            'source_kind': 'EXPENSE',
            'source_uid': uid,
            'action_code': 'RECOGNIZE_COST',
            'state': 'REQUESTED',
            'requested_by': '${policy.actorUserId}',
            'amount_paise': amountPaise,
            'request_key': 'expense-recognition:$uid',
            'payment_route_intent': route,
          },
        },
      },
      writeLocal: (txn, p) async {
        if (p.branchId != policy.branchId ||
            p.actorUserId != policy.actorUserId) {
          throw StateError('Branch or actor changed. Reopen the draft.');
        }
        await txn.insert('fin_expenses', {'branch_id': p.branchId, ...row});
        await txn.insert('ops_work_items', {
          'branch_id': p.branchId,
          'record_uid': request,
          'source_kind': 'EXPENSE',
          'source_uid': uid,
          'action_code': 'RECOGNIZE_COST',
          'state': 'REQUESTED',
          'requested_by': '${p.actorUserId}',
          'amount_paise': amountPaise,
          'request_key': 'expense-recognition:$uid',
          'reason': 'OPERATING; intended route $route',
          'record_version': 1,
          'modified_at_ms': now,
        });
      },
    );
    return uid;
  }

  Future<void> reviewExpense({
    required String requestUid,
    required int expectedVersion,
    required bool approve,
    required String reason,
  }) async {
    if (reason.trim().isEmpty || reason.trim().length > 1000) {
      throw const FormatException(
        'A review reason is required (up to 1000 characters).',
      );
    }
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: ExpensesFunctionKeys.approveExpense,
      domain: 'expense_entry',
      aggregateUid: requestUid,
      auditAction: approve ? 'APPROVE_EXPENSE' : 'REJECT_EXPENSE',
      commandBody: {
        'action': 'review',
        'fields': {
          'request_uid': requestUid,
          'expected_version': expectedVersion,
          'decision': approve ? 'APPROVED' : 'REJECTED',
          'reason': reason.trim(),
        },
      },
      writeLocal: (txn, p) async {
        if (!p.isSupervisor) {
          throw StateError('A supervisor must review the expense.');
        }
        final rows = await txn.rawQuery(
          'SELECT w.*,e.amount_paise AS source_amount,e.status AS source_status '
          'FROM ops_work_items w JOIN fin_expenses e '
          'ON e.branch_id=w.branch_id AND e.expense_uid=w.source_uid '
          "WHERE w.branch_id=? AND w.record_uid=? AND w.source_kind='EXPENSE' "
          "AND w.action_code='RECOGNIZE_COST' AND w.deleted_at_ms IS NULL AND e.deleted_at_ms IS NULL",
          [p.branchId, requestUid],
        );
        if (rows.length != 1 ||
            rows.single['state'] != 'REQUESTED' ||
            rows.single['source_status'] != 'DRAFT' ||
            ModuleFoundation.number(rows.single['record_version']) !=
                expectedVersion ||
            rows.single['source_amount'] != rows.single['amount_paise']) {
          throw StateError(
            'Expense request changed. Refresh the review queue.',
          );
        }
        if (rows.single['requested_by'] == '${p.actorUserId}') {
          throw StateError(
            'Another authorized reviewer must approve or reject this expense.',
          );
        }
        final changed = await txn.update(
          'ops_work_items',
          {
            'state': approve ? 'APPROVED' : 'REJECTED',
            'decided_by': '${p.actorUserId}',
            'decided_at_ms': now,
            'reason': reason.trim(),
            'record_version': expectedVersion + 1,
            'modified_at_ms': now,
          },
          where:
              'branch_id=? AND record_uid=? AND record_version=? AND state=?',
          whereArgs: [p.branchId, requestUid, expectedVersion, 'REQUESTED'],
        );
        if (changed != 1) throw StateError('Expense review conflict.');
      },
    );
  }

  Future<void> recognizeExpense(String expenseUid) async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: ExpensesFunctionKeys.recognizeCost,
      domain: 'expense_entry',
      aggregateUid: expenseUid,
      auditAction: 'RECOGNIZE_OPERATING_COST',
      commandBody: {
        'action': 'recognize',
        'fields': {'expense_uid': expenseUid},
      },
      writeLocal: (txn, p) async {
        if (controller != null) {
          final pending = await txn.query(
            'syn_queue',
            columns: ['event_uid'],
            where: "table_name='fin_expenses' AND record_uid=? AND direction='PUSH' AND status<>'SYNCED'",
            whereArgs: [expenseUid],
            limit: 1,
          );
          if (pending.isNotEmpty) {
            throw StateError(
              'Reconcile the earlier legacy expense operation before command recognition.',
            );
          }
        }
        final sources = await txn.query(
          'fin_expenses',
          where: 'branch_id=? AND expense_uid=? AND status=? AND deleted_at_ms IS NULL',
          whereArgs: [p.branchId, expenseUid, 'DRAFT'],
        );
        if (sources.length != 1) {
          throw StateError('Expense is unavailable or already recognized.');
        }
        final source = sources.single;
        _validateOperating('${source['category_name']}', 'OPERATING');
        final reviews = await txn.query(
          'ops_work_items',
          where:
              "branch_id=? AND source_kind='EXPENSE' AND source_uid=? "
              "AND action_code='RECOGNIZE_COST' AND state='APPROVED' AND deleted_at_ms IS NULL",
          whereArgs: [p.branchId, expenseUid],
        );
        if (reviews.length != 1 ||
            reviews.single['decided_by'] == null ||
            reviews.single['decided_by'] == reviews.single['requested_by'] ||
            reviews.single['amount_paise'] != source['amount_paise']) {
          throw StateError(
            'An independent approval for this exact amount is required.',
          );
        }
        final changed = await txn.update(
          'fin_expenses',
          {
            'status': 'POSTED',
            'sync_status': 'SYNCED',
            'last_updated': now,
            'row_version': ModuleFoundation.number(source['row_version']) + 1,
          },
          where: 'branch_id=? AND expense_uid=? AND status=?',
          whereArgs: [p.branchId, expenseUid, 'DRAFT'],
        );
        if (changed != 1) throw StateError('Expense recognition conflict.');
      },
    );
  }

  Future<void> saveBudget({
    required String categoryName,
    required int limitPaise,
    int? startMs,
    int? endMs,
  }) async {
    _validateOperating(categoryName, 'OPERATING');
    if (limitPaise < 0 || limitPaise > 9007199254740991) {
      throw const FormatException(
        'Budget must be non-negative and within the supported range.',
      );
    }
    final date = DateTime.now();
    final start =
        startMs ?? DateTime(date.year, date.month).millisecondsSinceEpoch;
    final end =
        endMs ?? DateTime(date.year, date.month + 1).millisecondsSinceEpoch;
    if (start < 0 || end <= start) {
      throw const FormatException('Budget period must end after it starts.');
    }
    final uid = await foundation.newUid(await database.open(), 'bdg');
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final row = <String, Object?>{
      'record_uid': uid,
      'category_code': categoryName.trim().toUpperCase(),
      'start_ms': start,
      'end_ms': end,
      'amount_paise': limitPaise,
      'state': 'ACTIVE',
      'record_version': 1,
      'modified_at_ms': now,
    };
    await foundation.commitEnvelope<void>(
      canonicalKey: ExpensesFunctionKeys.createCategoryBudget,
      domain: 'expense_entry',
      aggregateUid: uid,
      auditAction: 'CREATE_CATEGORY_BUDGET',
      commandBody: {
        'action': 'upsert',
        'fields': {
          'table': 'fin_budgets',
          'uid_col': 'record_uid',
          'uid_val': uid,
          'row': row,
        },
      },
      writeLocal: (txn, p) async {
        final overlap = await txn.query(
          'fin_budgets',
          columns: ['record_uid'],
          where:
              "branch_id=? AND category_code=? AND state='ACTIVE' "
              'AND deleted_at_ms IS NULL AND start_ms<? AND end_ms>?',
          whereArgs: [p.branchId, row['category_code'], end, start],
          limit: 1,
        );
        if (overlap.isNotEmpty) {
          throw StateError(
            'A category budget already covers this period. Review before revising it.',
          );
        }
        await txn.insert('fin_budgets', {'branch_id': p.branchId, ...row});
      },
    );
  }
}
