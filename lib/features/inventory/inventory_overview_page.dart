import 'package:flutter/material.dart';

import 'inventory_service.dart';

class InventoryOverviewPage extends StatelessWidget {
  const InventoryOverviewPage({super.key, required this.snapshot});

  final InventorySnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final stocked = snapshot.stocked;
    final out = stocked.where(
      (p) => InventoryService.number(p['qty_milli']) <= 0,
    ).length;
    final low = stocked.where((p) {
      final qty = InventoryService.number(p['qty_milli']);
      final level = InventoryService.number(p['reorder_level_milli']);
      return qty > 0 && level > 0 && qty <= level;
    }).length;
    final cards = <(String, String, IconData)>[
      ('Products', '${snapshot.products.length}', Icons.inventory_2_outlined),
      ('Stock Value', InventoryService.rupees(snapshot.totalValuePaise),
          Icons.payments_outlined),
      ('Low Stock', '$low', Icons.warning_amber_outlined),
      ('Out of Stock', '$out', Icons.remove_shopping_cart_outlined),
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Inventory overview', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 5),
        Text('Current activated branch · local encrypted stock',
          style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 15),
        LayoutBuilder(builder: (context, size) {
          final estimated = (size.maxWidth / 200).floor();
          final columns = estimated < 1 ? 1 : (estimated > 4 ? 4 : estimated);
          return GridView.builder(
            shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
            itemCount: cards.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              childAspectRatio: size.maxWidth < 500 ? 1.65 : 1.85,
              crossAxisSpacing: 10, mainAxisSpacing: 10,
            ),
            itemBuilder: (_, i) {
              final card = cards[i];
              return Card(child: Padding(
                padding: const EdgeInsets.all(13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(card.$1, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge),
                    Row(children: [
                      Icon(card.$3, color: Theme.of(context).colorScheme.primary,
                          size: 25),
                      const SizedBox(width: 8),
                      Expanded(child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(card.$2, style:
                            Theme.of(context).textTheme.titleLarge),
                      )),
                    ]),
                  ],
                ),
              ));
            },
          );
        }),
        const SizedBox(height: 18),
        Text('Recent stock activity', style: Theme.of(context).textTheme.titleMedium),
        if (snapshot.movements.isEmpty)
          const Padding(
            padding: EdgeInsets.all(18),
            child: Text('No stock movements recorded for this branch.'),
          ),
        for (final movement in snapshot.movements.take(6))
          Card(child: ListTile(
            dense: true,
            leading: Icon(Icons.swap_vert,
                color: Theme.of(context).colorScheme.primary),
            title: Text('${movement['item_name']}'),
            subtitle: Text('${movement['reason']} · ${movement['item_code']}'),
            trailing: Text(
              '${InventoryService.number(movement['qty_delta_milli']) > 0 ? '+' : ''}'
              '${InventoryService.quantity(InventoryService.number(movement['qty_delta_milli']))}',
            ),
          )),
        const SizedBox(height: 12),
        const Text('Stock value is estimated from current quantity × saved cost price.'),
      ],
    );
  }
}
