import 'package:flutter/material.dart';
import 'orders_service.dart';

class OrdersTablesPage extends StatelessWidget {
  const OrdersTablesPage({
    super.key, required this.snapshot, required this.service,
    required this.onChanged,
  });

  final OrdersSnapshot snapshot;
  final OrdersService service;
  final VoidCallback onChanged;

  Future<void> _edit(BuildContext context,
      [Map<String, Object?>? table]) async {
    final code = TextEditingController(
        text: table?['resource_code']?.toString() ?? '');
    final name = TextEditingController(
        text: table?['resource_name']?.toString() ?? '');
    final area = TextEditingController(
        text: table == null ? 'Main' : OrdersService.tableArea(table));
    final capacity = TextEditingController(
        text: table == null ? '4' :
          OrdersService.tableCapacity(table).toString());
    var active = table?['status'] != 'INACTIVE';
    final saved = await showDialog<bool>(
      context: context, builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          title: Text(table == null ? 'Add Table' : 'Edit Table'),
          content: SizedBox(width: 400,
            child: SingleChildScrollView(child: Column(
              mainAxisSize: MainAxisSize.min, children: [
                TextField(controller: code,
                  decoration: const InputDecoration(labelText: 'Table code')),
                TextField(controller: name,
                  decoration: const InputDecoration(labelText: 'Table name')),
                TextField(controller: area,
                  decoration: const InputDecoration(labelText: 'Area / floor')),
                TextField(controller: capacity,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Seats')),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Active table'),
                  value: active,
                  onChanged: (value) => setModal(() => active = value)),
              ]))),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save')),
          ],
        ),
      ),
    );
    final values = (
      code: code.text,
      name: name.text,
      area: area.text,
      capacity: capacity.text,
      active: active,
    );
    code.dispose();
    name.dispose();
    area.dispose();
    capacity.dispose();
    if (saved != true || !context.mounted) return;
    try {
      await service.saveTable(
        tableId: table?['resource_id'] as int?,
        code: values.code, name: values.name, area: values.area,
        capacity: int.tryParse(values.capacity) ?? 0,
        active: values.active,
      );
      onChanged();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16), children: [
      Text('Tables & Seating',
        style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 7),
      const Text('Create table codes, areas and capacities. Occupied status is derived from saved OPEN orders.'),
      const SizedBox(height: 10),
      Align(alignment: Alignment.centerLeft,
        child: FilledButton.icon(
          onPressed: () => _edit(context),
          icon: const Icon(Icons.add), label: const Text('Add Table'))),
      const SizedBox(height: 12),
      if (snapshot.tables.isEmpty)
        const ListTile(title: Text('No tables configured. Parcel orders work without tables.')),
      LayoutBuilder(builder: (context, constraints) {
        final width = constraints.maxWidth < 500
            ? constraints.maxWidth
            : (constraints.maxWidth - 12) / 2;
        return Wrap(spacing: 12, runSpacing: 12, children: [
          for (final table in snapshot.tables)
            SizedBox(width: width, child: Card(
              child: ListTile(
                leading: Icon(
                  table['open_sale_id'] != null
                    ? Icons.event_seat : Icons.event_seat_outlined,
                  color: table['open_sale_id'] != null
                    ? Theme.of(context).colorScheme.error
                    : Theme.of(context).colorScheme.primary,
                ),
                title: Text(table['resource_name'].toString()),
                subtitle: Text(table['resource_code'].toString() + ' • ' +
                  OrdersService.tableArea(table) + ' • ' +
                  OrdersService.tableCapacity(table).toString() + ' seats'),
                trailing: Column(mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min, children: [
                    Text(table['status'] == 'INACTIVE' ? 'Inactive' :
                      table['open_sale_id'] != null ? 'Occupied' : 'Free',
                      style: Theme.of(context).textTheme.labelMedium),
                    const Icon(Icons.edit_outlined, size: 17),
                  ]),
                onTap: () => _edit(context, table),
              ),
            )),
        ]);
      }),
    ],
  );
}
