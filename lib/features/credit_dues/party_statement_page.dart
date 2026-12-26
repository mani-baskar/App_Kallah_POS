import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/common/document_share/document_share_engine.dart';
import '../../core/common/print/print_engine.dart';
import 'party_statement_export.dart';
import 'party_statement_service.dart';

enum _Output { whatsapp, save, excel, print58, print80, printA4, share }

class PartyStatementPage extends StatefulWidget {
  const PartyStatementPage({super.key, required this.service});
  final PartyStatementService service;

  static Future<void> open(
    BuildContext context,
    PartyStatementService service,
  ) => Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (_) => PartyStatementPage(service: service)),
  );

  @override
  State<PartyStatementPage> createState() => _PartyStatementPageState();
}

class _PartyStatementPageState extends State<PartyStatementPage> {
  late Future<PartyStatement> _load = widget.service.load();
  DateTimeRange? _range;
  bool _busy = false;

  Future<void> _pick(PartyStatement data) async {
    final today = DateTime.now();
    final last = data.entries.lastOrNull?.when;
    final first = data.entries.firstOrNull?.when;
    final result = await showDateRangePicker(
      context: context,
      firstDate: DateTime(
        first != null && first.year < 1900 ? first.year : 1900,
      ),
      lastDate: last != null && last.isAfter(today) ? last : today,
      initialDateRange: _range,
      helpText: 'Statement period',
    );
    if (mounted && result != null) setState(() => _range = result);
  }

  Future<void> _output(PartyStatement data, _Output action) async {
    if (_busy) return;
    setState(() => _busy = true);
    Future<void> authorize() async {
      await widget.service.authorize(data);
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) {
        throw StateError('Reopen this statement to export.');
      }
    }

    try {
      final filename =
          '${data.party.title}_Statement_${DateTime.now().millisecondsSinceEpoch}';
      if (action == _Output.excel) {
        final bytes = PartyStatementExport.excel(data);
        await authorize();
        await FilePicker.saveFile(
          dialogTitle: 'Save statement',
          fileName: '$filename.xlsx',
          bytes: bytes,
        );
        return;
      }
      final mm = switch (action) {
        _Output.print58 => 58,
        _Output.print80 => 80,
        _ => null,
      };
      final bytes = await PartyStatementExport.pdf(data, mm: mm);
      if (!mounted) return;
      if (action == _Output.save) {
        await PrintEngine.savePdf(
          bytes: bytes,
          name: filename,
          authorize: authorize,
        );
      } else if (action == _Output.whatsapp || action == _Output.share) {
        final direct = action == _Output.whatsapp && Platform.isAndroid;
        final digits = data.phone.replaceAll(RegExp(r'[^0-9]'), '');
        final contact =
            digits.length >= 10 &&
                digits.length <= 15 &&
                RegExp(r'^[+0-9()\s-]+$').hasMatch(data.phone)
            ? data.phone
            : null;
        await DocumentShareEngine.share(
          bytes: bytes,
          name: filename,
          mimeType: 'application/pdf',
          authorize: authorize,
          destination: direct
              ? ShareDestination.whatsApp
              : ShareDestination.system,
          contact: direct ? contact : null,
        );
      } else {
        await PrintEngine.printPdf(
          bytes: bytes,
          name: filename,
          authorize: authorize,
          format: PartyStatementExport.paper(mm),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Statement export failed. $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text('${widget.service.party.title} Statement'),
      actions: [
        IconButton(
          tooltip: 'Refresh',
          onPressed: _busy
              ? null
              : () => setState(() => _load = widget.service.load()),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: SafeArea(
      child: FutureBuilder<PartyStatement>(
        future: _load,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text('Cannot open statement. ${snapshot.error}'),
              ),
            );
          }
          final full = snapshot.requireData;
          final range = _range;
          final data = range == null
              ? full
              : full.between(range.start, range.end);
          final theme = Theme.of(context);
          return CustomScrollView(
            key: ValueKey(data.period),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        data.company,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      if (data.showBranch)
                        Text(
                          'Branch · ${data.branch}',
                          style: theme.textTheme.bodyMedium,
                        ),
                      const Divider(height: 24),
                      Text(
                        data.party.title.toUpperCase(),
                        style: theme.textTheme.labelSmall,
                      ),
                      Text(data.name, style: theme.textTheme.titleMedium),
                      if (data.phone.isNotEmpty) Text(data.phone),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [
                          ActionChip(
                            avatar: const Icon(Icons.date_range, size: 18),
                            label: Text(
                              range == null
                                  ? 'All time  ·  Select dates'
                                  : data.period,
                            ),
                            onPressed: _busy ? null : () => _pick(full),
                          ),
                          if (range != null)
                            ActionChip(
                              label: const Text('All time'),
                              onPressed: _busy
                                  ? null
                                  : () => setState(() => _range = null),
                            ),
                        ],
                      ),
                      Card(
                        margin: const EdgeInsets.symmetric(vertical: 12),
                        color: theme.colorScheme.secondaryContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            children: [
                              for (final item in data.summary) ...[
                                if (item.$1 == data.dueLabel)
                                  const Divider(height: 18),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 3,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          item.$1,
                                          style: item.$1 == data.dueLabel
                                              ? theme.textTheme.titleSmall
                                              : null,
                                        ),
                                      ),
                                      Flexible(
                                        child: Text(
                                          '₹${statementAmount(item.$2)}',
                                          textAlign: TextAlign.end,
                                          style: theme.textTheme.titleMedium
                                              ?.copyWith(
                                                fontWeight:
                                                    item.$1 == data.dueLabel
                                                    ? FontWeight.w800
                                                    : FontWeight.w500,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        children: [
                          FilledButton.icon(
                            icon: const Icon(Icons.share_outlined, size: 18),
                            onPressed: _busy
                                ? null
                                : () => _output(
                                    data,
                                    Platform.isAndroid
                                        ? _Output.whatsapp
                                        : _Output.share,
                                  ),
                            label: Text(
                              Platform.isAndroid ? 'WhatsApp PDF' : 'Share PDF',
                            ),
                          ),
                          OutlinedButton(
                            onPressed: _busy
                                ? null
                                : () => _output(data, _Output.save),
                            child: const Text('Save PDF'),
                          ),
                          PopupMenuButton<_Output>(
                            enabled: !_busy,
                            tooltip: 'More statement options',
                            onSelected: (action) => _output(data, action),
                            itemBuilder: (_) => [
                              if (Platform.isAndroid)
                                const PopupMenuItem(
                                  value: _Output.share,
                                  child: Text('Share PDF via…'),
                                ),
                              const PopupMenuItem(
                                value: _Output.excel,
                                child: Text('Save Excel'),
                              ),
                              const PopupMenuItem(
                                value: _Output.print58,
                                child: Text('Print 58 mm'),
                              ),
                              const PopupMenuItem(
                                value: _Output.print80,
                                child: Text('Print 80 mm'),
                              ),
                              const PopupMenuItem(
                                value: _Output.printA4,
                                child: Text('Print A4'),
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (_busy) const LinearProgressIndicator(),
                      const SizedBox(height: 14),
                      Text(
                        data.entries.isEmpty
                            ? 'No entries in this period'
                            : '${data.entries.length} entries  ·  Oldest first',
                        style: theme.textTheme.labelLarge,
                      ),
                    ],
                  ),
                ),
              ),
              SliverList.builder(
                itemCount: data.entries.length,
                itemBuilder: (_, i) {
                  final row = data.entries[i];
                  return ListTile(
                    title: Text(row.description),
                    subtitle: Text(
                      [
                        statementDate(row.when),
                        if (range == null && row.creditDetails != null)
                          row.creditDetails!,
                      ].join('  '),
                    ),
                    trailing: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (row.delta != 0)
                          Text(
                            "${row.delta > 0 ? '+' : '−'}₹${statementAmount(row.delta.abs())}",
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: row.delta > 0
                                  ? theme.colorScheme.error
                                  : theme.colorScheme.primary,
                            ),
                          ),
                        Text(
                          'Bal ₹${statementAmount(row.balance)}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          );
        },
      ),
    ),
  );
}
