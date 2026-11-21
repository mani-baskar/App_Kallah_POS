import 'package:flutter/material.dart';

import 'inventory_service.dart';

class InventoryCountAdjustmentPage extends StatefulWidget {
  const InventoryCountAdjustmentPage({
    super.key, required this.snapshot, required this.service,
    required this.onSaved,
  });

  final InventorySnapshot snapshot;
  final InventoryService service;
  final VoidCallback onSaved;

  @override
  State<InventoryCountAdjustmentPage> createState() =>
      _InventoryCountAdjustmentPageState();
}

class _InventoryCountAdjustmentPageState
    extends State<InventoryCountAdjustmentPage> {
  final _count = TextEditingController();
  final _reason = TextEditingController();
  int? _selectedId;
  bool _saving = false;
  String? _message;

  @override
  void dispose() {
    _count.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final id = _selectedId;
    if (id == null || _saving) return;
    setState(() { _saving = true; _message = null; });
    try {
      final counted = InventoryService.parseMilli(_count.text);
      final difference = await widget.service.countAndAdjust(
        itemId: id, countedMilli: counted, reason: _reason.text,
      );
      if (!mounted) return;
      setState(() {
        _message = difference == 0
            ? 'Count matches the ledger; nothing changed.'
            : 'Posted adjustment: ${difference > 0 ? '+' : ''}'
              '${InventoryService.quantity(difference)}';
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_message!),
      ));
      _count.clear();
      _reason.clear();
      widget.onSaved();
    } catch (e) {
      if (mounted) setState(() => _message = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final products = widget.snapshot.stocked;
    final selected = _selectedId == null
        ? null
        : products.where((item) => item['item_id'] == _selectedId).firstOrNull;
    final colors = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text('Physical Stock Count',
          style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 7),
        const Text('Enter the physically counted total. Only the difference '
            'is recorded as an adjustment. Existing history is never replaced.'),
        const SizedBox(height: 18),
        if (products.isEmpty)
          const Card(child: Padding(
            padding: EdgeInsets.all(18),
            child: Text('No branch products are priced yet. '
                'First open Products → Price / reorder level.'),
          ))
        else ...[
          DropdownButtonFormField<int>(
            key: const ValueKey('inventory-count-product'),
            initialValue: _selectedId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Select product *', border: OutlineInputBorder(),
            ),
            items: [
              for (final item in products)
                DropdownMenuItem(
                  value: InventoryService.number(item['item_id']),
                  child: Text('${item['item_name']} · ${item['item_code']}'),
                ),
            ],
            onChanged: _saving ? null : (id) => setState(() => _selectedId = id),
          ),
          const SizedBox(height: 13),
          if (selected != null)
            Card(child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                'Current ledger balance: '
                '${InventoryService.quantity(InventoryService.number(selected['qty_milli']))} '
                '${selected['unit_code']}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            )),
          TextField(
            controller: _count,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Physically counted quantity *',
              helperText: 'Example: 12 or 12.500',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 13),
          TextField(
            controller: _reason,
            minLines: 2, maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Reason / notes *',
              hintText: 'Physical count, damaged stock, wastage...',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 15),
          FilledButton.icon(
            onPressed: _saving || _selectedId == null ? null : _submit,
            icon: const Icon(Icons.check_circle_outline),
            label: Text(_saving ? 'Posting...' : 'Confirm count & adjust'),
          ),
        ],
        if (_message != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(_message!, style: TextStyle(color: colors.primary)),
          ),
        const SizedBox(height: 18),
        Text('Owner / Manager only, verified from locally synced device '
            'permission. Adjustments write to the existing '
            'inv_stock_movements table, never directly to a stock total.',
            style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
