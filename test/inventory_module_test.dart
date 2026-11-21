import 'package:app_kallah_pos/features/inventory/inventory_service.dart';
import 'package:app_kallah_pos/features/inventory/inventory_overview_page.dart';
import 'package:app_kallah_pos/features/inventory/inventory_reorder_alerts_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _sample = InventorySnapshot(
  products: [
    <String, Object?>{
      'item_id': 1, 'branch_item_id': 11, 'item_name': 'Tea',
      'item_code': 'TEA', 'unit_code': 'PCS', 'qty_milli': 2500,
      'cost_price_paise': 1000, 'reorder_level_milli': 3000,
    },
    <String, Object?>{
      'item_id': 2, 'branch_item_id': 12, 'item_name': 'Bun',
      'item_code': 'BUN', 'unit_code': 'PCS', 'qty_milli': 0,
      'cost_price_paise': 2000, 'reorder_level_milli': 5000,
    },
    <String, Object?>{
      'item_id': 3, 'branch_item_id': null, 'item_name': 'Not stocked',
      'item_code': 'OTHER', 'unit_code': 'PCS', 'qty_milli': 0,
      'cost_price_paise': 5000, 'reorder_level_milli': 0,
    },
  ],
  units: const [],
  categories: const [],
  movements: const [],
);

void main() {
  test('stock balance uses fixed milli units and preserves negatives', () {
    expect(InventoryService.parseMilli('2.500'), 2500);
    expect(InventoryService.parseMilli('10'), 10000);
    expect(InventoryService.parseMilli('0.001'), 1);
    expect(InventoryService.quantity(-500), '-0.5');
    expect(InventoryService.quantity(12345), '12.345');
    expect(() => InventoryService.parseMilli('-1'), throwsFormatException);
    expect(() => InventoryService.parseMilli('1.0005'), throwsFormatException);
    expect(() => InventoryService.parseMilli('abc'), throwsFormatException);
  });

  test('branch stock and low alerts exclude unpriced tenant products', () {
    expect(_sample.stocked, hasLength(2));
    expect(_sample.lowStock, hasLength(2));
    expect(_sample.totalValuePaise, 2500);
  });

  testWidgets('overview displays current stock KPIs', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: InventoryOverviewPage(snapshot: _sample)),
    ));
    expect(find.text('Inventory overview'), findsOneWidget);
    expect(find.text('Stock Value'), findsOneWidget);
    expect(find.text('₹25.00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('alerts suggest a top-up without recording a purchase',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: InventoryReorderAlertsPage(snapshot: _sample)),
    ));
    expect(find.text('Reorder & Alerts'), findsOneWidget);
    expect(find.text('Tea'), findsOneWidget);
    expect(find.text('Bun'), findsOneWidget);
    expect(find.text('Not stocked'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
