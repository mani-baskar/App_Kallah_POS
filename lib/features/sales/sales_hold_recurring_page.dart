import 'dart:convert';

import 'package:flutter/material.dart';

import '../../core/common/dropdown_suggestion/dropdown_suggestion_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import 'sales_service.dart';

class SalesHoldRecurringPage extends StatefulWidget {
  const SalesHoldRecurringPage({
    super.key,
    required this.service,
    required this.snapshot,
    required this.onResume,
    required this.onSaved,
  });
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
        content: Text(
          'Mark ${bill['sale_no']} VOID? The audit trail will remain.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Void Draft'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.service.voidDraft(SalesService.integer(bill['sale_id']));
      if (mounted) widget.onSaved();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$error')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openRecurringDialog() async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _RecurringScheduleDialog(service: widget.service),
    );
    if (saved == true && mounted) widget.onSaved();
  }

  Future<void> _toggleSchedule(Map<String, Object?> row) async {
    setState(() => _busy = true);
    try {
      final isActive = row['state'] == 'ACTIVE';
      await widget.service.toggleRecurringSchedule(
        recordUid: '${row['record_uid']}',
        active: !isActive,
      );
      if (mounted) widget.onSaved();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Map<String, dynamic> _decodePayload(Object? raw) {
    if (raw is! String || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : const {};
    } catch (_) {
      return {'customer_name': raw};
    }
  }

  @override
  Widget build(BuildContext context) {
    final canVoid = widget.snapshot.policy.can(SalesFunctionKeys.holdVoid);
    final canRecurring =
        widget.snapshot.policy.can(SalesFunctionKeys.recurringManage);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Hold & Recurring Billing',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Text(
          'Held drafts: ${widget.snapshot.drafts.length}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (widget.snapshot.drafts.isEmpty)
          const Card(
            child: ListTile(
              title: Text('No held bills'),
              subtitle: Text('Use Hold Bill in New Billing to resume later.'),
            ),
          ),
        for (final bill in widget.snapshot.drafts)
          Card(
            child: ListTile(
              title: Text('${bill['sale_no']}'),
              subtitle: Text(
                '${SalesService.money(SalesService.integer(bill['total_paise']))} · Draft, not included in sales',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Resume',
                    onPressed: _busy
                        ? null
                        : () => widget.onResume(
                              SalesService.integer(bill['sale_id']),
                            ),
                    icon: const Icon(Icons.play_arrow_outlined),
                  ),
                  if (canVoid)
                    IconButton(
                      tooltip: 'Void draft',
                      onPressed: _busy ? null : () => _void(bill),
                      icon: const Icon(Icons.cancel_outlined),
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: Text(
                'Recurring Billing Schedules (${widget.snapshot.recurringSchedules.length})',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (canRecurring)
              FilledButton.icon(
                onPressed: _busy ? null : _openRecurringDialog,
                icon: const Icon(Icons.event_repeat_outlined),
                label: const Text('Add Schedule'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (widget.snapshot.recurringSchedules.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.event_repeat_outlined),
              title: Text('No recurring billing schedules yet'),
              subtitle: Text(
                'Set up daily, weekly, or monthly subscription/delivery billing.',
              ),
            ),
          )
        else
          for (final sch in widget.snapshot.recurringSchedules)
            Builder(
              builder: (_) {
                final info = _decodePayload(sch['source_uid']);
                final isActive = sch['state'] == 'ACTIVE';
                final amt = SalesService.integer(info['amount_paise']);
                return Card(
                  child: ListTile(
                    leading: Icon(
                      Icons.event_repeat_outlined,
                      color: isActive
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.outline,
                    ),
                    title: Text(
                      '${info['customer_name'] ?? 'Recurring Bill'} · ${sch['cadence']}',
                    ),
                    subtitle: Text(
                      '${SalesService.money(amt)} · ${sch['state']} · Next due '
                      '${ModuleFoundation.formatDate(SalesService.integer(sch['next_due_ms']))}',
                    ),
                    trailing: canRecurring
                        ? OutlinedButton(
                            onPressed: _busy ? null : () => _toggleSchedule(sch),
                            child: Text(isActive ? 'Pause' : 'Resume'),
                          )
                        : null,
                  ),
                );
              },
            ),
      ],
    );
  }
}

class _RecurringScheduleDialog extends StatefulWidget {
  const _RecurringScheduleDialog({required this.service});
  final SalesService service;

  @override
  State<_RecurringScheduleDialog> createState() =>
      _RecurringScheduleDialogState();
}

class _RecurringScheduleDialogState extends State<_RecurringScheduleDialog> {
  final _customer = TextEditingController();
  final _amount = TextEditingController();
  final _notes = TextEditingController();
  String _cadence = 'MONTHLY';
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _customer.dispose();
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.saveRecurringSchedule(
        customerName: _customer.text,
        cadence: _cadence,
        amountPaise: SalesService.parsePaise(_amount.text),
        notes: _notes.text,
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
        title: const Text('New Recurring Billing Schedule'),
        content: SingleChildScrollView(
          child: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SmartSuggestionField(
                  controller: _customer,
                  database: widget.service.database,
                  kind: 'customer',
                  labelText: 'Customer Name *',
                  autofocus: true,
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _cadence,
                  decoration: const InputDecoration(labelText: 'Billing Frequency'),
                  items: const [
                    DropdownMenuItem(value: 'DAILY', child: Text('Daily')),
                    DropdownMenuItem(value: 'WEEKLY', child: Text('Weekly')),
                    DropdownMenuItem(value: 'MONTHLY', child: Text('Monthly')),
                  ],
                  onChanged: (v) => setState(() => _cadence = v ?? 'MONTHLY'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Recurring Amount (₹) *'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _notes,
                  decoration: const InputDecoration(labelText: 'Notes (optional)'),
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
            child: Text(_saving ? 'Saving...' : 'Save Schedule'),
          ),
        ],
      );
}
