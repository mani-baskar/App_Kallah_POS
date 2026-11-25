import 'package:flutter/material.dart';
import 'sales_service.dart';

class SalesPaymentsPage extends StatefulWidget {
  const SalesPaymentsPage({
    super.key,
    required this.service,
    required this.snapshot,
    required this.onSaved,
  });
  final SalesService service;
  final SalesSnapshot snapshot;
  final VoidCallback onSaved;

  @override
  State<SalesPaymentsPage> createState() => _SalesPaymentsPageState();
}

class _SalesPaymentsPageState extends State<SalesPaymentsPage> {
  bool _busy = false;

  Future<void> _confirmPending(Map<String, Object?> payment) async {
    final paymentId = SalesService.integer(payment['payment_id']);
    final amountText = SalesService.money(
      SalesService.integer(payment['amount_paise']),
    );
    final ref = await showDialog<String>(
      context: context,
      builder: (_) => _ConfirmDigitalPaymentDialog(
        saleNo: '${payment['sale_no']}',
        method: '${payment['method']}',
        amountText: amountText,
        initialRef: (payment['reference_code']?.toString() ?? '').trim(),
      ),
    );
    if (ref == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.service.confirmPendingPayment(
        paymentId,
        referenceCode: ref.isEmpty ? null : ref,
      );
      if (mounted) widget.onSaved();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancelPending(Map<String, Object?> payment) async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Cancel pending ${payment['method']}?'),
        content: Text(
          'Mark the pending ${SalesService.money(SalesService.integer(payment['amount_paise']))} '
          'entry on ${payment['sale_no']} as CANCELLED so you can collect another payment method?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep Pending'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel Pending'),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.service.cancelPendingPayment(
        SalesService.integer(payment['payment_id']),
      );
      if (mounted) widget.onSaved();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _collect(Map<String, Object?> bill) async {
    final total = SalesService.integer(bill['total_paise']);
    final paid = SalesService.integer(bill['paid_paise']);
    final pending = SalesService.integer(bill['pending_paise']);
    final collectible = (total - paid - pending).clamp(0, total);
    if (collectible <= 0) return;

    final result = await showDialog<(String, int)>(
      context: context,
      builder: (_) => _CollectInvoiceDialog(
        saleNo: '${bill['sale_no']}',
        collectiblePaise: collectible,
      ),
    );
    if (result == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.service.collect(
        SalesService.integer(bill['sale_id']),
        SalesPaymentInput(method: result.$1, amountPaise: result.$2),
      );
      if (mounted) widget.onSaved();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pendingPayments = widget.snapshot.pendingPayments;
    final creditInvoices = widget.snapshot.posted.where((row) {
      final total = SalesService.integer(row['total_paise']);
      final paid = SalesService.integer(row['paid_paise']);
      final pending = SalesService.integer(row['pending_paise']);
      return (total - paid - pending) > 0;
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Payments & Credit',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 6),
        Text(
          'Unconfirmed / Credit outstanding (latest 500 bills): '
          '${SalesService.money(widget.snapshot.outstanding)}',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        const Text(
          'Pending UPI/Card/Bank transfers are NOT confirmed income until verified below. '
          'Credit bills are also tracked in Credit & Dues.',
        ),
        if (_busy)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: LinearProgressIndicator(minHeight: 2),
          ),
        const SizedBox(height: 14),
        Text(
          'Pending Digital Verification (${pendingPayments.length})',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        if (pendingPayments.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.check_circle_outline),
              title: Text('No pending UPI / Card / Bank payments'),
            ),
          )
        else
          for (final p in pendingPayments)
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.qr_code_2_rounded,
                  color: Color(0xFF245A9C),
                ),
                title: Text(
                  '${p['sale_no']} · ${p['method']} ${SalesService.money(SalesService.integer(p['amount_paise']))}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${(p['customer_name']?.toString() ?? '').isEmpty ? 'Walk-in Customer' : p['customer_name']}'
                  ' · Pending verification',
                ),
                trailing: Wrap(
                  spacing: 6,
                  children: [
                    TextButton(
                      onPressed: _busy ? null : () => _cancelPending(p),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: _busy ? null : () => _confirmPending(p),
                      child: const Text('Confirm'),
                    ),
                  ],
                ),
              ),
            ),
        const SizedBox(height: 16),
        Text(
          'Credit & Unpaid Invoices (${creditInvoices.length})',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        if (creditInvoices.isEmpty)
          const Card(
            child: ListTile(title: Text('No unpaid credit invoices')),
          )
        else
          for (final bill in creditInvoices)
            () {
              final total = SalesService.integer(bill['total_paise']);
              final paid = SalesService.integer(bill['paid_paise']);
              final pending = SalesService.integer(bill['pending_paise']);
              final due = total - paid - pending;
              final customer = (bill['customer_name']?.toString() ?? '').trim();
              return Card(
                child: ListTile(
                  leading: const Icon(
                    Icons.account_balance_wallet_outlined,
                    color: Color(0xFF995019),
                  ),
                  title: Text(
                    '${bill['sale_no']}${customer.isEmpty ? '' : ' · $customer'}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text('Unpaid due: ${SalesService.money(due)}'),
                  trailing: OutlinedButton(
                    onPressed: _busy ? null : () => _collect(bill),
                    child: const Text('Collect'),
                  ),
                ),
              );
            }(),
      ],
    );
  }
}

class _ConfirmDigitalPaymentDialog extends StatefulWidget {
  const _ConfirmDigitalPaymentDialog({
    required this.saleNo,
    required this.method,
    required this.amountText,
    required this.initialRef,
  });

  final String saleNo;
  final String method;
  final String amountText;
  final String initialRef;

  @override
  State<_ConfirmDigitalPaymentDialog> createState() =>
      _ConfirmDigitalPaymentDialogState();
}

class _ConfirmDigitalPaymentDialogState
    extends State<_ConfirmDigitalPaymentDialog> {
  late final TextEditingController _ref = TextEditingController(
    text: widget.initialRef,
  );

  @override
  void dispose() {
    _ref.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Confirm ${widget.method} · ${widget.saleNo}'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Verify bank/QR receipt of ${widget.amountText}:'),
        const SizedBox(height: 12),
        TextField(
          controller: _ref,
          maxLength: 150,
          decoration: const InputDecoration(
            labelText: 'UTR / Reference no. (optional)',
            border: OutlineInputBorder(),
            counterText: '',
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _ref.text.trim()),
        child: const Text('Confirm Received'),
      ),
    ],
  );
}

class _CollectInvoiceDialog extends StatefulWidget {
  const _CollectInvoiceDialog({
    required this.saleNo,
    required this.collectiblePaise,
  });

  final String saleNo;
  final int collectiblePaise;

  @override
  State<_CollectInvoiceDialog> createState() => _CollectInvoiceDialogState();
}

class _CollectInvoiceDialogState extends State<_CollectInvoiceDialog> {
  late final TextEditingController _amount = TextEditingController(
    text: (widget.collectiblePaise / 100).toStringAsFixed(2),
  );
  String _method = 'CASH';
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _submit() {
    try {
      final paise = SalesService.parsePaise(_amount.text);
      if (paise <= 0 || paise > widget.collectiblePaise) {
        setState(() => _error = 'Amount must be between ₹0.01 and due.');
        return;
      }
      Navigator.pop(context, (_method, paise));
    } catch (e) {
      setState(() => _error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Collect · ${widget.saleNo}'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Unpaid balance: ${SalesService.money(widget.collectiblePaise)}'),
        const SizedBox(height: 10),
        TextField(
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Collect amount (\u20b9)',
            border: const OutlineInputBorder(),
            errorText: _error,
          ),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          initialValue: _method,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Method',
            border: OutlineInputBorder(),
          ),
          items: const [
            DropdownMenuItem(value: 'CASH', child: Text('Cash (confirmed)')),
            DropdownMenuItem(value: 'UPI', child: Text('UPI (pending)')),
            DropdownMenuItem(value: 'CARD', child: Text('Card (pending)')),
            DropdownMenuItem(value: 'BANK', child: Text('Bank (pending)')),
          ],
          onChanged: (v) {
            if (v != null) setState(() => _method = v);
          },
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Record')),
    ],
  );
}
