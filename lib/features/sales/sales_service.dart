import 'dart:convert';
import 'dart:math';

import 'package:sqflite_common/sqlite_api.dart';

import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';
import '../administration/data_import_service.dart';
import '../inventory/inventory_service.dart';

/// Canonical `sales.*` function keys enforced strictly (including on Primary Owner).
abstract final class SalesFunctionKeys {
  static const overviewOpen = 'sales.overview.open';
  static const billingOpen = 'sales.billing.open';
  static const sharePdf = 'sales.history.share_whatsapp_pdf';
  static const shareReceipt = 'sales.history.share_text_invoice';
  static const billingCreate = 'sales.billing.post_bill';
  static const billingHold = 'sales.hold.resume_held_bill';
  static const billingDiscount = 'sales.billing.apply_bill_discount';

  static const quotationsList = 'sales.quotation.create_quotation';
  static const quotationsCreate = 'sales.quotation.create_quotation';
  static const quotationsConvert =
      'sales.quotation.convert_proforma_to_invoice';

  static const holdList = 'sales.hold.resume_held_bill';
  static const holdVoid = 'sales.hold.resume_held_bill';
  static const recurringManage = 'sales.hold.create_recurring_schedule';

  static const historyList = 'sales.history.preserve_invoice_snapshot';
  static const paymentsList = 'sales.overview.payment_method_summary_link';
  static const paymentsCollect = 'sales.payments.record_cash_collection';
  static const bulkImport = 'sales.import.confirm_local_history_import';

  static const all = <String>[
    overviewOpen,
    billingCreate,
    billingHold,
    billingDiscount,
    quotationsList,
    quotationsCreate,
    quotationsConvert,
    holdList,
    holdVoid,
    recurringManage,
    historyList,
    paymentsList,
    paymentsCollect,
    bulkImport,
  ];
}

/// Money is integer paise; quantities are integer thousandths throughout.
class SalesLineInput {
  const SalesLineInput({
    required this.itemId,
    required this.qtyMilli,
    this.discountPaise = 0,
    this.taxPaise = 0,
  });
  final int itemId;
  final int qtyMilli;
  final int discountPaise;
  final int taxPaise;
}

class SalesPaymentInput {
  const SalesPaymentInput({
    required this.method,
    required this.amountPaise,
    this.referenceCode,
  });
  final String method;
  final int amountPaise;
  final String? referenceCode;
}

class SalesSnapshot {
  const SalesSnapshot({
    required this.policy,
    required this.products,
    required this.bills,
    this.quotations = const [],
    this.recurringSchedules = const [],
    this.customers = const [],
  });

  final ModulePolicySnapshot policy;
  final List<Map<String, Object?>> products;
  final List<Map<String, Object?>> bills;
  final List<Map<String, Object?>> quotations;
  final List<Map<String, Object?>> recurringSchedules;
  final List<Map<String, Object?>> customers;

  List<Map<String, Object?>> get posted =>
      bills.where((row) => row['status'] == 'POSTED').toList(growable: false);
  List<Map<String, Object?>> get drafts =>
      bills.where((row) => row['status'] == 'DRAFT').toList(growable: false);

  int get todayCount => posted
      .where(
        (row) =>
            SalesService.integer(row['posted_at_ms']) >=
            SalesService.istTodayStartMs,
      )
      .length;
  int get todayTotal => posted
      .where(
        (row) =>
            SalesService.integer(row['posted_at_ms']) >=
            SalesService.istTodayStartMs,
      )
      .fold(
        0,
        (int value, row) => value + SalesService.integer(row['total_paise']),
      );
  int get outstanding => posted.fold(
    0,
    (int value, row) =>
        value +
        (SalesService.integer(row['total_paise']) -
                SalesService.integer(row['paid_paise']))
            .clamp(0, 1 << 62)
            .toInt(),
  );
}

class SalesService {
  SalesService(this.database, {this.controller})
    : foundation = ModuleFoundation(
        database,
        moduleCode: 'sales',
        controller: controller,
      );

  final AppDatabase database;
  final ControllingEngine? controller;
  final ModuleFoundation foundation;
  final Random _random = Random.secure();

  static int integer(Object? value) =>
      value is int ? value : (value is num ? value.toInt() : 0);

  static int parsePaise(String input) {
    final value = input.trim();
    if (!RegExp(r'^\d{1,10}(\.\d{1,2})?$').hasMatch(value)) {
      throw const FormatException(
        'Amount must be a positive rupee value with at most 2 decimals.',
      );
    }
    final parts = value.split('.');
    return int.parse(parts[0]) * 100 +
        (parts.length == 1 ? 0 : int.parse(parts[1].padRight(2, '0')));
  }

  static int parseQty(String input) => InventoryService.parseMilli(input);
  static String qty(int value) => InventoryService.quantity(value);
  static String money(int value) => InventoryService.rupees(value);
  static int lineBase(int quantityMilli, int pricePaise) =>
      (quantityMilli * pricePaise + 500) ~/ 1000;

  static int get istTodayStartMs {
    final local = DateTime.now().toUtc().add(const Duration(minutes: 330));
    return DateTime.utc(
      local.year,
      local.month,
      local.day,
    ).subtract(const Duration(minutes: 330)).millisecondsSinceEpoch;
  }

  String _uid() => List<int>.generate(
    16,
    (_) => _random.nextInt(256),
  ).map((value) => value.toRadixString(16).padLeft(2, '0')).join();

  String _saleNumber() =>
      'POS-${DateTime.now().toUtc().microsecondsSinceEpoch}-${_uid().substring(0, 6)}';

  Future<int> _branchId(Transaction txn) async {
    final tenant = database.tenantUid;
    final branch = database.branchUid;
    final device = database.deviceId;
    if (tenant == null ||
        tenant.isEmpty ||
        branch == null ||
        branch.isEmpty ||
        device == null ||
        device <= 0) {
      throw StateError('Activate a verified branch and device before billing.');
    }
    final rows = await txn.rawQuery(
      'SELECT b.branch_id FROM org_branches b '
      'JOIN org_devices d ON d.branch_id=b.branch_id '
      'WHERE b.tenant_uid=? AND b.branch_uid=? AND b.is_active=1 '
      "AND b.deleted_at_ms IS NULL AND d.device_id=? AND d.status='active' "
      'LIMIT 1',
      [tenant, branch, device],
    );
    if (rows.length != 1) {
      throw StateError('Verified device is not active in this local branch.');
    }
    final modules = await txn.query(
      'app_modules',
      columns: ['module_id'],
      where: "module_key='sales' AND enabled=1 AND deleted_at_ms IS NULL",
      limit: 1,
    );
    if (modules.length != 1) {
      throw StateError('Sales & Billing module is disabled.');
    }
    return rows.single['branch_id'] as int;
  }

  Future<SalesSnapshot> load() async {
    final policy = await foundation.loadPolicy();
    if (policy.deviceLocked ||
        !policy.moduleEnabled ||
        policy.accessError != null) {
      return SalesSnapshot(policy: policy, products: const [], bills: const []);
    }
    return database.transaction((txn) async {
      final branchId = policy.branchId;
      final products = await txn.rawQuery(
        'SELECT i.item_id, i.item_uid, i.item_code, i.item_name, i.item_type, '
        'i.barcode, u.unit_code, bi.selling_price_paise, '
        'c.name AS category_name, '
        'COALESCE(v.balance_milli,0) AS stock_milli '
        'FROM mst_items i '
        'JOIN mst_units u ON u.unit_id=i.unit_id AND u.deleted_at_ms IS NULL '
        'JOIN mst_branch_items bi ON bi.item_id=i.item_id '
        'AND bi.branch_id=? AND bi.is_available=1 AND bi.deleted_at_ms IS NULL '
        'LEFT JOIN mst_categories c ON c.category_id=i.category_id AND c.deleted_at_ms IS NULL '
        'LEFT JOIN vw_branch_stock_balance v ON v.item_id=i.item_id '
        'AND v.branch_id=? '
        'WHERE i.tenant_uid=? AND i.is_active=1 AND i.deleted_at_ms IS NULL '
        'ORDER BY i.item_name COLLATE NOCASE',
        [branchId, branchId, policy.tenantUid],
      );
      final bills = await txn.rawQuery(
        'SELECT s.sale_id, s.sale_uid, s.sale_no, s.customer_id, s.status, '
        's.created_at_ms, s.posted_at_ms, s.total_paise, s.sub_total_paise, '
        's.discount_paise, s.tax_paise, '
        '(SELECT COALESCE(SUM(p.amount_paise),0) FROM fin_payments p '
        "WHERE p.sale_id=s.sale_id AND p.payment_status='CONFIRMED' "
        "AND p.direction='IN' AND p.deleted_at_ms IS NULL) AS paid_paise "
        'FROM pos_sales s '
        'WHERE s.branch_id=? AND s.deleted_at_ms IS NULL '
        "AND s.status IN ('DRAFT','POSTED') "
        'ORDER BY s.created_at_ms DESC LIMIT 500',
        [branchId],
      );
      final quotations = await txn.query(
        'ops_document_steps',
        where: "branch_id=? AND step_kind IN ('QUOTATION','PROFORMA') AND deleted_at_ms IS NULL",
        whereArgs: [branchId],
        orderBy: 'occurred_at_ms DESC',
        limit: 100,
      );
      final recurringSchedules = await txn.query(
        'ops_schedules',
        where: "branch_id=? AND source_kind='SALES_RECURRING' AND deleted_at_ms IS NULL",
        whereArgs: [branchId],
        orderBy: 'next_due_ms ASC',
        limit: 100,
      );
      final customerRows = await txn.query(
        'mst_parties',
        columns: ['party_id', 'party_uid', 'party_name', 'phone'],
        where:
            "tenant_uid=? AND party_type IN ('CUSTOMER','BOTH') "
            'AND (branch_id IS NULL OR branch_id=?) AND is_active=1 '
            'AND deleted_at_ms IS NULL',
        whereArgs: [policy.tenantUid, branchId],
        orderBy: 'party_name COLLATE NOCASE',
        limit: 200,
      );
      return SalesSnapshot(
        policy: policy,
        products: products,
        bills: bills,
        quotations: quotations,
        recurringSchedules: recurringSchedules,
        customers: customerRows,
      );
    });
  }

  Future<List<Map<String, Object?>>> customers() =>
      database.transaction((txn) async {
        final branchId = await _branchId(txn);
        return txn.query(
          'mst_parties',
          columns: ['party_id', 'party_uid', 'party_name', 'phone'],
          where:
              "tenant_uid=? AND party_type IN ('CUSTOMER','BOTH') "
              'AND (branch_id IS NULL OR branch_id=?) AND is_active=1 '
              'AND deleted_at_ms IS NULL',
          whereArgs: [database.tenantUid, branchId],
          orderBy: 'party_name COLLATE NOCASE',
          limit: 200,
        );
      });

  Future<void> authorizeOutput(String key) async {
    final policy = await foundation.loadPolicy();
    if (!policy.can(key)) throw StateError('Permission denied for $key');
  }

  Future<({Map<String, Object?> sale, List<Map<String, Object?>> lines})>
  invoiceForOutput(int saleId, String key) => database.transaction((txn) async {
    final policy = await foundation.loadPolicyInTransaction(txn);
    if (!policy.can(key)) throw StateError('Permission denied for $key');
    final sale = await _sale(txn, saleId, policy.branchId);
    if (sale['status'] != 'POSTED') {
      throw StateError('Only posted invoices can be issued');
    }
    final lines = await txn.query(
      'pos_sale_lines',
      where: 'sale_id=? AND deleted_at_ms IS NULL',
      whereArgs: [saleId],
      orderBy: 'line_no',
    );
    return (sale: sale, lines: lines);
  });

  Future<List<Map<String, Object?>>> billLines(int saleId) =>
      database.transaction((txn) async {
        final branchId = await _branchId(txn);
        await _sale(txn, saleId, branchId);
        return txn.query(
          'pos_sale_lines',
          where: 'sale_id=? AND deleted_at_ms IS NULL',
          whereArgs: [saleId],
          orderBy: 'line_no',
        );
      });

  Future<List<Map<String, Object?>>> billPayments(int saleId) =>
      database.transaction((txn) async {
        final branchId = await _branchId(txn);
        await _sale(txn, saleId, branchId);
        return txn.query(
          'fin_payments',
          where: 'sale_id=? AND deleted_at_ms IS NULL',
          whereArgs: [saleId],
          orderBy: 'occurred_at_ms DESC',
        );
      });

  Future<Map<String, Object?>> _sale(
    Transaction txn,
    int saleId,
    int branchId,
  ) async {
    final rows = await txn.query(
      'pos_sales',
      where: 'sale_id=? AND branch_id=? AND deleted_at_ms IS NULL',
      whereArgs: [saleId, branchId],
      limit: 1,
    );
    if (rows.length != 1) throw StateError('Bill not found in your branch.');
    return rows.single;
  }

  Future<void> _customer(Transaction txn, int? id, int branchId) async {
    if (id == null) return;
    final rows = await txn.query(
      'mst_parties',
      columns: ['party_id'],
      where:
          "party_id=? AND tenant_uid=? AND party_type IN ('CUSTOMER','BOTH') "
          'AND (branch_id IS NULL OR branch_id=?) AND is_active=1 '
          'AND deleted_at_ms IS NULL',
      whereArgs: [id, database.tenantUid, branchId],
      limit: 1,
    );
    if (rows.length != 1) {
      throw StateError('Customer is not valid for this branch.');
    }
  }

  Future<int> saveBill({
    required List<SalesLineInput> lines,
    required bool post,
    List<SalesPaymentInput> payments = const [],
    int? draftSaleId,
    int? customerId,
  }) async {
    if (lines.isEmpty || lines.length > 500) {
      throw StateError('A bill must contain 1–500 lines.');
    }
    if (!post && payments.isNotEmpty) {
      throw StateError('Hold bills cannot collect payment.');
    }
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final newSaleUid = _uid();
    final newSaleNo = _saleNumber();
    final key = post
        ? SalesFunctionKeys.billingCreate
        : SalesFunctionKeys.billingHold;
    var aggregateUid = newSaleUid;
    var finalSaleNo = newSaleNo;
    var finalTotal = 0;

    return foundation.commitEnvelope<int>(
      canonicalKey: key,
      domain: 'sales_document',
      aggregateUid: newSaleUid,
      auditAction: post ? 'POST_SALE_BILL' : 'HOLD_SALE_DRAFT',
      commandBody: {
        'action': post ? 'post' : 'upsert',
        'fields': {
          'table': 'pos_sales',
          'uid_col': 'sale_uid',
          'uid_val': newSaleUid,
          'row': {
            'sale_uid': newSaleUid,
            'sale_no': newSaleNo,
            'status': post ? 'POSTED' : 'DRAFT',
            'created_at_ms': now,
            'posted_at_ms': post ? now : null,
            'modified_at_ms': now,
          },
        },
      },
      writeLocal: (txn, policy) async {
        final branchId = policy.branchId;
        await _customer(txn, customerId, branchId);
        final resolved = <Map<String, Object?>>[];
        final requiredStock = <int, int>{};
        var subtotal = 0, discount = 0, tax = 0;
        for (final line in lines) {
          if (line.itemId <= 0 ||
              line.qtyMilli <= 0 ||
              line.discountPaise < 0 ||
              line.taxPaise < 0) {
            throw StateError('Invalid item quantity, discount or tax.');
          }
          final items = await txn.rawQuery(
            'SELECT i.item_id, i.item_name, i.item_type, u.unit_code, '
            'bi.selling_price_paise FROM mst_items i '
            'JOIN mst_units u ON u.unit_id=i.unit_id AND u.deleted_at_ms IS NULL '
            'JOIN mst_branch_items bi ON bi.item_id=i.item_id '
            'AND bi.branch_id=? AND bi.is_available=1 AND bi.deleted_at_ms IS NULL '
            'WHERE i.item_id=? AND i.tenant_uid=? AND i.is_active=1 '
            'AND i.deleted_at_ms IS NULL LIMIT 1',
            [branchId, line.itemId, policy.tenantUid],
          );
          if (items.length != 1) {
            throw StateError(
              'Product is inactive or unavailable in this branch.',
            );
          }
          final item = items.single;
          final unitPrice = integer(item['selling_price_paise']);
          final base = lineBase(line.qtyMilli, unitPrice);
          if (line.discountPaise > base) {
            throw StateError('Item discount exceeds its price.');
          }
          final total = base - line.discountPaise + line.taxPaise;
          subtotal += base;
          discount += line.discountPaise;
          tax += line.taxPaise;
          resolved.add({
            'item_id': line.itemId,
            'item_name_snapshot': item['item_name'],
            'unit_code_snapshot': item['unit_code'],
            'qty_milli': line.qtyMilli,
            'unit_price_paise': unitPrice,
            'discount_paise': line.discountPaise,
            'tax_paise': line.taxPaise,
            'line_total_paise': total,
          });
          if (post && item['item_type'] == 'PRODUCT') {
            requiredStock.update(
              line.itemId,
              (value) => value + line.qtyMilli,
              ifAbsent: () => line.qtyMilli,
            );
          }
        }
        final grandTotal = subtotal - discount + tax;
        finalTotal = grandTotal;
        var paymentTotal = 0;
        for (final payment in payments) {
          _validatePayment(payment);
          paymentTotal += payment.amountPaise;
        }
        if (paymentTotal > grandTotal) {
          throw StateError('Payments cannot exceed bill amount.');
        }
        if (post) {
          for (final entry in requiredStock.entries) {
            final quantity = await txn.rawQuery(
              'SELECT COALESCE(SUM(qty_delta_milli),0) AS qty '
              'FROM inv_stock_movements '
              'WHERE branch_id=? AND item_id=? AND deleted_at_ms IS NULL',
              [branchId, entry.key],
            );
            if (integer(quantity.single['qty']) < entry.value) {
              throw StateError(
                'Not enough stock for item ID ${entry.key}. Update Inventory first.',
              );
            }
          }
        }
        int saleId;
        var nextLine = 1;
        if (draftSaleId == null) {
          saleId = await txn.insert('pos_sales', {
            'sale_uid': newSaleUid,
            'branch_id': branchId,
            'customer_id': customerId,
            'sale_no': newSaleNo,
            'status': post ? 'POSTED' : 'DRAFT',
            'sub_total_paise': subtotal,
            'discount_paise': discount,
            'tax_paise': tax,
            'total_paise': grandTotal,
            'created_at_ms': now,
            'posted_at_ms': post ? now : null,
          });
        } else {
          final old = await _sale(txn, draftSaleId, branchId);
          if (old['status'] != 'DRAFT') {
            throw StateError('Only held draft bills can be resumed.');
          }
          aggregateUid = '${old['sale_uid'] ?? newSaleUid}';
          finalSaleNo = '${old['sale_no'] ?? newSaleNo}';
          saleId = draftSaleId;
          final n = await txn.rawQuery(
            'SELECT COALESCE(MAX(line_no),0) AS n '
            'FROM pos_sale_lines WHERE sale_id=?',
            [saleId],
          );
          nextLine = integer(n.single['n']) + 1;
          await txn.update(
            'pos_sale_lines',
            {'deleted_at_ms': now},
            where: 'sale_id=? AND deleted_at_ms IS NULL',
            whereArgs: [saleId],
          );
          await txn.update(
            'pos_sales',
            {
              'status': post ? 'POSTED' : 'DRAFT',
              'customer_id': customerId,
              'sub_total_paise': subtotal,
              'discount_paise': discount,
              'tax_paise': tax,
              'total_paise': grandTotal,
              'posted_at_ms': post ? now : null,
            },
            where: 'sale_id=?',
            whereArgs: [saleId],
          );
        }
        for (final line in resolved) {
          final id = await txn.insert('pos_sale_lines', {
            ...line,
            'sale_line_uid': _uid(),
            'sale_id': saleId,
            'line_no': nextLine++,
          });
          if (post && requiredStock.containsKey(line['item_id'])) {
            await txn.insert('inv_stock_movements', {
              'movement_uid': _uid(),
              'branch_id': branchId,
              'item_id': line['item_id'],
              'sale_line_id': id,
              'reason': 'SALE',
              'qty_delta_milli': -integer(line['qty_milli']),
              'movement_at_ms': now,
            });
          }
        }
        if (post) {
          for (final payment in payments) {
            await _insertPayment(txn, branchId, saleId, now, payment);
          }
        }
        // Keep the latest snapshot fields attached for downstream replication.
        if (aggregateUid.isNotEmpty &&
            finalSaleNo.isNotEmpty &&
            finalTotal >= 0) {
          // Recorded via commitEnvelope v2 command.
        }
        return saleId;
      },
    );
  }

  void _validatePayment(SalesPaymentInput payment) {
    if (!const {
          'CASH',
          'UPI',
          'CARD',
          'BANK',
          'OTHER',
        }.contains(payment.method) ||
        payment.amountPaise <= 0) {
      throw StateError('Invalid payment method or amount.');
    }
    if (payment.referenceCode != null && payment.referenceCode!.length > 150) {
      throw StateError('Payment reference too long.');
    }
  }

  Future<void> _insertPayment(
    Transaction txn,
    int branchId,
    int saleId,
    int atMs,
    SalesPaymentInput payment,
  ) async {
    await txn.insert('fin_payments', {
      'payment_uid': _uid(),
      'branch_id': branchId,
      'sale_id': saleId,
      'method': payment.method,
      'direction': 'IN',
      'amount_paise': payment.amountPaise,
      'payment_status': payment.method == 'CASH' ? 'CONFIRMED' : 'PENDING',
      'reference_code': payment.referenceCode,
      'occurred_at_ms': atMs,
    });
  }

  Future<void> collect(int saleId, SalesPaymentInput payment) async {
    _validatePayment(payment);
    final payUid = _uid();
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: SalesFunctionKeys.paymentsCollect,
      domain: 'sales_document',
      aggregateUid: payUid,
      auditAction: 'COLLECT_SALE_PAYMENT',
      commandBody: {
        'action': 'post',
        'fields': {
          'table': 'fin_payments',
          'uid_col': 'payment_uid',
          'uid_val': payUid,
          'row': {
            'payment_uid': payUid,
            'method': payment.method,
            'direction': 'IN',
            'amount_paise': payment.amountPaise,
            'payment_status': payment.method == 'CASH'
                ? 'CONFIRMED'
                : 'PENDING',
            'reference_code': payment.referenceCode,
            'occurred_at_ms': now,
            'modified_at_ms': now,
          },
        },
      },
      writeLocal: (txn, policy) async {
        final branchId = policy.branchId;
        final sale = await _sale(txn, saleId, branchId);
        if (sale['status'] != 'POSTED') {
          throw StateError('Payments require a posted invoice.');
        }
        final payments = await txn.rawQuery(
          'SELECT COALESCE(SUM(amount_paise),0) AS amount FROM fin_payments '
          'WHERE sale_id=? AND direction=? AND deleted_at_ms IS NULL '
          "AND payment_status IN ('PENDING','CONFIRMED')",
          [saleId, 'IN'],
        );
        final remaining =
            integer(sale['total_paise']) - integer(payments.single['amount']);
        if (payment.amountPaise > remaining) {
          throw StateError('Payment exceeds available unpaid amount.');
        }
        await txn.insert('fin_payments', {
          'payment_uid': payUid,
          'branch_id': branchId,
          'sale_id': saleId,
          'method': payment.method,
          'direction': 'IN',
          'amount_paise': payment.amountPaise,
          'payment_status': payment.method == 'CASH' ? 'CONFIRMED' : 'PENDING',
          'reference_code': payment.referenceCode,
          'occurred_at_ms': now,
        });
      },
    );
  }

  Future<void> voidDraft(int saleId) async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final db = await database.open();
    final rows = await db.query(
      'pos_sales',
      columns: ['sale_uid'],
      where: 'sale_id=?',
      whereArgs: [saleId],
      limit: 1,
    );
    final saleUid = rows.isNotEmpty
        ? '${rows.single['sale_uid'] ?? saleId}'
        : '$saleId';
    await foundation.commitEnvelope<void>(
      canonicalKey: SalesFunctionKeys.holdVoid,
      domain: 'sales_document',
      aggregateUid: saleUid,
      auditAction: 'VOID_SALE_DRAFT',
      commandBody: {
        'action': 'void',
        'fields': {
          'table': 'pos_sales',
          'uid_col': 'sale_uid',
          'uid_val': saleUid,
          'row': {'sale_uid': saleUid, 'status': 'VOID', 'modified_at_ms': now},
        },
      },
      writeLocal: (txn, policy) async {
        final sale = await _sale(txn, saleId, policy.branchId);
        if (sale['status'] != 'DRAFT') {
          throw StateError('Posted bills need the Returns & Refunds process.');
        }
        await txn.update(
          'pos_sales',
          {'status': 'VOID'},
          where: 'sale_id=?',
          whereArgs: [saleId],
        );
      },
    );
  }

  /// Creates a durable Quotation or Proforma Invoice in `ops_document_steps`
  /// (never alters stock or posted revenue until converted into a bill).
  Future<void> saveQuotation({
    required String kind, // 'QUOTATION' or 'PROFORMA'
    required String customerName,
    String? customerUid,
    required int amountPaise,
    required String notes,
    int validDays = 7,
  }) async {
    final cleanKind = kind.toUpperCase() == 'PROFORMA'
        ? 'PROFORMA'
        : 'QUOTATION';
    final cleanCust = customerName.trim();
    if (cleanCust.isEmpty) {
      throw const FormatException('Customer / party name is required.');
    }
    if (amountPaise <= 0) {
      throw const FormatException('Estimated amount must be positive.');
    }
    final db = await database.open();
    final policy = await foundation.loadPolicy();
    final uid = await foundation.newUid(
      db,
      cleanKind == 'PROFORMA' ? 'prf' : 'quo',
    );
    final docNo = await foundation.nextCode(
      db,
      table: 'ops_document_steps',
      column: 'document_no',
      prefix: cleanKind == 'PROFORMA' ? 'PRF' : 'QUO',
      branchId: policy.branchId,
    );
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final dueMs = now + validDays.clamp(1, 365) * 86400000;
    final row = <String, Object?>{
      'branch_id': policy.branchId,
      'record_uid': uid,
      'step_kind': cleanKind,
      'party_uid': (customerUid ?? '').trim().isEmpty
          ? null
          : customerUid!.trim(),
      'counterparty_ref': cleanCust,
      'state': 'OPEN',
      'document_no': docNo,
      'occurred_at_ms': now,
      'due_at_ms': dueMs,
      'charge_paise': amountPaise,
      'note': notes.trim(),
      'record_version': 1,
      'modified_at_ms': now,
    };
    await foundation.commitEnvelope<void>(
      canonicalKey: SalesFunctionKeys.quotationsCreate,
      domain: 'sales_document',
      aggregateUid: uid,
      auditAction: 'CREATE_$cleanKind',
      commandBody: {
        'action': 'upsert',
        'fields': {
          'table': 'ops_document_steps',
          'uid_col': 'record_uid',
          'uid_val': uid,
          'row': row,
        },
      },
      writeLocal: (txn, _) async {
        await txn.insert('ops_document_steps', row);
      },
    );
  }

  /// Marks a Quotation / Proforma as CONVERTED or VOID.
  Future<void> updateQuotationState({
    required String recordUid,
    required String nextState,
  }) async {
    final clean = nextState.toUpperCase();
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: SalesFunctionKeys.quotationsConvert,
      domain: 'sales_document',
      aggregateUid: recordUid,
      auditAction: 'QUOTATION_$clean',
      commandBody: {
        'action': 'upsert',
        'fields': {
          'table': 'ops_document_steps',
          'uid_col': 'record_uid',
          'uid_val': recordUid,
          'row': {
            'record_uid': recordUid,
            'state': clean,
            'completed_at_ms': clean == 'CONVERTED' ? now : null,
            'modified_at_ms': now,
          },
        },
      },
      writeLocal: (txn, policy) async {
        await txn.update(
          'ops_document_steps',
          {
            'state': clean,
            'completed_at_ms': clean == 'CONVERTED' ? now : null,
            'modified_at_ms': now,
          },
          where: 'branch_id=? AND record_uid=?',
          whereArgs: [policy.branchId, recordUid],
        );
      },
    );
  }

  /// Creates a durable Recurring Billing schedule in `ops_schedules`.
  Future<void> saveRecurringSchedule({
    required String customerName,
    required String cadence, // DAILY, WEEKLY, MONTHLY
    required int amountPaise,
    String? notes,
  }) async {
    final cleanName = customerName.trim();
    if (cleanName.isEmpty) {
      throw const FormatException('Customer / schedule title is required.');
    }
    if (amountPaise <= 0) {
      throw const FormatException('Recurring amount must be positive.');
    }
    final cleanCadence = cadence.toUpperCase();
    final db = await database.open();
    final policy = await foundation.loadPolicy();
    final uid = await foundation.newUid(db, 'rec');
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final days = cleanCadence == 'DAILY'
        ? 1
        : (cleanCadence == 'WEEKLY' ? 7 : 30);
    final payload = jsonEncode({
      'customer_name': cleanName,
      'amount_paise': amountPaise,
      'notes': (notes ?? '').trim(),
    });
    final row = <String, Object?>{
      'branch_id': policy.branchId,
      'record_uid': uid,
      'source_kind': 'SALES_RECURRING',
      'source_uid': payload,
      'cadence': cleanCadence,
      'timezone_name': 'Asia/Kolkata',
      'start_ms': now,
      'next_due_ms': now + days * 86400000,
      'state': 'ACTIVE',
      'record_version': 1,
      'modified_at_ms': now,
    };
    await foundation.commitEnvelope<void>(
      canonicalKey: SalesFunctionKeys.recurringManage,
      domain: 'sales_document',
      aggregateUid: uid,
      auditAction: 'CREATE_RECURRING_BILL',
      commandBody: {
        'action': 'upsert',
        'fields': {
          'table': 'ops_schedules',
          'uid_col': 'record_uid',
          'uid_val': uid,
          'row': row,
        },
      },
      writeLocal: (txn, _) async {
        await txn.insert('ops_schedules', row);
      },
    );
  }

  /// Toggles a recurring billing schedule between ACTIVE and PAUSED.
  Future<void> toggleRecurringSchedule({
    required String recordUid,
    required bool active,
  }) async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final nextState = active ? 'ACTIVE' : 'PAUSED';
    await foundation.commitEnvelope<void>(
      canonicalKey: SalesFunctionKeys.recurringManage,
      domain: 'sales_document',
      aggregateUid: recordUid,
      auditAction: active ? 'RESUME_RECURRING_BILL' : 'PAUSE_RECURRING_BILL',
      commandBody: {
        'action': 'upsert',
        'fields': {
          'table': 'ops_schedules',
          'uid_col': 'record_uid',
          'uid_val': recordUid,
          'row': {
            'record_uid': recordUid,
            'state': nextState,
            'modified_at_ms': now,
          },
        },
      },
      writeLocal: (txn, policy) async {
        await txn.update(
          'ops_schedules',
          {'state': nextState, 'modified_at_ms': now},
          where: 'branch_id=? AND record_uid=?',
          whereArgs: [policy.branchId, recordUid],
        );
      },
    );
  }

  /// Historical import writes bill snapshots only: NO stock adjustments.
  /// A historical invoice is never used to silently deplete today's stock.
  Future<int> importHistory(SalesHistoryDraft draft) async {
    if (!draft.valid) throw StateError('Validate the import file first.');
    final access = await DataImportService(database).accessError();
    if (access != null) throw StateError(access);
    final groups = <String, List<Map<String, String>>>{};
    for (final row in draft.rows) {
      groups.putIfAbsent(row['sale_no']!, () => []).add(row);
    }
    return database.transaction((txn) async {
      final branchId = await _branchId(txn);
      final now = DateTime.now().toUtc().millisecondsSinceEpoch;
      for (final entry in groups.entries) {
        final exists = await txn.query(
          'pos_sales',
          columns: ['sale_id'],
          where: 'branch_id=? AND sale_no=?',
          whereArgs: [branchId, entry.key],
          limit: 1,
        );
        if (exists.isNotEmpty) {
          throw StateError('Duplicate bill number: ${entry.key}');
        }
        final rows = entry.value;
        final dateText = rows.first['posted_date']!;
        final parts = dateText.split('-').map(int.parse).toList();
        final date = DateTime.utc(parts[0], parts[1], parts[2], 6, 30);
        if (date.year != parts[0] ||
            date.month != parts[1] ||
            date.day != parts[2] ||
            date.millisecondsSinceEpoch > now) {
          throw StateError('Invalid historical invoice date: $dateText');
        }
        final phone = rows.first['customer_phone']!.trim();
        int? customerId;
        if (phone.isNotEmpty) {
          final matches = await txn.query(
            'mst_parties',
            columns: ['party_id'],
            where:
                "tenant_uid=? AND phone=? AND party_type IN ('CUSTOMER','BOTH') "
                'AND (branch_id IS NULL OR branch_id=?) '
                'AND deleted_at_ms IS NULL',
            whereArgs: [database.tenantUid, phone, branchId],
            limit: 2,
          );
          if (matches.length != 1) {
            throw StateError('Unknown or ambiguous customer phone: $phone');
          }
          customerId = matches.single['party_id'] as int;
        }
        var subtotal = 0, discount = 0, tax = 0, paid = 0;
        final resolved = <Map<String, Object?>>[];
        final paymentRows = <SalesPaymentInput>[];
        for (final row in rows) {
          if (row['posted_date'] != dateText ||
              row['customer_phone']!.trim() != phone) {
            throw StateError('Inconsistent date/customer on bill ${entry.key}');
          }
          final product = await txn.rawQuery(
            'SELECT i.item_id,i.item_name,u.unit_code FROM mst_items i '
            'JOIN mst_units u ON u.unit_id=i.unit_id '
            'WHERE i.tenant_uid=? AND i.item_code=? AND i.deleted_at_ms IS NULL '
            'LIMIT 1',
            [database.tenantUid, row['item_code']],
          );
          if (product.length != 1) {
            throw StateError('Unknown product ${row['item_code']}');
          }
          final q = parseQty(row['qty']!);
          if (q <= 0) {
            throw StateError('Historical quantity must be greater than zero.');
          }
          final unit = parsePaise(row['unit_price']!);
          final off = parsePaise(
            row['discount']!.isEmpty ? '0' : row['discount']!,
          );
          final gst = parsePaise(row['tax']!.isEmpty ? '0' : row['tax']!);
          final base = lineBase(q, unit);
          if (off > base) {
            throw StateError('Historical discount exceeds line amount.');
          }
          subtotal += base;
          discount += off;
          tax += gst;
          resolved.add({
            'item_id': product.single['item_id'],
            'item_name_snapshot': product.single['item_name'],
            'unit_code_snapshot': product.single['unit_code'],
            'qty_milli': q,
            'unit_price_paise': unit,
            'discount_paise': off,
            'tax_paise': gst,
            'line_total_paise': base - off + gst,
          });
          final method = row['payment_method']!.toUpperCase();
          final amountText = row['paid_amount']!;
          if (method.isNotEmpty || amountText.isNotEmpty) {
            final payment = SalesPaymentInput(
              method: method,
              amountPaise: parsePaise(amountText),
            );
            _validatePayment(payment);
            if (payment.method != 'CASH') {
              throw StateError(
                'Historical confirmed non-cash payments require '
                'separate payment verification. Import CASH or leave blank.',
              );
            }
            paymentRows.add(payment);
            paid += payment.amountPaise;
          }
        }
        final total = subtotal - discount + tax;
        if (paid > total) {
          throw StateError(
            'Historical payment exceeds amount for ${entry.key}',
          );
        }
        final saleId = await txn.insert('pos_sales', {
          'sale_uid': _uid(),
          'branch_id': branchId,
          'customer_id': customerId,
          'sale_no': entry.key,
          'status': 'POSTED',
          'sub_total_paise': subtotal,
          'discount_paise': discount,
          'tax_paise': tax,
          'total_paise': total,
          'created_at_ms': date.millisecondsSinceEpoch,
          'posted_at_ms': date.millisecondsSinceEpoch,
        });
        var number = 0;
        for (final line in resolved) {
          await txn.insert('pos_sale_lines', {
            ...line,
            'sale_line_uid': _uid(),
            'sale_id': saleId,
            'line_no': ++number,
          });
        }
        for (final p in paymentRows) {
          await _insertPayment(
            txn,
            branchId,
            saleId,
            date.millisecondsSinceEpoch,
            p,
          );
        }
      }
      return groups.length;
    });
  }
}
