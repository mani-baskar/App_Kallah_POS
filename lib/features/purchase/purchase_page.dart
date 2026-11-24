import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/common/app_data_provider.dart';
import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';
import '../../ui_kit/ui_kit.dart';
import 'purchase_service.dart';

class PurchasePage extends StatefulWidget {
  const PurchasePage({super.key, required this.database, this.controller});
  final AppDatabase database;
  final ControllingEngine? controller;

  @override
  State<PurchasePage> createState() => _PurchasePageState();
}

class _PurchasePageState extends State<PurchasePage> {
  late final PurchaseService _service = PurchaseService(
    widget.database,
    controller: widget.controller,
  );
  late Future<PurchaseSnapshot> _snapshot = _service.load();
  PurchaseSnapshot? _lastData;
  String _selectedId = 'overview';
  StreamSubscription<void>? _sub;

  static const _tabs = <UiItem<void>>[
    UiItem(id: 'overview', title: 'Overview', icon: Icons.dashboard_outlined),
    UiItem(id: 'planning', title: 'Planning', icon: Icons.playlist_add_check_outlined),
    UiItem(id: 'orders', title: 'Purchase Orders', icon: Icons.description_outlined),
    UiItem(id: 'receipts', title: 'Receipts (GRN)', icon: Icons.inventory_outlined),
    UiItem(id: 'history', title: 'History', icon: Icons.history_outlined),
  ];

  @override
  void initState() {
    super.initState();
    _sub = AppDataProvider.shared.catalogChanges.listen((_) => _refresh());
  }

  @override
  void dispose() { _sub?.cancel(); super.dispose(); }

  void _refresh() {
    if (!mounted) return;
    setState(() {
      _snapshot = _service.load();
    });
  }

  List<UiItem<void>> _visibleTabs(ModulePolicySnapshot p) => [
        if (p.can(PurchaseFunctionKeys.overviewOpen)) _tabs[0],
        if (p.can(PurchaseFunctionKeys.planningSuggestions)) _tabs[1],
        if (p.can(PurchaseFunctionKeys.ordersList)) _tabs[2],
        if (p.can(PurchaseFunctionKeys.receiptsList)) _tabs[3],
        if (p.can(PurchaseFunctionKeys.historyList)) _tabs[4],
      ];

  Future<void> _openPoDialog(PurchaseSnapshot data) async {
    if (data.suppliers.isEmpty) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _PoDialog(suppliers: data.suppliers, service: _service),
    );
    if (saved == true && mounted) _refresh();
  }

  Future<void> _openReceiptDialog(PurchaseSnapshot data) async {
    if (data.suppliers.isEmpty || data.items.isEmpty) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ReceiptDialog(
        suppliers: data.suppliers,
        items: data.items,
        service: _service,
      ),
    );
    if (saved == true && mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<PurchaseSnapshot>(
        future: _snapshot,
        builder: (context, result) {
          if (result.hasData) _lastData = result.requireData;
          final data = result.data ?? _lastData;
          if (data == null) return const Center(child: CircularProgressIndicator());
          final p = data.policy;
          if (p.deviceLocked || !p.moduleEnabled || p.accessError != null) {
            return ModuleBlockedView(policy: p, onRetry: _refresh);
          }
          final visible = _visibleTabs(p);
          if (visible.isEmpty) return const Center(child: Text('No Purchase submodules enabled.'));
          final activeId = visible.any((t) => t.id == _selectedId) ? _selectedId : visible.first.id;
          return LayoutBuilder(
            builder: (context, c) => UiSubModuleNavigation<void>(
              key: const ValueKey('purchase-submodules'),
              items: visible,
              style: UiSubModuleStyle.iconLabelTabs,
              selectedId: activeId,
              contentHeight: c.maxHeight.isFinite
                  ? (c.maxHeight - 56).clamp(1.0, 3000.0).toDouble()
                  : 480.0,
              onChanged: (tab) => setState(() => _selectedId = tab.id),
              pageBuilder: (_, tab) => _buildTab(data, tab.id),
            ),
          );
        },
      );

  Widget _buildTab(PurchaseSnapshot data, String id) {
    final p = data.policy;
    switch (id) {
      case 'overview':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Text('Purchase Overview', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                ModuleKpiCard(
                  title: 'Total Spend',
                  value: ModuleFoundation.rupees(data.totalSpendPaise),
                  subtitle: '${data.purchases.length} receipts',
                  icon: Icons.shopping_bag_outlined,
                  onTap: () => setState(() => _selectedId = 'receipts'),
                ),
                ModuleKpiCard(
                  title: 'Open POs',
                  value: '${data.orders.length}',
                  subtitle: p.branchName,
                  icon: Icons.description_outlined,
                  onTap: () => setState(() => _selectedId = 'orders'),
                ),
                ModuleKpiCard(
                  title: 'Reorder Needed',
                  value: '${data.lowStockItems.length}',
                  subtitle: 'Below min threshold',
                  icon: Icons.warning_amber_outlined,
                  onTap: () => setState(() => _selectedId = 'planning'),
                ),
              ],
            ),
          ],
        );
      case 'planning':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Text('Reorder Suggestions (${data.lowStockItems.length})',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (data.lowStockItems.isEmpty)
              const ListTile(title: Text('All stocked products are above reorder threshold.'))
            else
              for (final item in data.lowStockItems)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.notification_important_outlined),
                    title: Text('${item['item_name']}'),
                    subtitle: Text(
                      'On-hand: ${ModuleFoundation.quantity(ModuleFoundation.number(item['qty_milli']))} · '
                      'Min: ${ModuleFoundation.quantity(ModuleFoundation.number(item['reorder_level_milli']))}',
                    ),
                  ),
                ),
          ],
        );
      case 'orders':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Purchase Orders (${data.orders.length})',
                      style: Theme.of(context).textTheme.titleMedium),
                ),
                if (p.can(PurchaseFunctionKeys.ordersCreate))
                  FilledButton.tonalIcon(
                    onPressed: () => _openPoDialog(data),
                    icon: const Icon(Icons.add),
                    label: const Text('New PO'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (data.orders.isEmpty)
              const ListTile(title: Text('No purchase orders yet.'))
            else
              for (final o in data.orders)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.description_outlined),
                    title: Text('${o['document_no'] ?? o['step_uid']} · ${o['state']}'),
                    subtitle: Text('${o['notes'] ?? ''}'),
                  ),
                ),
          ],
        );
      case 'receipts':
      case 'history':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Purchase Receipts (${data.purchases.length})',
                      style: Theme.of(context).textTheme.titleMedium),
                ),
                if (p.can(PurchaseFunctionKeys.receiptsPost))
                  FilledButton.icon(
                    onPressed: () => _openReceiptDialog(data),
                    icon: const Icon(Icons.add),
                    label: const Text('Receive Stock'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (data.purchases.isEmpty)
              const ListTile(title: Text('No purchase receipts recorded yet.'))
            else
              for (final r in data.purchases)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.inventory_outlined),
                    title: Text('${r['purchase_no']} · ${r['supplier_name'] ?? 'Supplier'}'),
                    subtitle: Text(
                      '${r['status']} · ${ModuleFoundation.formatDate(ModuleFoundation.number(r['received_at_ms']))}',
                    ),
                    trailing: Text(
                      ModuleFoundation.rupees(ModuleFoundation.number(r['total_paise'])),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

class _PoDialog extends StatefulWidget {
  const _PoDialog({required this.suppliers, required this.service});
  final List<Map<String, Object?>> suppliers;
  final PurchaseService service;
  @override
  State<_PoDialog> createState() => _PoDialogState();
}

class _PoDialogState extends State<_PoDialog> {
  late String _supUid = '${widget.suppliers.first['party_uid']}';
  final _notes = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() { _notes.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Create Purchase Order'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _supUid,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Supplier *'),
              items: [for (final s in widget.suppliers) DropdownMenuItem(value: '${s['party_uid']}', child: Text('${s['party_name']}'))],
              onChanged: (v) { if (v != null) setState(() => _supUid = v); },
            ),
            TextField(controller: _notes, autofocus: true, decoration: const InputDecoration(labelText: 'Items / notes')),
            if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ),
        actions: [
          TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: _saving ? null : () async {
              setState(() { _saving = true; _error = null; });
              try {
                await widget.service.createPurchaseOrder(supplierUid: _supUid, notes: _notes.text);
                if (context.mounted) Navigator.pop(context, true);
              } catch (e) {
                if (mounted) setState(() { _error = '$e'; _saving = false; });
              }
            },
            child: const Text('Create PO'),
          ),
        ],
      );
}

class _ReceiptDialog extends StatefulWidget {
  const _ReceiptDialog({required this.suppliers, required this.items, required this.service});
  final List<Map<String, Object?>> suppliers;
  final List<Map<String, Object?>> items;
  final PurchaseService service;
  @override
  State<_ReceiptDialog> createState() => _ReceiptDialogState();
}

class _ReceiptDialogState extends State<_ReceiptDialog> {
  late int _supId = ModuleFoundation.number(widget.suppliers.first['party_id']);
  late int _itemId = ModuleFoundation.number(widget.items.first['item_id']);
  final _qty = TextEditingController(text: '10');
  final _cost = TextEditingController(text: '50');
  bool _credit = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() { _qty.dispose(); _cost.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Receive Stock (GRN)'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: _supId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Supplier *'),
                items: [for (final s in widget.suppliers) DropdownMenuItem(value: ModuleFoundation.number(s['party_id']), child: Text('${s['party_name']}'))],
                onChanged: (v) { if (v != null) setState(() => _supId = v); },
              ),
              DropdownButtonFormField<int>(
                initialValue: _itemId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Product *'),
                items: [for (final i in widget.items) DropdownMenuItem(value: ModuleFoundation.number(i['item_id']), child: Text('${i['item_name']}'))],
                onChanged: (v) { if (v != null) setState(() => _itemId = v); },
              ),
              TextField(controller: _qty, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Quantity *')),
              TextField(controller: _cost, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Unit Cost ₹ *')),
              SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Credit payable (due in 7 days)'), value: _credit, onChanged: (v) => setState(() => _credit = v)),
              if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: _saving ? null : () async {
              setState(() { _saving = true; _error = null; });
              try {
                await widget.service.postPurchaseReceipt(
                  supplierId: _supId,
                  itemId: _itemId,
                  qtyMilli: ModuleFoundation.parseMilli(_qty.text),
                  unitCostPaise: ModuleFoundation.parsePaise(_cost.text),
                  createPayable: _credit,
                );
                if (context.mounted) Navigator.pop(context, true);
              } catch (e) {
                if (mounted) setState(() { _error = '$e'; _saving = false; });
              }
            },
            child: const Text('Post GRN'),
          ),
        ],
      );
}
