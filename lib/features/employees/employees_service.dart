import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';

/// All 34 canonical `employees.*` function keys.
abstract final class EmployeesFunctionKeys {
  static const exitClearanceStatus =
      'employees.documents_history.exit_clearance_status';
  static const branchStaffCount = 'employees.overview.branch_staff_count';
  static const staffingAvailability =
      'employees.overview.staffing_availability';
  static const presentAbsentToday = 'employees.overview.present_absent_today';
  static const onDutyNow = 'employees.overview.on_duty_now';
  static const attendanceAttention = 'employees.overview.attendance_attention';
  static const pendingLeaveRequests =
      'employees.overview.pending_leave_requests';
  static const payrollReadiness = 'employees.overview.payroll_readiness';
  static const incentiveSnapshot = 'employees.overview.incentive_snapshot';
  static const employeeProfileView =
      'employees.staff_directory.employee_profile_view';
  static const employeeProfileCreate =
      'employees.staff_directory.employee_profile_create';
  static const employeeProfileDeactivate =
      'employees.staff_directory.employee_profile_deactivate';
  static const assignmentRoleBadge =
      'employees.staff_directory.assignment_role_badge';
  static const todayAttendanceBoard =
      'employees.attendance_shifts.today_attendance_board';
  static const clockIn = 'employees.attendance_shifts.clock_in';
  static const qrPinAttendance =
      'employees.attendance_shifts.qr_pin_attendance';
  static const attendancePeriodSummary =
      'employees.attendance_shifts.attendance_period_summary';
  static const leaveBalance = 'employees.leave_management.leave_balance';
  static const leaveApproval = 'employees.leave_management.leave_approval';
  static const leaveAccrual = 'employees.leave_management.leave_accrual';
  static const salaryStructureEdit =
      'employees.salary_payroll.salary_structure_edit';
  static const payrollDraftPreview =
      'employees.salary_payroll.payroll_draft_preview';
  static const salaryAdvanceRequest =
      'employees.salary_payroll.salary_advance_request';
  static const payrollFinalizeLock =
      'employees.salary_payroll.payroll_finalize_lock';
  static const payrollPaymentStatus =
      'employees.salary_payroll.payroll_payment_status';
  static const commissionCalculation =
      'employees.incentives_performance.commission_calculation';
  static const salesAttributionReview =
      'employees.incentives_performance.sales_attribution_review';
  static const targetAchievement =
      'employees.incentives_performance.target_achievement';
  static const bonusApproval =
      'employees.incentives_performance.bonus_approval';
  static const returnCommissionAdjustment =
      'employees.incentives_performance.return_commission_adjustment';
  static const documentIndex = 'employees.documents_history.document_index';
  static const employmentTimeline =
      'employees.documents_history.employment_timeline';
  static const offboardingChecklist =
      'employees.documents_history.offboarding_checklist';
  static const fullFinalSettlement =
      'employees.documents_history.full_final_settlement';

  static const all = <String>[
    exitClearanceStatus,
    branchStaffCount,
    staffingAvailability,
    presentAbsentToday,
    onDutyNow,
    attendanceAttention,
    pendingLeaveRequests,
    payrollReadiness,
    incentiveSnapshot,
    employeeProfileView,
    employeeProfileCreate,
    employeeProfileDeactivate,
    assignmentRoleBadge,
    todayAttendanceBoard,
    clockIn,
    qrPinAttendance,
    attendancePeriodSummary,
    leaveBalance,
    leaveApproval,
    leaveAccrual,
    salaryStructureEdit,
    payrollDraftPreview,
    salaryAdvanceRequest,
    payrollFinalizeLock,
    payrollPaymentStatus,
    commissionCalculation,
    salesAttributionReview,
    targetAchievement,
    bonusApproval,
    returnCommissionAdjustment,
    documentIndex,
    employmentTimeline,
    offboardingChecklist,
    fullFinalSettlement,
  ];
}

class EmployeesSnapshot {
  const EmployeesSnapshot({
    required this.policy,
    required this.users,
    required this.punches,
    required this.leaves,
    required this.payLines,
    required this.staffCount,
  });

  final ModulePolicySnapshot policy;
  final List<Map<String, Object?>> users;
  final List<Map<String, Object?>> punches;
  final List<Map<String, Object?>> leaves;
  final List<Map<String, Object?>> payLines;
  final int staffCount;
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

  Future<EmployeesSnapshot> load() => database.transaction((txn) async {
    final p = await foundation.loadPolicyInTransaction(txn);
    final roster = await ModuleFoundation.branchStaff(txn, p);
    final self = roster
        .where((r) => r['user_id'] == p.actorUserId)
        .firstOrNull?['user_uid'];
    final filter = p.isSupervisor ? '' : ' AND user_uid=?';
    final args = <Object?>[p.branchId, if (!p.isSupervisor) self];
    final users =
        p.canAny([
          EmployeesFunctionKeys.employeeProfileView,
          EmployeesFunctionKeys.clockIn,
          EmployeesFunctionKeys.leaveApproval,
          EmployeesFunctionKeys.salaryStructureEdit,
        ])
        ? roster
        : <Map<String, Object?>>[];
    final punches = p.can(EmployeesFunctionKeys.todayAttendanceBoard)
        ? await txn.query(
            'hrm_staff_punches',
            where: 'branch_id=? AND deleted_at_ms IS NULL$filter',
            whereArgs: args,
            orderBy: 'clock_in_ms DESC',
            limit: 100,
          )
        : <Map<String, Object?>>[];
    final leaves =
        p.canAny([
          EmployeesFunctionKeys.leaveApproval,
          EmployeesFunctionKeys.leaveBalance,
        ])
        ? await txn.query(
            'hrm_staff_leave_entries',
            where:
                "branch_id=? AND entry_kind='REQUEST' AND deleted_at_ms IS NULL$filter",
            whereArgs: args,
            orderBy: 'start_ms DESC',
            limit: 100,
          )
        : <Map<String, Object?>>[];
    final payLines =
        p.isSupervisor &&
            p.canAny([
              EmployeesFunctionKeys.payrollDraftPreview,
              EmployeesFunctionKeys.salaryStructureEdit,
              EmployeesFunctionKeys.payrollFinalizeLock,
            ])
        ? await txn.query(
            'hrm_staff_pay_lines',
            where: 'branch_id=? AND deleted_at_ms IS NULL',
            whereArgs: [p.branchId],
            orderBy: 'effective_ms DESC',
            limit: 100,
          )
        : <Map<String, Object?>>[];
    return EmployeesSnapshot(
      policy: p,
      users: users,
      punches: punches,
      leaves: leaves,
      payLines: payLines,
      staffCount: p.can(EmployeesFunctionKeys.branchStaffCount)
          ? roster.length
          : 0,
    );
  });

  Future<void> recordPunch({
    required String staffUid,
    required String punchKind,
  }) async {
    final kind = punchKind.trim().toUpperCase();
    if (!{'IN', 'OUT'}.contains(kind))
      throw const FormatException('Select clock-in or clock-out.');
    final uid = await foundation.newUid(await database.open(), 'pnc');
    final now = DateTime.now().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: EmployeesFunctionKeys.clockIn,
      domain: 'staff_hr',
      aggregateUid: uid,
      auditAction: 'STAFF_PUNCH_$kind',
      commandBody: {
        'action': 'clock',
        'fields': {
          'user_uid': staffUid,
          'kind': kind,
          'event_ms': now,
          'request_uid': uid,
        },
      },
      writeLocal: (txn, p) async {
        final staff = await ModuleFoundation.requireStaff(txn, p, staffUid);
        if (!p.isSupervisor && staff['user_id'] != p.actorUserId) {
          throw StateError(
            'Only a supervisor can record another employee attendance.',
          );
        }
        final open = await txn.query(
          'hrm_staff_punches',
          where: "branch_id=? AND user_uid=? AND state='OPEN' AND deleted_at_ms IS NULL",
          whereArgs: [p.branchId, staffUid],
        );
        if (kind == 'IN') {
          if (open.isNotEmpty)
            throw StateError('This employee is already clocked in.');
          await txn.insert('hrm_staff_punches', {
            'branch_id': p.branchId,
            'record_uid': uid,
            'user_uid': staffUid,
            'clock_in_ms': now,
            'method': 'MANUAL',
            'state': 'OPEN',
            'record_version': 1,
            'modified_at_ms': now,
          });
        } else {
          if (open.length != 1 ||
              ModuleFoundation.number(open.single['clock_in_ms']) > now) {
            throw StateError(
              'An unambiguous open attendance interval is required.',
            );
          }
          await txn.update(
            'hrm_staff_punches',
            {
              'clock_out_ms': now,
              'state': 'CLOSED',
              'record_version':
                  ModuleFoundation.number(open.single['record_version']) + 1,
              'modified_at_ms': now,
            },
            where: "branch_id=? AND record_uid=? AND state='OPEN'",
            whereArgs: [p.branchId, open.single['record_uid']],
          );
        }
      },
    );
  }

  Future<void> applyLeave({
    required String staffUid,
    required String leaveKind,
    required String reason,
    int? startMs,
    int? endMs,
    int minutes = 480,
  }) async {
    final note = ModuleFoundation.requiredNote(reason);
    final kind = leaveKind.trim().toUpperCase();
    if (!{'PAID', 'UNPAID', 'CASUAL', 'SICK', 'ANNUAL'}.contains(kind))
      throw const FormatException('Unsupported leave type.');
    final now = DateTime.now().millisecondsSinceEpoch;
    final start = startMs ?? now, end = endMs ?? start + 86400000;
    if (end <= start || minutes <= 0 || minutes > (end - start) ~/ 60000)
      throw const FormatException(
        'Check leave interval and requested minutes.',
      );
    final uid = await foundation.newUid(await database.open(), 'lv');
    await foundation.commitEnvelope<void>(
      canonicalKey: EmployeesFunctionKeys.leaveApproval,
      domain: 'staff_hr',
      aggregateUid: uid,
      auditAction: 'REQUEST_LEAVE',
      commandBody: {
        'action': 'request_leave',
        'fields': {
          'record_uid': uid,
          'user_uid': staffUid,
          'leave_kind': kind,
          'start_ms': start,
          'end_ms': end,
          'minutes': minutes,
          'reason': note,
        },
      },
      writeLocal: (txn, p) async {
        final staff = await ModuleFoundation.requireStaff(txn, p, staffUid);
        if (!p.isSupervisor && staff['user_id'] != p.actorUserId)
          throw StateError('Request leave only for yourself.');
        final overlap = await txn.query(
          'hrm_staff_leave_entries',
          columns: ['record_uid'],
          where:
              "branch_id=? AND user_uid=? AND entry_kind='REQUEST' "
              "AND state IN ('PENDING','APPROVED') AND deleted_at_ms IS NULL AND start_ms<? AND end_ms>?",
          whereArgs: [p.branchId, staffUid, end, start],
          limit: 1,
        );
        if (overlap.isNotEmpty)
          throw StateError(
            'A pending or approved leave overlaps this interval.',
          );
        await txn.insert('ops_work_items', {
          'branch_id': p.branchId,
          'record_uid': uid,
          'source_kind': 'LEAVE',
          'source_uid': uid,
          'action_code': 'APPROVE_LEAVE',
          'state': 'REQUESTED',
          'requested_by': '${p.actorUserId}',
          'reason': note,
          'request_key': 'leave:$uid',
          'record_version': 1,
          'modified_at_ms': now,
        });
        await txn.insert('hrm_staff_leave_entries', {
          'branch_id': p.branchId,
          'record_uid': uid,
          'user_uid': staffUid,
          'leave_kind': kind,
          'source_uid': uid,
          'entry_kind': 'REQUEST',
          'minutes_delta': minutes,
          'start_ms': start,
          'end_ms': end,
          'state': 'PENDING',
          'approval_uid': uid,
          'record_version': 1,
          'modified_at_ms': now,
        });
      },
    );
  }

  Future<void> postSalaryLine({
    required String staffUid,
    required int amountPaise,
    required String payKind,
  }) async {
    ModuleFoundation.positiveAmount(amountPaise);
    final kind = payKind.trim().toUpperCase();
    if (!{'SALARY', 'INCENTIVE', 'ADVANCE'}.contains(kind))
      throw const FormatException('Unsupported pay component.');
    final key = kind == 'ADVANCE'
        ? EmployeesFunctionKeys.salaryAdvanceRequest
        : kind == 'INCENTIVE'
        ? EmployeesFunctionKeys.bonusApproval
        : EmployeesFunctionKeys.salaryStructureEdit;
    final now = DateTime.now();
    final period = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final uid = await foundation.newUid(await database.open(), 'payl');
    await foundation.commitEnvelope<void>(
      canonicalKey: key,
      domain: 'staff_hr',
      aggregateUid: uid,
      auditAction: 'DRAFT_PAYROLL_COMPONENT',
      commandBody: {
        'action': 'draft_component',
        'fields': {
          'record_uid': uid,
          'user_uid': staffUid,
          'period_key': period,
          'component': kind,
          'amount_paise': amountPaise,
        },
      },
      writeLocal: (txn, p) async {
        if (!p.isSupervisor)
          throw StateError('Compensation entry requires a supervisor.');
        await ModuleFoundation.requireStaff(txn, p, staffUid);
        final existing = await txn.query(
          'hrm_staff_pay_lines',
          columns: ['record_uid'],
          where: 'branch_id=? AND user_uid=? AND period_key=? AND component=? AND deleted_at_ms IS NULL',
          whereArgs: [p.branchId, staffUid, period, kind],
          limit: 1,
        );
        if (existing.isNotEmpty)
          throw StateError(
            'This period component already exists. Review its draft or correction.',
          );
        await txn.insert('ops_work_items', {
          'branch_id': p.branchId,
          'record_uid': uid,
          'source_kind': kind == 'ADVANCE' ? 'SALARY_ADVANCE' : 'PAYROLL',
          'source_uid': uid,
          'action_code': kind == 'ADVANCE'
              ? 'REQUEST_ADVANCE'
              : 'FINALIZE_PAYROLL',
          'state': 'REQUESTED',
          'requested_by': '${p.actorUserId}',
          'amount_paise': amountPaise,
          'request_key': 'payroll:$uid',
          'record_version': 1,
          'modified_at_ms': now.millisecondsSinceEpoch,
        });
        await txn.insert('hrm_staff_pay_lines', {
          'branch_id': p.branchId,
          'record_uid': uid,
          'user_uid': staffUid,
          'period_key': period,
          'component': kind,
          'source_uid': '$period:$kind',
          'effective_ms': now.millisecondsSinceEpoch,
          'quantity_milli': 1000,
          'rate_paise': amountPaise,
          'amount_paise': amountPaise,
          'state': kind == 'ADVANCE' ? 'REQUESTED' : 'DRAFT',
          'approval_uid': uid,
          'record_version': 1,
          'modified_at_ms': now.millisecondsSinceEpoch,
        });
      },
    );
  }

  Future<void> finalizeSalaryLine(
    String uid, {
    required int expectedVersion,
    required String reason,
  }) async {
    final note = ModuleFoundation.requiredNote(reason);
    final now = DateTime.now().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: EmployeesFunctionKeys.payrollFinalizeLock,
      domain: 'staff_hr',
      aggregateUid: uid,
      auditAction: 'FINALIZE_PAYROLL_COMPONENT',
      commandBody: {
        'action': 'finalize_component',
        'fields': {
          'record_uid': uid,
          'expected_version': expectedVersion,
          'reason': note,
        },
      },
      writeLocal: (txn, p) async {
        if (!p.isSupervisor)
          throw StateError('Supervisor payroll review is required.');
        final rows = await txn.rawQuery(
          'SELECT l.*,w.requested_by,w.state AS review_state,w.amount_paise AS review_amount '
          'FROM hrm_staff_pay_lines l JOIN ops_work_items w '
          'ON w.branch_id=l.branch_id AND w.record_uid=l.approval_uid '
          "WHERE l.branch_id=? AND l.record_uid=? AND l.state='DRAFT' AND w.source_kind='PAYROLL' "
          "AND w.action_code='FINALIZE_PAYROLL' AND l.record_version=? "
          'AND l.deleted_at_ms IS NULL AND w.deleted_at_ms IS NULL',
          [p.branchId, uid, expectedVersion],
        );
        if (rows.length != 1 ||
            rows.single['requested_by'] == '${p.actorUserId}' ||
            rows.single['review_state'] != 'REQUESTED' ||
            rows.single['review_amount'] != rows.single['amount_paise']) {
          throw StateError(
            'An independent reviewer and unchanged payroll draft are required.',
          );
        }
        final r = rows.single;
        await ModuleFoundation.requireStaff(txn, p, r['user_uid'] as String);
        if (r['component'] == 'INCENTIVE')
          foundation.requireFunctions(p, [EmployeesFunctionKeys.bonusApproval]);
        await txn.update(
          'ops_work_items',
          {
            'state': 'APPROVED',
            'decided_by': '${p.actorUserId}',
            'decided_at_ms': now,
            'reason': note,
            'record_version': 2,
            'modified_at_ms': now,
          },
          where: 'branch_id=? AND record_uid=?',
          whereArgs: [p.branchId, r['approval_uid']],
        );
        await txn.update(
          'hrm_staff_pay_lines',
          {
            'state': 'POSTED',
            'record_version': expectedVersion + 1,
            'modified_at_ms': now,
          },
          where: 'branch_id=? AND record_uid=?',
          whereArgs: [p.branchId, uid],
        );
      },
    );
  }
}
