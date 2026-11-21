import 'package:flutter/material.dart';
import 'orders_service.dart';

class OrdersLiveOrdersPage extends StatelessWidget {
  const OrdersLiveOrdersPage({
    super.key, required this.snapshot, required this.service,
    required this.onEdit, required this.onChanged,
  });

  final OrdersSnapshot snapshot;
  final OrdersService service;
  final ValueChanged<Map<String, Object?>> onEdit;
  final VoidCallback onChanged;

  Future<void> _showLines(BuildContext context, int orderId) async {
    await showModalBottomSheet<void>(context: context,
      isScrollControlled: true, builder: (ctx) =>
        SafeArea(child: Padding(padding: const EdgeInsets.all(18),
          child: FutureBuilder<List<Map<String, Object?>>>(
            future: service.orderLines(orderId),
            builder: (context, result) {
              if (result.hasError) return Text(result.error.toString());
              if (!result.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              return ListView(shrinkWrap: true, children: [
                Text('Order items', style: Theme.of(ctx).textTheme.titleLarge),
                const SizedBox(height: 12),
                for (final line in result.requireData)
                  ListTile(
                    title: Text(line['item_name_snapshot'].toString()),
                    subtitle: Text(OrdersService.quantity(
                      OrdersService.number(line['qty_milli'])) + ' ' +
                      line['unit_code_snapshot'].toString()),
                    trailing: Text(OrdersService.money(
                      OrdersService.number(line['line_total_paise']))),
                  ),
              ]);
            },
          ))));
  }

  Future<void> _billing(
      BuildContext context, Map<String, Object?> row) async {
    final okay = await showDialog<bool>(context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Send to Sales & Billing?'),
        content: const Text('The order becomes a held DRAFT bill. Complete payment and stock posting in Sales & Billing.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Back')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Send')),
        ],
      ));
    if (okay != true || !context.mounted) return;
    try {
      await service.sendToBilling(OrdersService.number(row['sale_id']),
          OrdersService.number(row['row_version']));
      onChanged();
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sent to Sales & Billing draft list.')));
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(12), children: [
      Text('Live Orders', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 6),
      const Text('OPEN orders only. Changes are saved locally and captured by the existing sync queue.'),
      if (snapshot.open.isEmpty)
        const ListTile(title: Text('No running orders')),
      for (final row in snapshot.open)
        Card(child: Padding(padding: const EdgeInsets.all(10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ListTile(
                title: Text(row['sale_no'].toString()),
                subtitle: Text(row['table_name']?.toString() ?? 'Parcel / takeaway'),
                trailing: Text(OrdersService.money(
                  OrdersService.number(row['total_paise']))),
              ),
              Wrap(spacing: 8, children: [
                OutlinedButton.icon(onPressed: () => _showLines(context,
                    OrdersService.number(row['sale_id'])),
                  icon: const Icon(Icons.visibility_outlined),
                  label: const Text('Items')),
                OutlinedButton.icon(onPressed: () => onEdit(row),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit')),
                FilledButton.icon(onPressed: () => _billing(context, row),
                  icon: const Icon(Icons.receipt_long_outlined),
                  label: const Text('Send to Billing')),
              ]),
            ],
          ))),
    ],
  );
}
