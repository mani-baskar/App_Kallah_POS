import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/common/whatsapp_share.dart';
import 'sales_service.dart';

class SalesHistoryPage extends StatefulWidget {
  const SalesHistoryPage({super.key,
    required this.service, required this.snapshot});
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

  Future<Uint8List> _makePdf(Map<String, Object?> sale) async {
    final rows = await widget.service.billLines(
      SalesService.integer(sale['sale_id']));
    final document = pw.Document();
    document.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      build: (_) => [
        pw.Text('KALLAH POS · SALES INVOICE',
          style: pw.TextStyle(fontSize: 22,
              fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 8),
        pw.Text('Invoice: '+sale['sale_no'].toString()),
        pw.Text('Total: Rs '+(SalesService.integer(
            sale['total_paise'])/100).toStringAsFixed(2)),
        pw.SizedBox(height: 14),
        pw.TableHelper.fromTextArray(
          headers: ['Product', 'Qty', 'Rate (Rs)', 'Line (Rs)'],
          data: [
            for (final row in rows) [
              row['item_name_snapshot'].toString(),
              SalesService.qty(SalesService.integer(row['qty_milli'])),
              (SalesService.integer(row['unit_price_paise'])/100)
                  .toStringAsFixed(2),
              (SalesService.integer(row['line_total_paise'])/100)
                  .toStringAsFixed(2),
            ],
          ],
        ),
        pw.SizedBox(height: 12),
        pw.Text('Confirmed collection: Rs '+(SalesService.integer(
            sale['paid_paise'])/100).toStringAsFixed(2)),
        pw.Text('Generated from local branch invoice history.'),
        pw.Text('Tax invoice branding/GST registration requires business setup.'),
      ],
    ));
    return document.save();
  }

  Future<void> _output(Map<String, Object?> sale,
      {required bool whatsApp}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _makePdf(sale);
      final safeName = sale['sale_id'].toString();
      final filename = 'KALLAH_Invoice_'+safeName+'.pdf';
      if (whatsApp) {
        if (!Platform.isAndroid) throw UnsupportedError(
          'Direct WhatsApp PDF is Android-only. Save the PDF on Windows.');
        await WhatsAppShare.shareAttachment(
          bytes: bytes, filename: filename,
          mimeType: 'application/pdf',
          caption: 'KALLAH POS invoice '+sale['sale_no'].toString()+
              ' · '+SalesService.money(
                  SalesService.integer(sale['total_paise'])),
        );
      } else {
        await FilePicker.saveFile(dialogTitle: 'Save sales invoice PDF',
            fileName: filename, bytes: bytes);
      }
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _preview(Map<String, Object?> sale) {
    final id = SalesService.integer(sale['sale_id']);
    showModalBottomSheet<void>(
      context: context, isScrollControlled: true,
      builder: (sheetContext) => SafeArea(child: Padding(
        padding: const EdgeInsets.all(16),
        child: SizedBox(height: MediaQuery.sizeOf(sheetContext).height * 0.72,
          child: Column(children: [
          Text('Invoice '+sale['sale_no'].toString(),
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          Flexible(child: FutureBuilder<List<Map<String, Object?>>>(
            future: widget.service.billLines(id),
            builder: (_, result) {
              if (result.hasError) return Text(result.error.toString());
              if (!result.hasData) return const CircularProgressIndicator();
              return ListView(shrinkWrap: true, children: [
                for (final row in result.requireData)
                  ListTile(
                    title: Text(row['item_name_snapshot'].toString()),
                    subtitle: Text(SalesService.qty(
                        SalesService.integer(row['qty_milli']))+
                        ' × '+SalesService.money(SalesService.integer(
                            row['unit_price_paise']))),
                    trailing: Text(SalesService.money(SalesService.integer(
                        row['line_total_paise']))),
                  ),
              ]);
            },
          )),
          const SizedBox(height: 10),
          Text('Total: '+SalesService.money(
              SalesService.integer(sale['total_paise']))),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton.icon(onPressed: () {
              Navigator.pop(sheetContext);
              _output(sale, whatsApp: false);
            }, icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('Save PDF')),
            OutlinedButton.icon(onPressed: () {
              Navigator.pop(sheetContext);
              _output(sale, whatsApp: true);
            }, icon: const Icon(Icons.share_outlined),
              label: const Text('WhatsApp PDF')),
          ]),
        ]),
        ),
      )),
    );
  }

  @override
  Widget build(BuildContext context) {
    final search = _query.text.trim().toLowerCase();
    final bills = widget.snapshot.posted.where((row) =>
        row['sale_no'].toString().toLowerCase().contains(search)).toList();
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('Bill History', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      const Text('Posted invoices are immutable; corrections belong to '
          'Returns & Refunds. WhatsApp PDF caption may need manual paste.'),
      const SizedBox(height: 12),
      TextField(controller: _query, onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(
          prefixIcon: Icon(Icons.search), labelText: 'Search invoice number',
          border: OutlineInputBorder())),
      const SizedBox(height: 9),
      if (bills.isEmpty)
        const Card(child: ListTile(title: Text('No matching posted bills'))),
      for (final bill in bills)
        Card(child: ListTile(
          leading: const Icon(Icons.receipt_long_outlined),
          title: Text(bill['sale_no'].toString()),
          subtitle: Text('Collected: '+SalesService.money(
              SalesService.integer(bill['paid_paise']))),
          trailing: Text(SalesService.money(
              SalesService.integer(bill['total_paise']))),
          onTap: _busy ? null : () => _preview(bill),
        )),
    ]);
  }
}
