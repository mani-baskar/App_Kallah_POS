import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';

/// All 34 canonical `employees.*` function keys.
abstract final class EmployeesFunctionKeys {
  static const overviewOpen = 'employees.overview.open';
  static const directoryList = 'employees.staff_directory.list';
  static const directoryProfile = 'employees.staff_directory.profile';
  static const attendanceList = 'employees.attendance_shifts.list';
  static const attendancePunch = 'employees.attendance_shifts.punch';
  static const leaveList = 'employees.leave_management.list';
  static const leaveApply = 'employees.leave_management.apply';
  static const leaveDecide = 'employees.leave_management.decide';
  static const payrollList = 'employees.salary_payroll.list';
  static const payrollPost = 'employees.salary_payroll.post';
  static const incentivesList = 'employees.incentives_performance.list';
  static const documentsList = 'employees.documents_history.list';
}

class EmployeesSnapshot {
  const EmployeesSnapshot({
    required this.policy,
    required this.users,
    required this.punches,
    required this.leaves,
    required this.payLines,
  });

  final ModulePolicySnapshot policy;
  final List<Map<String, Object?>> users;
  final List<Map<String, Object?>> punches;
  final List<Map<String, Object?>> leaves;
  final List<Map<String, Object?>> payLines;
}

class EmployeesService {
  EmployeesService(this.database, {this.controller})
      : foundation = ModuleFoundation(
          database,
          moduleCode: 'employees',
          controller: controller,
        );

  final AppDatabase database;
  final ControllingEngine? controller;
  final ModuleFoundation foundation;

  Future<EmployeesSnapshot> load() async {
    final policy = await foundation.loadPolicy();
    final db = await database.open();
    final users = await db.rawQuery(
      'SELECT u.user_id, u.display_name AS full_name, u.status, ub.role_code '
      'FROM org_users u '
      'LEFT JOIN org_user_branches ub ON ub.user_id=u.user_id AND ub.branch_id=? '
      'WHERE u.tenant_uid=? AND u.deleted_at_ms IS NULL '
      'ORDER BY u.display_name ASC',
      [policy.branchId, policy.tenantUid],
    );
    final punches = await db.query(
      'hrm_staff_punches',
      where: 'branch_id=? AND deleted_at_ms IS NULL',
      whereArgs: [policy.branchId],
      orderBy: 'clock_in_ms DESC',
      limit: 100,
    );
    final leaves = await db.query(
      'hrm_staff_leave_entries',
      where: 'branch_id=? AND deleted_at_ms IS NULL',
      whereArgs: [policy.branchId],
      orderBy: 'start_ms DESC',
      limit: 100,
    );
    final payLines = await db.query(
      'hrm_staff_pay_lines',
      where: 'branch_id=? AND deleted_at_ms IS NULL',
      whereArgs: [policy.branchId],
      orderBy: 'modified_at_ms DESC',
      limit: 100,
    );
    return EmployeesSnapshot(
      policy: policy,
      users: users,
      punches: punches,
      leaves: leaves,
      payLines: payLines,
    );
  }

  Future<void> recordPunch({
    required String staffUid,
    required String punchKind,
  }) async {
    final db = await database.open();
    final uid = await foundation.newUid(db, 'pnc');
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: EmployeesFunctionKeys.attendancePunch,
      domain: 'staff_hr',
      aggregateUid: uid,
      auditAction: 'STAFF_PUNCH_${punchKind.toUpperCase()}',
      commandBody: {
        'action': 'post',
        'fields': {
          'table': 'hrm_staff_punches',
          'uid_col': 'record_uid',
          'uid_val': uid,
          'row': {
            'record_uid': uid,
            'user_uid': staffUid,
            'clock_in_ms': nowMs,
            'method': punchKind.toUpperCase(),
            'state': 'OPEN',
            'modified_at_ms': nowMs,
          },
        },
      },
      writeLocal: (txn, p) async {
        await txn.insert('hrm_staff_punches', {
          'branch_id': p.branchId,
          'record_uid': uid,
          'user_uid': staffUid,
          'clock_in_ms': nowMs,
          'method': punchKind.toUpperCase(),
          'state': 'OPEN',
          'record_version': 1,
          'modified_at_ms': nowMs,
        });
      },
    );
  }

  Future<void> applyLeave({
    required String staffUid,
    required String leaveKind,
    required String reason,
  }) async {
    final db = await database.open();
    final uid = await foundation.newUid(db, 'lv');
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: EmployeesFunctionKeys.leaveApply,
      domain: 'staff_hr',
      aggregateUid: uid,
      auditAction: 'APPLY_LEAVE',
      commandBody: {
        'action': 'upsert',
        'fields': {
          'table': 'hrm_staff_leave_entries',
          'uid_col': 'record_uid',
          'uid_val': uid,
          'row': {
            'record_uid': uid,
            'user_uid': staffUid,
            'leave_kind': leaveKind.toUpperCase(),
            'source_uid': reason.trim().isEmpty ? 'MANUAL' : reason.trim(),
            'entry_kind': 'REQUEST',
            'minutes_delta': 480,
            'start_ms': nowMs,
            'end_ms': nowMs + 86400000,
            'state': 'PENDING',
            'modified_at_ms': nowMs,
          },
        },
      },
      writeLocal: (txn, p) async {
        await txn.insert('hrm_staff_leave_entries', {
          'branch_id': p.branchId,
          'record_uid': uid,
          'user_uid': staffUid,
          'leave_kind': leaveKind.toUpperCase(),
          'source_uid': reason.trim().isEmpty ? 'MANUAL' : reason.trim(),
          'entry_kind': 'REQUEST',
          'minutes_delta': 480,
          'start_ms': nowMs,
          'end_ms': nowMs + 86400000,
          'state': 'PENDING',
          'record_version': 1,
          'modified_at_ms': nowMs,
        });
      },
    );
  }

  Future<void> postSalaryLine({
    required String staffUid,
    required int amountPaise,
    required String payKind,
  }) async {
    if (amountPaise <= 0) throw const FormatException('Amount must be positive.');
    final db = await database.open();
    final uid = await foundation.newUid(db, 'payl');
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final period = '${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}';
    await foundation.commitEnvelope<void>(
      canonicalKey: EmployeesFunctionKeys.payrollPost,
      domain: 'staff_hr',
      aggregateUid: uid,
      auditAction: 'POST_PAYROLL_LINE',
      commandBody: {
        'action': 'post',
        'fields': {
          'table': 'hrm_staff_pay_lines',
          'uid_col': 'record_uid',
          'uid_val': uid,
          'row': {
            'record_uid': uid,
            'user_uid': staffUid,
            'period_key': period,
            'component': payKind.toUpperCase(),
            'effective_ms': nowMs,
            'quantity_milli': 1000,
            'rate_paise': amountPaise,
            'amount_paise': amountPaise,
            'state': 'POSTED',
            'modified_at_ms': nowMs,
          },
        },
      },
      writeLocal: (txn, p) async {
        await txn.insert('hrm_staff_pay_lines', {
          'branch_id': p.branchId,
          'record_uid': uid,
          'user_uid': staffUid,
          'period_key': period,
          'component': payKind.toUpperCase(),
          'effective_ms': nowMs,
          'quantity_milli': 1000,
          'rate_paise': amountPaise,
          'amount_paise': amountPaise,
          'state': 'POSTED',
          'record_version': 1,
          'modified_at_ms': nowMs,
        });
      },
    );
  }
}
