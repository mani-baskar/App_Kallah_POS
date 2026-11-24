import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/common/app_data_provider.dart';
import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';
import '../../ui_kit/ui_kit.dart';
import 'cash_service.dart';

class CashPage extends StatefulWidget {
  const CashPage({super.key, required this.database, this.controller});
  final AppDatabase database;
  final ControllingEngine? controller;

  @override
  State<CashPage> createState() => _CashPageState();
}

class _CashPageState extends State<CashPage> {
  late final CashService _service = CashService(
    widget.database,
    controller: widget.controller,
  );
  late Future<CashSnapshot> _snapshot = _service.load();
  CashSnapshot? _lastData;
  String _selectedId = 'overview';
  StreamSubscription<void>? _sub;

  static const _tabs = <UiItem<void>>[
    UiItem(id: 'overview', title: 'Overview', icon: Icons.dashboard_outlined),
    UiItem(id: 'register', title: 'Cash Register', icon: Icons.point_of_sale_outlined),
    UiItem(id: 'payments', title: 'Payments', icon: Icons.payments_outlined),
    UiItem(id: 'shifts', title: 'Shifts', icon: Icons.schedule_outlined),
    UiItem(id: 'transfers', title: 'Transfers', icon: Icons.swap_horiz_outlined),
  ];

  @override
  void initState() {
    super.initState();
    _sub = AppDataProvider.shared.catalogChanges.listen((_) => _refresh());
  }

  @override
  void dispose() { _sub?.cancel(); super.dispose(); }

  void _refresh() {
    if (!mounted) return;
    setState(() {
      _snapshot = _service.load();
    });
  }

  List<UiItem<void>> _visibleTabs(ModulePolicySnapshot p) => [
        if (p.can(CashFunctionKeys.overviewOpen)) _tabs[0],
        if (p.can(CashFunctionKeys.registerStatus)) _tabs[1],
        if (p.can(CashFunctionKeys.paymentsList)) _tabs[2],
        if (p.can(CashFunctionKeys.shiftsList)) _tabs[3],
        if (p.can(CashFunctionKeys.transferList)) _tabs[4],
      ];

  Future<void> _openCashEntryDialog(String kind, String direction) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _CashEntryDialog(
        service: _service,
        kind: kind,
        direction: direction,
      ),
    );
    if (saved == true && mounted) _refresh();
  }

  Future<void> _openRegisterDialog(Map<String, Object?>? openSession) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _RegisterSessionDialog(
        service: _service,
        openSession: openSession,
      ),
    );
    if (saved == true && mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<CashSnapshot>(
        future: _snapshot,
        builder: (context, result) {
          if (result.hasData) _lastData = result.requireData;
          final data = result.data ?? _lastData;
          if (data == null) return const Center(child: CircularProgressIndicator());
          final p = data.policy;
          if (p.deviceLocked || !p.moduleEnabled || p.accessError != null) {
            return ModuleBlockedView(policy: p, onRetry: _refresh);
          }
          final visible = _visibleTabs(p);
          if (visible.isEmpty) return const Center(child: Text('No Cash submodules enabled.'));
          final activeId = visible.any((t) => t.id == _selectedId) ? _selectedId : visible.first.id;
          return LayoutBuilder(
            builder: (context, c) => UiSubModuleNavigation<void>(
              key: const ValueKey('cash-submodules'),
              items: visible,
              style: UiSubModuleStyle.iconLabelTabs,
              selectedId: activeId,
              contentHeight: c.maxHeight.isFinite
                  ? (c.maxHeight - 56).clamp(1.0, 3000.0).toDouble()
                  : 480.0,
              onChanged: (tab) => setState(() => _selectedId = tab.id),
              pageBuilder: (_, tab) => _buildTab(data, tab.id),
            ),
          );
        },
      );

  Widget _buildTab(CashSnapshot data, String id) {
    final p = data.policy;
    switch (id) {
      case 'overview':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Text('Cash Handling Overview', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                ModuleKpiCard(
                  title: 'Drawer Balance',
                  value: ModuleFoundation.rupees(data.drawerBalancePaise),
                  subtitle: data.openSession != null ? 'Register OPEN' : 'Register CLOSED',
                  icon: Icons.point_of_sale_outlined,
                  onTap: () => setState(() => _selectedId = 'register'),
                ),
                ModuleKpiCard(
                  title: 'Cash Entries',
                  value: '${data.entries.length}',
                  subtitle: p.branchName,
                  icon: Icons.swap_horiz_outlined,
                ),
                ModuleKpiCard(
                  title: 'Payments',
                  value: '${data.payments.length}',
                  subtitle: 'Cash / UPI / Card',
                  icon: Icons.payments_outlined,
                  onTap: () => setState(() => _selectedId = 'payments'),
                ),
              ],
            ),
          ],
        );
      case 'register':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (data.openSession == null && p.can(CashFunctionKeys.registerOpen))
                  FilledButton.icon(
                    onPressed: () => _openRegisterDialog(null),
                    icon: const Icon(Icons.lock_open_outlined),
                    label: const Text('Open Register'),
                  ),
                if (data.openSession != null && p.can(CashFunctionKeys.registerClose))
                  OutlinedButton.icon(
                    onPressed: () => _openRegisterDialog(data.openSession),
                    icon: const Icon(Icons.lock_outline),
                    label: const Text('Close Register'),
                  ),
                if (p.can(CashFunctionKeys.registerCashIn))
                  FilledButton.tonalIcon(
                    onPressed: () => _openCashEntryDialog('CASH_IN', 'IN'),
                    icon: const Icon(Icons.add),
                    label: const Text('Cash In'),
                  ),
                if (p.can(CashFunctionKeys.registerCashOut))
                  FilledButton.tonalIcon(
                    onPressed: () => _openCashEntryDialog('CASH_OUT', 'OUT'),
                    icon: const Icon(Icons.remove),
                    label: const Text('Cash Out'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (data.entries.isEmpty)
              const ListTile(title: Text('No cash drawer entries yet.'))
            else
              for (final e in data.entries)
                Card(
                  child: ListTile(
                    leading: Icon(
                      e['direction'] == 'IN'
                          ? Icons.arrow_downward
                          : Icons.arrow_upward,
                    ),
                    title: Text('${e['entry_kind']} · ${e['notes'] ?? ''}'),
                    subtitle: Text(ModuleFoundation.formatDate(ModuleFoundation.number(e['event_ms']))),
                    trailing: Text(
                      '${e['direction'] == 'IN' ? '+' : '-'}${ModuleFoundation.rupees(ModuleFoundation.number(e['amount_paise']))}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
          ],
        );
      case 'payments':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Text('All Payments (${data.payments.length})', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (data.payments.isEmpty)
              const ListTile(title: Text('No payments recorded yet.'))
            else
              for (final pay in data.payments)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.payments_outlined),
                    title: Text('${pay['method']} · ${pay['direction']} · ${pay['payment_status']}'),
                    subtitle: Text('${pay['reference_code'] ?? ''} · ${ModuleFoundation.formatDate(ModuleFoundation.number(pay['occurred_at_ms']))}'),
                    trailing: Text(ModuleFoundation.rupees(ModuleFoundation.number(pay['amount_paise']))),
                  ),
                ),
          ],
        );
      case 'shifts':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Text('Cashier Shifts (${data.sessions.length})', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (data.sessions.isEmpty)
              const ListTile(title: Text('No shifts opened yet.'))
            else
              for (final s in data.sessions)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.schedule_outlined),
                    title: Text('${s['status']} · Open ${ModuleFoundation.rupees(ModuleFoundation.number(s['opening_paise']))}'),
                    subtitle: Text(
                      'Opened ${ModuleFoundation.formatDate(ModuleFoundation.number(s['opened_at_ms']))}'
                      '${s['closing_paise'] != null ? ' · Closed ${ModuleFoundation.rupees(ModuleFoundation.number(s['closing_paise']))}' : ''}',
                    ),
                  ),
                ),
          ],
        );
      case 'transfers':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Row(
              children: [
                Expanded(child: Text('Bank / Safe Transfers', style: Theme.of(context).textTheme.titleMedium)),
                if (p.can(CashFunctionKeys.transferBank))
                  FilledButton.tonalIcon(
                    onPressed: () => _openCashEntryDialog('BANK_DEPOSIT', 'OUT'),
                    icon: const Icon(Icons.account_balance_outlined),
                    label: const Text('Bank Deposit'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            for (final e in data.entries.where((x) => '${x['entry_kind']}'.contains('BANK') || '${x['entry_kind']}'.contains('SAFE')))
              Card(
                child: ListTile(
                  leading: const Icon(Icons.account_balance_outlined),
                  title: Text('${e['entry_kind']} · ${e['notes'] ?? ''}'),
                  trailing: Text(ModuleFoundation.rupees(ModuleFoundation.number(e['amount_paise']))),
                ),
              ),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

class _RegisterSessionDialog extends StatefulWidget {
  const _RegisterSessionDialog({required this.service, this.openSession});
  final CashService service;
  final Map<String, Object?>? openSession;
  @override
  State<_RegisterSessionDialog> createState() => _RegisterSessionDialogState();
}

class _RegisterSessionDialogState extends State<_RegisterSessionDialog> {
  final _amt = TextEditingController(text: '1000');
  bool _saving = false;
  String? _error;

  @override
  void dispose() { _amt.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final closing = widget.openSession != null;
    return AlertDialog(
      title: Text(closing ? 'Close Cash Register' : 'Open Cash Register'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _amt,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: closing ? 'Counted Closing Cash ₹ *' : 'Opening Float ₹ *'),
          ),
          if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ],
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(
          onPressed: _saving ? null : () async {
            setState(() { _saving = true; _error = null; });
            try {
              final paise = ModuleFoundation.parsePaise(_amt.text);
              if (closing) {
                await widget.service.closeRegister(
                  sessionId: ModuleFoundation.number(widget.openSession!['cash_session_id']),
                  sessionUid: '${widget.openSession!['cash_session_uid']}',
                  closingPaise: paise,
                );
              } else {
                await widget.service.openRegister(openingPaise: paise);
              }
              if (context.mounted) Navigator.pop(context, true);
            } catch (e) {
              if (mounted) setState(() { _error = '$e'; _saving = false; });
            }
          },
          child: Text(closing ? 'Close' : 'Open'),
        ),
      ],
    );
  }
}

class _CashEntryDialog extends StatefulWidget {
  const _CashEntryDialog({required this.service, required this.kind, required this.direction});
  final CashService service;
  final String kind;
  final String direction;
  @override
  State<_CashEntryDialog> createState() => _CashEntryDialogState();
}

class _CashEntryDialogState extends State<_CashEntryDialog> {
  final _amt = TextEditingController(text: '500');
  final _notes = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() { _amt.dispose(); _notes.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.kind.replaceAll('_', ' ')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: _amt, autofocus: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Amount ₹ *')),
            TextField(controller: _notes, decoration: const InputDecoration(labelText: 'Notes / Reference')),
            if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ),
        actions: [
          TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: _saving ? null : () async {
              setState(() { _saving = true; _error = null; });
              try {
                await widget.service.postCashEntry(
                  direction: widget.direction,
                  entryKind: widget.kind,
                  amountPaise: ModuleFoundation.parsePaise(_amt.text),
                  notes: _notes.text,
                );
                if (context.mounted) Navigator.pop(context, true);
              } catch (e) {
                if (mounted) setState(() { _error = '$e'; _saving = false; });
              }
            },
            child: const Text('Post'),
          ),
        ],
      );
}
