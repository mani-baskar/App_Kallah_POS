import 'package:flutter/material.dart';
import 'orders_service.dart';

class OrdersManagementPage extends StatelessWidget {
  const OrdersManagementPage({
    super.key, required this.snapshot, required this.service,
    required this.onChanged,
  });
  final OrdersSnapshot snapshot;
  final OrdersService service;
  final VoidCallback onChanged;

  Future<void> _transfer(
      BuildContext context, Map<String, Object?> order) async {
    final options = snapshot.tables.where((table) =>
      table['status'] == 'ACTIVE' &&
      (table['open_sale_id'] == null ||
       table['resource_id'] == order['resource_id'])).toList();
    final selected = await showDialog<int>(context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Transfer / unassign table'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, -1),
            child: const Text('Parcel / no table')),
          for (final table in options)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx,
                  OrdersService.number(table['resource_id'])),
              child: Text(table['resource_name'].toString() + ' • ' +
                OrdersService.tableArea(table))),
          SimpleDialogOption(onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel')),
        ],
      ));
    if (selected == null || !context.mounted) return;
    try {
      await service.transferOrder(
        orderId: OrdersService.number(order['sale_id']),
        expectedVersion: OrdersService.number(order['row_version']),
        tableId: selected == -1 ? null : selected,
      );
      onChanged();
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Table transfer saved locally.')));
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(14), children: [
      Text('Order Management',
        style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 7),
      const Text('Move a running order to a free table, or remove its table assignment.'),
      const SizedBox(height: 12),
      if (snapshot.open.isEmpty)
        const ListTile(title: Text('No open orders to manage')),
      for (final order in snapshot.open)
        Card(child: ListTile(
          title: Text(order['sale_no'].toString()),
          subtitle: Text(order['table_name']?.toString() ??
              'Parcel / takeaway'),
          trailing: OutlinedButton.icon(
            onPressed: () => _transfer(context, order),
            icon: const Icon(Icons.swap_horiz),
            label: const Text('Transfer')),
        )),
      const SizedBox(height: 14),
      const Text('Order merge/split, cancellation approvals and waiter history need approved persistent audit fields; they are not enabled yet.'),
    ],
  );
}
