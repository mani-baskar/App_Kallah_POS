import 'package:app_kallah_pos/core/common/module_foundation/module_foundation.dart';
import 'package:app_kallah_pos/core/database/app_database.dart';
import 'package:app_kallah_pos/features/cash/cash_service.dart';
import 'package:app_kallah_pos/features/orders/orders_service.dart';
import 'package:app_kallah_pos/features/returns/returns_service.dart';
import 'package:app_kallah_pos/features/sales/sales_new_bill_page.dart';
import 'package:app_kallah_pos/features/sales/sales_quotation_builder_page.dart';
import 'package:app_kallah_pos/features/sales/sales_service.dart';
import 'package:app_kallah_pos/features/sales/sales_filter.dart';
import 'package:app_kallah_pos/features/sales/sales_history_page.dart';
import 'package:app_kallah_pos/features/sales/sales_overview_page.dart';
import 'package:app_kallah_pos/ui_kit/analytics_filter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _PricingSalesService extends SalesService {
  _PricingSalesService({this.rates = const {}})
    : super(
        AppDatabase(
          databasePath: inMemoryDatabasePath,
          databaseKey: 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=',
          databaseFactory: databaseFactoryFfi,
        ),
      );
  final Map<int, Map<int, ({int pricePaise, int version})>> rates;
  @override
  Future<Map<int, ({int pricePaise, int version})>> customerPrices(
    int customerId,
  ) async => rates[customerId] ?? {};
}

class _EditPaymentSalesService extends _PricingSalesService {
  int editRequests = 0;
  String? requestedMethod;
  int? requestedHeader;

  @override
  Future<Map<String, Object?>> billHeader(int saleId) async {
    requestedHeader = saleId;
    return {
      'sale_id': saleId,
      'sale_no': 'POS-A0501-fixture',
      'customer_id': 7,
      'status': 'POSTED',
      'discount_paise': 0,
      'posted_at_ms': DateTime.now().millisecondsSinceEpoch,
    };
  }

  @override
  Future<List<Map<String, Object?>>> billLines(int saleId) async => [
    {
      'item_id': 1,
      'qty_milli': 1000,
      'unit_price_paise': 1500,
      'discount_paise': 0,
    },
  ];

  @override
  Future<List<Map<String, Object?>>> billPayments(int saleId) async => [
    {'method': 'CASH', 'direction': 'IN', 'payment_status': 'CONFIRMED'},
  ];

  @override
  Future<void> editPostedBill({
    required int saleId,
    required List<SalesLineInput> lines,
    int? customerId,
    int billDiscountPaise = 0,
    int? billDateMs,
    String? paymentMethod,
  }) async {
    editRequests++;
    requestedMethod = paymentMethod;
    // Stop after the request, so this UI test never opens a printer or writes data.
    throw StateError('Test edit request captured');
  }
}

SalesService _fakeSalesService() => _PricingSalesService();

Future<void> _selectFilterGroup(WidgetTester tester, String key) async {
  await tester.pumpAndSettle();
  final target = find.byKey(ValueKey('filter-group-$key'));
  final scrollable = find.descendant(
    of: find.byKey(const ValueKey('analytics-filter-groups')),
    matching: find.byType(Scrollable),
  );
  await tester.scrollUntilVisible(
    target,
    key == 'product' ? -150 : 150,
    scrollable: scrollable,
  );
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

List<Map<String, Object?>> _filterFacts() {
  final now = DateTime.now().millisecondsSinceEpoch;
  return [
    for (final row in [
      (11, 'Butter Bun', 1, 'Bakery', 7, 'Ravi', 'CASH'),
      (12, 'Tea', 2, 'Drinks', 8, 'Meena', 'UPI'),
      (13, 'Bread', 1, 'Bakery', 8, 'Meena', 'CASH'),
    ])
      {
        'item_id': row.$1,
        'item_name': row.$2,
        'category_id': row.$3,
        'category_name': row.$4,
        'customer_id': row.$5,
        'customer_name': row.$6,
        'payment_methods': row.$7,
        'total_paise': 2000,
        'paid_paise': 2000,
        'pending_paise': 0,
        'bill_time_ms': now,
      },
  ];
}

class _FilterSalesService extends _PricingSalesService {
  Set<int> requestedCustomers = {};
  int? requestedFromMs;
  int? requestedToMs;
  bool failQuery = false;

  List<Map<String, Object?>> get testBills => [
    for (var i = 1; i <= 30; i++)
      {
        'sale_id': i,
        'sale_no': 'POS-A${i.toString().padLeft(4, '0')}-fixture',
        'status': 'POSTED',
        'customer_id': i == 1 ? 7 : 8,
        'customer_name': i == 1 ? 'Ravi' : 'Meena',
        'total_paise': 2000,
        'paid_paise': 2000,
        'pending_paise': 0,
        'posted_at_ms': DateTime.now().millisecondsSinceEpoch,
      },
  ];

  @override
  Future<List<Map<String, Object?>>> loadSalesFilterRows() async =>
      _filterFacts();

  @override
  Future<SalesOverviewAnalytics> queryOverviewAnalytics({
    int? fromMs,
    int? toMs,
    Set<int> itemIds = const {},
    Set<int> categoryIds = const {},
    Set<int> customerIds = const {},
    bool historyOnly = false,
    Set<String> paymentModes = const {},
  }) async {
    requestedCustomers = customerIds;
    requestedFromMs = fromMs;
    requestedToMs = toMs;
    if (failQuery) throw StateError('Synthetic read failure');
    return SalesOverviewAnalytics(
      billCount: customerIds.contains(7) ? 1 : 30,
      matchingBills: customerIds.contains(7) ? [testBills.first] : testBills,
    );
  }
}

ModulePolicySnapshot _allowAllSalesPolicy() => ModulePolicySnapshot(
  moduleCode: 'sales',
  tenantUid: 'ten-1',
  branchId: 1,
  branchUid: 'br-1',
  branchName: 'Ponmalar Bakery',
  branchCode: 'B34',
  deviceId: 1,
  deviceLocked: false,
  moduleEnabled: true,
  actorUserId: 1,
  actorRoleCode: 'OWNER',
  planName: 'Diamond',
  hasWriteLease: true,
  writeLeaseExpired: false,
  writeLeasePolicyRevision: '1',
  writeLeaseInstallationUid: 'inst-1',
  writeLeaseFunctions: SalesFunctionKeys.all.toSet(),
  enabledFeatures: SalesFunctionKeys.all.toSet(),
  disabledFeatures: const <String>{},
  planLimits: const <String, int>{},
  hasCanonicalKeysSeeded: true,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Shared filters narrow category products and customer descendants', () {
    final data = SalesFilterData.fromRows(_filterFacts());
    AnalyticsFilterGroup group(String key) =>
        data.groups.singleWhere((group) => group.key == key);
    const selection = AnalyticsFilterSelection(
      selectedByGroup: {
        'category': {'1'},
      },
    );
    expect(data.optionsFor(group('product'), selection).map((o) => o.id), [
      '13',
      '11',
    ]);
    final normalized = data.normalize(
      selection.copyWith(
        selectedByGroup: {
          'category': {'1'},
          'product': {'11'},
          'customer': {'8'},
        },
      ),
    );
    expect(normalized.selectedFor('product'), isEmpty);
    expect(normalized.selectedFor('category'), {'1'});
    expect(data.optionsFor(group('product'), normalized).map((o) => o.id), [
      '13',
    ]);
    final ravi = data.normalize(
      selection.copyWith(
        selectedByGroup: {
          'customer': {'7'},
          'category': {'2'},
          'product': {'12'},
          'payment': {'UPI'},
        },
      ),
    );
    expect(ravi.selectedFor('category'), isEmpty);
    expect(ravi.selectedFor('product'), isEmpty);
    expect(ravi.selectedFor('payment'), isEmpty);
    expect(data.optionsFor(group('category'), ravi).map((o) => o.id), ['1']);
  });

  test(
    'Page configuration omits groups and filters period without losing data',
    () {
      final rows = _filterFacts();
      rows.last['bill_time_ms'] = DateTime.now()
          .add(const Duration(days: 2))
          .millisecondsSinceEpoch;
      final data = SalesFilterData.fromRows(
        rows,
        visibleGroups: {'category', 'product'},
      );
      expect(data.groups.map((g) => g.key), ['product', 'category']);
      final selection = data.normalize(
        const AnalyticsFilterSelection(
          selectedByGroup: {
            'customer': {'7'},
            'product': {'13'},
          },
        ),
      );
      expect(selection.selectedByGroup, isEmpty);
      final all = data.normalize(
        const AnalyticsFilterSelection(
          datePreset: AnalyticsDatePreset.allTime,
          selectedByGroup: {
            'product': {'13'},
          },
        ),
      );
      expect(all.selectedFor('product'), {'13'});
      expect(
        all.activeCount(defaultDatePreset: AnalyticsDatePreset.allTime),
        1,
      );
    },
  );

  testWidgets('Shared filter UI prunes product when customer changes', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final data = SalesFilterData.fromRows(_filterFacts());
    await tester.pumpWidget(
      MaterialApp(
        home: AnalyticsFilterPage(
          title: 'Sales Filters',
          groups: data.groups,
          records: data.records,
          initial: const AnalyticsFilterSelection(),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('filter-group-category')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('filter-option-category-1')));
    await tester.tap(find.byKey(const ValueKey('filter-group-product')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('filter-option-product-12')),
      findsNothing,
    );
    await tester.tap(find.byKey(const ValueKey('filter-option-product-11')));
    await _selectFilterGroup(tester, 'customer');
    await tester.tap(find.byKey(const ValueKey('filter-option-customer-8')));
    await _selectFilterGroup(tester, 'product');
    expect(
      find.byKey(const ValueKey('filter-option-product-11')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('filter-option-product-13')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  for (final size in [const Size(390, 844), const Size(1280, 800)]) {
    testWidgets(
      'Bill History pinned filter and existing status controls at $size',
      (tester) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final service = _FilterSalesService();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SalesHistoryPage(
                service: service,
                snapshot: SalesSnapshot(
                  policy: _allowAllSalesPolicy(),
                  products: const [],
                  deviceLetter: 'A',
                  bills: [
                    ...service.testBills,
                    {...service.testBills.first, 'sale_id': 99, 'sale_no': 'POS-B0001-test'},
                    {...service.testBills.first, 'sale_id': 100, 'sale_no': 'POS-A0100-test', 'posting_device_id': 2},
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('BA0001'), findsOneWidget);
        await tester.tap(find.text('Other Devices'));
        await tester.pumpAndSettle();
        expect(find.text('BB0001'), findsOneWidget);
        expect(find.text('BA0100'), findsOneWidget);
        expect(find.text('BA0001'), findsNothing);
        await tester.tap(find.text('This Device'));
        await tester.pumpAndSettle();
        final action = find.byKey(const ValueKey('sales-history-filter-btn'));
        final before = tester.getRect(action);
        await tester.drag(find.byType(ListView).last, const Offset(0, -700));
        await tester.pumpAndSettle();
        expect(tester.getRect(action), before);
        await tester.tap(action);
        await tester.pumpAndSettle();
        await _selectFilterGroup(tester, 'customer');
        await tester.tap(
          find.byKey(const ValueKey('filter-option-customer-7')),
        );
        await tester.tap(find.byKey(const ValueKey('analytics-filter-submit')));
        await tester.pumpAndSettle();
        expect(service.requestedCustomers, {7});
        expect(service.requestedFromMs, isNull);
        expect(service.requestedToMs, isNull);
        expect(find.text('BA0001'), findsOneWidget);
        expect(find.text('BA0002'), findsNothing);
        expect(find.widgetWithText(ChoiceChip, 'Paid'), findsOneWidget);
        expect(find.byTooltip('Compact list'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('History reset restores All Time and read failures show Retry', (
    tester,
  ) async {
    final service = _FilterSalesService();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SalesHistoryPage(
            service: service,
            snapshot: SalesSnapshot(
              policy: _allowAllSalesPolicy(),
              products: const [],
              bills: service.testBills,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sales-history-filter-btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('filter-date-today')));
    await tester.tap(find.byKey(const ValueKey('analytics-filter-reset')));
    service.failQuery = true;
    await tester.tap(find.byKey(const ValueKey('analytics-filter-submit')));
    await tester.pumpAndSettle();
    expect(
      find.text('Could not load matching bills. Please retry.'),
      findsOneWidget,
    );
    expect(find.text('BA0001'), findsNothing);
    service.failQuery = false;
    await tester.tap(find.widgetWithText(TextButton, 'Retry'));
    await tester.pumpAndSettle();
    expect(service.requestedFromMs, isNull);
    expect(service.requestedToMs, isNull);
    expect(find.text('Filters'), findsOneWidget);
  });

  testWidgets('Overview opens the shared dependent filter page', (
    tester,
  ) async {
    final service = _FilterSalesService();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SalesOverviewPage(
            service: service,
            snapshot: SalesSnapshot(
              policy: _allowAllSalesPolicy(),
              products: const [],
              bills: const [],
            ),
            onOpen: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sales-overview-filter-btn')));
    await tester.pumpAndSettle();
    expect(find.byType(AnalyticsFilterPage), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('filter-group-category')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('filter-option-category-2')));
    await tester.tap(find.byKey(const ValueKey('filter-group-product')));
    await tester.pumpAndSettle();
    expect(find.text('Tea'), findsOneWidget);
    expect(find.text('Butter Bun'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Page parameters can hide product and date filters', (
    tester,
  ) async {
    final data = SalesFilterData.fromRows(
      _filterFacts(),
      visibleGroups: {'customer'},
    );
    await tester.pumpWidget(
      MaterialApp(
        home: AnalyticsFilterPage(
          title: 'Customer Filters',
          groups: data.groups,
          records: data.records,
          initial: const AnalyticsFilterSelection(),
          showDatePresets: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('filter-group-customer')), findsOneWidget);
    expect(find.byKey(const ValueKey('filter-group-product')), findsNothing);
    expect(find.byKey(const ValueKey('filter-group-category')), findsNothing);
    expect(find.text('Period'), findsNothing);
    expect(find.text('Ravi'), findsOneWidget);
  });

  testWidgets('Editing an older filtered bill reloads its saved customer', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1100, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final service = _EditPaymentSalesService();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SalesNewBillPage(
            service: service,
            editSaleId: 501,
            onSaved: () {},
            snapshot: SalesSnapshot(
              policy: _allowAllSalesPolicy(),
              bills: const [],
              customers: const [
                {'party_id': 7, 'party_name': 'Ravi'},
              ],
              products: const [
                {
                  'item_id': 1,
                  'item_uid': 'bun',
                  'item_name': 'Butter Bun',
                  'item_code': 'BUN',
                  'item_type': 'PRODUCT',
                  'unit_code': 'PCS',
                  'selling_price_paise': 1500,
                  'is_available': 1,
                  'stock_milli': 10000,
                  'branch_item_id': 1,
                  'decimal_precision': 0,
                },
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(service.requestedHeader, 501);
    expect(find.text('Ravi'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Customer pricing long press updates totals and clears on walk-in',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1100, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final service = _PricingSalesService(
        rates: const {
          7: {1: (pricePaise: 1200, version: 1)},
        },
      );
      final snapshot = SalesSnapshot(
        policy: _allowAllSalesPolicy(),
        products: const [
          {
            'item_id': 1,
            'item_uid': 'bun',
            'item_code': 'BUN',
            'item_name': 'Butter Bun',
            'item_type': 'PRODUCT',
            'unit_code': 'PCS',
            'decimal_precision': 0,
            'selling_price_paise': 1500,
            'is_available': 1,
            'branch_item_id': 1,
            'stock_milli': 20000,
          },
        ],
        customers: const [
          {'party_id': 7, 'party_uid': 'cust-7', 'party_name': 'Ravi'},
        ],
        bills: const [],
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SalesNewBillPage(
              service: service,
              snapshot: snapshot,
              onSaved: () {},
              initialQuotation: const {
                'record_uid': 'q1',
                'party_uid': 'cust-7',
                'counterparty_ref': 'Ravi',
                'note': '{"lines":[{"item_id":1,"qty_milli":2000}]}',
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('\u20b9 24.00'), findsWidgets);
      final unit = find.byKey(const ValueKey('bill-unit-price-1'));
      await tester.longPress(unit);
      await tester.pumpAndSettle();
      final input = find.byKey(const ValueKey('customer-unit-price-input'));
      expect(input, findsOneWidget);
      await tester.enterText(input, '0');
      await tester.tap(find.text('Apply'));
      await tester.pump();
      expect(find.text('Enter a price greater than zero.'), findsOneWidget);
      await tester.enterText(input, '10');
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(find.text('\u20b9 20.00'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('bill-customer')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Walk in Customer').last);
      await tester.pumpAndSettle();
      expect(find.text('\u20b9 30.00'), findsWidgets);
      await tester.longPress(unit);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('customer-unit-price-input')),
        findsNothing,
      );
      expect(
        find.text(
          'Select an existing saved customer to edit their unit price.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('Changing an edited Cash bill to UPI requires confirmation', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1100, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final service = _EditPaymentSalesService();
    final snapshot = SalesSnapshot(
      policy: _allowAllSalesPolicy(),
      products: const [{
        'item_id': 1, 'item_uid': 'bun', 'item_code': 'BUN',
        'item_name': 'Butter Bun', 'item_type': 'PRODUCT', 'unit_code': 'PCS',
        'decimal_precision': 0, 'selling_price_paise': 1500,
        'is_available': 1, 'branch_item_id': 1, 'stock_milli': 20000,
      }],
      bills: const [{
        'sale_id': 42, 'sale_no': 'POS-B0042-example', 'status': 'POSTED',
        'total_paise': 1500,
      }],
    );
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SalesNewBillPage(
      service: service, snapshot: snapshot, editSaleId: 42, onSaved: () {},
    ))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('UPI').last);
    await tester.pumpAndSettle();
    expect(find.text('Change payment method?'), findsOneWidget);
    expect(find.textContaining('originally recorded as Cash'), findsOneWidget);
    expect(find.textContaining('full bill amount'), findsOneWidget);
    expect(service.editRequests, 0);

    await tester.tap(find.text('No'));
    await tester.pumpAndSettle();
    expect(find.text('Change payment method?'), findsNothing);
    expect(find.text('Butter Bun'), findsWidgets);
    expect(service.editRequests, 0);

    await tester.tap(find.text('UPI').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK, Process'));
    await tester.pumpAndSettle();
    expect(service.editRequests, 1);
    expect(service.requestedMethod, 'UPI');
  });

  test('same local sale id retains distinct originating bill codes', () {
    for (final letter in ['C', 'F', 'G']) {
      final row = {'sale_id': 34, 'sale_no': 'POS-${letter}0010-abcdef'};
      expect(SalesService.shortBillCode(row), 'B${letter}0010');
      expect(SalesService.shortBillCode(row, draft: true), 'H${letter}0010');
    }
  });

  test('shortBillCode & shortDocCode always return memorable max-5-char codes', () {
    expect(
      SalesService.shortBillCode({'sale_id': 1, 'status': 'POSTED'}),
      'B0001',
    );
    expect(
      SalesService.shortBillCode({'sale_id': 42, 'status': 'DRAFT'}),
      'H0042',
    );
    expect(
      SalesService.shortBillCode({'sale_id': 123456, 'status': 'POSTED'}).length,
      lessThanOrEqualTo(5),
    );
    expect(
      SalesService.shortDocCode({
        'step_kind': 'QUOTATION',
        'document_no': 'QUO001',
      }),
      'Q0001',
    );
    expect(
      SalesService.shortDocCode({
        'step_kind': 'PROFORMA',
        'document_no': 'PRF012',
      }),
      'P0012',
    );
  });

  test('Multi-device short codes prefix A, B, C across bills, drafts, quotes, orders, returns, and shifts', () {
    expect(ModuleFoundation.deviceIndexLetter(0), 'A');
    expect(ModuleFoundation.deviceIndexLetter(1), 'B');
    expect(ModuleFoundation.deviceIndexLetter(2), 'C');
    expect(ModuleFoundation.deviceIndexLetter(25), 'Z');
    expect(ModuleFoundation.deviceIndexLetter(26), 'AA');

    expect(
      SalesService.shortBillCode({'sale_id': 9, 'sale_no': 'POS-A0001-9f2e84', 'status': 'POSTED'}),
      'BA0001',
    );
    expect(
      SalesService.shortBillCode({'sale_id': 10, 'sale_no': 'POS-B0001-b3711c', 'status': 'POSTED'}),
      'BB0001',
    );
    expect(
      SalesService.shortBillCode({'sale_id': 11, 'sale_no': 'POS-C0004-c11111', 'status': 'DRAFT'}),
      'HC0004',
    );
    expect(
      SalesService.shortDocCode({'step_kind': 'QUOTATION', 'document_no': 'QB0002'}),
      'QB0002',
    );
    expect(
      SalesService.shortDocCode({'step_kind': 'PROFORMA', 'document_no': 'PC0003'}),
      'PC0003',
    );
    expect(
      OrdersService.shortOrderCode({'sale_id': 5, 'sale_no': 'ORD-B0001-a1b2c3'}),
      'OB0001',
    );
    expect(
      ReturnsService.shortReturnCode({'return_id': 5, 'return_no': 'RET-B0002'}),
      'RB0002',
    );
    expect(
      CashService.shortSessionCode({'cash_session_id': 5, 'cash_session_uid': 'cs-B0001-a1b2c3'}),
      'SB0001',
    );
  });

  test('decodeQuotationNote parses itemized JSON lines and plain legacy text', () {
    final jsonResult = SalesService.decodeQuotationNote(
      '{"note":"Urgent delivery","lines":[{"item_name":"Butter Bun","qty_milli":2000,"line_total_paise":3000}]}',
    );
    expect(jsonResult.note, 'Urgent delivery');
    expect(jsonResult.lines.length, 1);
    expect(jsonResult.lines.first['item_name'], 'Butter Bun');

    final legacy = SalesService.decodeQuotationNote('Plain text estimate note');
    expect(legacy.note, 'Plain text estimate note');
    expect(legacy.lines, isEmpty);
  });

  testWidgets('SalesQuotationBuilderPage adds catalog products and computes live total', (
    tester,
  ) async {
    final service = _fakeSalesService();
    final snapshot = SalesSnapshot(
      policy: _allowAllSalesPolicy(),
      products: const [
        {
          'item_id': 1,
          'item_uid': 'item-bun',
          'item_code': 'PRD001',
          'item_name': 'Butter Bun',
          'unit_code': 'BOX',
          'selling_price_paise': 1500,
          'category_code': 'SNACKS',
          'category_name': 'Snacks',
        },
        {
          'item_id': 2,
          'item_uid': 'item-tea',
          'item_code': 'PRD002',
          'item_name': 'Masala Tea',
          'unit_code': 'PCS',
          'selling_price_paise': 2000,
          'category_code': 'BEV',
          'category_name': 'Beverages',
        },
      ],
      bills: const [],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: SalesQuotationBuilderPage(
          service: service,
          snapshot: snapshot,
          initialKind: 'QUOTATION',
        ),
      ),
    );
    await tester.pump();

    // Tap Butter Bun twice (2 x ₹15 = ₹30) and Masala Tea once (₹20) => ₹50.00
    await tester.tap(find.byKey(const ValueKey('quote-prod-card-1')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('quote-prod-card-1')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('quote-prod-card-2')));
    await tester.pump();

    expect(find.text('₹50.00'), findsWidgets);
    expect(find.text('2 items'), findsOneWidget);
  });

  testWidgets('SalesNewBillPage pre-fills cart items & customer from initialQuotation', (
    tester,
  ) async {
    final service = _fakeSalesService();
    final snapshot = SalesSnapshot(
      policy: _allowAllSalesPolicy(),
      products: const [
        {
          'item_id': 1,
          'item_uid': 'item-bun',
          'item_code': 'PRD001',
          'item_name': 'Butter Bun',
          'item_type': 'PRODUCT',
          'unit_code': 'BOX',
          'decimal_precision': 0,
          'selling_price_paise': 1500,
          'is_available': 1,
          'branch_item_id': 1,
          'stock_milli': 20000,
          'category_code': 'SNACKS',
          'category_name': 'Snacks',
        },
      ],
      bills: const [],
      customers: const [
        {'party_id': 7, 'party_uid': 'cust-7', 'party_name': 'Ravi Kumar'},
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SalesNewBillPage(
            service: service,
            snapshot: snapshot,
            onSaved: () {},
            initialQuotation: const {
              'record_uid': 'quo-1',
              'step_kind': 'QUOTATION',
              'document_no': 'Q0001',
              'party_uid': 'cust-7',
              'counterparty_ref': 'Ravi Kumar',
              'note':
                  '{"note":"","lines":[{"item_id":1,"item_code":"PRD001","item_name":"Butter Bun","qty_milli":2000,"unit_price_paise":1500,"line_total_paise":3000}]}',
            },
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.textContaining('Converting Q0001'), findsOneWidget);
    expect(find.text('Ravi Kumar'), findsOneWidget);
    expect(find.text('₹ 30.00'), findsWidgets);
  });
}
