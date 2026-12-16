import 'dart:convert';
import 'dart:io';

import 'package:app_kallah_pos/core/common/feedback/in_app_feedback_recorder.dart';
import 'package:app_kallah_pos/core/common/module_foundation/module_foundation.dart';
import 'package:app_kallah_pos/core/common/print/printer_escpos_adapter.dart';
import 'package:app_kallah_pos/core/database/app_database.dart';
import 'package:app_kallah_pos/features/customers/customers_service.dart';
import 'package:app_kallah_pos/features/inventory/inventory_service.dart';
import 'package:app_kallah_pos/features/sales/sales_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_common_ffi.dart';

Future<({AppDatabase db, int branchId, int itemId, int customerId, Directory dir})>
    _seedSalesDb() async {
  sqfliteFfiInit();
  final dir = await Directory.systemTemp.createTemp('kallah_v1_final_');
  final db = AppDatabase(
    databaseFactory: databaseFactoryFfiNoIsolate,
    databasePath: path.join(dir.path, 'pos.db'),
    databaseKey: base64UrlEncode(List<int>.generate(32, (i) => i + 1)),
    tenantUid: 'tenant-v1',
    branchUid: 'branch-v1',
    deviceId: 11,
    userId: 21,
  );
  await db.open();
  await db.upsertHostedBranch(
    hostedTenantUid: 'tenant-v1',
    hostedBranchUid: 'branch-v1',
    hostedTenantName: 'KPS Bakery',
    hostedBranchCode: 'MAIN',
    hostedBranchName: 'Main Branch',
    hostedBusinessType: 'bakery',
  );
  await db.applySystemRoster(
    devices: const [
      {
        'device_id': 11,
        'status': 'active',
        'label': 'Counter 1',
        'platform': 'android',
        'assigned_user_id': 21,
      },
    ],
    users: const [
      {
        'user_id': 21,
        'display_name': 'Cashier',
        'role_code': 'employee',
        'status': 'active',
      },
    ],
  );
  await db.applySystemCatalog(
    modules: const [
      {'module_key': 'sales', 'title': 'Sales', 'enabled': true},
      {'module_key': 'inventory', 'title': 'Inventory', 'enabled': true},
      {'module_key': 'customers', 'title': 'Customers', 'enabled': true},
    ],
    features: [
      for (final k in SalesFunctionKeys.all.toSet())
        {'module_key': 'sales', 'feature_key': k, 'enabled': true},
      for (final k in InventoryFunctionKeys.all.toSet())
        {'module_key': 'inventory', 'feature_key': k, 'enabled': true},
      for (final k in CustomersFunctionKeys.all.toSet())
        {'module_key': 'customers', 'feature_key': k, 'enabled': true},
    ],
    assetModules: const [
      {
        'id': 'sales',
        'title': 'Sales & Billing',
        'group': 'DAILY OPERATIONS',
        'icon': 'point_of_sale',
        'order': 1,
      },
      {
        'id': 'inventory',
        'title': 'Inventory & Stock',
        'group': 'YOUR SHOP',
        'icon': 'inventory',
        'order': 2,
      },
      {
        'id': 'customers',
        'title': 'Customers',
        'group': 'PEOPLE & PARTNERS',
        'icon': 'groups',
        'order': 3,
      },
    ],
  );
  final raw = await db.open();
  final branchId =
      (await raw.query('org_branches', limit: 1)).single['branch_id'] as int;
  final inv = InventoryService(db);
  await inv.saveUnit(
    unitCode: 'PCS',
    unitName: 'Piece',
    decimalPrecision: 3,
  );
  await inv.saveCategory(categoryCode: 'CAT01', name: 'Sweets');
  final itemId = await inv.saveProduct(
    itemName: 'Mysore Pak',
    itemType: 'PRODUCT',
    unitCode: 'PCS',
    categoryCode: 'CAT01',
  );
  await inv.saveBranchPricing(
    itemId: itemId,
    sellingPricePaise: 51200,
    costPricePaise: 30000,
    isAvailable: true,
    openingQtyMilli: 10000,
  );
  final custSvc = CustomersService(db);
  final customerId = await custSvc.saveCustomer(
    name: 'Ramesh Kumar',
    phone: '9876543210',
    businessName: 'Sri Murugan Traders',
  );
  return (
    db: db,
    branchId: branchId,
    itemId: itemId,
    customerId: customerId,
    dir: dir,
  );
}

void main() {
  test('Thermal ESC/POS header resets left margin cleanly and trailer uses reliable Function B auto-cut', () {
    expect(
      PrinterEscPosAdapter.headerCommands,
      [0x1b, 0x40, 0x1b, 0x61, 0x00, 0x1d, 0x4c, 0x00, 0x00],
    );
    expect(
      PrinterEscPosAdapter.trailerCommands(autoCut: true),
      [0x0a, 0x1b, 0x64, 0x05, 0x1d, 0x56, 0x42, 0x00],
    );
    expect(
      PrinterEscPosAdapter.trailerCommands(autoCut: false),
      [0x0a, 0x0a, 0x0a, 0x0a],
    );
  });

  test('Customer + Business name resolves on bills and overall bill discount works on new and posted bills', () async {
    final fx = await _seedSalesDb();
    addTearDown(() async {
      await fx.db.close();
      await fx.dir.delete(recursive: true);
    });

    final sales = SalesService(fx.db);

    // 1. Save a bill of Rs 512 with Rs 12 overall discount -> Rs 500 payable.
    final saleId = await sales.saveBill(
      customerId: fx.customerId,
      post: true,
      billDiscountPaise: 1200,
      lines: [SalesLineInput(itemId: fx.itemId, qtyMilli: 1000)],
      payments: const [SalesPaymentInput(method: 'CASH', amountPaise: 50000)],
    );

    final snap1 = await sales.invoiceForOutput(
      saleId,
      SalesFunctionKeys.sharePdf,
    );
    expect(snap1.customer.name, 'Ramesh Kumar');
    expect(snap1.customer.details, contains('Business: Sri Murugan Traders'));
    final details = PartyBillingDetails.fromParty({
      'party_name': 'Ramesh Kumar',
      'address_json': jsonEncode({'business_name': 'Sri Murugan Traders'}),
    });
    expect(details.displayLabel, 'Ramesh Kumar · Sri Murugan Traders');
    expect(snap1.sale['sub_total_paise'], 51200);
    expect(snap1.sale['discount_paise'], 1200);
    expect(snap1.sale['total_paise'], 50000);

    // 2. Edit overall bill discount on already-posted bill from Rs 12 -> Rs 20 -> Rs 492 payable.
    await sales.updatePostedBillDiscount(saleId, billDiscountPaise: 2000);
    final snap2 = await sales.invoiceForOutput(
      saleId,
      SalesFunctionKeys.sharePdf,
    );
    expect(snap2.sale['discount_paise'], 2000);
    expect(snap2.sale['total_paise'], 49200);

    final raw = await fx.db.open();
    final payRow = (await raw.query(
      'fin_payments',
      where: 'sale_id=? AND deleted_at_ms IS NULL',
      whereArgs: [saleId],
    )).single;
    expect(payRow['amount_paise'], 49200);

    // 3. Repeat sale creates a BRAND-NEW sale without touching the original bill.
    final repeatId = await sales.saveBill(
      customerId: fx.customerId,
      post: true,
      lines: [SalesLineInput(itemId: fx.itemId, qtyMilli: 1000)],
      payments: const [SalesPaymentInput(method: 'CASH', amountPaise: 51200)],
    );
    expect(repeatId, isNot(equals(saleId)));
    final origAfter = await sales.invoiceForOutput(
      saleId,
      SalesFunctionKeys.sharePdf,
    );
    final repeatSnap = await sales.invoiceForOutput(
      repeatId,
      SalesFunctionKeys.sharePdf,
    );
    expect(origAfter.sale['total_paise'], 49200);
    expect(repeatSnap.sale['total_paise'], 51200);
  });

  test('Posted bill edit saves using the current SQLite sale-line schema', () async {
    final fx = await _seedSalesDb();
    addTearDown(() async {
      await fx.db.close();
      await fx.dir.delete(recursive: true);
    });
    final sales = SalesService(fx.db);
    final saleId = await sales.saveBill(
      customerId: fx.customerId,
      post: true,
      lines: [SalesLineInput(itemId: fx.itemId, qtyMilli: 1000)],
      payments: const [SalesPaymentInput(method: 'CASH', amountPaise: 51200)],
    );
    final raw = await fx.db.open();
    final original = (await raw.query(
      'pos_sales', where: 'sale_id=?', whereArgs: [saleId],
    )).single;
    final stockBefore = await raw.rawQuery(
      'SELECT movement_uid, qty_delta_milli FROM inv_stock_movements ORDER BY movement_uid',
    );
    final commandCount = (await raw.query('syn_replica_commands')).length;
    final billDateMs = DateTime(2026, 12, 1, 23, 59, 59).millisecondsSinceEpoch;

    await sales.editPostedBill(
      saleId: saleId,
      customerId: fx.customerId,
      lines: [SalesLineInput(
        itemId: fx.itemId, qtyMilli: 1000, unitPricePaise: 50000,
      )],
      billDiscountPaise: 1000,
      billDateMs: billDateMs,
    );

    final invoice = await sales.invoiceForOutput(saleId, SalesFunctionKeys.sharePdf);
    expect(invoice.sale['sale_uid'], original['sale_uid']);
    expect(invoice.sale['sale_no'], original['sale_no']);
    expect(invoice.sale['status'], 'POSTED');
    expect(invoice.sale['sub_total_paise'], 50000);
    expect(invoice.sale['discount_paise'], 1000);
    expect(invoice.sale['total_paise'], 49000);
    expect(invoice.sale['posted_at_ms'], billDateMs);
    expect(invoice.lines, hasLength(1));
    expect(invoice.lines.single['unit_price_paise'], 50000);
    expect(invoice.lines.single['tax_rate_milli_pct'], 0);
    expect(invoice.lines.single.containsKey('tax_rate_bps'), isFalse);
    final payments = await raw.query(
      'fin_payments', where: 'sale_id=? AND deleted_at_ms IS NULL',
      whereArgs: [saleId],
    );
    expect(payments, hasLength(1));
    expect(payments.single['amount_paise'], 49000);
    expect(await raw.rawQuery(
      'SELECT movement_uid, qty_delta_milli FROM inv_stock_movements ORDER BY movement_uid',
    ), stockBefore);
    expect((await raw.query('syn_replica_commands')).length, commandCount + 1);
    expect(await raw.rawQuery('PRAGMA foreign_key_check'), isEmpty);
  });

  test('Cash to UPI bill edit preserves the cash receipt and becomes pending', () async {
    final fx = await _seedSalesDb();
    addTearDown(() async {
      await fx.db.close();
      await fx.dir.delete(recursive: true);
    });
    final sales = SalesService(fx.db);
    final lines = [SalesLineInput(itemId: fx.itemId, qtyMilli: 1000)];
    final saleId = await sales.saveBill(
      post: true, lines: lines,
      payments: const [SalesPaymentInput(method: 'CASH', amountPaise: 51200)],
    );
    final original = (await sales.billPayments(saleId)).single;

    await sales.editPostedBill(
      saleId: saleId, lines: lines, billDiscountPaise: 1200,
      paymentMethod: 'UPI',
    );
    final payments = await sales.billPayments(saleId);
    expect(payments, hasLength(2));
    final cancelled = payments.singleWhere((p) => p['payment_status'] == 'CANCELLED');
    final upi = payments.singleWhere((p) => p['payment_status'] == 'PENDING');
    expect(cancelled['payment_uid'], original['payment_uid']);
    expect(cancelled['method'], 'CASH');
    expect(cancelled['amount_paise'], 51200);
    expect(upi['method'], 'UPI');
    expect(upi['amount_paise'], 50000);
    expect(upi['cash_session_id'], isNull);
    final snapshot = await sales.load();
    final bill = snapshot.bills.singleWhere((b) => b['sale_id'] == saleId);
    expect(bill['paid_paise'], 0);
    expect(bill['pending_paise'], 50000);
    expect(snapshot.pendingPayments.single['payment_uid'], upi['payment_uid']);

    // Editing UPI again keeps the pending receipt instead of adding another.
    await sales.editPostedBill(
      saleId: saleId, lines: lines, billDiscountPaise: 1200,
      paymentMethod: 'UPI',
    );
    final afterRepeat = await sales.billPayments(saleId);
    expect(afterRepeat, hasLength(2));
    expect(afterRepeat.singleWhere((p) => p['payment_status'] == 'PENDING')
        ['payment_uid'], upi['payment_uid']);

    // Returning to Cash records one confirmed receipt; the old UPI stays as history.
    await sales.editPostedBill(
      saleId: saleId, lines: lines, billDiscountPaise: 1200,
      paymentMethod: 'CASH',
    );
    final afterCash = await sales.billPayments(saleId);
    expect(afterCash.where((p) => p['payment_status'] == 'CANCELLED'), hasLength(2));
    final cash = afterCash.singleWhere((p) => p['payment_status'] == 'CONFIRMED');
    expect(cash['method'], 'CASH');
    expect(cash['amount_paise'], 50000);
    final raw = await fx.db.open();
    expect(await raw.rawQuery('PRAGMA foreign_key_check'), isEmpty);
  });

  testWidgets('FeedbackRecordingOverlay shows animated RGB frame and bottom-center Stop button', (tester) async {
    final captureKey = GlobalKey();
    final controller = FeedbackRecordingController(skipPlatformChannels: true);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: FeedbackRecordingOverlay(
          captureKey: captureKey,
          controller: controller,
          child: const Scaffold(body: Center(child: Text('POS Screen'))),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('feedback-rgb-frame')), findsNothing);
    expect(find.byKey(const ValueKey('feedback-stop-button')), findsNothing);

    await controller.start(
      captureKey: captureKey,
      screen: 'sales',
      appVersion: '1.3.9',
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byKey(const ValueKey('feedback-rgb-frame')), findsOneWidget);
    expect(find.byKey(const ValueKey('feedback-rec-timer')), findsOneWidget);
    expect(find.byKey(const ValueKey('feedback-stop-button')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('feedback-stop-button')));
    await tester.pumpAndSettle();

    expect(controller.isRecording, isFalse);
    expect(find.byKey(const ValueKey('feedback-rgb-frame')), findsNothing);
    expect(find.byKey(const ValueKey('feedback-stop-button')), findsNothing);
  });
}
