import 'package:sqflite_common/sqlite_api.dart';

import '../../core/common/module_foundation/module_foundation.dart';
import 'credit_dues_service.dart';

enum StatementParty {
  customer('Customer', CreditDuesFunctionKeys.customerStatement),
  supplier('Supplier', CreditDuesFunctionKeys.supplierStatement);

  const StatementParty(this.title, this.permission);
  final String title;
  final String permission;
  bool get isCustomer => this == customer;
}

String statementDate(DateTime date) =>
    "${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}";

String statementAmount(int paise) =>
    "${paise < 0 ? '-' : ''}${paise.abs() ~/ 100}.${(paise.abs() % 100).toString().padLeft(2, '0')}";

class StatementEntry {
  const StatementEntry(
    this.when,
    this.description,
    this.delta,
    this.balance,
    this.creditDetails, {
    this.isInvoice = false,
  });
  final bool isInvoice;
  final String? creditDetails;
  final DateTime when;
  final String description;
  // Positive increases the amount due, for both receivables and payables.
  final int delta;
  final int balance;
}

class PartyStatement {
  PartyStatement({
    required this.party,
    required this.name,
    required this.phone,
    required this.company,
    required this.branch,
    required this.branchId,
    required this.tenant,
    required this.actor,
    required this.entries,
    this.start,
    this.end,
    this.opening = 0,
  });
  final StatementParty party;
  final String name, phone, company, branch, tenant;
  final int branchId;
  final int? actor;
  final List<StatementEntry> entries;
  final DateTime? start, end;
  final int opening;
  int get closing => entries.lastOrNull?.balance ?? opening;
  String get period => start == null
      ? 'All time'
      : '${statementDate(start!)} - ${statementDate(end!)}';
  String get title => '${party.title} Statement';
  bool get showBranch =>
      branch.isNotEmpty && company.toLowerCase() != branch.toLowerCase();
  String get totalLabel => party.isCustomer ? 'Total Sales' : 'Total Purchases';
  // Gross posted invoices in the selected period. Refunds increase the
  // balance too, but are not new sales or purchases.
  late final int invoiceTotal = entries
      .where((row) => row.isInvoice)
      .fold<int>(0, (total, row) => total + row.delta);
  String get dueLabel =>
      party.isCustomer ? 'Amount Receivable' : 'Amount Payable';
  int get due => closing > 0 ? closing : 0;
  List<(String, int)> get summary => [
    ('Opening Balance', opening),
    (totalLabel, invoiceTotal),
    if (closing < 0) ('Credit Balance', -closing),
    (dueLabel, due),
  ];

  PartyStatement between(DateTime from, DateTime through) {
    final first = DateTime(from.year, from.month, from.day);
    final until = DateTime(through.year, through.month, through.day + 1);
    if (!first.isBefore(until)) throw ArgumentError('Invalid date range');
    var prior = opening;
    final rows = <StatementEntry>[];
    for (final row in entries) {
      if (!row.when.isBefore(until)) break;
      if (row.when.isBefore(first)) {
        prior = row.balance;
      } else {
        rows.add(row);
      }
    }
    return PartyStatement(
      party: party,
      name: name,
      phone: phone,
      company: company,
      branch: branch,
      branchId: branchId,
      tenant: tenant,
      actor: actor,
      entries: rows,
      start: first,
      end: through,
      opening: prior,
    );
  }
}

class PartyStatementService {
  PartyStatementService(this.credit, this.party, this.uid);
  final CreditDuesService credit;
  final StatementParty party;
  final String uid;

  Future<({ModulePolicySnapshot policy, Map<String, Object?> person})> _scope(
    Transaction txn,
  ) async {
    final policy = await credit.foundation.loadPolicyInTransaction(txn);
    if (!policy.can(party.permission)) {
      throw StateError('Statement access is disabled.');
    }
    if (party.isCustomer) {
      final directory = await ModuleFoundation(
        credit.database,
        moduleCode: 'customers',
      ).loadPolicyInTransaction(txn);
      if (!directory.can(
        'customers.customer_directory.name_and_phone_search',
      )) {
        throw StateError('Customer directory access is disabled.');
      }
    }
    final person = await ModuleFoundation.requireParty(
      txn,
      policy,
      uid,
      party.name.toUpperCase(),
      active: false,
    );
    if (!party.isCustomer) {
      final directory = await ModuleFoundation(
        credit.database,
        moduleCode: 'suppliers',
      ).loadPolicyInTransaction(txn);
      if (!directory.can('suppliers.supplier_directory.search_supplier')) {
        return (policy: policy, person: {...person, 'phone': null});
      }
    }
    return (policy: policy, person: person);
  }

  Future<void> authorize(PartyStatement snapshot) =>
      credit.database.transaction((txn) async {
        final current = await _scope(txn);
        if (current.policy.branchId != snapshot.branchId ||
            current.policy.tenantUid != snapshot.tenant ||
            current.policy.actorUserId != snapshot.actor ||
            current.person['party_name'] != snapshot.name ||
            (current.person['phone'] ?? '') != snapshot.phone) {
          throw StateError('Account changed. Reopen this statement.');
        }
      });

  Future<PartyStatement> load() async {
    final scopeTenant = credit.database.tenantUid;
    final business = (await credit.database.readSystemBusinessName())?.trim();
    return credit.database.transaction((txn) async {
      final (:policy, :person) = await _scope(txn);
      final customer = party.isCustomer;
      final doc = customer ? 'sale' : 'purchase';
      final owner = customer ? 'customer_id' : 'supplier_id';
      final posted = customer ? 'posted_at_ms' : 'received_at_ms';
      final side = customer ? 'RECEIVABLE' : 'PAYABLE';
      final incoming = customer ? 'IN' : 'OUT';
      final label = customer ? 'Sale' : 'Purchase';
      // Only fixed identifiers vary between the two ledgers. Bind all user data.
      // Posted documents and confirmed money movements are authoritative.
      // A credit obligation mirrors its invoice, and allocations can split a
      // single payment across many invoices. Neither is another cash movement.
      final rows = await txn.rawQuery(
        """
    WITH docs AS (
      SELECT ${doc}_id AS id, ${doc}_uid AS uid, ${doc}_no AS num,
             COALESCE($posted,created_at_ms) AS stamp, total_paise AS amount
      FROM pos_${doc}s
      WHERE branch_id=?1 AND $owner=?2 AND status='POSTED' AND deleted_at_ms IS NULL
    ), returns AS (
      SELECT r.return_id AS id, r.return_uid AS uid, r.return_no AS num,
             COALESCE(r.posted_at_ms,r.created_at_ms) AS stamp,
             r.total_paise AS amount, d.num AS original
      FROM docs d JOIN pos_returns r ON r.${doc}_id=d.id
      WHERE r.branch_id=?1 AND r.status='POSTED' AND r.deleted_at_ms IS NULL
    ), obligations AS (
      SELECT o.*,d.num FROM crd_obligations o
      LEFT JOIN docs d ON o.source_kind='${doc.toUpperCase()}' AND d.uid=o.source_uid
      WHERE o.branch_id=?1 AND o.party_uid=?3 AND o.side=?4
        AND o.deleted_at_ms IS NULL AND o.state NOT IN ('VOID','CANCELLED')
        AND (d.id IS NOT NULL OR o.source_kind<>'${doc.toUpperCase()}' OR
          NOT EXISTS (SELECT 1 FROM pos_${doc}s x WHERE x.${doc}_uid=o.source_uid))
    ), movements AS (
      SELECT d.stamp,0 AS priority,d.uid,'$label' AS kind,d.num,d.amount AS delta,
             NULL AS note,o.state,o.due_ms,1 AS is_invoice FROM docs d
        LEFT JOIN obligations o ON o.source_uid=d.uid AND o.num IS NOT NULL
      UNION ALL
      SELECT issue_ms,0,record_uid,source_kind,source_uid,principal_paise,NULL,state,due_ms,0
        FROM obligations WHERE num IS NULL
      UNION ALL
      SELECT stamp,1,uid,'Return',num,-amount,original,NULL,NULL,0 FROM returns
      UNION ALL
      SELECT p.occurred_at_ms,2,p.payment_uid,p.method || ' ' ||
             CASE WHEN p.direction='IN' THEN 'received' ELSE 'paid' END,
             COALESCE(d.num,r.num),
             CASE WHEN p.direction='$incoming' THEN -p.amount_paise ELSE p.amount_paise END,
             CASE WHEN r.id IS NOT NULL THEN 'Refund' END,NULL,NULL,0
        FROM fin_payments p
        LEFT JOIN docs d ON p.${doc}_id=d.id
        LEFT JOIN returns r ON p.return_id=r.id
        WHERE p.branch_id=?1 AND p.payment_status='CONFIRMED' AND p.deleted_at_ms IS NULL
          AND (d.id IS NOT NULL OR r.id IS NOT NULL)
      UNION ALL
      SELECT a.effective_ms,3,a.record_uid,
             CASE WHEN a.direction='APPLY' THEN '' ELSE 'Reversal: ' END ||
             CASE WHEN a.evidence_kind='SETTLEMENT' THEN COALESCE(s.method || ' ','') || 'Settlement'
                  ELSE REPLACE(a.evidence_kind,'_',' ') END,
             o.num,
             CASE WHEN a.direction='APPLY' THEN -a.amount_paise ELSE a.amount_paise END,NULL,NULL,NULL,0
        FROM obligations o JOIN crd_allocations a
          ON a.branch_id=o.branch_id AND a.obligation_uid=o.record_uid
        LEFT JOIN fin_standalone_settlements s ON a.evidence_kind='SETTLEMENT'
          AND s.branch_id=a.branch_id AND s.record_uid=a.evidence_uid
        WHERE a.deleted_at_ms IS NULL
          AND (s.record_uid IS NULL OR (s.party_uid=?3 AND s.state='CONFIRMED' AND s.deleted_at_ms IS NULL))
          AND NOT (a.evidence_kind='PAYMENT' AND a.direction='APPLY'
            AND EXISTS (SELECT 1 FROM fin_payments p WHERE p.branch_id=?1 AND p.payment_uid=a.evidence_uid))
          AND NOT (a.evidence_kind='RETURN_CREDIT' AND a.direction='APPLY'
            AND EXISTS (SELECT 1 FROM returns r WHERE a.evidence_uid IN
              (r.uid,r.num,r.uid||':'||a.record_uid,r.num||':'||a.record_uid)))
      UNION ALL
      SELECT occurred_at_ms,4,record_uid,'Claim '||state,document_no,0,charge_paise,NULL,NULL,0
        FROM ops_document_steps WHERE ?4='PAYABLE' AND branch_id=?1 AND party_uid=?3
          AND step_kind='CRD_SUPPLIER_CLAIM' AND deleted_at_ms IS NULL
    )
    SELECT * FROM movements ORDER BY stamp,priority,uid
    """,
        [policy.branchId, person['party_id'], uid, side],
      );
      final entries = <StatementEntry>[];
      var balance = 0;
      for (final row in rows) {
        final delta = ModuleFoundation.number(row['delta']);
        balance += delta;
        final ref = ModuleFoundation.displayReference(row['num']);
        final note = row['note'];
        final description = [
          row['kind'],
          if (ref.isNotEmpty) ref,
          if (note is int)
            '(INR ${statementAmount(note)}, memo only)'
          else if (note != null)
            ModuleFoundation.displayReference(note),
        ].join(' ');
        entries.add(
          StatementEntry(
            DateTime.fromMillisecondsSinceEpoch(row['stamp'] as int),
            description,
            delta,
            balance,
            row['state'] == null
                ? null
                : [
                    row['state'],
                    if (row['due_ms'] case final int due when due > 0)
                      'Due ${statementDate(DateTime.fromMillisecondsSinceEpoch(due))}',
                  ].join(' / '),
            isInvoice: row['is_invoice'] == 1,
          ),
        );
      }
      return PartyStatement(
        party: party,
        name: person['party_name'] as String,
        phone: person['phone'] as String? ?? '',
        company:
            scopeTenant == policy.tenantUid &&
                business != null &&
                business.isNotEmpty
            ? business
            : policy.branchName,
        branch: policy.branchName,
        branchId: policy.branchId,
        tenant: policy.tenantUid,
        actor: policy.actorUserId,
        entries: entries,
      );
    });
  }
}
