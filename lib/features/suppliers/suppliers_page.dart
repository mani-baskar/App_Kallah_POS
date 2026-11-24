import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/common/app_data_provider.dart';
import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/dropdown_suggestion/dropdown_suggestion_engine.dart';
import '../../core/common/image_process/image_process_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';
import '../../ui_kit/ui_kit.dart';
import 'suppliers_service.dart';

class SuppliersPage extends StatefulWidget {
  const SuppliersPage({super.key, required this.database, this.controller});
  final AppDatabase database;
  final ControllingEngine? controller;

  @override
  State<SuppliersPage> createState() => _SuppliersPageState();
}

class _SuppliersPageState extends State<SuppliersPage> {
  late final SuppliersService _service = SuppliersService(
    widget.database,
    controller: widget.controller,
  );
  late Future<SuppliersSnapshot> _snapshot = _service.load();
  SuppliersSnapshot? _lastData;
  String _selectedId = 'overview';
  String _search = '';
  StreamSubscription<void>? _sub;

  static const _tabs = <UiItem<void>>[
    UiItem(id: 'overview', title: 'Overview', icon: Icons.dashboard_outlined),
    UiItem(id: 'directory', title: 'Directory', icon: Icons.local_shipping_outlined),
    UiItem(id: 'catalog', title: 'Catalog', icon: Icons.list_alt_outlined),
    UiItem(id: 'quotes', title: 'Compare Quotes', icon: Icons.compare_arrows_outlined),
    UiItem(id: 'credit', title: 'Payables', icon: Icons.account_balance_wallet_outlined),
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
        if (p.can(SuppliersFunctionKeys.overviewOpen)) _tabs[0],
        if (p.can(SuppliersFunctionKeys.directoryList)) _tabs[1],
        if (p.can(SuppliersFunctionKeys.catalogList)) _tabs[2],
        if (p.can(SuppliersFunctionKeys.quotesCompare)) _tabs[3],
        if (p.can(SuppliersFunctionKeys.creditLedger)) _tabs[4],
      ];

  Future<void> _openSupplierDialog([Map<String, Object?>? existing]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _SupplierDialog(existing: existing, service: _service),
    );
    if (saved == true && mounted) _refresh();
  }

  Future<void> _openOfferDialog(SuppliersSnapshot data) async {
    if (data.suppliers.isEmpty || data.items.isEmpty) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _OfferDialog(
        suppliers: data.suppliers,
        items: data.items,
        service: _service,
      ),
    );
    if (saved == true && mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<SuppliersSnapshot>(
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
          if (visible.isEmpty) {
            return const Center(child: Text('No Suppliers submodules enabled.'));
          }
          final activeId = visible.any((t) => t.id == _selectedId)
              ? _selectedId
              : visible.first.id;
          return LayoutBuilder(
            builder: (context, c) => UiSubModuleNavigation<void>(
              key: const ValueKey('suppliers-submodules'),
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

  Widget _buildTab(SuppliersSnapshot data, String id) {
    final p = data.policy;
    switch (id) {
      case 'overview':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Text('Suppliers Overview', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                ModuleKpiCard(
                  title: 'Suppliers',
                  value: '${data.suppliers.length}',
                  subtitle: p.branchName,
                  icon: Icons.local_shipping_outlined,
                  onTap: () => setState(() => _selectedId = 'directory'),
                ),
                ModuleKpiCard(
                  title: 'Catalog Offers',
                  value: '${data.catalogLines.length}',
                  subtitle: 'Rate & lead-time quotes',
                  icon: Icons.list_alt_outlined,
                  onTap: () => setState(() => _selectedId = 'catalog'),
                ),
                ModuleKpiCard(
                  title: 'Payables',
                  value: ModuleFoundation.rupees(data.totalPayablePaise),
                  subtitle: '${data.payables.length} open bills',
                  icon: Icons.account_balance_wallet_outlined,
                  onTap: () => setState(() => _selectedId = 'credit'),
                ),
              ],
            ),
          ],
        );
      case 'directory':
        final list = data.suppliers.where((s) {
          final q = _search.trim().toLowerCase();
          return q.isEmpty ||
              '${s['party_name']} ${s['phone'] ?? ''} ${s['tax_number'] ?? ''}'
                  .toLowerCase()
                  .contains(q);
        }).toList();
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      onChanged: (v) => setState(() => _search = v),
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Search suppliers by name / phone / GST',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (p.can(SuppliersFunctionKeys.directoryCreate))
                    FilledButton.icon(
                      onPressed: () => _openSupplierDialog(),
                      icon: const Icon(Icons.add),
                      label: const Text('Supplier'),
                    ),
                ],
              ),
            ),
            Expanded(
              child: list.isEmpty
                  ? const Center(child: Text('No suppliers yet.'))
                  : ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (_, i) {
                        final s = list[i];
                        return Card(
                          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          child: ListTile(
                            leading: EntityImageAvatar(
                              entityKind: 'supplier',
                              entityUid: '${s['party_uid'] ?? ''}',
                              label: '${s['party_name'] ?? ''}',
                            ),
                            title: Text('${s['party_name']}'),
                            subtitle: Text(
                              '${s['phone'] ?? 'No phone'}'
                              '${s['tax_number'] != null ? ' · GST ${s['tax_number']}' : ''}',
                            ),
                            trailing: p.can(SuppliersFunctionKeys.directoryEdit)
                                ? IconButton(
                                    icon: const Icon(Icons.edit_outlined),
                                    onPressed: () => _openSupplierDialog(s),
                                  )
                                : null,
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      case 'catalog':
      case 'quotes':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    id == 'quotes'
                        ? 'Quote Comparison (Lowest Rate First)'
                        : 'Supplier Catalog (${data.catalogLines.length})',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (p.can(SuppliersFunctionKeys.catalogManage))
                  FilledButton.tonalIcon(
                    onPressed: () => _openOfferDialog(data),
                    icon: const Icon(Icons.add),
                    label: const Text('Offer'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (data.catalogLines.isEmpty)
              const ListTile(title: Text('No supplier catalog offers yet.'))
            else
              for (final line in data.catalogLines)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.local_offer_outlined),
                    title: Text('${line['item_name'] ?? line['item_uid']} · ${line['supplier_name'] ?? ''}'),
                    subtitle: Text(
                      'Lead ${line['lead_days']}d · Min ${ModuleFoundation.quantity(ModuleFoundation.number(line['min_milli']))}',
                    ),
                    trailing: Text(
                      ModuleFoundation.rupees(ModuleFoundation.number(line['unit_price_paise'])),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
          ],
        );
      case 'credit':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Text(
              'Supplier Payables (${ModuleFoundation.rupees(data.totalPayablePaise)})',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            if (data.payables.isEmpty)
              const ListTile(title: Text('No open supplier payables.'))
            else
              for (final pay in data.payables)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.account_balance_wallet_outlined),
                    title: Text('${pay['source_uid'] ?? pay['record_uid']}'),
                    subtitle: Text('State: ${pay['state']}'),
                    trailing: Text(
                      ModuleFoundation.rupees(ModuleFoundation.number(pay['principal_paise'])),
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

class _SupplierDialog extends StatefulWidget {
  const _SupplierDialog({required this.existing, required this.service});
  final Map<String, Object?>? existing;
  final SuppliersService service;
  @override
  State<_SupplierDialog> createState() => _SupplierDialogState();
}

class _SupplierDialogState extends State<_SupplierDialog> {
  late final _name = TextEditingController(text: '${widget.existing?['party_name'] ?? ''}');
  late final _phone = TextEditingController(text: '${widget.existing?['phone'] ?? ''}');
  late final _gst = TextEditingController(text: '${widget.existing?['tax_number'] ?? ''}');
  late final _addr = TextEditingController(text: '${widget.existing?['address_json'] ?? ''}');
  late bool _active = ModuleFoundation.number(widget.existing?['is_active'] ?? 1) == 1;
  bool _saving = false;
  String? _error;

  @override
  void dispose() { _name.dispose(); _phone.dispose(); _gst.dispose(); _addr.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.existing == null ? 'Add Supplier' : 'Edit Supplier'),
        content: SingleChildScrollView(
          child: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SmartSuggestionField(
                  controller: _name,
                  database: widget.service.database,
                  kind: 'supplier',
                  labelText: 'Supplier name *',
                  autofocus: true,
                ),
                const SizedBox(height: 10),
                EntityImagePickerField(
                  entityKind: 'supplier',
                  entityUid: '${widget.existing?['party_uid'] ?? 'draft_sup_${DateTime.now().millisecondsSinceEpoch}'}',
                  label: _name.text,
                  onChanged: (_) {},
                ),
                TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone')),
                TextField(controller: _gst, decoration: const InputDecoration(labelText: 'GSTIN (optional)')),
                TextField(controller: _addr, decoration: const InputDecoration(labelText: 'Address (optional)')),
                SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Active'), value: _active, onChanged: (v) => setState(() => _active = v)),
                if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: _saving ? null : () async {
              setState(() { _saving = true; _error = null; });
              try {
                await widget.service.saveSupplier(
                  partyId: widget.existing?['party_id'] as int?,
                  name: _name.text,
                  phone: _phone.text,
                  taxNumber: _gst.text,
                  address: _addr.text,
                  isActive: _active,
                );
                if (context.mounted) Navigator.pop(context, true);
              } catch (e) {
                if (mounted) setState(() { _error = '$e'; _saving = false; });
              }
            },
            child: Text(_saving ? 'Saving...' : 'Save'),
          ),
        ],
      );
}

class _OfferDialog extends StatefulWidget {
  const _OfferDialog({required this.suppliers, required this.items, required this.service});
  final List<Map<String, Object?>> suppliers;
  final List<Map<String, Object?>> items;
  final SuppliersService service;
  @override
  State<_OfferDialog> createState() => _OfferDialogState();
}

class _OfferDialogState extends State<_OfferDialog> {
  late String _supUid = '${widget.suppliers.first['party_uid']}';
  late String _itemUid = '${widget.items.first['item_uid']}';
  final _price = TextEditingController(text: '100');
  final _lead = TextEditingController(text: '2');
  bool _saving = false;
  String? _error;

  @override
  void dispose() { _price.dispose(); _lead.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Add Supplier Catalog Offer'),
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
            DropdownButtonFormField<String>(
              initialValue: _itemUid,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Product *'),
              items: [for (final i in widget.items) DropdownMenuItem(value: '${i['item_uid']}', child: Text('${i['item_name']}'))],
              onChanged: (v) { if (v != null) setState(() => _itemUid = v); },
            ),
            TextField(controller: _price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Unit Rate ₹ *')),
            TextField(controller: _lead, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Lead days')),
            if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ),
        actions: [
          TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: _saving ? null : () async {
              setState(() { _saving = true; _error = null; });
              try {
                await widget.service.saveCatalogOffer(
                  supplierUid: _supUid,
                  itemUid: _itemUid,
                  unitPricePaise: ModuleFoundation.parsePaise(_price.text),
                  leadDays: int.tryParse(_lead.text.trim()) ?? 2,
                );
                if (context.mounted) Navigator.pop(context, true);
              } catch (e) {
                if (mounted) setState(() { _error = '$e'; _saving = false; });
              }
            },
            child: const Text('Save'),
          ),
        ],
      );
}
