import 'package:flutter/material.dart';

import 'orders_service.dart';

class OrdersTablesPage extends StatelessWidget {
  const OrdersTablesPage({
    super.key,
    required this.snapshot,
    required this.service,
    required this.onChanged,
  });

  final OrdersSnapshot snapshot;
  final OrdersService service;
  final VoidCallback onChanged;

  Future<void> _edit(
    BuildContext context, [
    Map<String, Object?>? table,
  ]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _TableDialog(table: table, service: service),
    );
    if (saved == true) onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final canManage = snapshot.policy.can(OrdersFunctionKeys.tablesManage);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Tables & Seating', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 7),
        const Text(
          'Create dining tables, areas and seating capacities. Table codes auto-generate (TBL001) if left blank.',
        ),
        const SizedBox(height: 10),
        if (canManage)
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: () => _edit(context),
              icon: const Icon(Icons.add),
              label: const Text('Add Table'),
            ),
          ),
        const SizedBox(height: 12),
        if (snapshot.tables.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.table_restaurant_outlined),
              title: Text('No tables configured'),
              subtitle: Text('Parcel orders work without tables.'),
            ),
          ),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth < 500
                ? constraints.maxWidth
                : (constraints.maxWidth - 12) / 2;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final table in snapshot.tables)
                  SizedBox(
                    width: width,
                    child: Card(
                      child: ListTile(
                        leading: Icon(
                          table['open_sale_id'] != null
                              ? Icons.event_seat
                              : Icons.event_seat_outlined,
                          color: table['open_sale_id'] != null
                              ? Theme.of(context).colorScheme.error
                              : Theme.of(context).colorScheme.primary,
                        ),
                        title: Text('${table['resource_name']}'),
                        subtitle: Text(
                          '${table['resource_code']} • ${OrdersService.tableArea(table)} • '
                          '${OrdersService.tableCapacity(table)} seats',
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              table['status'] == 'INACTIVE'
                                  ? 'Inactive'
                                  : table['open_sale_id'] != null
                                      ? 'Occupied'
                                      : 'Free',
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                            if (canManage)
                              const Icon(Icons.edit_outlined, size: 17),
                          ],
                        ),
                        onTap: canManage ? () => _edit(context, table) : null,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _TableDialog extends StatefulWidget {
  const _TableDialog({required this.table, required this.service});
  final Map<String, Object?>? table;
  final OrdersService service;

  @override
  State<_TableDialog> createState() => _TableDialogState();
}

class _TableDialogState extends State<_TableDialog> {
  late final TextEditingController _name = TextEditingController(
    text: widget.table?['resource_name']?.toString() ?? '',
  );
  late final TextEditingController _area = TextEditingController(
    text: widget.table == null ? 'Main' : OrdersService.tableArea(widget.table!),
  );
  late final TextEditingController _capacity = TextEditingController(
    text: widget.table == null
        ? '4'
        : OrdersService.tableCapacity(widget.table!).toString(),
  );
  late bool _active = widget.table?['status'] != 'INACTIVE';
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _area.dispose();
    _capacity.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.saveTable(
        tableId: widget.table?['resource_id'] as int?,
        code: widget.table?['resource_code']?.toString() ?? '',
        name: _name.text,
        area: _area.text,
        capacity: int.tryParse(_capacity.text.trim()) ?? 4,
        active: _active,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.table == null ? 'Add Table' : 'Edit Table'),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _name,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Table name * (e.g. Table 1)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _area,
                  decoration: const InputDecoration(
                    labelText: 'Area / floor (e.g. Main, AC Hall)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _capacity,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Seats'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Active table'),
                  value: _active,
                  onChanged: (value) => setState(() => _active = value),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _error!,
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving...' : 'Save'),
          ),
        ],
      );
}
