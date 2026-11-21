import 'package:flutter/material.dart';
import 'sales_service.dart';

class SalesOverviewPage extends StatelessWidget {
  const SalesOverviewPage({
    super.key, required this.snapshot, required this.onOpen,
  });
  final SalesSnapshot snapshot;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final collected = snapshot.posted.fold<int>(0,
      (sum, bill) => sum + SalesService.integer(bill['paid_paise']));
    final values = <(String, String, IconData)>[
      ("Today's Sales", SalesService.money(snapshot.todayTotal),
          Icons.currency_rupee_outlined),
      ("Today's Bills", snapshot.todayCount.toString(), Icons.receipt_outlined),
      ('Collected (recent)', SalesService.money(collected), Icons.payments_outlined),
      ('Due (recent)', SalesService.money(snapshot.outstanding),
          Icons.pending_actions_outlined),
    ];
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('Sales overview', style: theme.textTheme.titleLarge),
      const SizedBox(height: 6),
      const Text('Active branch · encrypted local invoices. '
          'Collection and dues cover the latest 500 bills.'),
      const SizedBox(height: 15),
      LayoutBuilder(builder: (context, size) => GridView.builder(
        shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
        itemCount: values.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: (size.maxWidth / 210).floor().clamp(1, 4),
          childAspectRatio: 1.85, mainAxisSpacing: 8, crossAxisSpacing: 8),
        itemBuilder: (_, i) {
          final card = values[i];
          return Card(child: Padding(padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(card.$1, maxLines: 1, overflow: TextOverflow.ellipsis),
                Row(children: [
                  Icon(card.$3, size: 26, color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                  Expanded(child: FittedBox(
                    fit: BoxFit.scaleDown, alignment: Alignment.centerRight,
                    child: Text(card.$2, style: theme.textTheme.titleLarge))),
                ]),
              ]),
          ));
        },
      )),
      const SizedBox(height: 14),
      Wrap(spacing: 9, runSpacing: 9, children: [
        FilledButton.icon(onPressed: () => onOpen('billing'),
          icon: const Icon(Icons.add), label: const Text('New Bill')),
        OutlinedButton.icon(onPressed: () => onOpen('hold'),
          icon: const Icon(Icons.pause_circle_outline),
          label: Text('Held Bills ('+snapshot.drafts.length.toString()+')')),
        OutlinedButton.icon(onPressed: () => onOpen('history'),
          icon: const Icon(Icons.history), label: const Text('Bill History')),
      ]),
      const SizedBox(height: 17),
      Text('Recent posted bills', style: theme.textTheme.titleMedium),
      if (snapshot.posted.isEmpty)
        const Padding(padding: EdgeInsets.all(15),
          child: Text('No posted bills for this branch yet.')),
      for (final bill in snapshot.posted.take(8))
        Card(child: ListTile(
          title: Text(bill['sale_no'].toString()),
          subtitle: Text('Confirmed: ' + SalesService.money(
              SalesService.integer(bill['paid_paise']))),
          trailing: Text(SalesService.money(
              SalesService.integer(bill['total_paise']))),
          onTap: () => onOpen('history'),
        )),
    ]);
  }
}
