import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';

/// All 27 canonical `customers.*` function keys from the mapping doc.
abstract final class CustomersFunctionKeys {
  static const overviewLanding = 'customers.overview.overview_landing';
  static const customerCount = 'customers.overview.customer_count';
  static const newCustomerCount = 'customers.overview.new_customer_count';
  static const repeatCustomerRate = 'customers.overview.repeat_customer_rate';
  static const customerProfileView =
      'customers.customer_directory.customer_profile_view';
  static const nameAndPhoneSearch =
      'customers.customer_directory.name_and_phone_search';
  static const addCustomer = 'customers.customer_directory.add_customer';
  static const customerPreferences =
      'customers.customer_directory.customer_preferences';
  static const addressesAndPreferredAddress =
      'customers.customer_directory.addresses_and_preferred_address';
  static const taxIdentity = 'customers.customer_directory.tax_identity';
  static const reviewedProfileMerge =
      'customers.customer_directory.reviewed_profile_merge';
  static const createGroup = 'customers.customer_groups.create_group';
  static const assignGroup = 'customers.customer_groups.assign_group';
  static const retailAndWholesaleClassification =
      'customers.customer_groups.retail_and_wholesale_classification';
  static const loyaltyProgramRules =
      'customers.loyalty_rewards.loyalty_program_rules';
  static const earnPointsOnEligibleSale =
      'customers.loyalty_rewards.earn_points_on_eligible_sale';
  static const reversePointsForReturnOrVoid =
      'customers.loyalty_rewards.reverse_points_for_return_or_void';
  static const redeemPoints = 'customers.loyalty_rewards.redeem_points';
  static const customerSpecificOfferEligibility =
      'customers.loyalty_rewards.customer_specific_offer_eligibility';
  static const creditLinkedTab = 'customers.credit_dues.credit_linked_tab';
  static const recordCommunicationConsent =
      'customers.communication_engagement.record_communication_consent';
  static const greetingTemplateManagement =
      'customers.communication_engagement.greeting_template_management';
  static const manualWhatsappSharing =
      'customers.communication_engagement.manual_whatsapp_sharing';
  static const recordCustomerFeedback =
      'customers.feedback_insights.record_customer_feedback';
  static const createComplaint = 'customers.feedback_insights.create_complaint';
  static const customerVisitFrequency =
      'customers.feedback_insights.customer_visit_frequency';
  static const customerRetentionSummary =
      'customers.feedback_insights.customer_retention_summary';

  static const all = <String>[
    overviewLanding,
    customerCount,
    newCustomerCount,
    repeatCustomerRate,
    customerProfileView,
    nameAndPhoneSearch,
    addCustomer,
    customerPreferences,
    addressesAndPreferredAddress,
    taxIdentity,
    reviewedProfileMerge,
    createGroup,
    assignGroup,
    retailAndWholesaleClassification,
    loyaltyProgramRules,
    earnPointsOnEligibleSale,
    reversePointsForReturnOrVoid,
    redeemPoints,
    customerSpecificOfferEligibility,
    creditLinkedTab,
    recordCommunicationConsent,
    greetingTemplateManagement,
    manualWhatsappSharing,
    recordCustomerFeedback,
    createComplaint,
    customerVisitFrequency,
    customerRetentionSummary,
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
    required this.customerCount,
    required this.creditAvailable,
    required this.totalReceivablePaise,
  });

  final ModulePolicySnapshot policy;
  final List<Map<String, Object?>> customers;
  final List<Map<String, Object?>> groups;
  final List<Map<String, Object?>> rewards;
  final List<Map<String, Object?>> interactions;
  final List<Map<String, Object?>> obligations;
  final int totalLoyaltyPoints;
  final int customerCount;
  final bool creditAvailable;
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

  Future<CustomersSnapshot> load() => database.transaction((txn) async {
    final p = await foundation.loadPolicyInTransaction(txn);
    final credit = await ModuleFoundation(
      database,
      moduleCode: 'credit_dues',
    ).loadPolicyInTransaction(txn);
    final mayRead = p.canAny([
      CustomersFunctionKeys.customerProfileView,
      CustomersFunctionKeys.nameAndPhoneSearch,
    ]);
    final customers = mayRead
        ? await txn.rawQuery(
            'SELECT p.* FROM mst_parties p WHERE ${ModuleFoundation.partyScope('CUSTOMER')} '
            'ORDER BY p.party_name,p.party_uid',
            ModuleFoundation.partyScopeArgs(p),
          )
        : <Map<String, Object?>>[];
    // Search-only access must not materialize tax identity, addresses or notes.
    final safeCustomers = p.can(CustomersFunctionKeys.customerProfileView)
        ? customers
        : customers
              .map(
                (r) => <String, Object?>{
                  for (final k in [
                    'party_id',
                    'party_uid',
                    'party_name',
                    'phone',
                    'is_active',
                  ])
                    k: r[k],
                },
              )
              .toList();
    final count = p.can(CustomersFunctionKeys.customerCount)
        ? ModuleFoundation.number(
            (await txn.rawQuery(
              'SELECT COUNT(*) AS n FROM mst_parties p WHERE ${ModuleFoundation.partyScope('CUSTOMER')}',
              ModuleFoundation.partyScopeArgs(p),
            )).single['n'],
          )
        : 0;
    final groups = p.can(CustomersFunctionKeys.createGroup)
        ? await txn.query(
            'crm_groups',
            where: 'branch_id=? AND deleted_at_ms IS NULL',
            whereArgs: [p.branchId],
            orderBy: 'name,record_uid',
          )
        : <Map<String, Object?>>[];
    final rewards = p.can(CustomersFunctionKeys.loyaltyProgramRules)
        ? await txn.rawQuery(
            'SELECT r.* FROM crm_reward_entries r JOIN mst_parties p ON p.party_uid=r.party_uid '
            'WHERE r.branch_id=? AND r.deleted_at_ms IS NULL '
            'AND ${ModuleFoundation.partyScope('CUSTOMER')} ORDER BY r.event_ms DESC,r.record_uid LIMIT 100',
            [p.branchId, ...ModuleFoundation.partyScopeArgs(p)],
          )
        : <Map<String, Object?>>[];
    final points = p.can(CustomersFunctionKeys.loyaltyProgramRules)
        ? ModuleFoundation.number(
            (await txn.rawQuery(
              'SELECT COALESCE(SUM(r.points_delta),0) AS n FROM crm_reward_entries r '
              'JOIN mst_parties p ON p.party_uid=r.party_uid WHERE r.branch_id=? '
              'AND r.deleted_at_ms IS NULL AND ${ModuleFoundation.partyScope('CUSTOMER')}',
              [p.branchId, ...ModuleFoundation.partyScopeArgs(p)],
            )).single['n'],
          )
        : 0;
    final interactions = await txn.rawQuery(
      'SELECT c.* FROM crm_interactions c JOIN mst_parties p ON p.party_uid=c.party_uid '
      'WHERE c.branch_id=? AND c.deleted_at_ms IS NULL '
      'AND ${ModuleFoundation.partyScope('CUSTOMER')} AND '
      "((c.interaction_kind='FEEDBACK' AND ?=1) OR "
      "(c.interaction_kind='NOTE' AND ?=1) OR "
      "(c.interaction_kind='CONSENT' AND ?=1)) "
      'ORDER BY c.event_ms DESC,c.record_uid LIMIT 100',
      [
        p.branchId,
        ...ModuleFoundation.partyScopeArgs(p),
        p.can(CustomersFunctionKeys.recordCustomerFeedback) ? 1 : 0,
        p.can(CustomersFunctionKeys.manualWhatsappSharing) ? 1 : 0,
        p.can(CustomersFunctionKeys.recordCommunicationConsent) ? 1 : 0,
      ],
    );
    final creditAvailable =
        p.can(CustomersFunctionKeys.creditLinkedTab) &&
        credit.can('credit.accounts.customer_outstanding');
    final obligations = await ModuleFoundation.linkedOutstanding(
      txn,
      p,
      credit,
      consumerKey: CustomersFunctionKeys.creditLinkedTab,
      ownerKey: 'credit.accounts.customer_outstanding',
      side: 'RECEIVABLE',
    );
    return CustomersSnapshot(
      policy: p,
      customers: safeCustomers,
      customerCount: count,
      groups: groups,
      rewards: rewards,
      interactions: interactions,
      obligations: obligations,
      creditAvailable: creditAvailable,
      totalLoyaltyPoints: points,
      totalReceivablePaise: obligations.fold(
        0,
        (n, r) => n + ModuleFoundation.number(r['outstanding_paise']),
      ),
    );
  });

  Future<int> saveCustomer({
    int? partyId,
    String? newPartyUid,
    int? expectedRowVersion,
    required String name,
    String? phone,
    String? taxNumber,
    String? address,
    bool isActive = true,
  }) => foundation.saveBranchParty(
    side: 'CUSTOMER',
    canonicalKey: CustomersFunctionKeys.addCustomer,
    domain: 'customer',
    name: name,
    phone: phone,
    taxNumber: taxNumber,
    address: address,
    isActive: isActive,
    partyId: partyId,
    newPartyUid: newPartyUid,
    expectedRowVersion: expectedRowVersion,
    addressKey: CustomersFunctionKeys.addressesAndPreferredAddress,
    taxKey: CustomersFunctionKeys.taxIdentity,
  );

  Future<void> saveGroup({required String groupName, String? groupType}) async {
    final clean = groupName.trim();
    if (clean.isEmpty || clean.length > 100) {
      throw const FormatException('Group name must contain 1–100 characters.');
    }
    final type = (groupType ?? 'SEGMENT').trim().toUpperCase();
    if (!{'SEGMENT', 'VIP', 'RETAIL', 'WHOLESALE'}.contains(type)) {
      throw const FormatException('Unsupported customer group type.');
    }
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
      canonicalKey: CustomersFunctionKeys.createGroup,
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
            'group_kind': type,
            'state': 'ACTIVE',
            'modified_at_ms': nowMs,
          },
        },
      },
      writeLocal: (txn, p) async {
        if (p.branchId != policy.branchId ||
            p.actorUserId != policy.actorUserId) {
          throw StateError('Branch or actor changed. Reopen the group.');
        }
        final duplicate = await txn.query(
          'crm_groups',
          columns: ['record_uid'],
          where:
              'branch_id=? AND LOWER(TRIM(name))=? AND deleted_at_ms IS NULL',
          whereArgs: [p.branchId, clean.toLowerCase()],
          limit: 1,
        );
        if (duplicate.isNotEmpty) {
          throw StateError('A customer group already uses this name.');
        }
        await txn.insert('crm_groups', {
          'branch_id': p.branchId,
          'record_uid': uid,
          'group_code': code,
          'name': clean,
          'group_kind': type,
          'state': 'ACTIVE',
          'record_version': 1,
          'modified_at_ms': nowMs,
        });
      },
    );
  }

  /// An explicit manager correction, not a sale award or checkout redemption.
  Future<void> postRewardPoints({
    required String partyUid,
    required int pointsDelta,
    required String reason,
    String? requestUid,
  }) async {
    if (pointsDelta == 0 || pointsDelta.abs() > 1000000000) {
      throw const FormatException(
        'Enter non-zero points within the supported range.',
      );
    }
    if (reason.trim().isEmpty || reason.trim().length > 1000) {
      throw const FormatException(
        'A correction reason is required (up to 1000 characters).',
      );
    }
    final uid =
        requestUid ?? await foundation.newUid(await database.open(), 'rwd');
    if (uid.isEmpty || uid.length > 128) {
      throw const FormatException('Invalid correction UID.');
    }
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final row = <String, Object?>{
      'record_uid': uid,
      'party_uid': partyUid,
      'program_uid': 'DEFAULT',
      'source_uid': uid,
      'entry_kind': 'ADJUSTMENT',
      'points_delta': pointsDelta,
      'event_ms': now,
      'record_version': 1,
      'modified_at_ms': now,
    };
    await foundation.commitEnvelope<void>(
      canonicalKey: CustomersFunctionKeys.redeemPoints,
      domain: 'crm_engagement',
      aggregateUid: uid,
      auditAction: 'LOYALTY_MANAGER_CORRECTION',
      commandBody: {
        'action': 'post',
        'fields': {
          'table': 'crm_reward_entries',
          'uid_col': 'record_uid',
          'uid_val': uid,
          'row': row,
          'reason': reason.trim(),
        },
      },
      writeLocal: (txn, p) async {
        if (!p.isSupervisor) {
          throw StateError('Manager permission is required for corrections.');
        }
        await ModuleFoundation.requireParty(txn, p, partyUid, 'CUSTOMER');
        final existing = await txn.query(
          'crm_reward_entries',
          where: 'branch_id=? AND record_uid=?',
          whereArgs: [p.branchId, uid],
        );
        if (existing.isNotEmpty) {
          throw StateError(
            'This correction was already posted. Refresh the ledger.',
          );
        }
        // Existing expiring awards require owner-specific allocation rules.
        // Do not consume them with an unallocated manual debit.
        if (pointsDelta < 0) {
          final balance = (await txn.rawQuery(
            'SELECT COALESCE(SUM(points_delta),0) AS n, '
            'COUNT(CASE WHEN expires_ms IS NOT NULL THEN 1 END) AS expiring '
            'FROM crm_reward_entries WHERE branch_id=? AND party_uid=? '
            "AND program_uid='DEFAULT' AND deleted_at_ms IS NULL",
            [p.branchId, partyUid],
          )).single;
          if (ModuleFoundation.number(balance['expiring']) > 0 ||
              ModuleFoundation.number(balance['n']) + pointsDelta < 0) {
            throw StateError(
              'Insufficient unexpired points or allocation review required.',
            );
          }
        }
        await txn.insert('crm_reward_entries', {
          'branch_id': p.branchId,
          ...row,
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
    final channel = kind.trim().toUpperCase();
    if (!{
      'FEEDBACK',
      'NOTE',
      'WHATSAPP',
      'SMS',
      'PHONE',
      'IN_PERSON',
    }.contains(channel)) {
      throw const FormatException('Unsupported interaction type.');
    }
    if (summary.trim().isEmpty || summary.trim().length > 2000) {
      throw const FormatException('Summary must contain 1–2000 characters.');
    }
    final feedback = channel == 'FEEDBACK';
    if (rating != null && (!feedback || rating < 1 || rating > 5)) {
      throw const FormatException('Feedback rating must be between 1 and 5.');
    }
    final policy = await foundation.loadPolicy();
    final uid = await foundation.newUid(await database.open(), 'int');
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final row = <String, Object?>{
      'record_uid': uid,
      'actor_uid': '${policy.actorUserId}',
      'party_uid': partyUid,
      'interaction_kind': feedback ? 'FEEDBACK' : 'NOTE',
      'channel': channel,
      'state': 'LOGGED',
      'note': summary.trim(),
      'score': rating,
      'event_ms': now,
      'record_version': 1,
      'modified_at_ms': now,
    };
    await foundation.commitEnvelope<void>(
      canonicalKey: feedback
          ? CustomersFunctionKeys.recordCustomerFeedback
          : CustomersFunctionKeys.manualWhatsappSharing,
      domain: 'crm_engagement',
      aggregateUid: uid,
      auditAction: feedback ? 'RECORD_FEEDBACK' : 'LOG_INTERACTION',
      commandBody: {
        'action': 'post',
        'fields': {
          'table': 'crm_interactions',
          'uid_col': 'record_uid',
          'uid_val': uid,
          'row': row,
        },
      },
      writeLocal: (txn, p) async {
        if (p.actorUserId != policy.actorUserId) {
          throw StateError('Actor changed. Reopen the interaction.');
        }
        await ModuleFoundation.requireParty(txn, p, partyUid, 'CUSTOMER');
        await txn.insert('crm_interactions', {
          'branch_id': p.branchId,
          'actor_uid': '${p.actorUserId}',
          ...row,
        });
      },
    );
  }
}
