import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';

/// All 25 canonical `suppliers.*` function keys from the mapping doc.
abstract final class SuppliersFunctionKeys {
  static const overviewOpen = 'suppliers.overview.open';
  static const supplierCount = 'suppliers.overview.supplier_count';
  static const supplierStatusSummary =
      'suppliers.overview.supplier_status_summary';
  static const deliveryAttention = 'suppliers.overview.delivery_attention';
  static const performanceSnapshot = 'suppliers.overview.performance_snapshot';
  static const searchSupplier = 'suppliers.supplier_directory.search_supplier';
  static const createSupplier = 'suppliers.supplier_directory.create_supplier';
  static const relationshipTerms =
      'suppliers.supplier_directory.relationship_terms';
  static const branchEligibility =
      'suppliers.supplier_directory.branch_eligibility';
  static const linkProduct = 'suppliers.supplier_catalog.link_product';
  static const minimumOrderQuantity =
      'suppliers.supplier_catalog.minimum_order_quantity';
  static const supplierPrice = 'suppliers.supplier_catalog.supplier_price';
  static const inboundCatalogReview =
      'suppliers.supplier_catalog.inbound_catalog_review';
  static const prepareRfq = 'suppliers.quotations_comparison.prepare_rfq';
  static const priceComparison =
      'suppliers.quotations_comparison.price_comparison';
  static const estimatedLandedCost =
      'suppliers.quotations_comparison.estimated_landed_cost';
  static const selectOffer = 'suppliers.quotations_comparison.select_offer';
  static const requestConfirmation =
      'suppliers.purchase_coordination.request_confirmation';
  static const recordAcknowledgement =
      'suppliers.purchase_coordination.record_acknowledgement';
  static const deliveryCommitment =
      'suppliers.purchase_coordination.delivery_commitment';
  static const dispatchReference =
      'suppliers.purchase_coordination.dispatch_reference';
  static const creditLedgerOpen = 'suppliers.supplier_credit_ledger.open';
  static const qualityScore =
      'suppliers.supplier_connect_performance.quality_score';
  static const connectionRequest =
      'suppliers.supplier_connect_performance.connection_request';
  static const shipmentProposal =
      'suppliers.supplier_connect_performance.shipment_proposal';

  static const all = <String>[
    overviewOpen,
    supplierCount,
    supplierStatusSummary,
    deliveryAttention,
    performanceSnapshot,
    searchSupplier,
    createSupplier,
    relationshipTerms,
    branchEligibility,
    linkProduct,
    minimumOrderQuantity,
    supplierPrice,
    inboundCatalogReview,
    prepareRfq,
    priceComparison,
    estimatedLandedCost,
    selectOffer,
    requestConfirmation,
    recordAcknowledgement,
    deliveryCommitment,
    dispatchReference,
    creditLedgerOpen,
    qualityScore,
    connectionRequest,
    shipmentProposal,
  ];
}

class SuppliersSnapshot {
  const SuppliersSnapshot({
    required this.policy,
    required this.suppliers,
    required this.catalogLines,
    required this.items,
    required this.payables,
    required this.totalPayablePaise,
    required this.supplierCount,
    required this.creditAvailable,
  });

  final ModulePolicySnapshot policy;
  final List<Map<String, Object?>> suppliers;
  final List<Map<String, Object?>> catalogLines;
  final List<Map<String, Object?>> items;
  final List<Map<String, Object?>> payables;
  final int totalPayablePaise;
  final int supplierCount;
  final bool creditAvailable;
}

class SuppliersService {
  SuppliersService(this.database, {this.controller})
    : foundation = ModuleFoundation(
        database,
        moduleCode: 'suppliers',
        controller: controller,
      );

  final AppDatabase database;
  final ControllingEngine? controller;
  final ModuleFoundation foundation;

  Future<SuppliersSnapshot> load() => database.transaction((txn) async {
    final p = await foundation.loadPolicyInTransaction(txn);
    final credit = await ModuleFoundation(
      database,
      moduleCode: 'credit_dues',
    ).loadPolicyInTransaction(txn);
    final suppliers = p.can(SuppliersFunctionKeys.searchSupplier)
        ? await txn.rawQuery(
            'SELECT p.* FROM mst_parties p WHERE ${ModuleFoundation.partyScope('SUPPLIER')} '
            'ORDER BY p.party_name,p.party_uid',
            ModuleFoundation.partyScopeArgs(p),
          )
        : <Map<String, Object?>>[];
    final count = p.can(SuppliersFunctionKeys.supplierCount)
        ? ModuleFoundation.number(
            (await txn.rawQuery(
              'SELECT COUNT(*) AS n FROM mst_parties p '
              'WHERE ${ModuleFoundation.partyScope('SUPPLIER')}',
              ModuleFoundation.partyScopeArgs(p),
            )).single['n'],
          )
        : 0;
    final mayReadCatalog = p.canAny([
      SuppliersFunctionKeys.linkProduct,
      SuppliersFunctionKeys.priceComparison,
    ]);
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final catalogLines = mayReadCatalog
        ? await txn.rawQuery(
            'SELECT scl.*,p.party_name AS supplier_name,i.item_name '
            'FROM sup_catalog_lines scl JOIN mst_parties p ON p.party_uid=scl.party_uid '
            'JOIN mst_items i ON i.item_uid=scl.item_uid '
            'JOIN mst_branch_items bi ON bi.item_id=i.item_id AND bi.branch_id=scl.branch_id '
            'WHERE scl.branch_id=? AND scl.deleted_at_ms IS NULL '
            "AND scl.state='ACTIVE' AND scl.valid_from_ms<=? "
            'AND (scl.valid_to_ms IS NULL OR scl.valid_to_ms>?) '
            'AND ${ModuleFoundation.partyScope('SUPPLIER')} AND p.is_active=1 '
            'AND i.tenant_uid=? AND i.is_active=1 AND i.deleted_at_ms IS NULL '
            'AND bi.is_available=1 AND bi.deleted_at_ms IS NULL '
            'ORDER BY i.item_uid,scl.unit_price_paise,scl.record_uid',
            [
              p.branchId,
              now,
              now,
              ...ModuleFoundation.partyScopeArgs(p),
              p.tenantUid,
            ],
          )
        : <Map<String, Object?>>[];
    final safeCatalog =
        p.canAny([
          SuppliersFunctionKeys.supplierPrice,
          SuppliersFunctionKeys.priceComparison,
        ])
        ? catalogLines
        : catalogLines
              .map(
                (r) => Map<String, Object?>.from(r)
                  ..remove('unit_price_paise')
                  ..remove('freight_paise')
                  ..remove('tax_paise'),
              )
              .toList();
    final items = p.can(SuppliersFunctionKeys.linkProduct)
        ? await txn.rawQuery(
            'SELECT i.item_uid,i.item_name FROM mst_items i JOIN mst_branch_items bi USING(item_id) '
            'WHERE i.tenant_uid=? AND bi.branch_id=? AND i.is_active=1 '
            'AND i.deleted_at_ms IS NULL AND bi.is_available=1 AND bi.deleted_at_ms IS NULL '
            'ORDER BY i.item_name,i.item_uid',
            [p.tenantUid, p.branchId],
          )
        : <Map<String, Object?>>[];
    final creditAvailable =
        p.can(SuppliersFunctionKeys.creditLedgerOpen) &&
        credit.can('credit.supplier_dues.supplier_outstanding');
    final payables = await ModuleFoundation.linkedOutstanding(
      txn,
      p,
      credit,
      consumerKey: SuppliersFunctionKeys.creditLedgerOpen,
      ownerKey: 'credit.supplier_dues.supplier_outstanding',
      side: 'PAYABLE',
    );
    return SuppliersSnapshot(
      policy: p,
      suppliers: suppliers,
      supplierCount: count,
      catalogLines: safeCatalog,
      items: items,
      payables: payables,
      creditAvailable: creditAvailable,
      totalPayablePaise: payables.fold(
        0,
        (n, r) => n + ModuleFoundation.number(r['outstanding_paise']),
      ),
    );
  });

  Future<int> saveSupplier({
    int? partyId,
    String? newPartyUid,
    int? expectedRowVersion,
    required String name,
    String? phone,
    String? taxNumber,
    String? address,
    bool isActive = true,
  }) => foundation.saveBranchParty(
    side: 'SUPPLIER',
    canonicalKey: SuppliersFunctionKeys.createSupplier,
    domain: 'supplier',
    name: name,
    phone: phone,
    taxNumber: taxNumber,
    address: address,
    isActive: isActive,
    partyId: partyId,
    newPartyUid: newPartyUid,
    expectedRowVersion: expectedRowVersion,
  );

  Future<void> saveCatalogOffer({
    required String supplierUid,
    required String itemUid,
    required int unitPricePaise,
    int minMilli = 1000,
    int leadDays = 2,
    int packMilli = 1000,
    int? validFromMs,
    int? validToMs,
  }) async {
    if (unitPricePaise < 0 ||
        unitPricePaise > 9007199254740991 ||
        minMilli <= 0 ||
        packMilli <= 0 ||
        minMilli % packMilli != 0 ||
        leadDays < 0 ||
        leadDays > 3650) {
      throw const FormatException(
        'Check price, positive whole-pack MOQ and lead days (0–3650).',
      );
    }
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final from = validFromMs ?? now;
    if (from < 0 || (validToMs != null && validToMs <= from)) {
      throw const FormatException(
        'Offer expiry must follow its effective date.',
      );
    }
    final uid = await foundation.newUid(await database.open(), 'off');
    final row = <String, Object?>{
      'record_uid': uid,
      'party_uid': supplierUid,
      'item_uid': itemUid,
      'offer_ref': uid,
      'pack_milli': packMilli,
      'min_milli': minMilli,
      'unit_price_paise': unitPricePaise,
      'lead_days': leadDays,
      'valid_from_ms': from,
      'valid_to_ms': validToMs,
      'state': 'ACTIVE',
      'record_version': 1,
      'modified_at_ms': now,
    };
    await foundation.commitEnvelope<void>(
      canonicalKey: SuppliersFunctionKeys.linkProduct,
      domain: 'supplier_catalog',
      aggregateUid: uid,
      auditAction: 'CREATE_SUPPLIER_OFFER',
      commandBody: {
        'action': 'upsert',
        'fields': {
          'table': 'sup_catalog_lines',
          'uid_col': 'record_uid',
          'uid_val': uid,
          'row': row,
        },
      },
      writeLocal: (txn, p) async {
        if (controller != null &&
            !{
              SuppliersFunctionKeys.supplierPrice,
              SuppliersFunctionKeys.minimumOrderQuantity,
            }.every(p.writeLeaseFunctions.contains)) {
          throw StateError(
            'The signed write lease must allow price and MOQ changes.',
          );
        }
        // Linking a product alone cannot authorize its price or MOQ editors.
        if (!p.can(SuppliersFunctionKeys.supplierPrice) ||
            !p.can(SuppliersFunctionKeys.minimumOrderQuantity) ||
            !p.can(SuppliersFunctionKeys.branchEligibility)) {
          throw StateError(
            'Price, MOQ and branch eligibility permissions are required.',
          );
        }
        await ModuleFoundation.requireParty(txn, p, supplierUid, 'SUPPLIER');
        final item = await txn.rawQuery(
          'SELECT i.item_uid FROM mst_items i JOIN mst_branch_items bi USING(item_id) '
          'WHERE i.item_uid=? AND i.tenant_uid=? AND bi.branch_id=? '
          'AND i.is_active=1 AND i.deleted_at_ms IS NULL '
          'AND bi.is_available=1 AND bi.deleted_at_ms IS NULL',
          [itemUid, p.tenantUid, p.branchId],
        );
        if (item.length != 1) {
          throw StateError('Product is not assigned to this branch.');
        }
        await txn.insert('sup_catalog_lines', {
          'branch_id': p.branchId,
          ...row,
        });
      },
    );
  }
}
