import 'package:sqflite_common/sqlite_api.dart';

import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';

/// All 37 canonical `credit.*` function keys.
abstract final class CreditDuesFunctionKeys {
  static const overviewOpen = 'credit.overview.open';
  static const totalReceivables = 'credit.overview.total_receivables';
  static const totalPayables = 'credit.overview.total_payables';
  static const overdueSummary = 'credit.overview.overdue_summary';
  static const dueToday = 'credit.overview.due_today';
  static const pendingAcknowledgements =
      'credit.overview.pending_acknowledgements';
  static const accountsOpen = 'credit.accounts.open';
  static const customerOutstanding = 'credit.accounts.customer_outstanding';
  static const customerCreditLimit = 'credit.accounts.customer_credit_limit';
  static const customerCreditStatus = 'credit.accounts.customer_credit_status';
  static const customerDueAgeing = 'credit.accounts.customer_due_ageing';
  static const customerStatement = 'credit.accounts.customer_statement';
  static const creditLimitChangeRequest =
      'credit.accounts.credit_limit_change_request';
  static const supplierDuesOpen = 'credit.supplier_dues.open';
  static const supplierOutstanding =
      'credit.supplier_dues.supplier_outstanding';
  static const supplierDueAgeing = 'credit.supplier_dues.supplier_due_ageing';
  static const supplierStatement = 'credit.supplier_dues.supplier_statement';
  static const supplierCreditLimit =
      'credit.supplier_dues.supplier_credit_limit';
  static const paymentClaimStatus = 'credit.supplier_dues.payment_claim_status';
  static const collectionsOpen = 'credit.collections.open';
  static const recordCustomerCollection =
      'credit.collections.record_customer_collection';
  static const allocateCustomerPayment =
      'credit.collections.allocate_customer_payment';
  static const allocateCustomerAdvance =
      'credit.collections.allocate_customer_advance';
  static const settleCustomerDue = 'credit.collections.settle_customer_due';
  static const allocateSupplierPayment =
      'credit.settlements.allocate_supplier_payment';
  static const agingBuckets = 'credit.due_management.aging_buckets';
  static const overdueQueue = 'credit.due_management.overdue_queue';
  static const dueDateExtensionRequest =
      'credit.due_management.due_date_extension_request';
  static const customerDueReminder = 'credit.follow_up.customer_due_reminder';
  static const supplierDueReminder = 'credit.follow_up.supplier_due_reminder';
  static const recordPaymentPromise = 'credit.follow_up.record_payment_promise';
  static const disputeCustomerDue = 'credit.follow_up.dispute_customer_due';
  static const automaticReminders = 'credit.follow_up.automatic_reminders';
  static const settlementsOpen = 'credit.settlements.open';
  static const supplierOwnerPaymentAcceptance =
      'credit.settlements.supplier_owner_payment_acceptance';
  static const approveWriteOff = 'credit.settlements.approve_write_off';
  static const customerReturnCreditAdjustment =
      'credit.settlements.customer_return_credit_adjustment';

  static const all = <String>[
    overviewOpen,
    totalReceivables,
    totalPayables,
    overdueSummary,
    dueToday,
    pendingAcknowledgements,
    accountsOpen,
    customerOutstanding,
    customerCreditLimit,
    customerCreditStatus,
    customerDueAgeing,
    customerStatement,
    creditLimitChangeRequest,
    supplierDuesOpen,
    supplierOutstanding,
    supplierDueAgeing,
    supplierStatement,
    supplierCreditLimit,
    paymentClaimStatus,
    collectionsOpen,
    recordCustomerCollection,
    allocateCustomerPayment,
    allocateCustomerAdvance,
    settleCustomerDue,
    allocateSupplierPayment,
    agingBuckets,
    overdueQueue,
    dueDateExtensionRequest,
    customerDueReminder,
    supplierDueReminder,
    recordPaymentPromise,
    disputeCustomerDue,
    automaticReminders,
    settlementsOpen,
    supplierOwnerPaymentAcceptance,
    approveWriteOff,
    customerReturnCreditAdjustment,
  ];
}

class CreditDuesSnapshot {
  const CreditDuesSnapshot({
    required this.policy,
    required this.receivables,
    required this.payables,
    required this.settlements,
    required this.parties,
    required this.totalReceivablePaise,
    required this.totalPayablePaise,
  });

  final ModulePolicySnapshot policy;
  final List<Map<String, Object?>> receivables;
  final List<Map<String, Object?>> payables;
  final List<Map<String, Object?>> settlements;
  final List<Map<String, Object?>> parties;
  final int totalReceivablePaise;
  final int totalPayablePaise;
}

class CreditDuesService {
  CreditDuesService(this.database, {this.controller})
    : foundation = ModuleFoundation(
        database,
        moduleCode: 'credit_dues',
        controller: controller,
      );

  final AppDatabase database;
  final ControllingEngine? controller;
  final ModuleFoundation foundation;

  Future<CreditDuesSnapshot> load() => database.transaction((txn) async {
    final p = await foundation.loadPolicyInTransaction(txn);
    Future<List<Map<String, Object?>>> due(
      String side,
      List<String> keys,
    ) async {
      final key = keys.where(p.can).firstOrNull;
      return key == null
          ? <Map<String, Object?>>[]
          : ModuleFoundation.linkedOutstanding(
              txn,
              p,
              p,
              consumerKey: key,
              ownerKey: key,
              side: side,
            );
    }

    final allRec = await due('RECEIVABLE', [
      CreditDuesFunctionKeys.accountsOpen,
      CreditDuesFunctionKeys.customerOutstanding,
      CreditDuesFunctionKeys.totalReceivables,
    ]);
    final allPay = await due('PAYABLE', [
      CreditDuesFunctionKeys.supplierDuesOpen,
      CreditDuesFunctionKeys.supplierOutstanding,
      CreditDuesFunctionKeys.totalPayables,
    ]);
    final rec =
        p.canAny([
          CreditDuesFunctionKeys.accountsOpen,
          CreditDuesFunctionKeys.customerOutstanding,
        ])
        ? allRec
        : <Map<String, Object?>>[];
    final pay =
        p.canAny([
          CreditDuesFunctionKeys.supplierDuesOpen,
          CreditDuesFunctionKeys.supplierOutstanding,
        ])
        ? allPay
        : <Map<String, Object?>>[];
    final settlements =
        p.canAny([
          CreditDuesFunctionKeys.collectionsOpen,
          CreditDuesFunctionKeys.settlementsOpen,
        ])
        ? await txn.query(
            'fin_standalone_settlements',
            where: 'branch_id=? AND deleted_at_ms IS NULL',
            whereArgs: [p.branchId],
            orderBy: 'modified_at_ms DESC',
            limit: 100,
          )
        : <Map<String, Object?>>[];
    final customer = await ModuleFoundation(
      database,
      moduleCode: 'customers',
    ).loadPolicyInTransaction(txn);
    final parties =
        p.can(CreditDuesFunctionKeys.accountsOpen) &&
            customer.can('customers.customer_directory.name_and_phone_search')
        ? await txn.rawQuery(
            'SELECT p.party_uid,p.party_name FROM mst_parties p WHERE ' +
                ModuleFoundation.partyScope('CUSTOMER') +
                ' AND p.is_active=1 ORDER BY p.party_name',
            ModuleFoundation.partyScopeArgs(p),
          )
        : <Map<String, Object?>>[];
    return CreditDuesSnapshot(
      policy: p,
      receivables: rec,
      payables: pay,
      settlements: settlements,
      parties: parties,
      totalReceivablePaise: p.can(CreditDuesFunctionKeys.totalReceivables)
          ? allRec.fold(
              0,
              (n, r) => n + ModuleFoundation.number(r['outstanding_paise']),
            )
          : 0,
      totalPayablePaise: p.can(CreditDuesFunctionKeys.totalPayables)
          ? allPay.fold(
              0,
              (n, r) => n + ModuleFoundation.number(r['outstanding_paise']),
            )
          : 0,
    );
  });

  static Future<int> remaining(
    DatabaseExecutor txn,
    int branch,
    Map<String, Object?> obligation,
  ) async {
    final applied = ModuleFoundation.number(
      (await txn.rawQuery(
        "SELECT COALESCE(SUM(CASE direction WHEN 'APPLY' THEN amount_paise ELSE -amount_paise END),0) AS n "
        'FROM crd_allocations WHERE branch_id=? AND obligation_uid=? AND deleted_at_ms IS NULL',
        [branch, obligation['record_uid']],
      )).single['n'],
    );
    return ModuleFoundation.number(obligation['principal_paise']) - applied;
  }

  Future<void> createObligation({
    required String partyUid,
    required String direction,
    required int totalPaise,
    required String sourceRef,
  }) async {
    ModuleFoundation.positiveAmount(totalPaise);
    if (direction.trim().toUpperCase() != 'RECEIVABLE')
      throw StateError(
        'Supplier payables originate from posted Purchase invoices.',
      );
    final ref = ModuleFoundation.requiredNote(
      sourceRef,
      label: 'Posted Sales reference',
      max: 128,
    );
    final uid = await foundation.newUid(await database.open(), 'ob');
    final now = DateTime.now().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: CreditDuesFunctionKeys.accountsOpen,
      domain: 'credit_obligation',
      aggregateUid: uid,
      auditAction: 'CAPTURE_SALES_RECEIVABLE',
      commandBody: {
        'action': 'capture_sales_receivable',
        'fields': {
          'record_uid': uid,
          'party_uid': partyUid,
          'sale_reference': ref,
          'principal_paise': totalPaise,
        },
      },
      writeLocal: (txn, p) async {
        await foundation.requireOwner(txn, 'sales', [
          'sales.history.preserve_invoice_snapshot',
        ], write: false);
        final party = await ModuleFoundation.requireParty(
          txn,
          p,
          partyUid,
          'CUSTOMER',
        );
        final sales = await txn.query(
          'pos_sales',
          where: "branch_id=? AND customer_id=? AND status='POSTED' AND deleted_at_ms IS NULL AND (sale_uid=? OR sale_no=?)",
          whereArgs: [p.branchId, party['party_id'], ref, ref],
        );
        if (sales.length != 1 || sales.single['total_paise'] != totalPaise)
          throw StateError(
            'Amount and customer must match one posted invoice.',
          );
        final sale = sales.single;
        final duplicate = await txn.query(
          'crd_obligations',
          columns: ['record_uid'],
          where: "branch_id=? AND side='RECEIVABLE' AND source_kind='SALE' AND source_uid=?",
          whereArgs: [p.branchId, sale['sale_uid']],
          limit: 1,
        );
        if (duplicate.isNotEmpty)
          throw StateError('This invoice already has a receivable.');
        final paid = await txn.query(
          'fin_payments',
          where: "branch_id=? AND sale_id=? AND direction='IN' AND payment_status='CONFIRMED' AND deleted_at_ms IS NULL",
          whereArgs: [p.branchId, sale['sale_id']],
        );
        final accepted = paid.fold<int>(
          0,
          (n, r) => n + ModuleFoundation.number(r['amount_paise']),
        );
        if (accepted >= totalPaise)
          throw StateError(
            'This invoice has no unpaid amount or needs reconciliation.',
          );
        await txn.insert('crd_obligations', {
          'branch_id': p.branchId,
          'record_uid': uid,
          'party_uid': partyUid,
          'side': 'RECEIVABLE',
          'source_kind': 'SALE',
          'source_uid': sale['sale_uid'],
          'principal_paise': totalPaise,
          'issue_ms': sale['posted_at_ms'] ?? sale['created_at_ms'],
          'due_ms': now,
          'original_due_ms': now,
          'currency': 'INR',
          'state': accepted == 0 ? 'OPEN' : 'PARTIAL',
          'record_version': 1,
          'modified_at_ms': now,
        });
        for (final payment in paid) {
          if (await _evidenceUsed(
                txn,
                p.branchId,
                payment['payment_uid'] as String,
              ) !=
              0)
            throw StateError(
              'Receipt already allocated; reconcile before capture.',
            );
          await txn.insert('crd_allocations', {
            'branch_id': p.branchId,
            'record_uid': await foundation.newUid(txn, 'alloc'),
            'obligation_uid': uid,
            'evidence_kind': 'PAYMENT',
            'evidence_uid': payment['payment_uid'],
            'leg_no': 1,
            'amount_paise': payment['amount_paise'],
            'direction': 'APPLY',
            'effective_ms': payment['occurred_at_ms'],
            'record_version': 1,
            'modified_at_ms': now,
          });
        }
      },
    );
  }

  Future<void> originatePurchaseInTransaction(
    Transaction txn,
    ModulePolicySnapshot purchase,
    String purchaseUid,
  ) async {
    await foundation.requireOwner(txn, 'purchase', [
      'purchase.invoices.approve_and_post_invoice',
    ]);
    final p = await foundation.requireOwner(txn, 'credit_dues', [
      CreditDuesFunctionKeys.supplierDuesOpen,
    ], write: false);
    if (p.branchId != purchase.branchId || p.tenantUid != purchase.tenantUid)
      throw StateError('Purchase/Credit scope mismatch.');
    final rows = await txn.rawQuery(
      "SELECT d.*,p.party_uid FROM pos_purchases d JOIN mst_parties p ON p.party_id=d.supplier_id "
      "WHERE d.branch_id=? AND d.purchase_uid=? AND d.status='POSTED' AND d.deleted_at_ms IS NULL",
      [p.branchId, purchaseUid],
    );
    if (rows.length != 1) throw StateError('Posted supplier invoice required.');
    final row = rows.single;
    await ModuleFoundation.requireParty(
      txn,
      p,
      row['party_uid'] as String,
      'SUPPLIER',
    );
    final principal = ModuleFoundation.number(row['total_paise']);
    ModuleFoundation.positiveAmount(principal);
    final now = DateTime.now().millisecondsSinceEpoch;
    await txn.insert('crd_obligations', {
      'branch_id': p.branchId,
      'record_uid': 'payable-$purchaseUid',
      'party_uid': row['party_uid'],
      'side': 'PAYABLE',
      'source_kind': 'PURCHASE',
      'source_uid': purchaseUid,
      'principal_paise': principal,
      'issue_ms': row['created_at_ms'],
      'due_ms': now,
      'original_due_ms': now,
      'currency': 'INR',
      'state': 'OPEN',
      'record_version': 1,
      'modified_at_ms': now,
    });
  }

  Future<void> settleObligation({
    required String obligationUid,
    required String partyUid,
    required String direction,
    required int amountPaise,
    required String method,
  }) async {
    ModuleFoundation.positiveAmount(amountPaise);
    if (direction != 'RECEIVABLE' ||
        !{'CASH', 'UPI', 'CARD', 'BANK'}.contains(method))
      throw StateError('Supplier payout requires its Cash owner workflow.');
    final uid = await foundation.newUid(await database.open(), 'collect');
    final now = DateTime.now().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: CreditDuesFunctionKeys.recordCustomerCollection,
      domain: 'credit_obligation',
      aggregateUid: uid,
      auditAction: 'REQUEST_CUSTOMER_COLLECTION',
      commandBody: {
        'action': 'request_collection',
        'fields': {
          'record_uid': uid,
          'obligation_uid': obligationUid,
          'party_uid': partyUid,
          'amount_paise': amountPaise,
          'intended_method': method,
        },
      },
      writeLocal: (txn, p) async {
        final obligation = await _obligation(txn, p, obligationUid);
        if (obligation['party_uid'] != partyUid ||
            obligation['side'] != direction)
          throw StateError('Due identity mismatch.');
        final reserved = ModuleFoundation.number(
          (await txn.rawQuery(
            "SELECT COALESCE(SUM(amount_paise),0) AS n FROM ops_work_items WHERE branch_id=? "
            "AND source_kind='CREDIT_COLLECTION' AND source_uid=? AND state='REQUESTED' AND deleted_at_ms IS NULL",
            [p.branchId, obligationUid],
          )).single['n'],
        );
        if (amountPaise + reserved >
            await remaining(txn, p.branchId, obligation))
          throw StateError('Collection exceeds unreserved outstanding.');
        await txn.insert('ops_work_items', {
          'branch_id': p.branchId,
          'record_uid': uid,
          'source_kind': 'CREDIT_COLLECTION',
          'source_uid': obligationUid,
          'action_code': 'COLLECT',
          'state': 'REQUESTED',
          'requested_by': '${p.actorUserId}',
          'amount_paise': amountPaise,
          'request_key': 'collection:$uid',
          'reason': 'Intended $method; awaiting owner payment evidence',
          'record_version': 1,
          'modified_at_ms': now,
        });
      },
    );
  }

  static Future<int> _evidenceUsed(
    DatabaseExecutor txn,
    int branch,
    String uid,
  ) async => ModuleFoundation.number(
    (await txn.rawQuery(
      "SELECT COALESCE(SUM(CASE direction WHEN 'APPLY' THEN amount_paise ELSE -amount_paise END),0) AS n "
      "FROM crd_allocations WHERE branch_id=? AND evidence_kind='PAYMENT' AND evidence_uid=? AND deleted_at_ms IS NULL",
      [branch, uid],
    )).single['n'],
  );

  static Future<Map<String, Object?>> _obligation(
    DatabaseExecutor txn,
    ModulePolicySnapshot p,
    String uid,
  ) async {
    final rows = await txn.query(
      'crd_obligations',
      where: "branch_id=? AND record_uid=? AND state IN ('OPEN','PARTIAL','OVERDUE') AND deleted_at_ms IS NULL",
      whereArgs: [p.branchId, uid],
    );
    if (rows.length != 1)
      throw StateError('Open obligation not available in this branch.');
    final row = rows.single;
    await ModuleFoundation.requireParty(
      txn,
      p,
      row['party_uid'] as String,
      row['side'] == 'RECEIVABLE' ? 'CUSTOMER' : 'SUPPLIER',
      active: false,
    );
    return row;
  }

  Future<void> allocateConfirmedPayment({
    required String obligationUid,
    required String paymentUid,
    required int amountPaise,
    required bool supplier,
    String? requestUid,
  }) async {
    ModuleFoundation.positiveAmount(amountPaise);
    final uid =
        requestUid ?? await foundation.newUid(await database.open(), 'alloc');
    final now = DateTime.now().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: supplier
          ? CreditDuesFunctionKeys.allocateSupplierPayment
          : CreditDuesFunctionKeys.allocateCustomerPayment,
      domain: 'credit_obligation',
      aggregateUid: uid,
      auditAction: 'ALLOCATE_CONFIRMED_PAYMENT',
      commandBody: {
        'action': 'allocate_payment',
        'fields': {
          'record_uid': uid,
          'obligation_uid': obligationUid,
          'payment_uid': paymentUid,
          'amount_paise': amountPaise,
        },
      },
      writeLocal: (txn, p) async {
        final obligation = await _obligation(txn, p, obligationUid);
        if ((obligation['side'] == 'PAYABLE') != supplier)
          throw StateError('Allocation side mismatch.');
        final join = supplier
            ? "JOIN pos_purchases d ON d.purchase_id=py.purchase_id JOIN mst_parties party ON party.party_id=d.supplier_id "
            : "JOIN pos_sales d ON d.sale_id=py.sale_id JOIN mst_parties party ON party.party_id=d.customer_id ";
        final payments = await txn.rawQuery(
          'SELECT py.*,party.party_uid AS payment_party FROM fin_payments py ' +
              join +
              "WHERE py.branch_id=? AND d.branch_id=py.branch_id AND py.payment_uid=? AND py.payment_status='CONFIRMED' "
                  "AND d.status='POSTED' AND py.deleted_at_ms IS NULL AND d.deleted_at_ms IS NULL",
          [p.branchId, paymentUid],
        );
        if (payments.length != 1 ||
            payments.single['payment_party'] != obligation['party_uid'] ||
            payments.single['direction'] != (supplier ? 'OUT' : 'IN'))
          throw StateError('A confirmed same-party owner payment is required.');
        final payment = payments.single;
        final used = await _evidenceUsed(txn, p.branchId, paymentUid);
        final left = await remaining(txn, p.branchId, obligation);
        if (amountPaise > left ||
            amountPaise + used >
                ModuleFoundation.number(payment['amount_paise']))
          throw StateError(
            'Allocation exceeds due or available receipt value.',
          );
        final leg = ModuleFoundation.number(
          (await txn.rawQuery(
            "SELECT COALESCE(MAX(leg_no),0)+1 AS n FROM crd_allocations WHERE branch_id=? AND evidence_kind='PAYMENT' AND evidence_uid=?",
            [p.branchId, paymentUid],
          )).single['n'],
        );
        await txn.insert('crd_allocations', {
          'branch_id': p.branchId,
          'record_uid': uid,
          'obligation_uid': obligationUid,
          'evidence_kind': 'PAYMENT',
          'evidence_uid': paymentUid,
          'leg_no': leg,
          'amount_paise': amountPaise,
          'direction': 'APPLY',
          'effective_ms': now,
          'record_version': 1,
          'modified_at_ms': now,
        });
        await txn.update(
          'crd_obligations',
          {
            'state': amountPaise == left ? 'SETTLED' : 'PARTIAL',
            'record_version':
                ModuleFoundation.number(obligation['record_version']) + 1,
            'modified_at_ms': now,
          },
          where: 'branch_id=? AND record_uid=?',
          whereArgs: [p.branchId, obligationUid],
        );
      },
    );
  }
}
