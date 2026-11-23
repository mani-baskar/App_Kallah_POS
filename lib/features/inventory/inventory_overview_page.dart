import 'package:flutter/material.dart';

import 'inventory_service.dart';

/// Inventory Overview covering all 7 canonical `inventory.overview.*` functions:
/// open, product_count, stock_valuation, low_stock_count, out_of_stock_count,
/// recent_activity, and permission_filtered_cards.
class InventoryOverviewPage extends StatefulWidget {
  const InventoryOverviewPage({
    super.key,
    required this.snapshot,
    this.onNavigateTab,
  });

  final InventorySnapshot snapshot;
  final void Function(String tabId)? onNavigateTab;

  @override
  State<InventoryOverviewPage> createState() => _InventoryOverviewPageState();
}

class _InventoryOverviewPageState extends State<InventoryOverviewPage> {
  String _window = 'all';

  List<Map<String, Object?>> _filteredMovements() {
    if (_window == 'all') return widget.snapshot.movements;
    final now = DateTime.now();
    final cutoffMs = switch (_window) {
      'today' => DateTime(now.year, now.month, now.day).millisecondsSinceEpoch,
      '7d' => now.subtract(const Duration(days: 7)).millisecondsSinceEpoch,
      '30d' => now.subtract(const Duration(days: 30)).millisecondsSinceEpoch,
      _ => 0,
    };
    return widget.snapshot.movements
        .where((m) => InventoryService.number(m['movement_at_ms']) >= cutoffMs)
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = widget.snapshot;
    final policy = snapshot.policy;
    final stocked = snapshot.stocked;
    final out = stocked
        .where((p) => InventoryService.number(p['qty_milli']) <= 0)
        .length;
    final neg = snapshot.negativeStock.length;
    final low = stocked.where((p) {
      final qty = InventoryService.number(p['qty_milli']);
      final level = InventoryService.number(p['reorder_level_milli']);
      return qty > 0 && level > 0 && qty <= level;
    }).length;

    // Permission-filtered KPI cards (`inventory.overview.permission_filtered_cards`)
    final cards = <(String, String, String, IconData, String?)>[
      if (policy.can(InventoryFunctionKeys.overviewProductCount))
        (
          'Products',
          '${snapshot.activeProducts.length}',
          '${stocked.length} stocked · ${snapshot.products.length - snapshot.activeProducts.length} inactive',
          Icons.inventory_2_outlined,
          'products',
        ),
      if (policy.can(InventoryFunctionKeys.overviewStockValuation))
        (
          'Stock Value',
          InventoryService.rupees(snapshot.totalValuePaise),
          snapshot.totalReservedMilli > 0
              ? 'Reserved: ${InventoryService.quantity(snapshot.totalReservedMilli)}'
              : 'Cost-layer & unit-cost basis',
          Icons.payments_outlined,
          'balance',
        ),
      if (policy.can(InventoryFunctionKeys.overviewLowStockCount))
        (
          'Low Stock',
          '$low',
          'At or below reorder level',
          Icons.warning_amber_outlined,
          'alerts',
        ),
      if (policy.can(InventoryFunctionKeys.overviewOutOfStockCount))
        (
          'Out of Stock',
          '$out',
          neg > 0 ? '$neg negative attention' : 'Zero balance items',
          Icons.remove_shopping_cart_outlined,
          'balance',
        ),
    ];

    final recent = _filteredMovements();
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Inventory overview', style: theme.textTheme.titleLarge),
            if (policy.branchName.isNotEmpty)
              Chip(
                visualDensity: VisualDensity.compact,
                label: Text(
                  '${policy.branchName}'
                  '${policy.branchCode.isEmpty ? '' : ' (${policy.branchCode})'}',
                ),
              ),
            if (policy.planName.isNotEmpty)
              Chip(
                visualDensity: VisualDensity.compact,
                label: Text('Plan: ${policy.planName}'),
              ),
            Chip(
              visualDensity: VisualDensity.compact,
              label: Text('Role: ${policy.actorRole}'),
            ),
            if (policy.hasWriteLease)
              Chip(
                visualDensity: VisualDensity.compact,
                avatar: Icon(
                  policy.writeLeaseExpired
                      ? Icons.error_outline
                      : Icons.verified_user_outlined,
                  size: 16,
                ),
                label: Text(
                  policy.writeLeaseExpired
                      ? 'Offline Lease Expired'
                      : 'Offline Write Lease Active',
                ),
              ),
            if (snapshot.pendingAdjustmentReviews > 0)
              ActionChip(
                visualDensity: VisualDensity.compact,
                avatar: const Icon(Icons.pending_actions_outlined, size: 16),
                label: Text(
                  '${snapshot.pendingAdjustmentReviews} pending count review(s)',
                ),
                onPressed: widget.onNavigateTab == null
                    ? null
                    : () => widget.onNavigateTab!('count'),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Offline-first local encrypted stock · ${snapshot.totalMovementCount} total ledger entries',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 14),
        if (cards.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('No overview KPI cards are granted for your role.'),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, size) {
              final estimated = (size.maxWidth / 210).floor();
              final columns = estimated < 1 ? 1 : (estimated > 4 ? 4 : estimated);
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: cards.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  childAspectRatio: size.maxWidth < 500 ? 1.5 : 1.7,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                ),
                itemBuilder: (_, i) {
                  final card = cards[i];
                  return Card(
                    child: InkWell(
                      onTap: (widget.onNavigateTab != null && card.$5 != null)
                          ? () => widget.onNavigateTab!(card.$5!)
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              card.$1,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelLarge,
                            ),
                            Row(
                              children: [
                                Icon(
                                  card.$4,
                                  color: theme.colorScheme.primary,
                                  size: 24,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerRight,
                                    child: Text(
                                      card.$2,
                                      style: theme.textTheme.titleLarge,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              card.$3,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        if (policy.can(InventoryFunctionKeys.overviewRecentActivity)) ...[
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Recent stock activity',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              for (final opt in const [
                ('all', 'All'),
                ('today', 'Today'),
                ('7d', '7d'),
                ('30d', '30d'),
              ])
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(opt.$2),
                    selected: _window == opt.$1,
                    onSelected: (_) => setState(() => _window = opt.$1),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (recent.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('No stock movements recorded for this window.'),
            )
          else
            for (final movement in recent.take(8))
              Card(
                child: ListTile(
                  dense: true,
                  leading: Icon(
                    Icons.swap_vert,
                    color: theme.colorScheme.primary,
                  ),
                  title: Text('${movement['item_name']}'),
                  subtitle: Text(
                    '${movement['reason']} · ${movement['item_code']}'
                    '${movement['notes'] == null ? '' : ' · ${movement['notes']}'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Text(
                    '${InventoryService.number(movement['qty_delta_milli']) > 0 ? '+' : ''}'
                    '${InventoryService.quantity(InventoryService.number(movement['qty_delta_milli']))}',
                  ),
                ),
              ),
        ],
        const SizedBox(height: 12),
        const Text(
          'Stock value uses inv_stock_cost_entries layers when posted, falling back to current quantity × saved cost price.',
        ),
      ],
    );
  }
}
