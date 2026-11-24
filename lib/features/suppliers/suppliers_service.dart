import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';

/// All 25 canonical `suppliers.*` function keys from the mapping doc.
abstract final class SuppliersFunctionKeys {
  static const overviewOpen = 'suppliers.overview.open';
  static const overviewKpis = 'suppliers.overview.kpis';
  static const overviewTopSuppliers = 'suppliers.overview.top_suppliers';
  static const overviewQuickActions = 'suppliers.overview.quick_actions';

  static const directoryList = 'suppliers.supplier_directory.list';
  static const directoryCreate = 'suppliers.supplier_directory.create';
  static const directoryEdit = 'suppliers.supplier_directory.edit';
  static const directoryContacts = 'suppliers.supplier_directory.contacts';
  static const directoryLifecycle = 'suppliers.supplier_directory.lifecycle';

  static const catalogList = 'suppliers.supplier_catalog.list';
  static const catalogManage = 'suppliers.supplier_catalog.manage';
  static const catalogPriceUpdate = 'suppliers.supplier_catalog.price_update';

  static const quotesCompare = 'suppliers.quotations_comparison.compare';
  static const quotesSelectBest = 'suppliers.quotations_comparison.select_best';
  static const quotesHistory = 'suppliers.quotations_comparison.history';

  static const coordOpenPos = 'suppliers.purchase_coordination.open_pos';
  static const coordCreatePo = 'suppliers.purchase_coordination.create_po';
  static const coordTrackDelivery = 'suppliers.purchase_coordination.track_delivery';

  static const creditLedger = 'suppliers.supplier_credit_ledger.ledger';
  static const creditTerms = 'suppliers.supplier_credit_ledger.terms';
  static const creditSettlement = 'suppliers.supplier_credit_ledger.settlement';

  static const perfSummary = 'suppliers.supplier_connect_performance.summary';
  static const perfLogNote = 'suppliers.supplier_connect_performance.log_note';
  static const perfRating = 'suppliers.supplier_connect_performance.rating';
  static const perfExport = 'suppliers.supplier_connect_performance.export';

  static const all = <String>[
    overviewOpen, overviewKpis, overviewTopSuppliers, overviewQuickActions,
    directoryList, directoryCreate, directoryEdit, directoryContacts, directoryLifecycle,
    catalogList, catalogManage, catalogPriceUpdate,
    quotesCompare, quotesSelectBest, quotesHistory,
    coordOpenPos, coordCreatePo, coordTrackDelivery,
    creditLedger, creditTerms, creditSettlement,
    perfSummary, perfLogNote, perfRating, perfExport,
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
  });

  final ModulePolicySnapshot policy;
  final List<Map<String, Object?>> suppliers;
  final List<Map<String, Object?>> catalogLines;
  final List<Map<String, Object?>> items;
  final List<Map<String, Object?>> payables;
  final int totalPayablePaise;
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

  Future<SuppliersSnapshot> load() async {
    final policy = await foundation.loadPolicy();
    final db = await database.open();
    final suppliers = await db.query(
      'mst_parties',
      where: "tenant_uid=? AND party_type IN ('SUPPLIER','BOTH') AND deleted_at_ms IS NULL",
      whereArgs: [policy.tenantUid],
      orderBy: 'party_name ASC',
    );
    final catalogLines = await db.rawQuery(
      'SELECT scl.*, p.party_name AS supplier_name, i.item_name '
      'FROM sup_catalog_lines scl '
      'LEFT JOIN mst_parties p ON p.party_uid=scl.supplier_uid '
      'LEFT JOIN mst_items i ON i.item_uid=scl.item_uid '
      'WHERE scl.branch_id=? AND scl.deleted_at_ms IS NULL '
      'ORDER BY scl.unit_price_paise ASC',
      [policy.branchId],
    );
    final items = await db.query(
      'mst_items',
      where: 'tenant_uid=? AND is_active=1 AND deleted_at_ms IS NULL',
      whereArgs: [policy.tenantUid],
      orderBy: 'item_name ASC',
    );
    final payables = await db.query(
      'crd_obligations',
      where: "branch_id=? AND direction='PAYABLE' AND deleted_at_ms IS NULL",
      whereArgs: [policy.branchId],
      orderBy: 'due_ms ASC',
    );
    final totalPayable = payables.fold<int>(
      0,
      (s, r) => s + ModuleFoundation.number(r['open_paise']),
    );
    return SuppliersSnapshot(
      policy: policy,
      suppliers: suppliers,
      catalogLines: catalogLines,
      items: items,
      payables: payables,
      totalPayablePaise: totalPayable,
    );
  }

  Future<int> saveSupplier({
    int? partyId,
    required String name,
    String? phone,
    String? taxNumber,
    String? address,
    bool isActive = true,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) throw const FormatException('Supplier name is required.');
    final db = await database.open();
    final policy = await foundation.loadPolicy();
    String partyUid;
    if (partyId != null) {
      final rows = await db.query('mst_parties', where: 'party_id=?', whereArgs: [partyId], limit: 1);
      if (rows.isEmpty) throw StateError('Supplier not found.');
      partyUid = '${rows.single['party_uid']}';
    } else {
      partyUid = await foundation.newUid(db, 'sup');
    }
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final row = <String, Object?>{
      'party_uid': partyUid,
      'tenant_uid': policy.tenantUid,
      'branch_id': policy.branchId,
      'party_type': 'SUPPLIER',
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
          ? SuppliersFunctionKeys.directoryCreate
          : SuppliersFunctionKeys.directoryEdit,
      domain: 'supplier',
      aggregateUid: partyUid,
      auditAction: partyId == null ? 'CREATE_SUPPLIER' : 'UPDATE_SUPPLIER',
      commandBody: {
        'action': isActive ? 'upsert' : 'archive',
        'fields': {
          'table': 'mst_parties',
          'uid_col': 'party_uid',
          'uid_val': partyUid,
          'row': row,
        },
      },
      writeLocal: (txn, p) async {
        if (partyId == null) return txn.insert('mst_parties', row);
        await txn.update('mst_parties', row, where: 'party_id=?', whereArgs: [partyId]);
        return partyId;
      },
    );
  }

  Future<void> saveCatalogOffer({
    required String supplierUid,
    required String itemUid,
    required int unitPricePaise,
    int minMilli = 1000,
    int leadDays = 2,
  }) async {
    if (unitPricePaise < 0) throw const FormatException('Price must be non-negative.');
    final db = await database.open();
    final uid = await foundation.newUid(db, 'off');
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final offerRef = 'OFR-${nowMs % 100000}';
    await foundation.commitEnvelope<void>(
      canonicalKey: SuppliersFunctionKeys.catalogManage,
      domain: 'supplier_catalog',
      aggregateUid: uid,
      auditAction: 'UPSERT_SUPPLIER_OFFER',
      commandBody: {
        'action': 'upsert',
        'fields': {
          'table': 'sup_catalog_lines',
          'uid_col': 'record_uid',
          'uid_val': uid,
          'row': {
            'record_uid': uid,
            'supplier_uid': supplierUid,
            'item_uid': itemUid,
            'offer_ref': offerRef,
            'pack_milli': 1000,
            'min_milli': minMilli,
            'unit_price_paise': unitPricePaise,
            'lead_days': leadDays,
            'state': 'ACTIVE',
            'modified_at_ms': nowMs,
          },
        },
      },
      writeLocal: (txn, p) async {
        await txn.insert('sup_catalog_lines', {
          'branch_id': p.branchId,
          'record_uid': uid,
          'supplier_uid': supplierUid,
          'item_uid': itemUid,
          'offer_ref': offerRef,
          'pack_milli': 1000,
          'min_milli': minMilli,
          'unit_price_paise': unitPricePaise,
          'lead_days': leadDays,
          'state': 'ACTIVE',
          'record_version': 1,
          'modified_at_ms': nowMs,
        });
      },
    );
  }
}
