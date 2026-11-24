import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';

/// All 27 canonical `customers.*` function keys from the mapping doc.
abstract final class CustomersFunctionKeys {
  static const overviewOpen = 'customers.overview.open';
  static const overviewKpis = 'customers.overview.kpis';
  static const overviewTopCustomers = 'customers.overview.top_customers';
  static const overviewQuickActions = 'customers.overview.quick_actions';

  static const directoryList = 'customers.customer_directory.list';
  static const directoryCreate = 'customers.customer_directory.create';
  static const directoryEdit = 'customers.customer_directory.edit';
  static const directoryProfile = 'customers.customer_directory.profile';
  static const directoryLifecycle = 'customers.customer_directory.lifecycle';
  static const directoryLookup = 'customers.customer_directory.lookup';

  static const groupsList = 'customers.customer_groups.list';
  static const groupsManage = 'customers.customer_groups.manage';
  static const groupsMembership = 'customers.customer_groups.membership';

  static const loyaltySummary = 'customers.loyalty_rewards.summary';
  static const loyaltyEarn = 'customers.loyalty_rewards.earn';
  static const loyaltyRedeem = 'customers.loyalty_rewards.redeem';
  static const loyaltyHistory = 'customers.loyalty_rewards.history';

  static const creditSummary = 'customers.credit_dues.summary';
  static const creditTerms = 'customers.credit_dues.terms';
  static const creditHandoff = 'customers.credit_dues.handoff';

  static const commLog = 'customers.communication_engagement.log';
  static const commHistory = 'customers.communication_engagement.history';
  static const commFollowUp = 'customers.communication_engagement.follow_up';

  static const feedbackList = 'customers.feedback_insights.list';
  static const feedbackRecord = 'customers.feedback_insights.record';
  static const feedbackSummary = 'customers.feedback_insights.summary';
  static const feedbackExport = 'customers.feedback_insights.export';

  static const all = <String>[
    overviewOpen, overviewKpis, overviewTopCustomers, overviewQuickActions,
    directoryList, directoryCreate, directoryEdit, directoryProfile,
    directoryLifecycle, directoryLookup,
    groupsList, groupsManage, groupsMembership,
    loyaltySummary, loyaltyEarn, loyaltyRedeem, loyaltyHistory,
    creditSummary, creditTerms, creditHandoff,
    commLog, commHistory, commFollowUp,
    feedbackList, feedbackRecord, feedbackSummary, feedbackExport,
  ];
}

class CustomersSnapshot {
  const CustomersSnapshot({
    required this.policy,
    required this.customers,
    required this.groups,
    required this.rewards,
    required this.interactions,
    required this.obligations,
    required this.totalLoyaltyPoints,
    required this.totalReceivablePaise,
  });

  final ModulePolicySnapshot policy;
  final List<Map<String, Object?>> customers;
  final List<Map<String, Object?>> groups;
  final List<Map<String, Object?>> rewards;
  final List<Map<String, Object?>> interactions;
  final List<Map<String, Object?>> obligations;
  final int totalLoyaltyPoints;
  final int totalReceivablePaise;
}

class CustomersService {
  CustomersService(this.database, {this.controller})
      : foundation = ModuleFoundation(
          database,
          moduleCode: 'customers',
          controller: controller,
        );

  final AppDatabase database;
  final ControllingEngine? controller;
  final ModuleFoundation foundation;

  Future<CustomersSnapshot> load() async {
    final policy = await foundation.loadPolicy();
    final db = await database.open();
    final customers = await db.query(
      'mst_parties',
      where: "tenant_uid=? AND party_type IN ('CUSTOMER','BOTH') AND deleted_at_ms IS NULL",
      whereArgs: [policy.tenantUid],
      orderBy: 'party_name ASC',
    );
    final groups = await db.query(
      'crm_groups',
      where: 'branch_id=? AND deleted_at_ms IS NULL',
      whereArgs: [policy.branchId],
      orderBy: 'name ASC',
    );
    final rewards = await db.query(
      'crm_reward_entries',
      where: 'branch_id=? AND deleted_at_ms IS NULL',
      whereArgs: [policy.branchId],
      orderBy: 'event_ms DESC',
      limit: 100,
    );
    final interactions = await db.query(
      'crm_interactions',
      where: 'branch_id=? AND deleted_at_ms IS NULL',
      whereArgs: [policy.branchId],
      orderBy: 'event_ms DESC',
      limit: 100,
    );
    final obligations = await db.query(
      'crd_obligations',
      where: "branch_id=? AND side='RECEIVABLE' AND deleted_at_ms IS NULL",
      whereArgs: [policy.branchId],
      orderBy: 'due_ms ASC',
      limit: 100,
    );
    final totalPoints = rewards.fold<int>(
      0,
      (sum, r) => sum + ModuleFoundation.number(r['points_delta']),
    );
    final totalDue = obligations.fold<int>(
      0,
      (sum, o) => sum + ModuleFoundation.number(o['principal_paise']),
    );
    return CustomersSnapshot(
      policy: policy,
      customers: customers,
      groups: groups,
      rewards: rewards,
      interactions: interactions,
      obligations: obligations,
      totalLoyaltyPoints: totalPoints,
      totalReceivablePaise: totalDue,
    );
  }

  Future<int> saveCustomer({
    int? partyId,
    required String name,
    String? phone,
    String? taxNumber,
    String? address,
    bool isActive = true,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw const FormatException('Customer name is required.');
    }
    final db = await database.open();
    final policy = await foundation.loadPolicy();
    String partyUid;
    if (partyId != null) {
      final rows = await db.query(
        'mst_parties',
        where: 'party_id=?',
        whereArgs: [partyId],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('Customer not found.');
      partyUid = '${rows.single['party_uid']}';
    } else {
      partyUid = await foundation.newUid(db, 'cust');
    }
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final row = <String, Object?>{
      'party_uid': partyUid,
      'tenant_uid': policy.tenantUid,
      'branch_id': policy.branchId,
      'party_type': 'CUSTOMER',
      'party_name': cleanName,
      'phone': (phone ?? '').trim().isEmpty ? null : phone!.trim(),
      'tax_number': (taxNumber ?? '').trim().isEmpty ? null : taxNumber!.trim(),
      'address_json': (address ?? '').trim().isEmpty ? null : address!.trim(),
      'is_active': isActive ? 1 : 0,
      'deleted_at_ms': null,
      'modified_at_ms': nowMs,
    };
    return foundation.commitEnvelope<int>(
      canonicalKey: partyId == null
          ? CustomersFunctionKeys.directoryCreate
          : CustomersFunctionKeys.directoryEdit,
      domain: 'customer',
      aggregateUid: partyUid,
      auditAction: partyId == null ? 'CREATE_CUSTOMER' : 'UPDATE_CUSTOMER',
      commandBody: {
        'action': isActive ? 'upsert' : 'archive',
        'fields': {
          'table': 'mst_parties',
          'uid_col': 'party_uid',
          'uid_val': partyUid,
          'customer_name': cleanName,
          'phone_e164': row['phone'],
          'address_line': row['address_json'],
          'gstin': row['tax_number'],
          'status': isActive ? 'active' : 'inactive',
          'row': row,
        },
      },
      writeLocal: (txn, p) async {
        if (partyId == null) {
          return txn.insert('mst_parties', row);
        }
        await txn.update('mst_parties', row, where: 'party_id=?', whereArgs: [partyId]);
        return partyId;
      },
    );
  }

  Future<void> saveGroup({required String groupName, String? groupType}) async {
    final clean = groupName.trim();
    if (clean.isEmpty) throw const FormatException('Group name is required.');
    final db = await database.open();
    final policy = await foundation.loadPolicy();
    final uid = await foundation.newUid(db, 'grp');
    final code = await foundation.nextCode(
      db,
      table: 'crm_groups',
      column: 'group_code',
      prefix: 'GRP',
      branchId: policy.branchId,
    );
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: CustomersFunctionKeys.groupsManage,
      domain: 'crm_group',
      aggregateUid: uid,
      auditAction: 'CREATE_CUSTOMER_GROUP',
      commandBody: {
        'action': 'upsert',
        'fields': {
          'table': 'crm_groups',
          'uid_col': 'record_uid',
          'uid_val': uid,
          'row': {
            'record_uid': uid,
            'group_code': code,
            'name': clean,
            'group_kind': (groupType ?? 'SEGMENT').toUpperCase(),
            'state': 'ACTIVE',
            'modified_at_ms': nowMs,
          },
        },
      },
      writeLocal: (txn, p) async {
        await txn.insert('crm_groups', {
          'branch_id': p.branchId,
          'record_uid': uid,
          'group_code': code,
          'name': clean,
          'group_kind': (groupType ?? 'SEGMENT').toUpperCase(),
          'state': 'ACTIVE',
          'record_version': 1,
          'modified_at_ms': nowMs,
        });
      },
    );
  }

  Future<void> postRewardPoints({
    required String partyUid,
    required int pointsDelta,
    required String reason,
  }) async {
    if (pointsDelta == 0) throw const FormatException('Points must be non-zero.');
    final db = await database.open();
    final uid = await foundation.newUid(db, 'rwd');
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final key = pointsDelta > 0
        ? CustomersFunctionKeys.loyaltyEarn
        : CustomersFunctionKeys.loyaltyRedeem;
    await foundation.commitEnvelope<void>(
      canonicalKey: key,
      domain: 'crm_engagement',
      aggregateUid: uid,
      auditAction: pointsDelta > 0 ? 'LOYALTY_EARN' : 'LOYALTY_REDEEM',
      commandBody: {
        'action': 'post',
        'fields': {
          'table': 'crm_reward_entries',
          'uid_col': 'record_uid',
          'uid_val': uid,
          'row': {
            'record_uid': uid,
            'party_uid': partyUid,
            'program_uid': 'DEFAULT',
            'source_uid': reason.trim().isEmpty ? 'MANUAL' : reason.trim(),
            'entry_kind': pointsDelta > 0 ? 'EARN' : 'REDEEM',
            'points_delta': pointsDelta,
            'event_ms': nowMs,
            'modified_at_ms': nowMs,
          },
        },
      },
      writeLocal: (txn, p) async {
        await txn.insert('crm_reward_entries', {
          'branch_id': p.branchId,
          'record_uid': uid,
          'party_uid': partyUid,
          'program_uid': 'DEFAULT',
          'source_uid': reason.trim().isEmpty ? 'MANUAL' : reason.trim(),
          'entry_kind': pointsDelta > 0 ? 'EARN' : 'REDEEM',
          'points_delta': pointsDelta,
          'event_ms': nowMs,
          'record_version': 1,
          'modified_at_ms': nowMs,
        });
      },
    );
  }

  Future<void> logInteraction({
    required String partyUid,
    required String kind,
    required String summary,
    int? rating,
  }) async {
    if (summary.trim().isEmpty) throw const FormatException('Summary is required.');
    final db = await database.open();
    final uid = await foundation.newUid(db, 'int');
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final isFeedback = kind.toUpperCase() == 'FEEDBACK';
    await foundation.commitEnvelope<void>(
      canonicalKey: isFeedback
          ? CustomersFunctionKeys.feedbackRecord
          : CustomersFunctionKeys.commLog,
      domain: 'crm_engagement',
      aggregateUid: uid,
      auditAction: isFeedback ? 'RECORD_FEEDBACK' : 'LOG_INTERACTION',
      commandBody: {
        'action': 'post',
        'fields': {
          'table': 'crm_interactions',
          'uid_col': 'record_uid',
          'uid_val': uid,
          'row': {
            'record_uid': uid,
            'party_uid': partyUid,
            'interaction_kind': isFeedback ? 'FEEDBACK' : 'NOTE',
            'channel': kind.toUpperCase(),
            'state': 'LOGGED',
            'note': summary.trim(),
            'score': rating,
            'event_ms': nowMs,
            'modified_at_ms': nowMs,
          },
        },
      },
      writeLocal: (txn, p) async {
        await txn.insert('crm_interactions', {
          'branch_id': p.branchId,
          'record_uid': uid,
          'party_uid': partyUid,
          'interaction_kind': isFeedback ? 'FEEDBACK' : 'NOTE',
          'channel': kind.toUpperCase(),
          'state': 'LOGGED',
          'actor_uid': '${p.actorUserId ?? ''}',
          'note': summary.trim(),
          'score': rating,
          'event_ms': nowMs,
          'record_version': 1,
          'modified_at_ms': nowMs,
        });
      },
    );
  }
}
