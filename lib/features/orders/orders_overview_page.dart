import 'package:flutter/material.dart';
import 'orders_service.dart';

class OrdersOverviewPage extends StatelessWidget {
  const OrdersOverviewPage({
    super.key, required this.snapshot, required this.onOpen,
  });
  final OrdersSnapshot snapshot;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final total = snapshot.open.fold<int>(0,
        (sum, row) => sum + OrdersService.number(row['total_paise']));
    final occupied = snapshot.occupiedTables;
    final available = snapshot.activeTables - occupied;
    final tiles = <(String, String, IconData, String)>[
      ('Running orders', snapshot.open.length.toString(),
          Icons.receipt_long_outlined, 'live'),
      ('Occupied tables', occupied.toString(),
          Icons.table_restaurant_outlined, 'tables'),
      ('Free tables', available.clamp(0, 999999).toString(),
          Icons.event_seat_outlined, 'tables'),
      ('Open value', OrdersService.money(total),
          Icons.currency_rupee_outlined, 'live'),
    ];
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('Orders & Tables', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 6),
      const Text('Branch-local running orders and seating. Payment is handled in Sales & Billing.'),
      const SizedBox(height: 18),
      LayoutBuilder(builder: (context, constraints) {
        final itemWidth = constraints.maxWidth < 500
            ? (constraints.maxWidth - 12) / 2
            : (constraints.maxWidth - 36) / 4;
        return Wrap(spacing: 12, runSpacing: 12, children: [
          for (final tile in tiles)
            SizedBox(width: itemWidth, child: Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(onTap: () => onOpen(tile.$4),
                child: Padding(padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tile.$1, maxLines: 2),
                      const SizedBox(height: 12),
                      Row(children: [
                        Icon(tile.$3, size: 27,
                          color: Theme.of(context).colorScheme.primary),
                        const SizedBox(width: 8),
                        Expanded(child: Text(tile.$2,
                          style: Theme.of(context).textTheme.titleMedium)),
                      ]),
                    ]))),
            )),
        ]);
      }),
      const SizedBox(height: 18),
      Text('Recent running orders',
        style: Theme.of(context).textTheme.titleMedium),
      if (snapshot.open.isEmpty)
        const Padding(padding: EdgeInsets.all(16),
          child: Text('No active orders. Start one from New Order.')),
      for (final order in snapshot.open.take(6))
        ListTile(
          leading: const Icon(Icons.room_service_outlined),
          title: Text(order['sale_no'].toString()),
          subtitle: Text(order['table_name']?.toString() ?? 'Parcel / takeaway'),
          trailing: Text(OrdersService.money(
            OrdersService.number(order['total_paise']))),
          onTap: () => onOpen('live'),
        ),
    ]);
  }
}
