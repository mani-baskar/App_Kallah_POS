import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../core/database/app_database.dart';
import 'data_import_service.dart';

// Administration is the only entry point. There is no More-menu import link.
class DataImportPage extends StatefulWidget {
  const DataImportPage({super.key, required this.database});

  final AppDatabase database;

  @override
  State<DataImportPage> createState() => _DataImportPageState();
}

class _DataImportPageState extends State<DataImportPage> {
  late final DataImportService _import;
  bool _checking = true;
  bool _busy = false;
  bool _bulk = true;
  ImportType _selected = ImportType.products;
  String? _accessProblem;
  String? _message;
  ImportDraft? _draft;

  @override
  void initState() {
    super.initState();
    _import = DataImportService(widget.database);
    _checkPermission();
  }

  Future<void> _checkPermission() async {
    final problem = await _import.accessError();
    if (!mounted) return;
    setState(() {
      _accessProblem = problem;
      _checking = false;
    });
  }

  Future<void> _execute(Future<void> Function() operation) async {
    if (_checking || _busy || _accessProblem != null) return;
    setState(() { _busy = true; _message = null; });
    try {
      await operation();
    } catch (error) {
      if (mounted) setState(() => _message = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _downloadSample() => _execute(() async {
    final Uint8List bytes = _bulk
        ? _import.excelSample() : _import.csvSample(_selected);
    final name = _bulk
        ? 'KALLAH_Shop_Setup.xlsx'
        : 'KALLAH_' + _selected.name + '_sample.csv';
    final saved = await FilePicker.saveFile(
      dialogTitle: 'Save your KALLAH import sample',
      fileName: name,
      bytes: bytes,
    );
    if (!mounted) return;
    if (saved != null) {
      setState(() => _message = 'Sample saved. Replace example values before upload.');
    }
  });

  Future<void> _uploadAndValidate() => _execute(() async {
    final selected = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: _bulk ? const ['xlsx'] : const ['csv'],
    );
    if (selected == null) return;
    // file_picker 13 uses an asynchronous length() API, not .size.
    final length = await selected.length();
    if (length == null || length <= 0 ||
        length > DataImportService.maxBytes) {
      throw StateError('File must be nonempty and smaller than 12 MB.');
    }
    final bytes = await selected.readAsBytes();
    final draft = _import.inspect(selected.name, bytes,
        csvType: _bulk ? null : _selected);
    if (!mounted) return;
    setState(() {
      _draft = draft;
      _message = draft.valid
          ? 'File format is valid. Check the summary and confirm local save.'
          : 'File has errors. No rows have been saved.';
    });
  });

  Future<void> _save() => _execute(() async {
    final draft = _draft;
    if (draft == null || !draft.valid) return;
    final saved = await _import.commit(draft);
    if (!mounted) return;
    setState(() {
      _draft = null;
      _message = 'Saved locally: ' + saved.added.toString() + ' inserted, ' +
          saved.updated.toString() + ' updated. Existing Sync Engine will '
          'send pending records to hosting when online.';
    });
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text('Administration · Data Import', style: theme.textTheme.titleLarge),
        const SizedBox(height: 10),
        const Text('Import processing, local role access, duplicate checks and '
            'plan limits use the encrypted SQLite database only. '
            'No online confirmation is made.'),
        const SizedBox(height: 18),
        if (_checking)
          const Center(child: CircularProgressIndicator())
        else if (_accessProblem != null) ...[
          Card(child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Data import unavailable on this device',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                const Text('Only devices linked to an active Owner or Manager '
                    'in local SQLite can import. Missing hourly-synced local '
                    'device permissions are denied, not checked online.'),
                const SizedBox(height: 8),
                SelectableText(_accessProblem!),
              ],
            ),
          )),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () {
                setState(() => _checking = true);
                _checkPermission();
              },
              icon: const Icon(Icons.refresh),
              label: const Text('Recheck local access'),
            ),
          ),
        ] else ...[
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true,
                  label: Text('Bulk Excel'), icon: Icon(Icons.table_chart)),
              ButtonSegment(value: false,
                  label: Text('Single CSV'), icon: Icon(Icons.description)),
            ],
            selected: {_bulk},
            onSelectionChanged: _busy ? null : (selection) {
              setState(() {
                _bulk = selection.first;
                _draft = null;
                _message = null;
              });
            },
          ),
          const SizedBox(height: 16),
          if (_bulk)
            const Text('New shop setup: one Excel workbook, multiple sheets '
                '(Units, Categories, Products, Stock & Prices, Customers, '
                'Suppliers, Employees, Staff). Clear unused sample rows.')
          else
            DropdownButtonFormField<ImportType>(
              initialValue: _selected,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'Choose data to update',
              ),
              items: [
                for (final type in ImportType.values)
                  DropdownMenuItem(value: type, child: Text(type.title)),
              ],
              onChanged: _busy ? null : (type) {
                if (type != null) setState(() {
                  _selected = type;
                  _draft = null;
                  _message = null;
                });
              },
            ),
          const SizedBox(height: 16),
          Wrap(spacing: 10, runSpacing: 10, children: [
            OutlinedButton.icon(
              onPressed: _busy ? null : _downloadSample,
              icon: const Icon(Icons.download_outlined),
              label: Text(_bulk ? 'Download Excel Sample' : 'Download CSV Sample'),
            ),
            FilledButton.icon(
              onPressed: _busy ? null : _uploadAndValidate,
              icon: const Icon(Icons.upload_file_outlined),
              label: const Text('Upload & Validate'),
            ),
          ]),
          if (_busy) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
          ],
          if (_draft != null) ...[
            const SizedBox(height: 18),
            Card(child: Padding(
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_draft!.name, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 7),
                  Text('Rows: ' + _draft!.rows.length.toString() +
                      '  ·  Errors: ' + _draft!.errors.length.toString()),
                  for (final error in _draft!.errors.take(30))
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Text(error,
                          style: TextStyle(color: theme.colorScheme.error)),
                    ),
                  if (_draft!.errors.length > 30)
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Text('More than 30 errors. Review the source file.'),
                    ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _busy || !_draft!.valid ? null : _save,
                    child: const Text('Confirm & Save to Local SQLite'),
                  ),
                ],
              ),
            )),
          ],
          const SizedBox(height: 16),
          const Text('Duplicate records update by code/phone. Employee and '
              'Staff imports create non-login profiles, never passwords or '
              'Manager/Owner privileges. A failed check rolls back all rows. '
              'Opening stock is inserted only when there is no prior movement.'),
        ],
        if (_message != null) ...[
          const SizedBox(height: 12),
          SelectableText(_message!),
        ],
      ],
    );
  }
}
