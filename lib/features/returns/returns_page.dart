import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/common/app_data_provider.dart';
import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/dropdown_suggestion/dropdown_suggestion_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';
import '../../ui_kit/ui_kit.dart';
import 'returns_service.dart';

class ReturnsPage extends StatefulWidget {
  const ReturnsPage({super.key, required this.database, this.controller});
  final AppDatabase database;
  final ControllingEngine? controller;

  @override
  State<ReturnsPage> createState() => _ReturnsPageState();
}

class _ReturnsPageState extends State<ReturnsPage> {
  late final ReturnsService _service = ReturnsService(
    widget.database,
    controller: widget.controller,
  );
  late Future<ReturnsSnapshot> _snapshot = _service.load();
  ReturnsSnapshot? _lastData;
  String _selectedId = 'overview';
  StreamSubscription<void>? _sub;

  static const _tabs = <UiItem<void>>[
    UiItem(id: 'overview', title: 'Overview', icon: Icons.dashboard_outlined),
    UiItem(id: 'returns', title: 'Sales Returns', icon: Icons.assignment_return_outlined),
    UiItem(id: 'refunds', title: 'Refunds', icon: Icons.currency_rupee_outlined),
    UiItem(id: 'damaged', title: 'Damaged Items', icon: Icons.broken_image_outlined),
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
        if (p.can(ReturnsFunctionKeys.overviewOpen)) _tabs[0],
        if (p.can(ReturnsFunctionKeys.salesReturnList)) _tabs[1],
        if (p.can(ReturnsFunctionKeys.refundsHistory)) _tabs[2],
        if (p.can(ReturnsFunctionKeys.damagedList)) _tabs[3],
      ];

  Future<void> _openReturnDialog(ReturnsSnapshot data) async {
    if (data.sales.isEmpty) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _SaleReturnDialog(sales: data.sales, service: _service),
    );
    if (saved == true && mounted) _refresh();
  }

  Future<void> _openDamagedDialog(ReturnsSnapshot data) async {
    if (data.items.isEmpty) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _DamagedDialog(items: data.items, service: _service),
    );
    if (saved == true && mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<ReturnsSnapshot>(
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
          if (visible.isEmpty) return const Center(child: Text('No Returns submodules enabled.'));
          final activeId = visible.any((t) => t.id == _selectedId) ? _selectedId : visible.first.id;
          return LayoutBuilder(
            builder: (context, c) => UiSubModuleNavigation<void>(
              key: const ValueKey('returns-submodules'),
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

  Widget _buildTab(ReturnsSnapshot data, String id) {
    final p = data.policy;
    switch (id) {
      case 'overview':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Text('Returns & Refunds Overview', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                ModuleKpiCard(
                  title: 'Total Returns',
                  value: '${data.returns.length}',
                  subtitle: p.branchName,
                  icon: Icons.assignment_return_outlined,
                  onTap: () => setState(() => _selectedId = 'returns'),
                ),
                ModuleKpiCard(
                  title: 'Refunded',
                  value: ModuleFoundation.rupees(data.totalRefundedPaise),
                  subtitle: '${data.refunds.length} payouts',
                  icon: Icons.currency_rupee_outlined,
                  onTap: () => setState(() => _selectedId = 'refunds'),
                ),
                ModuleKpiCard(
                  title: 'Damaged Logs',
                  value: '${data.damagedMovements.length}',
                  subtitle: 'Write-offs',
                  icon: Icons.broken_image_outlined,
                  onTap: () => setState(() => _selectedId = 'damaged'),
                ),
              ],
            ),
          ],
        );
      case 'returns':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Row(
              children: [
                Expanded(child: Text('Sales Returns (${data.returns.length})', style: Theme.of(context).textTheme.titleMedium)),
                if (p.can(ReturnsFunctionKeys.salesReturnCreate))
                  FilledButton.icon(
                    onPressed: data.sales.isEmpty ? null : () => _openReturnDialog(data),
                    icon: const Icon(Icons.add),
                    label: const Text('New Return'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (data.returns.isEmpty)
              const ListTile(title: Text('No returns posted yet.'))
            else
              for (final r in data.returns)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.assignment_return_outlined),
                    title: Text('${r['return_no']} · ${r['return_type']}'),
                    subtitle: Text('${r['status']} · ${ModuleFoundation.formatDate(ModuleFoundation.number(r['created_at_ms']))}'),
                    trailing: Text(
                      ModuleFoundation.rupees(ModuleFoundation.number(r['total_paise'])),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
          ],
        );
      case 'refunds':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Text('Refund Payouts (${data.refunds.length})', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (data.refunds.isEmpty)
              const ListTile(title: Text('No refunds processed yet.'))
            else
              for (final pay in data.refunds)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.currency_rupee_outlined),
                    title: Text('${pay['method']} · ${pay['reference_code'] ?? ''}'),
                    subtitle: Text('${pay['payment_status']} · ${ModuleFoundation.formatDate(ModuleFoundation.number(pay['occurred_at_ms']))}'),
                    trailing: Text(ModuleFoundation.rupees(ModuleFoundation.number(pay['amount_paise']))),
                  ),
                ),
          ],
        );
      case 'damaged':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Row(
              children: [
                Expanded(child: Text('Damaged & Write-Offs (${data.damagedMovements.length})', style: Theme.of(context).textTheme.titleMedium)),
                if (p.can(ReturnsFunctionKeys.damagedLog))
                  FilledButton.tonalIcon(
                    onPressed: () => _openDamagedDialog(data),
                    icon: const Icon(Icons.add),
                    label: const Text('Log Damage'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (data.damagedMovements.isEmpty)
              const ListTile(title: Text('No damaged write-offs logged.'))
            else
              for (final m in data.damagedMovements)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.broken_image_outlined),
                    title: Text('${m['item_name'] ?? 'Item'} (${ModuleFoundation.quantity(ModuleFoundation.number(m['qty_delta_milli']))})'),
                    subtitle: Text('${m['notes'] ?? ''} · ${ModuleFoundation.formatDate(ModuleFoundation.number(m['movement_at_ms']))}'),
                  ),
                ),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

class _SaleReturnDialog extends StatefulWidget {
  const _SaleReturnDialog({required this.sales, required this.service});
  final List<Map<String, Object?>> sales;
  final ReturnsService service;
  @override
  State<_SaleReturnDialog> createState() => _SaleReturnDialogState();
}

class _SaleReturnDialogState extends State<_SaleReturnDialog> {
  late int _saleId = ModuleFoundation.number(widget.sales.first['sale_id']);
  final _amt = TextEditingController(text: '50');
  String _method = 'CASH';
  bool _saving = false;
  String? _error;

  @override
  void dispose() { _amt.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Post Sale Return & Refund'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<int>(
              initialValue: _saleId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Original Bill *'),
              items: [for (final s in widget.sales) DropdownMenuItem(value: ModuleFoundation.number(s['sale_id']), child: Text('${s['sale_no']} (${ModuleFoundation.rupees(ModuleFoundation.number(s['total_paise']))})'))],
              onChanged: (v) { if (v != null) setState(() => _saleId = v); },
            ),
            TextField(controller: _amt, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Refund Amount ₹ *')),
            DropdownButtonFormField<String>(
              initialValue: _method,
              decoration: const InputDecoration(labelText: 'Refund Method'),
              items: const [
                DropdownMenuItem(value: 'CASH', child: Text('Cash')),
                DropdownMenuItem(value: 'UPI', child: Text('UPI')),
                DropdownMenuItem(value: 'CARD', child: Text('Card')),
              ],
              onChanged: (v) { if (v != null) setState(() => _method = v); },
            ),
            if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ),
        actions: [
          TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: _saving ? null : () async {
              setState(() { _saving = true; _error = null; });
              try {
                await widget.service.postSaleReturn(
                  saleId: _saleId,
                  refundPaise: ModuleFoundation.parsePaise(_amt.text),
                  method: _method,
                );
                if (context.mounted) Navigator.pop(context, true);
              } catch (e) {
                if (mounted) setState(() { _error = '$e'; _saving = false; });
              }
            },
            child: const Text('Post Return'),
          ),
        ],
      );
}

class _DamagedDialog extends StatefulWidget {
  const _DamagedDialog({required this.items, required this.service});
  final List<Map<String, Object?>> items;
  final ReturnsService service;
  @override
  State<_DamagedDialog> createState() => _DamagedDialogState();
}

class _DamagedDialogState extends State<_DamagedDialog> {
  late int _itemId = ModuleFoundation.number(widget.items.first['item_id']);
  final _qty = TextEditingController(text: '1');
  final _reason = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() { _qty.dispose(); _reason.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Log Damaged Stock Write-Off'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<int>(
              initialValue: _itemId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Product *'),
              items: [for (final i in widget.items) DropdownMenuItem(value: ModuleFoundation.number(i['item_id']), child: Text('${i['item_name']}'))],
              onChanged: (v) { if (v != null) setState(() => _itemId = v); },
            ),
            TextField(controller: _qty, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Damaged Qty *')),
            SmartSuggestionField(
              controller: _reason,
              kind: 'return_reason',
              labelText: 'Reason *',
            ),
            if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ),
        actions: [
          TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: _saving ? null : () async {
              setState(() { _saving = true; _error = null; });
              try {
                await widget.service.logDamagedWriteOff(
                  itemId: _itemId,
                  qtyMilli: ModuleFoundation.parseMilli(_qty.text),
                  reason: _reason.text,
                );
                if (context.mounted) Navigator.pop(context, true);
              } catch (e) {
                if (mounted) setState(() { _error = '$e'; _saving = false; });
              }
            },
            child: const Text('Log Write-Off'),
          ),
        ],
      );
}
