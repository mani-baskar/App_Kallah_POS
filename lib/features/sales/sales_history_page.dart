import 'package:flutter/material.dart';

import '../../core/common/document_share/document_share_engine.dart';
import '../../core/common/print/print_engine.dart';
import 'sales_service.dart';

enum _InvoiceAction { save, print, whatsApp, share, receiptImage, instagram }

class SalesHistoryPage extends StatefulWidget {
  const SalesHistoryPage({
    super.key,
    required this.service,
    required this.snapshot,
  });
  final SalesService service;
  final SalesSnapshot snapshot;

  @override
  State<SalesHistoryPage> createState() => _SalesHistoryPageState();
}

class _SalesHistoryPageState extends State<SalesHistoryPage> {
  final _query = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _output(Map<String, Object?> bill, _InvoiceAction action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final image =
          action == _InvoiceAction.receiptImage ||
          action == _InvoiceAction.instagram;
      final key = image
          ? SalesFunctionKeys.shareReceipt
          : SalesFunctionKeys.sharePdf;
      Future<void> authorize() => widget.service.authorizeOutput(key);
      final snapshot = await widget.service.invoiceForOutput(
        SalesService.integer(bill['sale_id']),
        key,
      );
      final sale = snapshot.sale;
      final reference = sale['sale_no'].toString();
      String money(Object? value) {
        final paise = SalesService.integer(value);
        return '${paise ~/ 100}.${(paise.abs() % 100).toString().padLeft(2, '0')}';
      }

      final bytes = await PrintEngine.tablePdf(
        title: 'SALES INVOICE $reference',
        details: [
          '${widget.snapshot.policy.branchName} · ${widget.snapshot.policy.branchCode}',
          'Total INR ${money(sale['total_paise'])}',
          'Discount INR ${money(sale['discount_paise'])} · Tax INR ${money(sale['tax_paise'])}',
        ],
        headers: const ['Product', 'Quantity', 'Rate (INR)', 'Line (INR)'],
        rows: [
          for (final row in snapshot.lines)
            [
              row['item_name_snapshot'].toString(),
              SalesService.qty(SalesService.integer(row['qty_milli'])),
              money(row['unit_price_paise']),
              money(row['line_total_paise']),
            ],
        ],
      );
      final name = 'KALLAH_Invoice_${sale['sale_id']}';
      switch (action) {
        case _InvoiceAction.save:
          await PrintEngine.savePdf(
            bytes: bytes,
            name: name,
            authorize: authorize,
          );
        case _InvoiceAction.print:
          await PrintEngine.printPdf(
            bytes: bytes,
            name: name,
            authorize: authorize,
          );
        case _InvoiceAction.whatsApp:
        case _InvoiceAction.share:
        case _InvoiceAction.receiptImage:
        case _InvoiceAction.instagram:
          final output = image
              ? await DocumentShareEngine.receiptImage(bytes)
              : bytes;
          await DocumentShareEngine.share(
            bytes: output,
            name: name,
            mimeType: image ? 'image/png' : 'application/pdf',
            destination: switch (action) {
              _InvoiceAction.whatsApp ||
              _InvoiceAction.receiptImage => ShareDestination.whatsApp,
              _InvoiceAction.instagram => ShareDestination.instagramPost,
              _ => ShareDestination.system,
            },
            authorize: authorize,
            caption: 'Invoice $reference · INR ${money(sale['total_paise'])}',
          );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _preview(Map<String, Object?> sale) {
    final policy = widget.snapshot.policy;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SizedBox(
            height: MediaQuery.sizeOf(sheet).height * 0.72,
            child: Column(
              children: [
                Text(
                  'Invoice ${sale['sale_no']}',
                  style: Theme.of(sheet).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: FutureBuilder<List<Map<String, Object?>>>(
                    future: widget.service.billLines(
                      SalesService.integer(sale['sale_id']),
                    ),
                    builder: (_, result) {
                      if (result.hasError) return Text(result.error.toString());
                      if (!result.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      return ListView(
                        children: [
                          for (final row in result.requireData)
                            ListTile(
                              title: Text(row['item_name_snapshot'].toString()),
                              subtitle: Text(
                                SalesService.qty(
                                  SalesService.integer(row['qty_milli']),
                                ),
                              ),
                              trailing: Text(
                                SalesService.money(
                                  SalesService.integer(row['line_total_paise']),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
                Text(
                  'Total ${SalesService.money(SalesService.integer(sale['total_paise']))}',
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final action in _InvoiceAction.values)
                      if (policy.can(
                        action == _InvoiceAction.receiptImage ||
                                action == _InvoiceAction.instagram
                            ? SalesFunctionKeys.shareReceipt
                            : SalesFunctionKeys.sharePdf,
                      ))
                        OutlinedButton.icon(
                          icon: Icon(
                            action == _InvoiceAction.print
                                ? Icons.print_outlined
                                : Icons.share_outlined,
                          ),
                          label: Text(switch (action) {
                            _InvoiceAction.save => 'Save PDF',
                            _InvoiceAction.print => 'Print',
                            _InvoiceAction.whatsApp => 'WhatsApp PDF',
                            _InvoiceAction.share => 'Share PDF',
                            _InvoiceAction.receiptImage =>
                              'WhatsApp receipt image',
                            _InvoiceAction.instagram => 'Instagram receipt',
                          }),
                          onPressed: () {
                            Navigator.pop(sheet);
                            _output(sale, action);
                          },
                        ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = _query.text.trim().toLowerCase();
    final bills = widget.snapshot.posted.where(
      (r) => r['sale_no'].toString().toLowerCase().contains(query),
    );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Bill History', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        TextField(
          controller: _query,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'Search invoice number',
            prefixIcon: Icon(Icons.search),
            border: OutlineInputBorder(),
          ),
        ),
        if (_busy) const LinearProgressIndicator(),
        for (final bill in bills)
          Card(
            child: ListTile(
              leading: const Icon(Icons.receipt_long_outlined),
              title: Text(bill['sale_no'].toString()),
              trailing: Text(
                SalesService.money(SalesService.integer(bill['total_paise'])),
              ),
              onTap: _busy ? null : () => _preview(bill),
            ),
          ),
        if (bills.isEmpty)
          const ListTile(title: Text('No matching posted bills')),
      ],
    );
  }
}
