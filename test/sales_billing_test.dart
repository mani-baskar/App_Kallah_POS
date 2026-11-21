import 'dart:convert';
import 'dart:typed_data';

import 'package:app_kallah_pos/core/database/app_database.dart';
import 'package:app_kallah_pos/features/administration/data_import_service.dart';
import 'package:app_kallah_pos/features/sales/sales_service.dart';
import 'package:app_kallah_pos/features/sales/sales_overview_page.dart';
import 'package:app_kallah_pos/features/sales/sales_quotation_orders_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test('paise and thousandths avoid floating point money quantities', () {
    expect(SalesService.parsePaise('10'), 1000);
    expect(SalesService.parsePaise('10.05'), 1005);
    expect(SalesService.parsePaise('0.01'), 1);
    expect(SalesService.parseQty('1.250'), 1250);
    expect(SalesService.lineBase(1500, 1999), 2999);
    expect(SalesService.money(1005), '₹10.05');
    expect(() => SalesService.parsePaise('1.999'), throwsFormatException);
    expect(() => SalesService.parsePaise('-5'), throwsFormatException);
    expect(() => SalesService.parseQty('1.0001'), throwsFormatException);
  });

  test('historical sales template validates CSV without writing a DB', () {
    final db = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: 'unused-in-parser-test',
      databaseKey: 'unused-in-parser-test',
    );
    final parser = DataImportService(db);
    final valid = parser.inspectSalesHistory(
      'Sales_History.csv', parser.salesHistoryCsvSample());
    expect(valid.valid, true);
    expect(valid.rows.length, 1);
    expect(valid.rows.first['sale_no'], 'BILL-001');
    expect(valid.rows.first['posted_date'], '2026-01-10');

    final invalid = parser.inspectSalesHistory('bad.csv',
      Uint8List.fromList(utf8.encode('sale_no,other\nA,B')));
    expect(invalid.valid, false);
    expect(invalid.errors, isNotEmpty);

    final noncash = parser.inspectSalesHistory('history.csv',
      Uint8List.fromList(utf8.encode(
        'sale_no,posted_date,item_code,qty,unit_price,discount,tax,customer_phone,payment_method,paid_amount\n'
        'BILL-002,2026-01-10,ITEM,1,15.00,0,0,,UPI,15.00\n',
      )));
    expect(noncash.valid, false);
    expect(noncash.errors.first, contains('CASH'));
  });

  final sales = SalesSnapshot(
    products: const [],
    bills: [
      <String, Object?>{
        'sale_id': 1,
        'sale_no': 'TEST-1',
        'status': 'POSTED',
        'posted_at_ms': SalesService.istTodayStartMs + 1000,
        'total_paise': 2500,
        'paid_paise': 1000,
      },
      <String, Object?>{
        'sale_id': 2, 'sale_no': 'DRAFT-1',
        'status': 'DRAFT', 'total_paise': 9999,
        'paid_paise': 0,
      },
    ],
  );

  test('drafts are not counted as sales or credit balances', () {
    expect(sales.posted, hasLength(1));
    expect(sales.drafts, hasLength(1));
    expect(sales.todayCount, 1);
    expect(sales.todayTotal, 2500);
    expect(sales.outstanding, 1500);
  });

  testWidgets('sales overview only displays branch snapshot KPIs',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SalesOverviewPage(
        snapshot: sales, onOpen: (_) {})),
    ));
    expect(find.text('Sales overview'), findsOneWidget);
    expect(find.text("Today's Sales"), findsOneWidget);
    expect(find.text('₹25.00'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('quotation page never suggests quotes were posted',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: SalesQuotationOrdersPage()),
    ));
    expect(find.text('Quotations & Orders'), findsOneWidget);
    expect(find.text('Quotation / Estimate'), findsOneWidget);
    expect(find.textContaining('Not available for saving yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
