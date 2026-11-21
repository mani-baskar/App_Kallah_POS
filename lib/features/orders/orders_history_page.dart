import 'package:flutter/material.dart';
import 'orders_service.dart';

class OrdersHistoryPage extends StatelessWidget {
  const OrdersHistoryPage({
    super.key, required this.snapshot, required this.service,
  });
  final OrdersSnapshot snapshot;
  final OrdersService service;

  Future<void> _inspect(BuildContext context, int saleId) async {
    await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Order items'),
      content: SizedBox(width: 450, child:
        FutureBuilder<List<Map<String, Object?>>>(
          future: service.orderLines(saleId),
          builder: (context, result) {
            if (result.hasError) return Text(result.error.toString());
            if (!result.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return ListView(shrinkWrap: true, children: [
              for (final line in result.requireData)
                ListTile(
                  title: Text(line['item_name_snapshot'].toString()),
                  subtitle: Text(OrdersService.quantity(
                    OrdersService.number(line['qty_milli']))),
                  trailing: Text(OrdersService.money(
                    OrdersService.number(line['line_total_paise']))),
                ),
            ]);
          },
        )),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx),
        child: const Text('Close'))],
    ));
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(12), children: [
      Text('Order History', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 6),
      const Text('Completed invoices, handed-off drafts and voided orders from this branch.'),
      if (snapshot.history.isEmpty)
        const ListTile(title: Text('No past orders in this branch')),
      for (final row in snapshot.history)
        Card(child: ListTile(
          leading: const Icon(Icons.history_outlined),
          title: Text(row['sale_no'].toString()),
          subtitle: Text(row['status'].toString() + ' • ' +
              (row['table_name']?.toString() ?? 'No table')),
          trailing: Text(OrdersService.money(
            OrdersService.number(row['total_paise']))),
          onTap: () => _inspect(context,
            OrdersService.number(row['sale_id'])),
        )),
    ],
  );
}
