import 'package:flutter/material.dart';

import 'inventory_service.dart';

class InventoryReorderAlertsPage extends StatelessWidget {
  const InventoryReorderAlertsPage({super.key, required this.snapshot});

  final InventorySnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final alerts = snapshot.lowStock.toList()
      ..sort((a, b) {
        final aQty = InventoryService.number(a['qty_milli']);
        final bQty = InventoryService.number(b['qty_milli']);
        return aQty.compareTo(bQty);
      });
    final theme = Theme.of(context);
    return ListView(padding: const EdgeInsets.all(14), children: [
      Text('Reorder & Alerts', style: theme.textTheme.titleLarge),
      const SizedBox(height: 4),
      Text('Local branch stock alerts · suggested top-up only',
          style: theme.textTheme.bodySmall),
      const SizedBox(height: 13),
      if (alerts.isEmpty)
        const Card(child: Padding(
          padding: EdgeInsets.all(20),
          child: Row(children: [
            Icon(Icons.check_circle_outline),
            SizedBox(width: 12),
            Expanded(child: Text('No low-stock or out-of-stock items.')),
          ]),
        )),
      for (final item in alerts)
        Card(child: ListTile(
          leading: Icon(
            Icons.notification_important_outlined,
            color: theme.colorScheme.error,
          ),
          title: Text('${item['item_name']}'),
          subtitle: Text('${item['item_code']} · ${item['unit_code']}'
              '\nCurrent ${InventoryService.quantity(InventoryService.number(item['qty_milli']))}'
              ' · Minimum ${InventoryService.quantity(InventoryService.number(item['reorder_level_milli']))}'),
          isThreeLine: true,
          trailing: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Text('Suggested add'),
              Text(InventoryService.number(item['reorder_level_milli']) > 0
                  ? InventoryService.quantity(
                      (InventoryService.number(item['reorder_level_milli']) -
                      InventoryService.number(item['qty_milli']')).clamp(0, 1000000000000))
                  : 'Set minimum',
                style: theme.textTheme.labelLarge),
            ],
          ),
        )),
      const SizedBox(height: 12),
      Text('Reorder level can be edited from Products → Price / reorder level. '
          'This page does not create purchase orders or change stock.',
          style: theme.textTheme.bodySmall),
    ]);
  }
}
