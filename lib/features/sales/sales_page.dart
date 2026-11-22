import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/common/app_data_provider.dart';
import '../../core/database/app_database.dart';
import '../../ui_kit/ui_kit.dart';
import 'sales_service.dart';
import 'sales_overview_page.dart';
import 'sales_new_bill_page.dart';
import 'sales_quotation_orders_page.dart';
import 'sales_hold_recurring_page.dart';
import 'sales_history_page.dart';
import 'sales_payments_page.dart';
import 'sales_bulk_import_page.dart';

class SalesPage extends StatefulWidget {
  const SalesPage({super.key, required this.database});
  final AppDatabase database;
  @override
  State<SalesPage> createState() => _SalesPageState();
}

class _SalesPageState extends State<SalesPage> {
  late final SalesService _service = SalesService(widget.database);
  late Future<SalesSnapshot> _snapshot = _service.load();
  String _selected = 'overview';
  int? _resumeId;
  int _billRevision = 0;

  static const _tabs = <UiItem<void>>[
    UiItem(id: 'overview', title: 'Overview', icon: Icons.dashboard_outlined),
    UiItem(id: 'billing', title: 'New Billing', icon: Icons.point_of_sale),
    UiItem(id: 'quotation', title: 'Quotations & Orders',
        icon: Icons.request_quote_outlined),
    UiItem(id: 'hold', title: 'Hold & Recurring',
        icon: Icons.pause_circle_outline),
    UiItem(id: 'history', title: 'Bill History', icon: Icons.receipt_long_outlined),
    UiItem(id: 'payments', title: 'Payments & Credit',
        icon: Icons.payments_outlined),
    UiItem(id: 'import', title: 'Bulk Import',
        icon: Icons.upload_file_outlined),
  ];
  List<UiItem<void>> _order = List.of(_tabs);
  static const _featureAliases = <String, List<String>>{
    'overview': ['overview'],
    'billing': ['billing', 'new_sale', 'newsale', 'new_billing', 'newbilling'],
    'quotation': ['quotation', 'quotations_orders', 'quotationsorders', 'quotation_orders'],
    'hold': ['hold', 'hold_recurring', 'holdrecurring', 'held_bills'],
    'history': ['history', 'sales_history', 'saleshistory', 'bill_history', 'billhistory'],
    'payments': ['payments', 'payments_credit', 'paymentscredit'],
    'import': ['import', 'bulk_import', 'bulkimport'],
  };

  Set<String> _enabledSubmodules = <String>{};
  bool _permissionsLoaded = false;
  StreamSubscription<void>? _catalogSubscription;

  List<UiItem<void>> get _visibleTabs => _order
      .where((tab) => _enabledSubmodules.contains(tab.id))
      .toList(growable: false);

  @override
  void initState() {
    super.initState();
    _catalogSubscription =
        AppDataProvider.shared.catalogChanges.listen((_) => _loadPermissions());
    _restoreOrder();
    _loadPermissions();
  }

  @override
  void dispose() {
    _catalogSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadPermissions() async {
    try {
      final enabled = await AppDataProvider.shared.readEnabledSubmodules(
        'sales',
        _featureAliases,
      );
      if (!mounted) return;
      setState(() {
        _enabledSubmodules = enabled;
        _permissionsLoaded = true;
        if (!_enabledSubmodules.contains(_selected)) {
          final visible = _visibleTabs;
          _selected = visible.isEmpty ? '' : visible.first.id;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _enabledSubmodules = <String>{};
        _permissionsLoaded = true;
        _selected = '';
      });
    }
  }

  Future<void> _restoreOrder() async {
    try {
      final ids = await AppDataProvider.shared.read('ui.sales.tabs');
      if (!mounted || ids is! List<String>) return;
      final byId = {for (final tab in _tabs) tab.id: tab};
      setState(() => _order = [for (final id in ids) byId[id]!]);
    } catch (_) {
      // Damaged or missing local UI preferences must never block billing.
    }
  }

  void _reorder(List<UiItem<void>> items) {
    final visibleIds = _visibleTabs.map((tab) => tab.id).toSet();
    var next = 0;
    final reordered = <UiItem<void>>[
      for (final current in _order)
        if (visibleIds.contains(current.id)) items[next++] else current,
    ];
    setState(() => _order = reordered);
    AppDataProvider.shared.write('ui.sales.tabs',
      data: reordered.map((e) => e.id).toList()).catchError((Object error) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Tab order not saved: $error')));
      });
  }

  void _refresh() => setState(() => _snapshot = _service.load());
  void _billSaved() => setState(() {
    _resumeId = null;
    _billRevision++;
    _snapshot = _service.load();
  });
  void _resume(int id) => setState(() {
    _resumeId = id;
    _billRevision++;
    _selected = 'billing';
  });

  Widget _content(SalesSnapshot data, UiItem<void> item) =>
      switch (item.id) {
        'overview' => SalesOverviewPage(snapshot: data,
            onOpen: (id) => setState(() => _selected = id)),
        'billing' => SalesNewBillPage(
            key: ValueKey('sales-bill-$_billRevision'),
            service: _service, snapshot: data, draftSaleId: _resumeId,
            onSaved: _billSaved),
        'quotation' => const SalesQuotationOrdersPage(),
        'hold' => SalesHoldRecurringPage(service: _service,
            snapshot: data, onResume: _resume, onSaved: _refresh),
        'history' => SalesHistoryPage(service: _service, snapshot: data),
        'payments' => SalesPaymentsPage(service: _service,
            snapshot: data, onSaved: _refresh),
        'import' => SalesBulkImportPage(database: widget.database,
            service: _service, onSaved: _refresh),
        _ => const Center(child: Text('Unknown Sales tab')),
      };

  @override
  Widget build(BuildContext context) => FutureBuilder<SalesSnapshot>(
    future: _snapshot,
    builder: (context, state) {
      if (state.hasError) return Center(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.warning_amber_outlined, size: 35),
          Padding(padding: const EdgeInsets.all(12),
            child: Text('Sales unavailable: '+state.error.toString())),
          OutlinedButton.icon(onPressed: _refresh,
            icon: const Icon(Icons.refresh), label: const Text('Retry')),
        ],
      ));
      if (!state.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      if (!_permissionsLoaded) {
        return const Center(child: CircularProgressIndicator());
      }
      final visibleTabs = _visibleTabs;
      if (visibleTabs.isEmpty) return const SizedBox.shrink();
      return LayoutBuilder(builder: (context, box) =>
        UiSubModuleNavigation<void>(
          key: const ValueKey('sales-submodules'),
          items: visibleTabs, style: UiSubModuleStyle.iconLabelTabs,
          contentHeight: box.maxHeight.isFinite ?
              (box.maxHeight - 56).clamp(160.0, 3000.0).toDouble() : 480.0,
          selectedId: _selected,
          onChanged: (item) => setState(() => _selected = item.id),
          onReorder: _reorder,
          pageBuilder: (_, tab) => _content(state.requireData, tab),
        ),
      );
    },
  );
}
