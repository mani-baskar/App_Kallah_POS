import 'package:flutter/material.dart';

import '../../core/common/dropdown_suggestion/dropdown_suggestion_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import 'sales_service.dart';

/// Real durable Quotations & Proforma Invoices backed by `ops_document_steps`
/// with Control-First policy gating and Sync v2 (`sales_document`).
class SalesQuotationOrdersPage extends StatefulWidget {
  const SalesQuotationOrdersPage({
    super.key,
    required this.service,
    required this.snapshot,
    required this.onSaved,
    required this.onOpenBilling,
  });

  final SalesService service;
  final SalesSnapshot snapshot;
  final VoidCallback onSaved;
  final VoidCallback onOpenBilling;

  @override
  State<SalesQuotationOrdersPage> createState() =>
      _SalesQuotationOrdersPageState();
}

class _SalesQuotationOrdersPageState extends State<SalesQuotationOrdersPage> {
  String _filter = 'ALL';
  bool _busy = false;

  Future<void> _openCreateDialog(String kind) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _QuotationDialog(
        service: widget.service,
        initialKind: kind,
      ),
    );
    if (saved == true && mounted) widget.onSaved();
  }

  Future<void> _updateState(
    Map<String, Object?> doc,
    String nextState, {
    bool openBillingAfter = false,
  }) async {
    setState(() => _busy = true);
    try {
      await widget.service.updateQuotationState(
        recordUid: '${doc['record_uid']}',
        nextState: nextState,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${doc['document_no']} marked $nextState.',
          ),
        ),
      );
      widget.onSaved();
      if (openBillingAfter) widget.onOpenBilling();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final policy = widget.snapshot.policy;
    final canCreate = policy.can(SalesFunctionKeys.quotationsCreate);
    final canConvert = policy.can(SalesFunctionKeys.quotationsConvert);
    final docs = widget.snapshot.quotations.where((d) {
      if (_filter == 'ALL') return true;
      return '${d['step_kind']}' == _filter;
    }).toList();
    final openCount =
        widget.snapshot.quotations.where((d) => d['state'] == 'OPEN').length;
    final totalOpenPaise = widget.snapshot.quotations
        .where((d) => d['state'] == 'OPEN')
        .fold<int>(0, (s, d) => s + SalesService.integer(d['charge_paise']));

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Quotations & Proforma Invoices',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            ModuleKpiCard(
              title: 'Open Quotes',
              value: '$openCount',
              icon: Icons.request_quote_outlined,
              subtitle: 'Not posted to sales yet',
            ),
            ModuleKpiCard(
              title: 'Pipeline Value',
              value: SalesService.money(totalOpenPaise),
              icon: Icons.currency_rupee_outlined,
              subtitle: 'Active offers',
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (canCreate) ...[
              FilledButton.icon(
                onPressed: _busy ? null : () => _openCreateDialog('QUOTATION'),
                icon: const Icon(Icons.add),
                label: const Text('New Quotation'),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _openCreateDialog('PROFORMA'),
                icon: const Icon(Icons.description_outlined),
                label: const Text('New Proforma'),
              ),
            ],
            for (final opt in const [
              ('ALL', 'All'),
              ('QUOTATION', 'Quotations'),
              ('PROFORMA', 'Proforma'),
            ])
              ChoiceChip(
                label: Text(opt.$2),
                selected: _filter == opt.$1,
                onSelected: (_) => setState(() => _filter = opt.$1),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (docs.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.request_quote_outlined),
              title: Text('No quotations or proforma invoices yet'),
              subtitle: Text(
                'Create a draft estimate or proforma without affecting stock.',
              ),
            ),
          )
        else
          for (final doc in docs)
            Card(
              child: ListTile(
                leading: Icon(
                  doc['step_kind'] == 'PROFORMA'
                      ? Icons.description_outlined
                      : Icons.request_quote_outlined,
                ),
                title: Text(
                  '${doc['document_no']} · ${doc['counterparty_ref'] ?? 'Walk-in'}',
                ),
                subtitle: Text(
                  '${doc['step_kind']} · ${doc['state']} · Valid till '
                  '${ModuleFoundation.formatDate(SalesService.integer(doc['due_at_ms']))}'
                  '${(doc['note'] ?? '').toString().isEmpty ? '' : '\n${doc['note']}'}',
                ),
                isThreeLine: (doc['note'] ?? '').toString().isNotEmpty,
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      SalesService.money(SalesService.integer(doc['charge_paise'])),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    if (doc['state'] == 'OPEN' && canConvert)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => _updateState(
                                      doc,
                                      'CONVERTED',
                                      openBillingAfter: true,
                                    ),
                            child: const Text('Convert'),
                          ),
                          IconButton(
                            tooltip: 'Void',
                            iconSize: 18,
                            onPressed: _busy
                                ? null
                                : () => _updateState(doc, 'VOID'),
                            icon: const Icon(Icons.cancel_outlined),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class _QuotationDialog extends StatefulWidget {
  const _QuotationDialog({required this.service, required this.initialKind});
  final SalesService service;
  final String initialKind;

  @override
  State<_QuotationDialog> createState() => _QuotationDialogState();
}

class _QuotationDialogState extends State<_QuotationDialog> {
  late String _kind = widget.initialKind;
  final _customer = TextEditingController();
  final _amount = TextEditingController();
  final _notes = TextEditingController();
  final _days = TextEditingController(text: '7');
  String? _customerUid;
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _customer.dispose();
    _amount.dispose();
    _notes.dispose();
    _days.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.saveQuotation(
        kind: _kind,
        customerName: _customer.text,
        customerUid: _customerUid,
        amountPaise: SalesService.parsePaise(_amount.text),
        notes: _notes.text,
        validDays: int.tryParse(_days.text.trim()) ?? 7,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(
          _kind == 'PROFORMA' ? 'New Proforma Invoice' : 'New Quotation / Estimate',
        ),
        content: SingleChildScrollView(
          child: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: _kind,
                  decoration: const InputDecoration(labelText: 'Document Type'),
                  items: const [
                    DropdownMenuItem(value: 'QUOTATION', child: Text('Quotation / Estimate')),
                    DropdownMenuItem(value: 'PROFORMA', child: Text('Proforma Invoice')),
                  ],
                  onChanged: (v) => setState(() => _kind = v ?? 'QUOTATION'),
                ),
                const SizedBox(height: 10),
                SmartSuggestionField(
                  controller: _customer,
                  database: widget.service.database,
                  kind: 'customer',
                  labelText: 'Customer Name *',
                  autofocus: true,
                  onSelected: (item) => _customerUid = item.valueCode,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Estimated Amount (₹) *'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _days,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Valid Days'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _notes,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Items / Terms Notes'),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _error!,
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving...' : 'Save'),
          ),
        ],
      );
}
