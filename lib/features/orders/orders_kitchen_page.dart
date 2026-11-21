import 'package:flutter/material.dart';
import 'orders_service.dart';

/// Read-only KOT queue backed by persisted OPEN order lines.
/// Preparation-status history, KOT printing and station mapping need their
/// own approved schema; do not pretend those states are persisted.
class OrdersKitchenPage extends StatelessWidget {
  const OrdersKitchenPage({
    super.key, required this.snapshot, required this.service,
    required this.onChanged,
  });
  final OrdersSnapshot snapshot;
  final OrdersService service;
  final VoidCallback onChanged;

  Future<void> _handoff(
      BuildContext context, Map<String, Object?> order) async {
    final confirmed = await showDialog<bool>(
      context: context, builder: (ctx) => AlertDialog(
        title: const Text('Food ready for billing?'),
        content: const Text(
          'Send this order to Sales & Billing as a held draft bill?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Send to Billing')),
        ],
      ));
    if (confirmed != true || !context.mounted) return;
    try {
      await service.sendToBilling(
        OrdersService.number(order['sale_id']),
        OrdersService.number(order['row_version']),
      );
      onChanged();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(14), children: [
      Text('Kitchen / KOT', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      const Text('Live kitchen ticket preview. Preparation stages and printer routing require approved database fields.'),
      if (snapshot.open.isEmpty)
        const ListTile(title: Text('No open kitchen tickets')),
      for (final order in snapshot.open)
        Card(child: ExpansionTile(
          leading: const Icon(Icons.restaurant_outlined),
          title: Text(order['sale_no'].toString()),
          subtitle: Text(order['table_name']?.toString() ?? 'Parcel / takeaway'),
          children: [
            FutureBuilder<List<Map<String, Object?>>>(
              future: service.orderLines(
                OrdersService.number(order['sale_id'])),
              builder: (context, result) {
                if (result.hasError) {
                  return Padding(padding: const EdgeInsets.all(12),
                    child: Text(result.error.toString()));
                }
                if (!result.hasData) return const LinearProgressIndicator();
                return Column(children: [
                  for (final line in result.requireData)
                    ListTile(
                      leading: const Icon(Icons.soup_kitchen_outlined),
                      title: Text(line['item_name_snapshot'].toString()),
                      trailing: Text(OrdersService.quantity(
                        OrdersService.number(line['qty_milli'])) + ' ' +
                        line['unit_code_snapshot'].toString()),
                    ),
                ]);
              },
            ),
            Padding(padding: const EdgeInsets.all(10),
              child: FilledButton.icon(
                onPressed: () => _handoff(context, order),
                icon: const Icon(Icons.receipt_long_outlined),
                label: const Text('Ready • Send to Billing')),
            ),
          ],
        )),
    ],
  );
}
