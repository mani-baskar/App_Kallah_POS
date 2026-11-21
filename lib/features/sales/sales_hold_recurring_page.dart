import 'package:flutter/material.dart';

import 'sales_service.dart';

class SalesHoldRecurringPage extends StatefulWidget {
  const SalesHoldRecurringPage({super.key, required this.service,
    required this.snapshot, required this.onResume, required this.onSaved});
  final SalesService service;
  final SalesSnapshot snapshot;
  final ValueChanged<int> onResume;
  final VoidCallback onSaved;

  @override
  State<SalesHoldRecurringPage> createState() => _SalesHoldRecurringPageState();
}

class _SalesHoldRecurringPageState extends State<SalesHoldRecurringPage> {
  bool _busy = false;

  Future<void> _void(Map<String, Object?> bill) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Cancel held bill?'),
        content: Text('Mark '+bill['sale_no'].toString()+
            ' VOID? The audit trail will remain.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep')),
          FilledButton(onPressed: () => Navigator.pop(context, true),
            child: const Text('Void Draft')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.service.voidDraft(SalesService.integer(bill['sale_id']));
      if (mounted) widget.onSaved();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16), children: [
      Text('Hold & Recurring',
        style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 7),
      Text('Held drafts: '+widget.snapshot.drafts.length.toString()),
      const SizedBox(height: 8),
      if (widget.snapshot.drafts.isEmpty)
        const Card(child: ListTile(
          title: Text('No held bills'),
          subtitle: Text('Use Hold Bill in New Billing to resume later.'))),
      for (final bill in widget.snapshot.drafts)
        Card(child: ListTile(
          title: Text(bill['sale_no'].toString()),
          subtitle: Text(SalesService.money(
            SalesService.integer(bill['total_paise']))+
            ' · Draft, not included in sales'),
          trailing: Wrap(mainAxisSize: MainAxisSize.min, children: [
            IconButton(
              tooltip: 'Resume',
              onPressed: _busy ? null :
                () => widget.onResume(SalesService.integer(bill['sale_id'])),
              icon: const Icon(Icons.play_arrow_outlined)),
            IconButton(
              tooltip: 'Void draft',
              onPressed: _busy ? null : () => _void(bill),
              icon: const Icon(Icons.cancel_outlined)),
          ]),
        )),
      const SizedBox(height: 17),
      const Card(child: ListTile(
        leading: Icon(Icons.event_repeat_outlined),
        title: Text('Recurring Billing — setup required'),
        subtitle: Text('A schedule, next-run timestamp, customer mapping '
            'and idempotent generation are not in the approved schema. '
            'No automatic invoices will be created.'),
      )),
    ],
  );
}
