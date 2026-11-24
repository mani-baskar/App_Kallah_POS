import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';

/// All 18 canonical `branches.*` function keys.
abstract final class BranchesFunctionKeys {
  static const currentBranchIdentity =
      'branches.overview.current_branch_identity';
  static const contactSummary = 'branches.overview.contact_summary';
  static const profileView = 'branches.branch_management.profile_view';
  static const branchCodeReadonly =
      'branches.branch_management.branch_code_readonly';
  static const currentRoster = 'branches.staff_allocation.current_roster';
  static const temporaryTransferRequest =
      'branches.staff_allocation.temporary_transfer_request';
  static const openingHours = 'branches.branch_configuration.opening_hours';
  static const receiptBranding =
      'branches.branch_configuration.receipt_branding';
  static const invoicePrefix = 'branches.branch_configuration.invoice_prefix';
  static const printerBinding = 'branches.branch_configuration.printer_binding';
  static const allowedPaymentMethods =
      'branches.branch_configuration.allowed_payment_methods';
  static const serviceMode = 'branches.branch_configuration.service_mode';
  static const statusTimeline = 'branches.stock_transfer.status_timeline';
  static const inboundInbox = 'branches.stock_transfer.inbound_inbox';
  static const receiptDiscrepancy =
      'branches.stock_transfer.receipt_discrepancy';
  static const confirmDispatch = 'branches.stock_transfer.confirm_dispatch';
  static const confirmReceipt = 'branches.stock_transfer.confirm_receipt';
  static const operationalReadiness =
      'branches.branch_performance.operational_readiness';

  static const all = <String>[
    currentBranchIdentity,
    contactSummary,
    profileView,
    branchCodeReadonly,
    currentRoster,
    temporaryTransferRequest,
    openingHours,
    receiptBranding,
    invoicePrefix,
    printerBinding,
    allowedPaymentMethods,
    serviceMode,
    statusTimeline,
    inboundInbox,
    receiptDiscrepancy,
    confirmDispatch,
    confirmReceipt,
    operationalReadiness,
  ];
}

class BranchesSnapshot {
  const BranchesSnapshot({
    required this.policy,
    required this.branches,
    required this.transfers,
    required this.staffCount,
  });

  final ModulePolicySnapshot policy;
  final List<Map<String, Object?>> branches;
  final List<Map<String, Object?>> transfers;
  final int staffCount;
}

class BranchesService {
  BranchesService(this.database, {this.controller})
    : foundation = ModuleFoundation(
        database,
        moduleCode: 'branches',
        controller: controller,
      );

  final AppDatabase database;
  final ControllingEngine? controller;
  final ModuleFoundation foundation;

  Future<BranchesSnapshot> load() => database.transaction((txn) async {
    final p = await foundation.loadPolicyInTransaction(txn);
    final branches =
        p.canAny([
          BranchesFunctionKeys.currentBranchIdentity,
          BranchesFunctionKeys.profileView,
          BranchesFunctionKeys.contactSummary,
        ])
        ? await txn.query(
            'org_branches',
            where: 'branch_id=? AND tenant_uid=? AND deleted_at_ms IS NULL',
            whereArgs: [p.branchId, p.tenantUid],
          )
        : <Map<String, Object?>>[];
    final transfers =
        p.canAny([
          BranchesFunctionKeys.statusTimeline,
          BranchesFunctionKeys.inboundInbox,
          BranchesFunctionKeys.receiptDiscrepancy,
        ])
        ? await txn.query(
            'ops_document_steps',
            where: "branch_id=? AND step_kind='TRANSFER' AND deleted_at_ms IS NULL",
            whereArgs: [p.branchId],
            orderBy: 'occurred_at_ms DESC,record_uid',
            limit: 100,
          )
        : <Map<String, Object?>>[];
    final employees = await ModuleFoundation(
      database,
      moduleCode: 'employees',
    ).loadPolicyInTransaction(txn);
    final staff =
        p.can(BranchesFunctionKeys.currentRoster) &&
            employees.can('employees.overview.branch_staff_count')
        ? await ModuleFoundation.branchStaff(txn, p)
        : <Map<String, Object?>>[];
    return BranchesSnapshot(
      policy: p,
      branches: branches,
      transfers: transfers,
      staffCount: staff.length,
    );
  });

  Future<void> createTransferRequest({
    required String targetBranchCode,
    required String notes,
  }) async {
    throw UnsupportedError(
      'Use the approved addressed Inventory transfer workflow.',
    );
  }
}
