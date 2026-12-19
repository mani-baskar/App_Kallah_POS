part of '../business_transaction_engine.dart';

/// Validated Business Sync v2 inbound/snapshot adapters for all 8 Inventory & Stock
/// aggregate domains (`inv_unit`, `inv_category`, `inv_product`, `inv_branch_item`,
/// `inv_stock_movement`, `inv_unit_conversion`, `inv_stock_reservation`, `inv_stock_cost`).
abstract final class InventoryDomainAdapter {
  static int _asInt(Object? v, [int fallback = 0]) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v.trim()) ?? fallback;
    return fallback;
  }

  static Future<int?> _resolveUnitId(
    Transaction txn, {
    String? unitUid,
    String? unitCode,
  }) async {
    if (unitUid != null && unitUid.isNotEmpty) {
      final byUid = await txn.query(
        'mst_units',
        columns: ['unit_id'],
        where: 'unit_uid=?',
        whereArgs: [unitUid],
        limit: 1,
      );
      if (byUid.isNotEmpty) return byUid.single['unit_id'] as int;
    }
    if (unitCode != null && unitCode.isNotEmpty) {
      final byCode = await txn.query(
        'mst_units',
        columns: ['unit_id'],
        where: 'unit_code=?',
        whereArgs: [unitCode],
        limit: 1,
      );
      if (byCode.isNotEmpty) return byCode.single['unit_id'] as int;
    }
    return null;
  }

  static Future<String?> _resolveLocalUnitUid(
    Transaction txn, {
    String? unitUid,
    String? unitCode,
  }) async {
    if (unitUid != null && unitUid.isNotEmpty) {
      final byUid = await txn.query(
        'mst_units',
        columns: ['unit_uid'],
        where: 'unit_uid=?',
        whereArgs: [unitUid],
        limit: 1,
      );
      if (byUid.isNotEmpty) return byUid.single['unit_uid'] as String;
    }
    if (unitCode != null && unitCode.isNotEmpty) {
      final byCode = await txn.query(
        'mst_units',
        columns: ['unit_uid'],
        where: 'unit_code=?',
        whereArgs: [unitCode],
        limit: 1,
      );
      if (byCode.isNotEmpty) return byCode.single['unit_uid'] as String;
    }
    return null;
  }

  static Future<int?> _resolveCategoryId(
    Transaction txn, {
    required String tenantUid,
    String? categoryUid,
    String? categoryCode,
  }) async {
    if (categoryUid != null && categoryUid.isNotEmpty) {
      final byUid = await txn.query(
        'mst_categories',
        columns: ['category_id'],
        where: 'category_uid=? AND tenant_uid=?',
        whereArgs: [categoryUid, tenantUid],
        limit: 1,
      );
      if (byUid.isNotEmpty) return byUid.single['category_id'] as int;
    }
    if (categoryCode != null && categoryCode.isNotEmpty) {
      final byCode = await txn.query(
        'mst_categories',
        columns: ['category_id'],
        where: 'tenant_uid=? AND category_code=?',
        whereArgs: [tenantUid, categoryCode],
        limit: 1,
      );
      if (byCode.isNotEmpty) return byCode.single['category_id'] as int;
    }
    return null;
  }

  static Future<Map<String, Object?>?> _resolveLocalItem(
    Transaction txn, {
    required String tenantUid,
    String? itemUid,
    String? itemCode,
  }) async {
    if (itemUid != null && itemUid.isNotEmpty) {
      final byUid = await txn.query(
        'mst_items',
        columns: ['item_id', 'item_uid'],
        where: 'item_uid=? AND tenant_uid=?',
        whereArgs: [itemUid, tenantUid],
        limit: 1,
      );
      if (byUid.isNotEmpty) return byUid.single;
    }
    if (itemCode != null && itemCode.isNotEmpty) {
      final byCode = await txn.query(
        'mst_items',
        columns: ['item_id', 'item_uid'],
        where: 'tenant_uid=? AND item_code=?',
        whereArgs: [tenantUid, itemCode],
        limit: 1,
      );
      if (byCode.isNotEmpty) return byCode.single;
    }
    return null;
  }

  static Future<void> applyAggregate(
    Transaction txn, {
    required String kind,
    required int branch,
    required String tenantUid,
    required String aggregateUid,
    required Map<String, Object?> aggregate,
  }) async {
    switch (kind) {
      case 'inv_unit':
        await _upsertUnit(txn, unitUid: aggregateUid, aggregate: aggregate);
      case 'inv_category':
        await _upsertCategory(
          txn,
          tenantUid: tenantUid,
          categoryUid: aggregateUid,
          aggregate: aggregate,
        );
      case 'inv_product':
        await _upsertProduct(
          txn,
          tenantUid: tenantUid,
          itemUid: aggregateUid,
          aggregate: aggregate,
        );
      case 'inv_branch_item':
        await _upsertBranchItem(
          txn,
          branch: branch,
          tenantUid: tenantUid,
          branchItemUid: aggregateUid,
          aggregate: aggregate,
        );
      case 'inv_stock_movement':
        await _insertStockMovement(
          txn,
          branch: branch,
          tenantUid: tenantUid,
          movementUid: aggregateUid,
          aggregate: aggregate,
        );
      case 'inv_unit_conversion':
        await _upsertUnitConversion(
          txn,
          branch: branch,
          tenantUid: tenantUid,
          recordUid: aggregateUid,
          aggregate: aggregate,
        );
      case 'inv_stock_reservation':
        await _upsertStockReservation(
          txn,
          branch: branch,
          tenantUid: tenantUid,
          recordUid: aggregateUid,
          aggregate: aggregate,
        );
      case 'inv_stock_cost':
        await _insertStockCost(
          txn,
          branch: branch,
          tenantUid: tenantUid,
          recordUid: aggregateUid,
          aggregate: aggregate,
        );
      default:
        throw FormatException('Unsupported inventory aggregate kind: $kind');
    }
  }

  static Future<void> applyUnit(
    Transaction txn,
    int branch,
    ReplicaChange change,
  ) => _upsertUnit(
    txn,
    unitUid: change.aggregateUid,
    aggregate: change.aggregate,
  );

  static Future<void> applyCategory(
    Transaction txn,
    int branch,
    ReplicaChange change,
  ) => _upsertCategory(
    txn,
    tenantUid: change.tenantUid,
    categoryUid: change.aggregateUid,
    aggregate: change.aggregate,
  );

  static Future<void> applyProduct(
    Transaction txn,
    int branch,
    ReplicaChange change,
  ) => _upsertProduct(
    txn,
    tenantUid: change.tenantUid,
    itemUid: change.aggregateUid,
    aggregate: change.aggregate,
  );

  static Future<void> applyBranchItem(
    Transaction txn,
    int branch,
    ReplicaChange change,
  ) => _upsertBranchItem(
    txn,
    branch: branch,
    tenantUid: change.tenantUid,
    branchItemUid: change.aggregateUid,
    aggregate: change.aggregate,
  );

  static Future<void> applyStockMovement(
    Transaction txn,
    int branch,
    ReplicaChange change,
  ) => _insertStockMovement(
    txn,
    branch: branch,
    tenantUid: change.tenantUid,
    movementUid: change.aggregateUid,
    aggregate: change.aggregate,
  );

  static Future<void> applyUnitConversion(
    Transaction txn,
    int branch,
    ReplicaChange change,
  ) => _upsertUnitConversion(
    txn,
    branch: branch,
    tenantUid: change.tenantUid,
    recordUid: change.aggregateUid,
    aggregate: change.aggregate,
  );

  static Future<void> applyStockReservation(
    Transaction txn,
    int branch,
    ReplicaChange change,
  ) => _upsertStockReservation(
    txn,
    branch: branch,
    tenantUid: change.tenantUid,
    recordUid: change.aggregateUid,
    aggregate: change.aggregate,
  );

  static Future<void> applyStockCost(
    Transaction txn,
    int branch,
    ReplicaChange change,
  ) => _insertStockCost(
    txn,
    branch: branch,
    tenantUid: change.tenantUid,
    recordUid: change.aggregateUid,
    aggregate: change.aggregate,
  );

  static Future<void> _upsertUnit(
    Transaction txn, {
    required String unitUid,
    required Map<String, Object?> aggregate,
  }) async {
    final code = aggregate['unit_code']?.toString().trim() ?? '';
    final name = aggregate['unit_name']?.toString().trim() ?? '';
    final precision = _asInt(aggregate['decimal_precision'], 3).clamp(0, 3);
    final deleted = aggregate['deleted'] == true;
    final isActive = deleted
        ? 0
        : (_asInt(aggregate['is_active'], 1) == 0 ? 0 : 1);
    if (code.isEmpty || name.isEmpty) {
      throw const FormatException('Invalid inv_unit aggregate');
    }
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final existing = await txn.query(
      'mst_units',
      columns: ['unit_id'],
      where: 'unit_uid=? OR unit_code=?',
      whereArgs: [unitUid, code],
      limit: 1,
    );
    final values = <String, Object?>{
      'unit_code': code,
      'unit_name': name,
      'decimal_precision': precision,
      'is_active': isActive,
      'deleted_at_ms': deleted ? nowMs : null,
      'sync_status': 'SYNCED',
    };
    if (existing.isEmpty) {
      await txn.insert('mst_units', {'unit_uid': unitUid, ...values});
    } else {
      await txn.update(
        'mst_units',
        values,
        where: 'unit_id=?',
        whereArgs: [existing.single['unit_id']],
      );
    }
  }

  static Future<void> _upsertCategory(
    Transaction txn, {
    required String tenantUid,
    required String categoryUid,
    required Map<String, Object?> aggregate,
  }) async {
    final code = aggregate['category_code']?.toString().trim() ?? '';
    final name = aggregate['name']?.toString().trim() ?? '';
    final sortOrder = _asInt(aggregate['sort_order'], 0);
    final deleted = aggregate['deleted'] == true;
    final isActive = deleted
        ? 0
        : (_asInt(aggregate['is_active'], 1) == 0 ? 0 : 1);
    if (code.isEmpty || name.isEmpty) {
      throw const FormatException('Invalid inv_category aggregate');
    }
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final existing = await txn.query(
      'mst_categories',
      columns: ['category_id'],
      where: 'category_uid=? OR (tenant_uid=? AND category_code=?)',
      whereArgs: [categoryUid, tenantUid, code],
      limit: 1,
    );
    final selfId = existing.isEmpty
        ? null
        : existing.single['category_id'] as int;
    int? parentId = await _resolveCategoryId(
      txn,
      tenantUid: tenantUid,
      categoryUid: aggregate['parent_category_uid']?.toString().trim(),
      categoryCode: aggregate['parent_category_code']?.toString().trim(),
    );
    if (selfId != null && parentId == selfId) {
      parentId = null;
    }
    final values = <String, Object?>{
      'tenant_uid': tenantUid,
      'category_code': code,
      'name': name,
      'parent_category_id': parentId,
      'sort_order': sortOrder < 0 ? 0 : sortOrder,
      'is_active': isActive,
      'deleted_at_ms': deleted ? nowMs : null,
      'sync_status': 'SYNCED',
    };
    if (existing.isEmpty) {
      await txn.insert('mst_categories', {
        'category_uid': categoryUid,
        ...values,
      });
    } else {
      await txn.update(
        'mst_categories',
        values,
        where: 'category_id=?',
        whereArgs: [selfId],
      );
    }
  }

  static Future<void> _upsertProduct(
    Transaction txn, {
    required String tenantUid,
    required String itemUid,
    required Map<String, Object?> aggregate,
  }) async {
    final code = aggregate['item_code']?.toString().trim() ?? '';
    final name = aggregate['item_name']?.toString().trim() ?? '';
    final rawType = (aggregate['item_type']?.toString().trim() ?? 'PRODUCT')
        .toUpperCase();
    final itemType = rawType == 'SERVICE' ? 'SERVICE' : 'PRODUCT';
    final deleted = aggregate['deleted'] == true;
    final isActive = deleted
        ? 0
        : (_asInt(aggregate['is_active'], 1) == 0 ? 0 : 1);
    if (code.isEmpty || name.isEmpty) {
      throw const FormatException('Invalid inv_product aggregate');
    }
    final unitId = await _resolveUnitId(
      txn,
      unitUid: aggregate['unit_uid']?.toString().trim(),
      unitCode: aggregate['unit_code']?.toString().trim(),
    );
    if (unitId == null) {
      throw const ReplicaHold('missing_unit_parent');
    }
    final catCode = aggregate['category_code']?.toString().trim();
    final catUid = aggregate['category_uid']?.toString().trim();
    final categoryId =
        (catCode == 'UNCATEGORIZED' && (catUid == null || catUid.isEmpty))
        ? null
        : await _resolveCategoryId(
            txn,
            tenantUid: tenantUid,
            categoryUid: catUid,
            categoryCode: catCode,
          );
    final barcodeRaw = aggregate['barcode']?.toString().trim();
    final descriptionRaw = aggregate['description']?.toString().trim();
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final existing = await txn.query(
      'mst_items',
      columns: ['item_id'],
      where: 'item_uid=? OR (tenant_uid=? AND item_code=?)',
      whereArgs: [itemUid, tenantUid, code],
      limit: 1,
    );
    final values = <String, Object?>{
      'tenant_uid': tenantUid,
      'item_code': code,
      'item_type': itemType,
      'item_name': name,
      'category_id': categoryId,
      'unit_id': unitId,
      'barcode': (barcodeRaw == null || barcodeRaw.isEmpty) ? null : barcodeRaw,
      'description': (descriptionRaw == null || descriptionRaw.isEmpty)
          ? null
          : descriptionRaw,
      'is_active': isActive,
      'deleted_at_ms': deleted ? nowMs : null,
      'sync_status': 'SYNCED',
    };
    if (existing.isEmpty) {
      await txn.insert('mst_items', {'item_uid': itemUid, ...values});
    } else {
      await txn.update(
        'mst_items',
        values,
        where: 'item_id=?',
        whereArgs: [existing.single['item_id']],
      );
    }
  }

  static Future<void> _upsertBranchItem(
    Transaction txn, {
    required int branch,
    required String tenantUid,
    required String branchItemUid,
    required Map<String, Object?> aggregate,
  }) async {
    final item = await _resolveLocalItem(
      txn,
      tenantUid: tenantUid,
      itemUid: aggregate['item_uid']?.toString().trim(),
      itemCode: aggregate['item_code']?.toString().trim(),
    );
    if (item == null) {
      throw const ReplicaHold('missing_product_parent');
    }
    final itemId = item['item_id'] as int;
    final sell = _asInt(aggregate['selling_price_paise'], 0);
    final cost = _asInt(aggregate['cost_price_paise'], 0);
    final reorder = _asInt(aggregate['reorder_level_milli'], 0);
    final deleted = aggregate['deleted'] == true;
    final isAvail = deleted
        ? 0
        : (_asInt(aggregate['is_available'], 1) == 0 ? 0 : 1);
    if (sell < 0 || cost < 0 || reorder < 0) {
      throw const FormatException('Invalid inv_branch_item amounts');
    }
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final existing = await txn.query(
      'mst_branch_items',
      columns: ['branch_item_id'],
      where: 'branch_item_uid=? OR (branch_id=? AND item_id=?)',
      whereArgs: [branchItemUid, branch, itemId],
      limit: 1,
    );
    final values = <String, Object?>{
      'branch_id': branch,
      'item_id': itemId,
      'selling_price_paise': sell,
      'cost_price_paise': cost,
      'reorder_level_milli': reorder,
      'is_available': isAvail,
      'deleted_at_ms': deleted ? nowMs : null,
      'sync_status': 'SYNCED',
    };
    if (existing.isEmpty) {
      await txn.insert('mst_branch_items', {
        'branch_item_uid': branchItemUid,
        ...values,
      });
    } else {
      await txn.update(
        'mst_branch_items',
        values,
        where: 'branch_item_id=?',
        whereArgs: [existing.single['branch_item_id']],
      );
    }
  }

  static Future<void> _insertStockMovement(
    Transaction txn, {
    required int branch,
    required String tenantUid,
    required String movementUid,
    required Map<String, Object?> aggregate,
  }) async {
    final existing = await txn.query(
      'inv_stock_movements',
      columns: ['movement_id'],
      where: 'movement_uid=?',
      whereArgs: [movementUid],
      limit: 1,
    );
    if (existing.isNotEmpty) return; // Ledger rows are immutable & idempotent.

    final item = await _resolveLocalItem(
      txn,
      tenantUid: tenantUid,
      itemUid: aggregate['item_uid']?.toString().trim(),
      itemCode: aggregate['item_code']?.toString().trim(),
    );
    if (item == null) {
      throw const ReplicaHold('missing_product_parent');
    }
    final itemId = item['item_id'] as int;
    final bi = await txn.query(
      'mst_branch_items',
      columns: ['branch_item_id'],
      where: 'branch_id=? AND item_id=?',
      whereArgs: [branch, itemId],
      limit: 1,
    );
    if (bi.isEmpty) {
      throw const ReplicaHold('missing_branch_item_parent');
    }
    final delta = _asInt(aggregate['qty_delta_milli'], 0);
    if (delta == 0) {
      throw const FormatException('Invalid inv_stock_movement zero delta');
    }
    final rawReason = (aggregate['reason']?.toString().trim() ?? 'ADJUSTMENT')
        .toUpperCase();
    final sourceLineUid = aggregate['source_line_uid']?.toString().trim();
    var localReason = rawReason;
    int? saleLineId;
    int? purchaseLineId;
    int? returnLineId;
    var notes = aggregate['notes']?.toString().trim();

    if (rawReason == 'SALE' &&
        sourceLineUid != null &&
        sourceLineUid.isNotEmpty) {
      final rows = await txn.query(
        'pos_sale_lines',
        columns: ['sale_line_id'],
        where: 'sale_line_uid=?',
        whereArgs: [sourceLineUid],
        limit: 1,
      );
      if (rows.isNotEmpty) saleLineId = rows.single['sale_line_id'] as int;
    } else if (rawReason == 'PURCHASE' &&
        sourceLineUid != null &&
        sourceLineUid.isNotEmpty) {
      final rows = await txn.query(
        'pos_purchase_lines',
        columns: ['purchase_line_id'],
        where: 'purchase_line_uid=?',
        whereArgs: [sourceLineUid],
        limit: 1,
      );
      if (rows.isNotEmpty)
        purchaseLineId = rows.single['purchase_line_id'] as int;
    } else if ((rawReason == 'SALE_RETURN' || rawReason == 'PURCHASE_RETURN') &&
        sourceLineUid != null &&
        sourceLineUid.isNotEmpty) {
      final rows = await txn.query(
        'pos_return_lines',
        columns: ['return_line_id'],
        where: 'return_line_uid=?',
        whereArgs: [sourceLineUid],
        limit: 1,
      );
      if (rows.isNotEmpty) returnLineId = rows.single['return_line_id'] as int;
    }

    // Preserve SQLite inv_stock_movements CHECK constraint cleanly when
    // transfer or remote source document lines are not yet present locally.
    final needsAdjustmentFallback =
        (rawReason == 'SALE' && saleLineId == null) ||
        (rawReason == 'PURCHASE' && purchaseLineId == null) ||
        ((rawReason == 'SALE_RETURN' || rawReason == 'PURCHASE_RETURN') &&
            returnLineId == null) ||
        (rawReason == 'OPENING' && delta <= 0) ||
        !const {
          'SALE',
          'PURCHASE',
          'SALE_RETURN',
          'PURCHASE_RETURN',
          'ADJUSTMENT',
          'OPENING',
        }.contains(rawReason);

    if (needsAdjustmentFallback) {
      localReason = 'ADJUSTMENT';
      final tag = '[$rawReason]';
      if (notes == null || notes.isEmpty) {
        notes = tag;
      } else if (!notes.startsWith(tag)) {
        notes = '$tag $notes';
      }
    }

    final movedAt = _asInt(
      aggregate['movement_at_ms'],
      DateTime.now().toUtc().millisecondsSinceEpoch,
    );
    await txn.insert('inv_stock_movements', {
      'movement_uid': movementUid,
      'branch_id': branch,
      'item_id': itemId,
      'sale_line_id': saleLineId,
      'purchase_line_id': purchaseLineId,
      'return_line_id': returnLineId,
      'reason': localReason,
      'qty_delta_milli': delta,
      'movement_at_ms': movedAt,
      'notes': notes,
      'sync_status': 'SYNCED',
    });
  }

  static Future<void> _upsertUnitConversion(
    Transaction txn, {
    required int branch,
    required String tenantUid,
    required String recordUid,
    required Map<String, Object?> aggregate,
  }) async {
    final item = await _resolveLocalItem(
      txn,
      tenantUid: tenantUid,
      itemUid: aggregate['item_uid']?.toString().trim(),
      itemCode: aggregate['item_code']?.toString().trim(),
    );
    final fromUid = await _resolveLocalUnitUid(
      txn,
      unitUid: aggregate['from_unit_uid']?.toString().trim(),
      unitCode: aggregate['from_unit_code']?.toString().trim(),
    );
    final toUid = await _resolveLocalUnitUid(
      txn,
      unitUid: aggregate['to_unit_uid']?.toString().trim(),
      unitCode: aggregate['to_unit_code']?.toString().trim(),
    );
    if (item == null || fromUid == null || toUid == null) {
      throw const ReplicaHold('missing_conversion_parent');
    }
    final numVal = _asInt(aggregate['numerator'], 0);
    final denVal = _asInt(aggregate['denominator'], 0);
    final effMs = _asInt(
      aggregate['effective_ms'],
      DateTime.now().toUtc().millisecondsSinceEpoch,
    );
    if (fromUid == toUid || numVal <= 0 || denVal <= 0) {
      throw const FormatException('Invalid inv_unit_conversion aggregate');
    }
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final deleted = aggregate['deleted'] == true;
    final existing = await txn.query(
      'mst_unit_conversions',
      columns: ['record_uid', 'record_version'],
      where: 'branch_id=? AND record_uid=?',
      whereArgs: [branch, recordUid],
      limit: 1,
    );
    if (existing.isEmpty) {
      await txn.insert('mst_unit_conversions', {
        'branch_id': branch,
        'record_uid': recordUid,
        'item_uid': item['item_uid'],
        'from_unit_uid': fromUid,
        'to_unit_uid': toUid,
        'numerator': numVal,
        'denominator': denVal,
        'effective_ms': effMs,
        'record_version': 1,
        'modified_at_ms': nowMs,
        'deleted_at_ms': deleted ? nowMs : null,
      });
    } else {
      await txn.update(
        'mst_unit_conversions',
        {
          'numerator': numVal,
          'denominator': denVal,
          'effective_ms': effMs,
          'record_version':
              ((existing.single['record_version'] as int?) ?? 1) + 1,
          'modified_at_ms': nowMs,
          'deleted_at_ms': deleted ? nowMs : null,
        },
        where: 'branch_id=? AND record_uid=?',
        whereArgs: [branch, recordUid],
      );
    }
  }

  static Future<void> _upsertStockReservation(
    Transaction txn, {
    required int branch,
    required String tenantUid,
    required String recordUid,
    required Map<String, Object?> aggregate,
  }) async {
    final item = await _resolveLocalItem(
      txn,
      tenantUid: tenantUid,
      itemUid: aggregate['item_uid']?.toString().trim(),
      itemCode: aggregate['item_code']?.toString().trim(),
    );
    if (item == null) {
      throw const ReplicaHold('missing_product_parent');
    }
    final srcLine = aggregate['source_line_uid']?.toString().trim() ?? '';
    final bucket = (aggregate['bucket']?.toString().trim() ?? 'ORDER_HOLD')
        .toUpperCase();
    final qty = _asInt(aggregate['qty_milli'], 0);
    final state = (aggregate['state']?.toString().trim() ?? 'ACTIVE')
        .toUpperCase();
    final expiresRaw = aggregate['expires_ms'];
    final expiresMs = expiresRaw == null ? null : _asInt(expiresRaw, 0);
    if (srcLine.isEmpty || bucket.isEmpty || qty <= 0) {
      throw const FormatException('Invalid inv_stock_reservation aggregate');
    }
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final deleted = aggregate['deleted'] == true;
    final existing = await txn.query(
      'inv_stock_reservations',
      columns: ['record_uid', 'record_version'],
      where:
          'branch_id=? AND (record_uid=? OR (source_line_uid=? AND bucket=?))',
      whereArgs: [branch, recordUid, srcLine, bucket],
      limit: 1,
    );
    if (existing.isEmpty) {
      await txn.insert('inv_stock_reservations', {
        'branch_id': branch,
        'record_uid': recordUid,
        'item_uid': item['item_uid'],
        'source_line_uid': srcLine,
        'bucket': bucket,
        'qty_milli': qty,
        'state': state,
        'expires_ms': expiresMs,
        'record_version': 1,
        'modified_at_ms': nowMs,
        'deleted_at_ms': deleted ? nowMs : null,
      });
    } else {
      await txn.update(
        'inv_stock_reservations',
        {
          'qty_milli': qty,
          'state': state,
          'expires_ms': expiresMs,
          'record_version':
              ((existing.single['record_version'] as int?) ?? 1) + 1,
          'modified_at_ms': nowMs,
          'deleted_at_ms': deleted ? nowMs : null,
        },
        where: 'branch_id=? AND record_uid=?',
        whereArgs: [branch, existing.single['record_uid']],
      );
    }
  }

  static Future<void> _insertStockCost(
    Transaction txn, {
    required int branch,
    required String tenantUid,
    required String recordUid,
    required Map<String, Object?> aggregate,
  }) async {
    final existing = await txn.query(
      'inv_stock_cost_entries',
      columns: ['record_uid'],
      where: 'branch_id=? AND record_uid=?',
      whereArgs: [branch, recordUid],
      limit: 1,
    );
    if (existing.isNotEmpty) return;

    final item = await _resolveLocalItem(
      txn,
      tenantUid: tenantUid,
      itemUid: aggregate['item_uid']?.toString().trim(),
      itemCode: aggregate['item_code']?.toString().trim(),
    );
    final mvUid = aggregate['movement_uid']?.toString().trim() ?? '';
    final layerRef = aggregate['layer_ref']?.toString().trim() ?? '';
    final qty = _asInt(aggregate['qty_delta_milli'], 0);
    final valPaise = _asInt(aggregate['value_delta_paise'], 0);
    final eventMs = _asInt(
      aggregate['event_ms'],
      DateTime.now().toUtc().millisecondsSinceEpoch,
    );
    if (item == null || mvUid.isEmpty || layerRef.isEmpty || qty == 0) {
      throw const ReplicaHold('missing_cost_parent');
    }
    final mv = await txn.query(
      'inv_stock_movements',
      columns: ['movement_id'],
      where: 'branch_id=? AND movement_uid=?',
      whereArgs: [branch, mvUid],
      limit: 1,
    );
    if (mv.isEmpty) {
      throw const ReplicaHold('missing_movement_parent');
    }
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await txn.insert('inv_stock_cost_entries', {
      'branch_id': branch,
      'record_uid': recordUid,
      'movement_uid': mvUid,
      'layer_ref': layerRef,
      'item_uid': item['item_uid'],
      'qty_delta_milli': qty,
      'value_delta_paise': valPaise,
      'event_ms': eventMs,
      'record_version': 1,
      'modified_at_ms': nowMs,
      'deleted_at_ms': aggregate['deleted'] == true ? nowMs : null,
    });
  }
}
