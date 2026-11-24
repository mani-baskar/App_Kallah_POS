import 'dart:convert';

import 'package:sqflite_common/sqlite_api.dart';

import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';

/// All 38 canonical `cash.*` function keys.
abstract final class CashFunctionKeys {
  static const overviewOpen = 'cash.overview.open';
  static const cashInSummary = 'cash.overview.cash_in_summary';
  static const expectedBalance = 'cash.overview.expected_balance';
  static const varianceSummary = 'cash.overview.variance_summary';
  static const currentShiftStatus = 'cash.overview.current_shift_status';
  static const pendingApprovals = 'cash.overview.pending_approvals';
  static const cashLimitAlert = 'cash.overview.cash_limit_alert';
  static const registerOpen = 'cash.register.open';
  static const assignCashier = 'cash.register.assign_cashier';
  static const openRegister = 'cash.register.open_register';
  static const closeRegister = 'cash.register.close_register';
  static const multipleDrawers = 'cash.register.multiple_drawers';
  static const paymentsOpen = 'cash.payments.open';
  static const manualCashIn = 'cash.payments.manual_cash_in';
  static const pettyCashPayout = 'cash.payments.petty_cash_payout';
  static const recordSaleCollection = 'cash.payments.record_sale_collection';
  static const makeSupplierPayment = 'cash.payments.make_supplier_payment';
  static const recordExpenseCashPayment =
      'cash.payments.record_expense_cash_payment';
  static const recordSalaryCashPayment =
      'cash.payments.record_salary_cash_payment';
  static const recordRefundCashPayout =
      'cash.payments.record_refund_cash_payout';
  static const recordCustomerAdvance = 'cash.payments.record_customer_advance';
  static const shiftsOpen = 'cash.shifts.open';
  static const handoverReceiverAcceptance =
      'cash.shifts.handover_receiver_acceptance';
  static const shiftHandoverHistory = 'cash.shifts.shift_handover_history';
  static const emergencyReassignment = 'cash.shifts.emergency_reassignment';
  static const reconciliationOpen = 'cash.reconciliation.open';
  static const blindCashClosing = 'cash.reconciliation.blind_cash_closing';
  static const varianceApproval = 'cash.reconciliation.variance_approval';
  static const endOfDayCashClose = 'cash.reconciliation.end_of_day_cash_close';
  static const drawerToManager = 'cash.transfers.drawer_to_manager';
  static const transferApproval = 'cash.transfers.transfer_approval';
  static const bankDepositRequest = 'cash.transfers.bank_deposit_request';
  static const bankSettlementVerification =
      'cash.transfers.bank_settlement_verification';
  static const interbranchCashHandoff =
      'cash.transfers.interbranch_cash_handoff';
  static const dailyCashBook = 'cash.audit.daily_cash_book';
  static const cashierStatement = 'cash.audit.cashier_statement';
  static const sourceLinkNavigation = 'cash.audit.source_link_navigation';
  static const reportHandoff = 'cash.audit.report_handoff';

  static const all = <String>[
    overviewOpen,
    cashInSummary,
    expectedBalance,
    varianceSummary,
    currentShiftStatus,
    pendingApprovals,
    cashLimitAlert,
    registerOpen,
    assignCashier,
    openRegister,
    closeRegister,
    multipleDrawers,
    paymentsOpen,
    manualCashIn,
    pettyCashPayout,
    recordSaleCollection,
    makeSupplierPayment,
    recordExpenseCashPayment,
    recordSalaryCashPayment,
    recordRefundCashPayout,
    recordCustomerAdvance,
    shiftsOpen,
    handoverReceiverAcceptance,
    shiftHandoverHistory,
    emergencyReassignment,
    reconciliationOpen,
    blindCashClosing,
    varianceApproval,
    endOfDayCashClose,
    drawerToManager,
    transferApproval,
    bankDepositRequest,
    bankSettlementVerification,
    interbranchCashHandoff,
    dailyCashBook,
    cashierStatement,
    sourceLinkNavigation,
    reportHandoff,
  ];
}

class CashSnapshot {
  const CashSnapshot({
    required this.policy,
    required this.sessions,
    required this.openSession,
    required this.entries,
    required this.payments,
    required this.drawerBalancePaise,
    required this.pendingCounts,
    required this.countFrozen,
  });

  final ModulePolicySnapshot policy;
  final List<Map<String, Object?>> sessions;
  final Map<String, Object?>? openSession;
  final List<Map<String, Object?>> entries;
  final List<Map<String, Object?>> payments;
  final int drawerBalancePaise;
  final List<Map<String, Object?>> pendingCounts;
  final bool countFrozen;
}

class CashService {
  CashService(this.database, {this.controller})
    : foundation = ModuleFoundation(
        database,
        moduleCode: 'cash',
        controller: controller,
      );

  final AppDatabase database;
  final ControllingEngine? controller;
  final ModuleFoundation foundation;

  Future<CashSnapshot> load() => database.transaction((txn) async {
    final p = await foundation.loadPolicyInTransaction(txn);
    final sessions =
        p.canAny([
          CashFunctionKeys.registerOpen,
          CashFunctionKeys.shiftsOpen,
          CashFunctionKeys.shiftHandoverHistory,
          CashFunctionKeys.currentShiftStatus,
          CashFunctionKeys.expectedBalance,
          CashFunctionKeys.reconciliationOpen,
        ])
        ? await txn.query(
            'fin_cash_sessions',
            where: 'branch_id=? AND deleted_at_ms IS NULL',
            whereArgs: [p.branchId],
            orderBy: 'opened_at_ms DESC',
            limit: 100,
          )
        : <Map<String, Object?>>[];
    final active = sessions.where((s) => s['status'] == 'OPEN').toList();
    final openSession = active.length == 1 ? active.single : null;
    final entries =
        p.canAny([
          CashFunctionKeys.paymentsOpen,
          CashFunctionKeys.dailyCashBook,
          CashFunctionKeys.cashInSummary,
          CashFunctionKeys.registerOpen,
        ])
        ? await txn.query(
            'fin_cash_entries',
            where: 'branch_id=? AND deleted_at_ms IS NULL',
            whereArgs: [p.branchId],
            orderBy: 'event_ms DESC,record_uid',
            limit: 100,
          )
        : <Map<String, Object?>>[];
    final payments = p.can(CashFunctionKeys.paymentsOpen)
        ? await txn.query(
            'fin_payments',
            where: "branch_id=? AND method='CASH' AND payment_status='CONFIRMED' AND deleted_at_ms IS NULL",
            whereArgs: [p.branchId],
            orderBy: 'occurred_at_ms DESC',
            limit: 100,
          )
        : <Map<String, Object?>>[];
    final pending = p.can(CashFunctionKeys.varianceApproval)
        ? await txn.query(
            'ops_work_items',
            where:
                "branch_id=? AND source_kind='CASH_SESSION' AND action_code='CLOSE_COUNT' "
                "AND state='REQUESTED' AND deleted_at_ms IS NULL",
            whereArgs: [p.branchId],
            orderBy: 'modified_at_ms',
          )
        : <Map<String, Object?>>[];
    final frozen =
        openSession != null &&
        (await txn.query(
          'ops_work_items',
          columns: ['record_uid'],
          where:
              "branch_id=? AND source_kind='CASH_SESSION' AND source_uid=? "
              "AND action_code='CLOSE_COUNT' AND state='REQUESTED' AND deleted_at_ms IS NULL",
          whereArgs: [p.branchId, openSession['cash_session_uid']],
          limit: 1,
        )).isNotEmpty;
    final balance =
        openSession != null && p.can(CashFunctionKeys.expectedBalance)
        ? await expectedBalance(txn, p.branchId, openSession)
        : 0;
    return CashSnapshot(
      policy: p,
      sessions: sessions,
      openSession: openSession,
      entries: entries,
      payments: payments,
      drawerBalancePaise: balance,
      pendingCounts: pending,
      countFrozen: frozen,
    );
  });

  static Future<int> expectedBalance(
    DatabaseExecutor txn,
    int branch,
    Map<String, Object?> session,
  ) async {
    final entries = ModuleFoundation.number(
      (await txn.rawQuery(
        "SELECT COALESCE(SUM(CASE direction WHEN 'IN' THEN amount_paise ELSE -amount_paise END),0) AS n "
        'FROM fin_cash_entries WHERE branch_id=? AND session_uid=? AND deleted_at_ms IS NULL',
        [branch, session['cash_session_uid']],
      )).single['n'],
    );
    final payments = ModuleFoundation.number(
      (await txn.rawQuery(
        "SELECT COALESCE(SUM(CASE p.direction WHEN 'IN' THEN p.amount_paise ELSE -p.amount_paise END),0) AS n "
        "FROM fin_payments p WHERE p.branch_id=? AND p.cash_session_id=? AND p.method='CASH' "
        "AND p.payment_status='CONFIRMED' AND p.deleted_at_ms IS NULL AND NOT EXISTS "
        "(SELECT 1 FROM fin_cash_entries e WHERE e.branch_id=p.branch_id AND e.source_kind='PAYMENT' "
        'AND e.source_uid=p.payment_uid AND e.deleted_at_ms IS NULL)',
        [branch, session['cash_session_id']],
      )).single['n'],
    );
    return ModuleFoundation.number(session['opening_paise']) +
        entries +
        payments;
  }

  Future<void> openRegister({
    required int openingPaise,
    String? sessionUid,
  }) async {
    ModuleFoundation.positiveAmount(openingPaise, allowZero: true);
    final uid =
        sessionUid ?? await foundation.newUid(await database.open(), 'cs');
    final now = DateTime.now().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: CashFunctionKeys.openRegister,
      domain: 'cash_register',
      aggregateUid: uid,
      auditAction: 'OPEN_CASH_REGISTER',
      commandBody: {
        'action': 'open_register',
        'fields': {
          'session_uid': uid,
          'opening_paise': openingPaise,
          'opened_at_ms': now,
        },
      },
      writeLocal: (txn, p) async {
        if ((await txn.query(
          'fin_cash_sessions',
          columns: ['cash_session_uid'],
          where: "branch_id=? AND status='OPEN' AND deleted_at_ms IS NULL",
          whereArgs: [p.branchId],
          limit: 1,
        )).isNotEmpty) {
          throw StateError(
            'An active drawer must be closed before another opens.',
          );
        }
        await txn.insert('fin_cash_sessions', {
          'cash_session_uid': uid,
          'branch_id': p.branchId,
          'opened_by_user_id': p.actorUserId,
          'opening_paise': openingPaise,
          'opened_at_ms': now,
          'status': 'OPEN',
          'last_updated': now,
          'row_version': 1,
          'sync_status': 'SYNCED',
        });
      },
    );
  }

  static Map<int, int> parseDenominations(String raw) {
    final result = <int, int>{};
    for (final part in raw.split(',')) {
      final pair = part.trim().split('=');
      if (pair.length != 2)
        throw const FormatException('Use denomination=count, e.g. 500=2,10=3.');
      final denomination = ModuleFoundation.parsePaise(pair[0]);
      final count = int.tryParse(pair[1].trim());
      if (!{
            100,
            200,
            500,
            1000,
            2000,
            5000,
            10000,
            20000,
            50000,
          }.contains(denomination) ||
          count == null ||
          count < 0 ||
          count > 1000000 ||
          result.containsKey(denomination)) {
        throw const FormatException(
          'Check unique denominations and non-negative counts.',
        );
      }
      result[denomination] = count;
    }
    return result;
  }

  Future<void> closeRegister({
    required int sessionId,
    required String sessionUid,
    required int closingPaise,
    Map<int, int>? denominationCounts,
  }) async {
    ModuleFoundation.positiveAmount(closingPaise, allowZero: true);
    if (denominationCounts == null || denominationCounts.isEmpty) {
      throw const FormatException('A denomination count is required.');
    }
    var total = 0;
    for (final e in denominationCounts.entries) {
      if (!{
            100,
            200,
            500,
            1000,
            2000,
            5000,
            10000,
            20000,
            50000,
          }.contains(e.key) ||
          e.value < 0 ||
          e.value > 1000000)
        throw const FormatException('Invalid denomination count.');
      total += e.key * e.value;
    }
    if (total != closingPaise)
      throw const FormatException('Denominations must equal counted cash.');
    final now = DateTime.now().millisecondsSinceEpoch;
    final countUid = await foundation.newUid(await database.open(), 'count');
    await foundation.commitEnvelope<void>(
      canonicalKey: CashFunctionKeys.closeRegister,
      domain: 'cash_register',
      aggregateUid: sessionUid,
      auditAction: 'SEAL_CASH_CLOSE_COUNT',
      commandBody: {
        'action': 'seal_count',
        'fields': {
          'session_uid': sessionUid,
          'count_uid': countUid,
          'closing_paise': closingPaise,
          'denominations': [
            for (final e in denominationCounts.entries)
              {'denomination_paise': e.key, 'quantity': e.value},
          ],
        },
      },
      writeLocal: (txn, p) async {
        foundation.requireFunctions(p, [CashFunctionKeys.endOfDayCashClose]);
        final rows = await txn.query(
          'fin_cash_sessions',
          where: "branch_id=? AND cash_session_id=? AND cash_session_uid=? AND status='OPEN' AND deleted_at_ms IS NULL",
          whereArgs: [p.branchId, sessionId, sessionUid],
        );
        if (rows.length != 1 ||
            rows.single['opened_by_user_id'] != p.actorUserId) {
          throw StateError(
            'Only the active drawer custodian can submit its closing count.',
          );
        }
        await foundation.requireLegacyReady(
          txn,
          'fin_cash_sessions',
          sessionUid,
        );
        final previous = await txn.query(
          'ops_work_items',
          columns: ['record_uid'],
          where: "branch_id=? AND request_key=? AND deleted_at_ms IS NULL",
          whereArgs: [p.branchId, 'cash-close:$sessionUid'],
        );
        if (previous.isNotEmpty)
          throw StateError(
            'A count has already been sealed. Refresh the drawer.',
          );
        final expected = await expectedBalance(txn, p.branchId, rows.single);
        if (expected == closingPaise) {
          await txn.update(
            'fin_cash_sessions',
            {
              'closing_paise': closingPaise,
              'closed_at_ms': now,
              'closed_by_user_id': p.actorUserId,
              'status': 'CLOSED',
              'last_updated': now,
              'sync_status': 'SYNCED',
              'row_version':
                  ModuleFoundation.number(rows.single['row_version']) + 1,
            },
            where: 'branch_id=? AND cash_session_id=?',
            whereArgs: [p.branchId, sessionId],
          );
        } else {
          await txn.insert('ops_work_items', {
            'branch_id': p.branchId,
            'record_uid': countUid,
            'source_kind': 'CASH_SESSION',
            'source_uid': sessionUid,
            'action_code': 'CLOSE_COUNT',
            'state': 'REQUESTED',
            'requested_by': '${p.actorUserId}',
            'amount_paise': closingPaise,
            'request_key': 'cash-close:$sessionUid',
            'reason': jsonEncode({
              'expected_paise': expected,
              'counted_paise': closingPaise,
              'denominations': [
                for (final e in denominationCounts.entries)
                  {'denomination_paise': e.key, 'quantity': e.value},
              ],
            }),
            'record_version': 1,
            'modified_at_ms': now,
          });
        }
      },
    );
  }

  Future<void> approveVariance(
    String countUid, {
    required int expectedVersion,
    required String reason,
  }) async {
    final note = ModuleFoundation.requiredNote(reason);
    final now = DateTime.now().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: CashFunctionKeys.varianceApproval,
      domain: 'cash_register',
      aggregateUid: countUid,
      auditAction: 'APPROVE_CASH_VARIANCE',
      commandBody: {
        'action': 'approve_count',
        'fields': {
          'count_uid': countUid,
          'expected_version': expectedVersion,
          'reason': note,
        },
      },
      writeLocal: (txn, p) async {
        foundation.requireFunctions(p, [
          CashFunctionKeys.closeRegister,
          CashFunctionKeys.endOfDayCashClose,
        ]);
        if (!p.isSupervisor)
          throw StateError('Supervisor approval is required.');
        final cases = await txn.query(
          'ops_work_items',
          where:
              "branch_id=? AND record_uid=? AND source_kind='CASH_SESSION' AND action_code='CLOSE_COUNT' "
              "AND state='REQUESTED' AND record_version=? AND deleted_at_ms IS NULL",
          whereArgs: [p.branchId, countUid, expectedVersion],
        );
        if (cases.length != 1 ||
            cases.single['requested_by'] == '${p.actorUserId}') {
          throw StateError(
            'A different authorized reviewer must decide this sealed count.',
          );
        }
        final request = cases.single;
        final rows = await txn.query(
          'fin_cash_sessions',
          where: "branch_id=? AND cash_session_uid=? AND status='OPEN' AND deleted_at_ms IS NULL",
          whereArgs: [p.branchId, request['source_uid']],
        );
        if (rows.length != 1)
          throw StateError('The drawer is unavailable or closed.');
        final evidence = jsonDecode(request['reason'] as String) as Map;
        if (await expectedBalance(txn, p.branchId, rows.single) !=
            evidence['expected_paise']) {
          throw StateError(
            'Drawer sources changed after count. A reviewed recount is required.',
          );
        }
        await txn.update(
          'ops_work_items',
          {
            'state': 'APPROVED',
            'decided_by': '${p.actorUserId}',
            'decided_at_ms': now,
            'record_version': expectedVersion + 1,
            'modified_at_ms': now,
          },
          where: 'branch_id=? AND record_uid=?',
          whereArgs: [p.branchId, countUid],
        );
        await txn.update(
          'fin_cash_sessions',
          {
            'status': 'CLOSED',
            'closing_paise': request['amount_paise'],
            'closed_by_user_id': p.actorUserId,
            'closed_at_ms': now,
            'last_updated': now,
            'row_version':
                ModuleFoundation.number(rows.single['row_version']) + 1,
            'sync_status': 'SYNCED',
          },
          where: 'branch_id=? AND cash_session_uid=?',
          whereArgs: [p.branchId, request['source_uid']],
        );
      },
    );
  }

  Future<void> postCashEntry({
    required String direction,
    required String entryKind,
    required int amountPaise,
    required String notes,
    String? requestUid,
  }) async {
    ModuleFoundation.positiveAmount(amountPaise);
    final note = ModuleFoundation.requiredNote(notes);
    final dir = direction.trim().toUpperCase();
    final kind = entryKind.trim().toUpperCase();
    if (!{'IN', 'OUT'}.contains(dir) ||
        !{'CASH_IN', 'CASH_OUT'}.contains(kind) ||
        (kind == 'CASH_IN') != (dir == 'IN')) {
      throw const FormatException(
        'Use the source-owned payout or reviewed custody-transfer workflow.',
      );
    }
    final uid =
        requestUid ?? await foundation.newUid(await database.open(), 'ce');
    final now = DateTime.now().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: CashFunctionKeys.manualCashIn,
      domain: 'cash_register',
      aggregateUid: uid,
      auditAction: 'MANUAL_$kind',
      commandBody: {
        'action': 'manual_cash',
        'fields': {
          'entry_uid': uid,
          'direction': dir,
          'amount_paise': amountPaise,
          'reason': note,
        },
      },
      writeLocal: (txn, p) async {
        final sessions = await txn.query(
          'fin_cash_sessions',
          where: "branch_id=? AND status='OPEN' AND deleted_at_ms IS NULL",
          whereArgs: [p.branchId],
        );
        if (sessions.length != 1 ||
            sessions.single['opened_by_user_id'] != p.actorUserId) {
          throw StateError(
            'An unambiguous open drawer and its custodian are required.',
          );
        }
        if (dir == 'OUT' && !p.isSupervisor)
          throw StateError('A supervisor must authorize manual cash removal.');
        final session = sessions.single;
        if ((await txn.query(
          'ops_work_items',
          columns: ['record_uid'],
          where:
              "branch_id=? AND source_kind='CASH_SESSION' AND source_uid=? "
              "AND action_code='CLOSE_COUNT' AND state='REQUESTED' AND deleted_at_ms IS NULL",
          whereArgs: [p.branchId, session['cash_session_uid']],
          limit: 1,
        )).isNotEmpty) {
          throw StateError('This drawer is frozen at its sealed count.');
        }
        if (dir == 'OUT' &&
            amountPaise > await expectedBalance(txn, p.branchId, session)) {
          throw StateError('Manual payout exceeds available physical cash.');
        }
        await txn.insert('fin_cash_entries', {
          'branch_id': p.branchId,
          'record_uid': uid,
          'session_uid': session['cash_session_uid'],
          'source_kind': 'MANUAL',
          'source_uid': uid,
          'leg_no': 1,
          'direction': dir,
          'amount_paise': amountPaise,
          'actor_uid': '${p.actorUserId}',
          'event_ms': now,
          'note': '[$kind] $note',
          'record_version': 1,
          'modified_at_ms': now,
        });
      },
    );
  }
}
