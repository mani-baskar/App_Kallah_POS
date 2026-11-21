import 'package:flutter/material.dart';

import '../../core/common/app_data_provider.dart';
import '../../core/database/app_database.dart';
import '../../ui_kit/ui_kit.dart';
import 'inventory_service.dart';
import 'inventory_overview_page.dart';
import 'inventory_products_page.dart';
import 'inventory_categories_units_page.dart';
import 'inventory_stock_balance_page.dart';
import 'inventory_count_adjustment_page.dart';
import 'inventory_stock_ledger_page.dart';
import 'inventory_reorder_alerts_page.dart';

/// Inventory's only entry point. The shared app shell owns headers and menu.
class InventoryPage extends StatefulWidget {
  const InventoryPage({super.key, required this.database});

  final AppDatabase database;

  @override
  State<InventoryPage> createState() => _InventoryPageState();
}

class _InventoryPageState extends State<InventoryPage> {
  late final InventoryService _service = InventoryService(widget.database);
  late Future<InventorySnapshot> _snapshot = _service.load();
  String _selectedId = 'overview';

  static const _tabs = <UiItem<void>>[
    UiItem(id: 'overview', title: 'Overview',
        icon: Icons.dashboard_outlined),
    UiItem(id: 'products', title: 'Products',
        icon: Icons.inventory_2_outlined),
    UiItem(id: 'categories', title: 'Categories & Units',
        icon: Icons.category_outlined),
    UiItem(id: 'balance', title: 'Stock Balance',
        icon: Icons.inventory_outlined),
    UiItem(id: 'count', title: 'Count & Adjust',
        icon: Icons.fact_check_outlined),
    UiItem(id: 'ledger', title: 'Stock Ledger',
        icon: Icons.history_outlined),
    UiItem(id: 'alerts', title: 'Reorder & Alerts',
        icon: Icons.notification_important_outlined),
  ];

  List<UiItem<void>> _ordered = List<UiItem<void>>.of(_tabs);

  @override
  void initState() {
    super.initState();
    _loadOrder();
  }

  Future<void> _loadOrder() async {
    try {
      final saved = await AppDataProvider.shared.read('ui.inventory.tabs');
      if (!mounted || saved is! List<String>) return;
      final known = {for (final tab in _tabs) tab.id: tab};
      final ids = <String>[];
      for (final id in saved) {
        if (known.containsKey(id) && !ids.contains(id)) ids.add(id);
      }
      for (final tab in _tabs) {
        if (!ids.contains(tab.id)) ids.add(tab.id);
      }
      setState(() {
        _ordered = [for (final id in ids) known[id]!];
      });
    } catch (_) {
      // Corrupt/absent device preference must not block local stock work.
    }
  }

  void _reorder(List<UiItem<void>> tabs) {
    setState(() => _ordered = List<UiItem<void>>.of(tabs));
    AppDataProvider.shared.write(
      'ui.inventory.tabs', data: tabs.map((tab) => tab.id).toList(),
    ).catchError((Object error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save tab order: $error')),
      );
    });
  }

  void _refresh() => setState(() => _snapshot = _service.load());

  Widget _content(InventorySnapshot data, UiItem<void> tab) {
    switch (tab.id) {
      case 'overview':
        return InventoryOverviewPage(snapshot: data);
      case 'products':
        return InventoryProductsPage(
          snapshot: data, service: _service, onSaved: _refresh,
        );
      case 'categories':
        return InventoryCategoriesUnitsPage(
          snapshot: data, service: _service, onSaved: _refresh,
        );
      case 'balance':
        return InventoryStockBalancePage(snapshot: data);
      case 'count':
        return InventoryCountAdjustmentPage(
          snapshot: data, service: _service, onSaved: _refresh,
        );
      case 'ledger':
        return InventoryStockLedgerPage(snapshot: data);
      case 'alerts':
        return InventoryReorderAlertsPage(snapshot: data);
      default:
        return const Center(child: Text('Unknown Inventory tab'));
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<InventorySnapshot>(
    future: _snapshot,
    builder: (context, result) {
      if (result.hasError) {
        return Center(child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.warning_amber_outlined, size: 36),
            const SizedBox(height: 12),
            Text('Inventory unavailable: ${result.error}',
              textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _refresh, icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ]),
        ));
      }
      if (!result.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final data = result.requireData;
      return LayoutBuilder(builder: (context, constraints) {
        // Template 03 header: 56 px. Content fills the remaining workspace.
        final contentHeight = constraints.maxHeight.isFinite
            ? (constraints.maxHeight - 56).clamp(160.0, 3000.0).toDouble()
            : 480.0;
        return UiSubModuleNavigation<void>(
          key: const ValueKey('inventory-submodules'),
          items: _ordered,
          style: UiSubModuleStyle.iconLabelTabs,
          selectedId: _selectedId,
          contentHeight: contentHeight,
          onChanged: (tab) => setState(() => _selectedId = tab.id),
          onReorder: _reorder,
          pageBuilder: (_, tab) => _content(data, tab),
        );
      });
    },
  );
}
