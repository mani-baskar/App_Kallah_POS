import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/database/app_database.dart';
import '../administration/data_import_service.dart';
import 'sales_service.dart';

/// Sales history import reuses Administration's file parsing, permission check
/// and upload size limits. Writes occur only on explicit confirmation.
class SalesBulkImportPage extends StatefulWidget {
  const SalesBulkImportPage({super.key, required this.database,
      required this.service, required this.onSaved});
  final AppDatabase database;
  final SalesService service;
  final VoidCallback onSaved;

  @override
  State<SalesBulkImportPage> createState() => _SalesBulkImportPageState();
}

class _SalesBulkImportPageState extends State<SalesBulkImportPage> {
  late final DataImportService _import = DataImportService(widget.database);
  SalesHistoryDraft? _draft;
  String? _accessProblem;
  String? _message;
  bool _checking = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final error = await _import.accessError();
    if (!mounted) return;
    setState(() {
      _checking = false;
      _accessProblem = error;
    });
  }

  Future<void> _sample() async {
    setState(() => _busy = true);
    try {
      await FilePicker.saveFile(
        dialogTitle: 'Save Sales History sample CSV',
        fileName: 'KALLAH_Sales_History_Sample.csv',
        bytes: _import.salesHistoryCsvSample(),
      );
    } catch (error) {
      if (mounted) setState(() => _message = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _upload() async {
    setState(() {
      _busy = true;
      _draft = null;
      _message = null;
    });
    try {
      final selection = await FilePicker.pickFile(
        type: FileType.custom, allowedExtensions: const ['csv', 'xlsx']);
      if (selection == null) return;
      final length = await selection.length();
      if (length == null || length <= 0 ||
          length > DataImportService.maxBytes) {
        throw StateError('File must be nonempty and at most 12 MB.');
      }
      final bytes = await selection.readAsBytes();
      final inspected = _import.inspectSalesHistory(selection.name, bytes);
      if (!mounted) return;
      setState(() {
        _draft = inspected;
        _message = inspected.valid
            ? 'Preview only. Confirm to import these invoices locally.'
            : 'Validation failed. Nothing was saved.';
      });
    } catch (error) {
      if (mounted) setState(() => _message = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _commit() async {
    final draft = _draft;
    if (draft == null || !draft.valid) return;
    setState(() => _busy = true);
    try {
      final count = await widget.service.importHistory(draft);
      if (!mounted) return;
      setState(() {
        _draft = null;
        _message = 'Imported '+count.toString()+' historical invoices locally.';
      });
      widget.onSaved();
    } catch (error) {
      if (mounted) setState(() => _message =
          error.toString()+' · Transaction rolled back.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16), children: [
      Text('Sales · Bulk Import',
          style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 10),
      const Text('Import historical posted invoice lines and CASH collections '
          'from CSV or Excel sheet "Sales History". The same invoice number '
          'may appear on multiple lines. Payment fields should be filled '
          'once per payment, not repeated on each product line.'),
      const SizedBox(height: 9),
      const Text('Important: history-only import never reduces current stock. '
          'Existing invoice numbers are rejected. Non-cash payments must '
          'be reconciled separately. This does not import quotation or '
          'recurring schedules.'),
      const SizedBox(height: 12),
      if (_checking)
        const LinearProgressIndicator()
      else if (_accessProblem != null) ...[
        Card(child: ListTile(
          leading: const Icon(Icons.lock_outline),
          title: const Text('Sales import permission denied'),
          subtitle: Text(_accessProblem!),
        )),
        OutlinedButton.icon(
          onPressed: () { setState(() => _checking = true); _check(); },
          icon: const Icon(Icons.refresh),
          label: const Text('Recheck permissions')),
      ] else ...[
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(onPressed: _busy ? null : _sample,
            icon: const Icon(Icons.download_outlined),
            label: const Text('CSV Sample')),
          FilledButton.icon(onPressed: _busy ? null : _upload,
            icon: const Icon(Icons.upload_file_outlined),
            label: const Text('Upload & Validate')),
        ]),
        if (_busy) const LinearProgressIndicator(),
        if (_draft != null) ...[
          const SizedBox(height: 14),
          Card(child: Padding(padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_draft!.filename,
                    style: Theme.of(context).textTheme.titleMedium),
                Text('Lines: '+_draft!.rows.length.toString()+
                    ' · Errors: '+_draft!.errors.length.toString()),
                for (final issue in _draft!.errors.take(20))
                  Padding(padding: const EdgeInsets.only(top: 6),
                    child: Text(issue)),
                if (_draft!.valid) ...[
                  const SizedBox(height: 9),
                  for (final row in _draft!.rows.take(4))
                    Text(row['sale_no']!+' · '+row['item_code']!+
                        ' × '+row['qty']!),
                  const SizedBox(height: 10),
                  FilledButton.icon(onPressed: _busy ? null : _commit,
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('Confirm Local Import')),
                ],
              ]),
          )),
        ],
      ],
      if (_message != null) ...[
        const SizedBox(height: 12),
        SelectableText(_message!),
      ],
    ],
  );
}
