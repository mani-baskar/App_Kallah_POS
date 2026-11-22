import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/common/app_data_provider.dart';
import '../../core/database/app_database.dart';
import '../../ui_kit/ui_kit.dart';
import 'orders_service.dart';
import 'orders_overview_page.dart';
import 'orders_new_order_page.dart';
import 'orders_live_orders_page.dart';
import 'orders_tables_page.dart';
import 'orders_kitchen_page.dart';
import 'orders_management_page.dart';
import 'orders_history_page.dart';

/// Orders has one entry point; the application's existing shell owns the menu.
class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key, required this.database});
  final AppDatabase database;

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  late final OrdersService _service = OrdersService(widget.database);
  late Future<OrdersSnapshot> _snapshot = _service.load();
  String _selected = 'overview';
  int? _editingId;
  int? _editingVersion;
  int? _editingTable;

  static const _tabs = <UiItem<void>>[
    UiItem(id: 'overview', title: 'Overview',
        icon: Icons.dashboard_outlined),
    UiItem(id: 'new', title: 'New Order',
        icon: Icons.add_shopping_cart_outlined),
    UiItem(id: 'live', title: 'Live Orders',
        icon: Icons.receipt_long_outlined),
    UiItem(id: 'tables', title: 'Tables & Seating',
        icon: Icons.table_restaurant_outlined),
    UiItem(id: 'kitchen', title: 'Kitchen / KOT',
        icon: Icons.soup_kitchen_outlined),
    UiItem(id: 'management', title: 'Order Management',
        icon: Icons.swap_horiz_outlined),
    UiItem(id: 'history', title: 'Order History',
        icon: Icons.history_outlined),
  ];
  List<UiItem<void>> _ordered = List<UiItem<void>>.of(_tabs);
  static const _featureAliases = <String, List<String>>{
    'overview': ['overview'],
    'new': ['new_order', 'neworder', 'new'],
    'live': ['live_orders', 'liveorders', 'live'],
    'tables': ['tables', 'tables_seating', 'tablesseating', 'table_seating'],
    'kitchen': ['kitchen', 'kitchen_kot', 'kitchenkot'],
    'management': ['management', 'order_management', 'ordermanagement'],
    'history': ['history', 'order_history', 'orderhistory'],
  };

  Set<String> _enabledSubmodules = <String>{};
  bool _permissionsLoaded = false;
  StreamSubscription<void>? _catalogSubscription;

  List<UiItem<void>> get _visibleTabs => _ordered
      .where((tab) => _enabledSubmodules.contains(tab.id))
      .toList(growable: false);

  @override
  void initState() {
    super.initState();
    _catalogSubscription =
        AppDataProvider.shared.catalogChanges.listen((_) => _loadPermissions());
    _loadOrder();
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
        'orders',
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

  Future<void> _loadOrder() async {
    try {
      final stored = await AppDataProvider.shared.read('ui.orders.tabs');
      if (!mounted || stored is! List<String>) return;
      final byId = {for (final tab in _tabs) tab.id: tab};
      final ids = <String>['overview'];
      for (final id in stored) {
        if (id != 'overview' && byId.containsKey(id) &&
            !ids.contains(id)) ids.add(id);
      }
      for (final tab in _tabs) {
        if (!ids.contains(tab.id)) ids.add(tab.id);
      }
      setState(() => _ordered = [
        for (final id in ids) byId[id]!,
      ]);
    } catch (_) {
      // Preferences cannot block local order entry.
    }
  }

  void _reorder(List<UiItem<void>> incoming) {
    final visibleIds = _visibleTabs.map((tab) => tab.id).toSet();
    final rest = incoming.where((item) => item.id != 'overview').toList();
    var next = 0;
    final reordered = <UiItem<void>>[
      for (final current in _ordered)
        if (current.id == 'overview') current
        else if (visibleIds.contains(current.id)) rest[next++] else current,
    ];
    setState(() => _ordered = reordered);
    AppDataProvider.shared.write('ui.orders.tabs',
      data: reordered.map((tab) => tab.id).toList(),
    ).catchError((Object error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to save tab order: ' + error.toString())));
    });
  }

  void _refresh({String? tab}) {
    setState(() {
      _snapshot = _service.load();
      if (tab != null) _selected = tab;
    });
  }

  void _edit(Map<String, Object?> order) {
    setState(() {
      _editingId = OrdersService.number(order['sale_id']);
      _editingVersion = OrdersService.number(order['row_version']);
      _editingTable = order['resource_id'] as int?;
      _selected = 'new';
    });
  }

  Widget _page(OrdersSnapshot data, UiItem<void> item) {
    switch (item.id) {
      case 'overview':
        return OrdersOverviewPage(snapshot: data,
          onOpen: (id) => setState(() => _selected = id));
      case 'new':
        return OrdersNewOrderPage(
          key: ValueKey('orders-edit-' + (_editingId?.toString() ?? 'new')),
          snapshot: data, service: _service,
          editingOrderId: _editingId,
          editingVersion: _editingVersion,
          editingTableId: _editingTable,
          onSaved: () {
            _editingId = null;
            _editingVersion = null;
            _editingTable = null;
            _refresh(tab: 'live');
          },
          onCancelEdit: () {
            setState(() {
              _editingId = null;
              _editingVersion = null;
              _editingTable = null;
              _selected = 'live';
            });
          },
        );
      case 'live':
        return OrdersLiveOrdersPage(snapshot: data, service: _service,
          onEdit: _edit, onChanged: () => _refresh(tab: 'live'));
      case 'tables':
        return OrdersTablesPage(snapshot: data, service: _service,
          onChanged: () => _refresh(tab: 'tables'));
      case 'kitchen':
        return OrdersKitchenPage(snapshot: data, service: _service,
          onChanged: () => _refresh(tab: 'kitchen'));
      case 'management':
        return OrdersManagementPage(snapshot: data, service: _service,
          onChanged: () => _refresh(tab: 'management'));
      case 'history':
        return OrdersHistoryPage(snapshot: data, service: _service);
      default:
        return const Center(child: Text('Unknown Orders section'));
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<OrdersSnapshot>(
    future: _snapshot,
    builder: (context, result) {
      if (result.hasError) {
        return Center(child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 36),
            const SizedBox(height: 12),
            Padding(padding: const EdgeInsets.all(16),
              child: Text('Orders unavailable: ' + result.error.toString(),
                textAlign: TextAlign.center)),
            FilledButton.icon(onPressed: _refresh,
              icon: const Icon(Icons.refresh), label: const Text('Retry')),
          ],
        ));
      }
      if (!result.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      if (!_permissionsLoaded) {
        return const Center(child: CircularProgressIndicator());
      }
      final visibleTabs = _visibleTabs;
      if (visibleTabs.isEmpty) return const SizedBox.shrink();
      return LayoutBuilder(builder: (context, constraints) {
        final height = constraints.maxHeight.isFinite
            ? (constraints.maxHeight - 56).clamp(160.0, 3000.0).toDouble()
            : 480.0;
        return UiSubModuleNavigation<void>(
          key: const ValueKey('orders-submodules'),
          items: visibleTabs,
          style: UiSubModuleStyle.iconLabelTabs, // existing Template 03
          selectedId: _selected,
          contentHeight: height,
          onChanged: (tab) => setState(() => _selected = tab.id),
          onReorder: _reorder,
          pageBuilder: (_, tab) => _page(result.requireData, tab),
        );
      });
    },
  );
}
