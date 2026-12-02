import 'package:flutter/material.dart';

import 'sales_service.dart';

class SalesOverviewPage extends StatelessWidget {
  const SalesOverviewPage({
    super.key,
    required this.snapshot,
    required this.onOpen,
  });

  final SalesSnapshot snapshot;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final policy = snapshot.policy;
    final collected = snapshot.posted.fold<int>(
      0,
      (sum, bill) => sum + SalesService.integer(bill['paid_paise']),
    );
    final kpis = <(String, String, String, IconData, Color, String)>[
      if (policy.canAny([
        SalesFunctionKeys.overviewTodayPostedSales,
        SalesFunctionKeys.overviewTodayPostedBillCount,
      ]))
        (
          "Today's Sales",
          policy.can(SalesFunctionKeys.overviewTodayPostedSales)
              ? SalesService.money(snapshot.todayTotal)
              : '—',
          policy.can(SalesFunctionKeys.overviewTodayPostedBillCount)
              ? '${snapshot.todayCount} posted today'
              : 'Posted summary',
          Icons.currency_rupee_outlined,
          colors.primary,
          'history',
        ),
      if (policy.canAny([
        SalesFunctionKeys.overviewAccuratePeriodTotals,
        SalesFunctionKeys.paymentsList,
      ]))
        (
          'Collected',
          SalesService.money(collected),
          'Confirmed cash / UPI',
          Icons.payments_outlined,
          const Color(0xFF2E7D32),
          'payments',
        ),
      if (policy.can(SalesFunctionKeys.overviewRecentUnpaidAmount))
        (
          'Pending / Due',
          SalesService.money(snapshot.outstanding),
          '${snapshot.pendingPayments.length} unverified · credit',
          Icons.pending_actions_outlined,
          Colors.orange.shade800,
          'payments',
        ),
      if (policy.canAny([
        SalesFunctionKeys.billingHold,
        SalesFunctionKeys.quotationsCreate,
      ]))
        (
          'Held / Quotes',
          '${snapshot.drafts.length} / ${snapshot.quotations.where((q) => q['state'] == 'OPEN').length}',
          'Drafts · Open quotes',
          Icons.request_quote_outlined,
          colors.tertiary,
          'quotation',
        ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 92),
      children: [
        // Compact 2x2 KPI Grid (matching Inventory Overview)
        if (kpis.isNotEmpty)
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 760 ? 4 : 2;
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: kpis.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  mainAxisExtent: 102,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemBuilder: (_, i) {
                  final card = kpis[i];
                  return InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => onOpen(card.$6),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          colors.surface,
                          card.$5.withValues(alpha: 0.1),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: card.$5.withValues(alpha: 0.22),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: card.$5.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(card.$4, size: 16, color: card.$5),
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                card.$1,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            card.$2,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        Text(
                          card.$3,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
        const SizedBox(height: 12),

        // Compact Quick Action Pills
        SizedBox(
          height: 38,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              FilledButton.icon(
                onPressed: () => onOpen('billing'),
                icon: const Icon(Icons.add, size: 17),
                label: const Text('New Bill'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () => onOpen('quotations'),
                icon: const Icon(Icons.request_quote_outlined, size: 17),
                label: const Text('Quotations'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () => onOpen('hold'),
                icon: const Icon(Icons.pause_circle_outline, size: 17),
                label: Text('Held (${snapshot.drafts.length})'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () => onOpen('history'),
                icon: const Icon(Icons.history, size: 17),
                label: const Text('History'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        Row(
          children: [
            Expanded(
              child: Text(
                'Recent Posted Bills',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (snapshot.posted.isNotEmpty)
              TextButton(
                onPressed: () => onOpen('history'),
                child: const Text('View all'),
              ),
          ],
        ),
        if (snapshot.posted.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            decoration: BoxDecoration(
              color: colors.primaryContainer.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.outlineVariant),
            ),
            child: const Center(
              child: Text('No posted bills for this branch yet.'),
            ),
          )
        else
          for (final bill in snapshot.posted.take(8))
            () {
              final shortCode = SalesService.shortBillCode(bill);
              final total = SalesService.integer(bill['total_paise']);
              final paid = SalesService.integer(bill['paid_paise']);
              final pending = SalesService.integer(bill['pending_paise']);
              final customer = (bill['customer_name']?.toString() ?? '').trim();
              final isPaid = paid >= total && total > 0;
              final statusLabel = isPaid
                  ? 'Paid'
                  : pending > 0
                  ? 'Pending'
                  : 'Due';
              final statusColor = isPaid
                  ? const Color(0xFF2E7D32)
                  : pending > 0
                  ? const Color(0xFF245A9C)
                  : Colors.orange.shade800;

              return Card(
                margin: const EdgeInsets.only(bottom: 7),
                elevation: 0.6,
                color: colors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: colors.outlineVariant.withValues(alpha: 0.85),
                  ),
                ),
                child: ListTile(
                  dense: true,
                  onTap: () => onOpen('history'),
                  leading: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      shortCode,
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 12,
                        color: colors.onPrimaryContainer,
                      ),
                    ),
                  ),
                  title: Text(
                    customer.isEmpty ? 'Walk-in Customer' : customer,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  subtitle: Text(
                    'Confirmed: ${SalesService.money(paid)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  trailing: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        SalesService.money(total),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          statusLabel,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: statusColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }(),
      ],
    );
  }
}
