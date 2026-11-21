import 'package:flutter/material.dart';
import 'sales_service.dart';

class SalesPaymentsPage extends StatefulWidget {
  const SalesPaymentsPage({super.key, required this.service,
    required this.snapshot, required this.onSaved});
  final SalesService service;
  final SalesSnapshot snapshot;
  final VoidCallback onSaved;

  @override
  State<SalesPaymentsPage> createState() => _SalesPaymentsPageState();
}

class _SalesPaymentsPageState extends State<SalesPaymentsPage> {
  bool _busy = false;
  final _amount = TextEditingController();
  String _method = 'CASH';

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _collect(Map<String, Object?> bill) async {
    final due = SalesService.integer(bill['total_paise']) -
        SalesService.integer(bill['paid_paise']);
    _amount.text = (due/100).toStringAsFixed(2);
    _method = 'CASH';
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text('Collect · '+bill['sale_no'].toString()),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Confirmed outstanding: '+SalesService.money(due)),
            const SizedBox(height: 10),
            TextField(controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(
                  decimal: true),
              decoration: const InputDecoration(
                labelText: 'Collect amount ₹', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            DropdownButton<String>(value: _method, isExpanded: true,
              items: const [
                DropdownMenuItem(value: 'CASH', child: Text('Cash (confirmed)')),
                DropdownMenuItem(value: 'UPI', child: Text('UPI (pending)')),
                DropdownMenuItem(value: 'CARD', child: Text('Card (pending)')),
                DropdownMenuItem(value: 'BANK', child: Text('Bank (pending)')),
              ],
              onChanged: (value) {
                if (value != null) update(() => _method = value);
              },
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Record')),
          ],
        ),
      ),
    );
    if (approved != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.service.collect(
        SalesService.integer(bill['sale_id']),
        SalesPaymentInput(method: _method,
            amountPaise: SalesService.parsePaise(_amount.text)),
      );
      if (mounted) widget.onSaved();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final due = widget.snapshot.posted.where((row) =>
      SalesService.integer(row['total_paise']) >
          SalesService.integer(row['paid_paise'])).toList();
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('Payments & Credit', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 7),
      Text('Confirmed outstanding (latest 500 bills): '+
          SalesService.money(widget.snapshot.outstanding)),
      const SizedBox(height: 8),
      const Text('Pending UPI/Card/Bank transfers are NOT confirmed income. '
          'The service prevents duplicate pending collection above the bill total.'),
      const SizedBox(height: 10),
      if (due.isEmpty)
        const Card(child: ListTile(title: Text('No outstanding invoices'))),
      for (final bill in due)
        Card(child: ListTile(
          title: Text(bill['sale_no'].toString()),
          subtitle: Text('Due: '+SalesService.money(
              SalesService.integer(bill['total_paise'])-
              SalesService.integer(bill['paid_paise']))),
          trailing: OutlinedButton(
            onPressed: _busy ? null : () => _collect(bill),
            child: const Text('Collect')),
        )),
    ]);
  }
}
