import 'package:flutter/material.dart';

import 'inventory_service.dart';

/// Reorder & Alerts covering all 3 canonical `inventory.reorder_alerts.*`
/// functions: low_stock_summary, edit_threshold_handoff, and
/// purchase_replenishment_handoff.
class InventoryReorderAlertsPage extends StatelessWidget {
  const InventoryReorderAlertsPage({
    super.key,
    required this.snapshot,
    this.service,
    this.onSaved,
    this.onEditThreshold,
  });

  final InventorySnapshot snapshot;
  final InventoryService? service;
  final VoidCallback? onSaved;
  final void Function(int itemId)? onEditThreshold;

  Future<void> _openReplenishmentHandoff(
    BuildContext context,
    int itemId,
  ) async {
    final svc = service;
    if (svc == null) return;
    try {
      final handoff = await svc.buildReplenishmentHandoff(itemId);
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text('Replenishment Handoff · ${handoff.itemName}'),
          content: SingleChildScrollView(
            child: SizedBox(
              width: 440,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Item Code: ${handoff.itemCode}'),
                  Text(
                    'On-hand: ${InventoryService.quantity(handoff.onHandMilli)} · '
                    'Reserved: ${InventoryService.quantity(handoff.reservedMilli)} · '
                    'Sellable: ${InventoryService.quantity(handoff.sellableMilli)} ${handoff.unitCode}',
                  ),
                  Text(
                    'Minimum threshold: ${InventoryService.quantity(handoff.reorderLevelMilli)} · '
                    'Suggested replenishment: ${InventoryService.quantity(handoff.suggestedQtyMilli)} ${handoff.unitCode}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const Divider(),
                  Text(
                    'Supplier Offers (${handoff.supplierOffers.length})',
                    style: Theme.of(dialog).textTheme.titleSmall,
                  ),
                  if (handoff.supplierOffers.isEmpty)
                    const Text('No supplier catalog lines linked yet.')
                  else
                    for (final offer in handoff.supplierOffers)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${offer['supplier_name']} (${offer['offer_ref']})',
                        ),
                        subtitle: Text(
                          'Rate ${InventoryService.rupees(InventoryService.number(offer['unit_price_paise']))}'
                          ' · Min ${InventoryService.quantity(InventoryService.number(offer['min_milli']))}'
                          ' · Lead ${offer['lead_days'] ?? '-'} days',
                        ),
                      ),
                  const Divider(),
                  Text(
                    'Open Replenishment / PO Steps (${handoff.openSteps.length})',
                    style: Theme.of(dialog).textTheme.titleSmall,
                  ),
                  if (handoff.openSteps.isEmpty)
                    const Text('No open purchase steps for this item.')
                  else
                    for (final step in handoff.openSteps)
                      Text(
                        '· ${step['step_kind']} ${step['document_no'] ?? step['step_uid']} '
                        '(${step['state']}) · Qty ${InventoryService.quantity(InventoryService.number(step['qty_milli']))}',
                      ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Replenishment handoff failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final policy = snapshot.policy;
    final canEditThreshold = policy.can(
      InventoryFunctionKeys.alertsEditThresholdHandoff,
    );
    final canReplenish = policy.can(
      InventoryFunctionKeys.alertsPurchaseReplenishmentHandoff,
    );

    final alerts = snapshot.lowStock.toList()
      ..sort((a, b) {
        final aQty = InventoryService.number(a['qty_milli']);
        final bQty = InventoryService.number(b['qty_milli']);
        return aQty.compareTo(bQty);
      });
    final negativeCount = alerts
        .where((i) => InventoryService.number(i['qty_milli']) < 0)
        .length;
    final outCount = alerts
        .where((i) => InventoryService.number(i['qty_milli']) == 0)
        .length;
    final lowCount = alerts
        .where((i) => InventoryService.number(i['qty_milli']) > 0)
        .length;

    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Text('Reorder & Alerts', style: theme.textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          'Local branch stock alerts · supplier quotes & open purchase steps',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            Chip(label: Text('Negative: $negativeCount')),
            Chip(label: Text('Out of Stock: $outCount')),
            Chip(label: Text('Low Stock: $lowCount')),
          ],
        ),
        const SizedBox(height: 10),
        if (alerts.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Row(
                children: [
                  Icon(Icons.check_circle_outline),
                  SizedBox(width: 12),
                  Expanded(child: Text('No low-stock or out-of-stock items.')),
                ],
              ),
            ),
          ),
        for (final item in alerts)
          () {
            final itemId = InventoryService.number(item['item_id']);
            final qty = InventoryService.number(item['qty_milli']);
            final reserved = InventoryService.number(item['reserved_milli']);
            final sellable = qty - reserved;
            final reorder = InventoryService.number(item['reorder_level_milli']);
            final offers = snapshot.supplierOffersByItemId[itemId] ?? const [];
            final openSteps = snapshot.openStepsByItemId[itemId] ?? const [];
            final suggested = reorder > sellable ? reorder - sellable : 0;
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        qty < 0
                            ? Icons.error_outline
                            : Icons.notification_important_outlined,
                        color: theme.colorScheme.error,
                      ),
                      title: Text('${item['item_name']}'),
                      subtitle: Text(
                        '${item['item_code']} · ${item['unit_code']}'
                        '\nOn-hand ${InventoryService.quantity(qty)}'
                        ' · Sellable ${InventoryService.quantity(sellable)}'
                        ' · Minimum ${InventoryService.quantity(reorder)}'
                        '${offers.isNotEmpty ? '\n${offers.length} supplier offer(s)' : ''}'
                        '${openSteps.isNotEmpty ? ' · ${openSteps.length} open PO step(s)' : ''}',
                      ),
                      trailing: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text('Suggested add'),
                          Text(
                            reorder > 0
                                ? InventoryService.quantity(suggested)
                                : 'Set minimum',
                            style: theme.textTheme.labelLarge,
                          ),
                        ],
                      ),
                    ),
                    if ((canEditThreshold && onEditThreshold != null) ||
                        (canReplenish && service != null))
                      Wrap(
                        spacing: 8,
                        children: [
                          if (canEditThreshold && onEditThreshold != null)
                            OutlinedButton.icon(
                              onPressed: () => onEditThreshold!(itemId),
                              icon: const Icon(Icons.edit_outlined, size: 16),
                              label: const Text('Edit Threshold'),
                            ),
                          if (canReplenish && service != null)
                            FilledButton.tonalIcon(
                              onPressed: () =>
                                  _openReplenishmentHandoff(context, itemId),
                              icon: const Icon(
                                Icons.shopping_cart_checkout_outlined,
                                size: 16,
                              ),
                              label: const Text('Replenish Handoff'),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            );
          }(),
        const SizedBox(height: 12),
        Text(
          'Reorder alerts never auto-create purchases or mutate stock. Use Edit Threshold or Replenish Handoff.',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
