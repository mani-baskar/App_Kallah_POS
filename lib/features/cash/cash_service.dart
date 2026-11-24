import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';

/// All 38 canonical `cash.*` function keys.
abstract final class CashFunctionKeys {
  static const overviewOpen = 'cash.overview.open';
  static const overviewKpis = 'cash.overview.kpis';
  static const overviewBalance = 'cash.overview.balance';
  static const overviewQuickActions = 'cash.overview.quick_actions';

  static const registerOpen = 'cash.register.open';
  static const registerClose = 'cash.register.close';
  static const registerCashIn = 'cash.register.cash_in';
  static const registerCashOut = 'cash.register.cash_out';
  static const registerStatus = 'cash.register.status';

  static const paymentsList = 'cash.payments.list';
  static const paymentsRecord = 'cash.payments.record';
  static const paymentsConfirmUpi = 'cash.payments.confirm_upi';
  static const paymentsFilter = 'cash.payments.filter';

  static const shiftsList = 'cash.shifts.list';
  static const shiftsHandover = 'cash.shifts.handover';
  static const shiftsSummary = 'cash.shifts.summary';

  static const reconCount = 'cash.reconciliation.count';
  static const reconVariance = 'cash.reconciliation.variance';
  static const reconApprove = 'cash.reconciliation.approve';

  static const transferBank = 'cash.transfers.bank_deposit';
  static const transferSafe = 'cash.transfers.safe_drop';
  static const transferList = 'cash.transfers.list';

  static const auditList = 'cash.audit.list';
  static const auditExport = 'cash.audit.export';

  static const all = <String>[
    overviewOpen, overviewKpis, overviewBalance, overviewQuickActions,
    registerOpen, registerClose, registerCashIn, registerCashOut, registerStatus,
    paymentsList, paymentsRecord, paymentsConfirmUpi, paymentsFilter,
    shiftsList, shiftsHandover, shiftsSummary,
    reconCount, reconVariance, reconApprove,
    transferBank, transferSafe, transferList,
    auditList, auditExport,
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
  });

  final ModulePolicySnapshot policy;
  final List<Map<String, Object?>> sessions;
  final Map<String, Object?>? openSession;
  final List<Map<String, Object?>> entries;
  final List<Map<String, Object?>> payments;
  final int drawerBalancePaise;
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

  Future<CashSnapshot> load() async {
    final policy = await foundation.loadPolicy();
    final db = await database.open();
    final sessions = await db.query(
      'fin_cash_sessions',
      where: 'branch_id=? AND deleted_at_ms IS NULL',
      whereArgs: [policy.branchId],
      orderBy: 'opened_at_ms DESC',
      limit: 50,
    );
    final openSession = sessions.where((s) => s['status'] == 'OPEN').firstOrNull;
    final entries = await db.query(
      'fin_cash_entries',
      where: 'branch_id=? AND deleted_at_ms IS NULL',
      whereArgs: [policy.branchId],
      orderBy: 'event_ms DESC',
      limit: 100,
    );
    final payments = await db.query(
      'fin_payments',
      where: 'branch_id=? AND deleted_at_ms IS NULL',
      whereArgs: [policy.branchId],
      orderBy: 'occurred_at_ms DESC',
      limit: 100,
    );
    var balance = openSession == null
        ? 0
        : ModuleFoundation.number(openSession['opening_paise']);
    for (final e in entries) {
      final amt = ModuleFoundation.number(e['amount_paise']);
      final dir = '${e['direction'] ?? 'IN'}'.toUpperCase();
      balance += dir == 'OUT' ? -amt : amt;
    }
    return CashSnapshot(
      policy: policy,
      sessions: sessions,
      openSession: openSession,
      entries: entries,
      payments: payments,
      drawerBalancePaise: balance,
    );
  }

  Future<void> openRegister({required int openingPaise}) async {
    if (openingPaise < 0) throw const FormatException('Opening cash must be >= 0.');
    final db = await database.open();
    final uid = await foundation.newUid(db, 'cs');
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: CashFunctionKeys.registerOpen,
      domain: 'cash_register',
      aggregateUid: uid,
      auditAction: 'OPEN_CASH_REGISTER',
      commandBody: {
        'action': 'upsert',
        'fields': {
          'table': 'fin_cash_sessions',
          'uid_col': 'cash_session_uid',
          'uid_val': uid,
          'row': {
            'cash_session_uid': uid,
            'opening_paise': openingPaise,
            'opened_at_ms': nowMs,
            'status': 'OPEN',
            'modified_at_ms': nowMs,
          },
        },
      },
      writeLocal: (txn, p) async {
        await txn.insert('fin_cash_sessions', {
          'cash_session_uid': uid,
          'branch_id': p.branchId,
          'opened_by_user_id': p.actorUserId,
          'opening_paise': openingPaise,
          'opened_at_ms': nowMs,
          'status': 'OPEN',
          'modified_at_ms': nowMs,
        });
      },
    );
  }

  Future<void> closeRegister({
    required int sessionId,
    required String sessionUid,
    required int closingPaise,
  }) async {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: CashFunctionKeys.registerClose,
      domain: 'cash_register',
      aggregateUid: sessionUid,
      auditAction: 'CLOSE_CASH_REGISTER',
      commandBody: {
        'action': 'upsert',
        'fields': {
          'table': 'fin_cash_sessions',
          'uid_col': 'cash_session_uid',
          'uid_val': sessionUid,
          'row': {
            'cash_session_uid': sessionUid,
            'closing_paise': closingPaise,
            'closed_at_ms': nowMs,
            'status': 'CLOSED',
            'modified_at_ms': nowMs,
          },
        },
      },
      writeLocal: (txn, p) async {
        await txn.update(
          'fin_cash_sessions',
          {
            'closed_by_user_id': p.actorUserId,
            'closing_paise': closingPaise,
            'closed_at_ms': nowMs,
            'status': 'CLOSED',
            'modified_at_ms': nowMs,
          },
          where: 'cash_session_id=?',
          whereArgs: [sessionId],
        );
      },
    );
  }

  Future<void> postCashEntry({
    required String direction,
    required String entryKind,
    required int amountPaise,
    required String notes,
  }) async {
    if (amountPaise <= 0) throw const FormatException('Amount must be positive.');
    final db = await database.open();
    final uid = await foundation.newUid(db, 'ce');
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final dir = direction.toUpperCase();
    await foundation.commitEnvelope<void>(
      canonicalKey: dir == 'IN'
          ? CashFunctionKeys.registerCashIn
          : CashFunctionKeys.registerCashOut,
      domain: 'cash_register',
      aggregateUid: uid,
      auditAction: 'CASH_${entryKind.toUpperCase()}',
      commandBody: {
        'action': 'post',
        'fields': {
          'table': 'fin_cash_entries',
          'uid_col': 'record_uid',
          'uid_val': uid,
          'row': {
            'record_uid': uid,
            'entry_kind': entryKind.toUpperCase(),
            'direction': dir,
            'amount_paise': amountPaise,
            'notes': notes.trim(),
            'event_ms': nowMs,
            'modified_at_ms': nowMs,
          },
        },
      },
      writeLocal: (txn, p) async {
        await txn.insert('fin_cash_entries', {
          'branch_id': p.branchId,
          'record_uid': uid,
          'entry_kind': entryKind.toUpperCase(),
          'direction': dir,
          'amount_paise': amountPaise,
          'notes': notes.trim(),
          'event_ms': nowMs,
          'record_version': 1,
          'modified_at_ms': nowMs,
        });
      },
    );
  }
}
