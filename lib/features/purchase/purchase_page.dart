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
  String _selectedId = 'overview';
  StreamSubscription<void>? _sub;

  static const _tabs = <UiItem<void>>[
    UiItem(id: 'overview', title: 'Overview', icon: Icons.dashboard_outlined),
    UiItem(
      id: 'planning',
      title: 'Planning',
      icon: Icons.playlist_add_check_outlined,
    ),
    UiItem(
      id: 'orders',
      title: 'Purchase Orders',
      icon: Icons.description_outlined,
    ),
    UiItem(
      id: 'receipts',
      title: 'Receipts (GRN)',
      icon: Icons.inventory_outlined,
    ),
    UiItem(
      id: 'invoices',
      title: 'Supplier Invoices',
      icon: Icons.receipt_long_outlined,
    ),
    UiItem(id: 'history', title: 'History', icon: Icons.history_outlined),
  ];

  @override
  void initState() {
    super.initState();
    _sub = AppDataProvider.shared.catalogChanges.listen((_) => _refresh());
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _refresh() {
    if (!mounted) return;
    setState(() {
      _snapshot = _service.load();
    });
  }

  List<UiItem<void>> _visibleTabs(ModulePolicySnapshot p) => [
    if (p.can(PurchaseFunctionKeys.overviewOpen)) _tabs[0],
    if (p.can(PurchaseFunctionKeys.createPurchaseRequest)) _tabs[1],
    if (p.canAny([
      PurchaseFunctionKeys.createPurchaseOrder,
      PurchaseFunctionKeys.purchaseOrderDetail,
    ]))
      _tabs[2],
    if (p.canAny([
      PurchaseFunctionKeys.createGoodsReceipt,
      PurchaseFunctionKeys.approveOrRejectReceipt,
    ]))
      _tabs[3],
    if (p.canAny([
      PurchaseFunctionKeys.captureSupplierInvoice,
      PurchaseFunctionKeys.supplierInvoiceHistory,
      PurchaseFunctionKeys.approveAndPostInvoice,
    ]))
      _tabs[4],
    if (p.can(PurchaseFunctionKeys.historyOpen)) _tabs[5],
  ];
  Future<void> _openPoDialog(PurchaseSnapshot data) async {
    if (data.suppliers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add an active supplier in Suppliers module first.'),
        ),
      );
      return;
    }
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _PoDialog(suppliers: data.suppliers, service: _service),
    );
    if (saved == true && mounted) _refresh();
  }

  Future<void> _openReceiptDialog(PurchaseSnapshot data) async {
    if (data.suppliers.isEmpty || data.items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            data.suppliers.isEmpty
                ? 'Add an active supplier in Suppliers module first.'
                : 'Add an active product in Inventory first.',
          ),
        ),
      );
      return;
    }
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

  Future<void> _inspectGrn(
    Map<String, Object?> row, {
    bool accept = true,
  }) async {
    final decision = await showModuleDecision(
      context,
      title: accept ? 'Inspect received goods' : 'Reject receipt',
      confirmLabel: accept ? 'Accept receipt' : 'Reject receipt',
      physical: accept,
    );
    if (decision == null || !mounted) return;
    try {
      await _service.approveReceipt(
        row['record_uid'] as String,
        expectedVersion: ModuleFoundation.number(row['record_version']),
        physicallyReceived: decision.physicallyVerified,
        accept: accept,
        reason: decision.reason,
      );
      if (accept) AppDataProvider.shared.notifyCatalogChanged();
      _refresh();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _captureInvoice(Map<String, Object?> row) async {
    final decision = await showModuleDecision(
      context,
      title: 'Capture supplier invoice',
      confirmLabel: 'Save invoice draft',
      fieldLabel: 'Supplier bill number *',
    );
    if (decision == null || !mounted) return;
    try {
      await _service.captureInvoice(
        row['record_uid'] as String,
        supplierBillNumber: decision.reason,
      );
      _refresh();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _approveInvoice(Map<String, Object?> row) async {
    final decision = await showModuleDecision(
      context,
      title: 'Review supplier invoice',
      confirmLabel: 'Approve and post',
    );
    if (decision == null || !mounted) return;
    try {
      await _service.approveInvoice(
        row['purchase_uid'] as String,
        expectedVersion: ModuleFoundation.number(row['row_version']),
        reason: decision.reason,
      );
      _refresh();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<PurchaseSnapshot>(
    future: _snapshot,
    builder: (context, result) {
      if (result.hasError) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Unable to load workspace: ${result.error}'),
              TextButton(onPressed: _refresh, child: const Text('Retry')),
            ],
          ),
        );
      }
      if (result.connectionState != ConnectionState.done || !result.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final data = result.requireData;
      final p = data.policy;
      if (p.deviceLocked || !p.moduleEnabled || p.accessError != null) {
        return ModuleBlockedView(policy: p, onRetry: _refresh);
      }
      final visible = _visibleTabs(p);
      if (visible.isEmpty)
        return const Center(child: Text('No Purchase submodules enabled.'));
      final activeId = visible.any((t) => t.id == _selectedId)
          ? _selectedId
          : visible.first.id;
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
            Text(
              'Purchase Overview',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                if (p.can(PurchaseFunctionKeys.supplierInvoiceHistory))
                  ModuleKpiCard(
                    title: 'Posted Invoice Value',
                    value: ModuleFoundation.rupees(data.totalSpendPaise),
                    subtitle: '${data.purchases.length} receipts',
                    icon: Icons.shopping_bag_outlined,
                    onTap: () => setState(() => _selectedId = 'receipts'),
                  ),
                if (p.can(PurchaseFunctionKeys.purchaseOrderDetail))
                  ModuleKpiCard(
                    title: 'Recent PO Drafts',
                    value: '${data.orders.length}',
                    subtitle: p.branchName,
                    icon: Icons.description_outlined,
                    onTap: () => setState(() => _selectedId = 'orders'),
                  ),
                if (p.can(PurchaseFunctionKeys.createPurchaseRequest))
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
            Text(
              'Reorder Suggestions (${data.lowStockItems.length})',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            if (data.lowStockItems.isEmpty)
              const ListTile(
                title: Text(
                  'All stocked products are above reorder threshold.',
                ),
              )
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
                  child: Text(
                    'Purchase Orders (${data.orders.length})',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (p.can(PurchaseFunctionKeys.createPurchaseOrder))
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
              for (final o in data.orders.where((r) => r['step_kind'] == 'PO'))
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.description_outlined),
                    title: Text(
                      '${o['document_no'] ?? o['record_uid']} · ${o['state']}',
                    ),
                    subtitle: Text('${o['note'] ?? ''}'),
                  ),
                ),
          ],
        );

      case 'receipts':
        final receipts = data.orders
            .where((r) => r['step_kind'] == 'GRN')
            .toList();
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Goods receipt drafts (${receipts.length})',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (p.can(PurchaseFunctionKeys.createGoodsReceipt))
                  FilledButton.icon(
                    onPressed: () => _openReceiptDialog(data),
                    icon: const Icon(Icons.add),
                    label: const Text('New GRN draft'),
                  ),
              ],
            ),
            const Text(
              'Inspection accepts stock. Supplier invoice approval creates the payable.',
            ),
            for (final r in receipts)
              Card(
                child: ListTile(
                  title: Text('${r['document_no']} · ${r['state']}'),
                  subtitle: Text(
                    '${r['item_name'] ?? ''} · ${ModuleFoundation.quantity(ModuleFoundation.number(r['qty_milli']))}',
                  ),
                  trailing: Wrap(
                    spacing: 6,
                    children: [
                      if (r['state'] == 'DRAFT' &&
                          p.isSupervisor &&
                          (p.actorRoleCode.toUpperCase() == 'OWNER' ||
                              r['requested_by'] != '${p.actorUserId}') &&
                          p.can(
                            PurchaseFunctionKeys.approveOrRejectReceipt,
                          )) ...[
                        TextButton(
                          onPressed: () => _inspectGrn(r),
                          child: const Text('Inspect / accept'),
                        ),
                        TextButton(
                          onPressed: () => _inspectGrn(r, accept: false),
                          child: const Text('Reject'),
                        ),
                      ],
                      if (r['state'] == 'ACCEPTED' &&
                          p.can(PurchaseFunctionKeys.captureSupplierInvoice))
                        TextButton(
                          onPressed: () => _captureInvoice(r),
                          child: const Text('Capture bill'),
                        ),
                    ],
                  ),
                ),
              ),
            if (receipts.isEmpty)
              const ListTile(title: Text('No goods receipts.')),
          ],
        );
      case 'invoices':
      case 'history':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Text(
              'Supplier invoices (${data.purchases.length})',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            for (final r in data.purchases)
              Card(
                child: ListTile(
                  title: Text(
                    '${r['purchase_no']} · ${r['supplier_name'] ?? 'Supplier'}',
                  ),
                  subtitle: Text(
                    '${r['status']} · ${ModuleFoundation.rupees(ModuleFoundation.number(r['total_paise']))}',
                  ),
                  trailing:
                      r['status'] == 'DRAFT' &&
                          p.isSupervisor &&
                          (p.actorRoleCode.toUpperCase() == 'OWNER' ||
                              r['requested_by'] != '${p.actorUserId}') &&
                          p.can(PurchaseFunctionKeys.approveAndPostInvoice)
                      ? TextButton(
                          onPressed: () => _approveInvoice(r),
                          child: const Text('Review / post'),
                        )
                      : null,
                ),
              ),
            if (data.purchases.isEmpty)
              const ListTile(title: Text('No supplier invoices.')),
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
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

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
          items: [
            for (final s in widget.suppliers)
              DropdownMenuItem(
                value: '${s['party_uid']}',
                child: Text('${s['party_name']}'),
              ),
          ],
          onChanged: (v) {
            if (v != null) setState(() => _supUid = v);
          },
        ),
        TextField(
          controller: _notes,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Purchase request details *',
          ),
        ),
        if (_error != null)
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _saving
            ? null
            : () async {
                setState(() {
                  _saving = true;
                  _error = null;
                });
                try {
                  await widget.service.createPurchaseOrder(
                    supplierUid: _supUid,
                    notes: _notes.text,
                  );
                  if (context.mounted) Navigator.pop(context, true);
                } catch (e) {
                  if (mounted)
                    setState(() {
                      _error = '$e';
                      _saving = false;
                    });
                }
              },
        child: const Text('Create PO'),
      ),
    ],
  );
}

class _ReceiptDialog extends StatefulWidget {
  const _ReceiptDialog({
    required this.suppliers,
    required this.items,
    required this.service,
  });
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
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _qty.dispose();
    _cost.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Save Goods Receipt Draft'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<int>(
            initialValue: _supId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Supplier *'),
            items: [
              for (final s in widget.suppliers)
                DropdownMenuItem(
                  value: ModuleFoundation.number(s['party_id']),
                  child: Text('${s['party_name']}'),
                ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _supId = v);
            },
          ),
          DropdownButtonFormField<int>(
            initialValue: _itemId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Product *'),
            items: [
              for (final i in widget.items)
                DropdownMenuItem(
                  value: ModuleFoundation.number(i['item_id']),
                  child: Text('${i['item_name']}'),
                ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _itemId = v);
            },
          ),
          TextField(
            controller: _qty,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Quantity *'),
          ),
          TextField(
            controller: _cost,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Unit Cost ₹ *'),
          ),
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _saving
            ? null
            : () async {
                setState(() {
                  _saving = true;
                  _error = null;
                });
                try {
                  await widget.service.postPurchaseReceipt(
                    supplierId: _supId,
                    itemId: _itemId,
                    qtyMilli: ModuleFoundation.parseMilli(_qty.text),
                    unitCostPaise: ModuleFoundation.parsePaise(_cost.text),
                  );
                  if (context.mounted) Navigator.pop(context, true);
                } catch (e) {
                  if (mounted)
                    setState(() {
                      _error = '$e';
                      _saving = false;
                    });
                }
              },
        child: const Text('Save GRN draft'),
      ),
    ],
  );
}
