import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/common/app_data_provider.dart';
import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';
import '../../ui_kit/ui_kit.dart';
import 'credit_dues_service.dart';

class CreditDuesPage extends StatefulWidget {
  const CreditDuesPage({super.key, required this.database, this.controller});
  final AppDatabase database;
  final ControllingEngine? controller;

  @override
  State<CreditDuesPage> createState() => _CreditDuesPageState();
}

class _CreditDuesPageState extends State<CreditDuesPage> {
  late final CreditDuesService _service = CreditDuesService(
    widget.database,
    controller: widget.controller,
  );
  late Future<CreditDuesSnapshot> _snapshot = _service.load();
  String _selectedId = 'overview';
  StreamSubscription<void>? _sub;

  static const _tabs = <UiItem<void>>[
    UiItem(id: 'overview', title: 'Overview', icon: Icons.dashboard_outlined),
    UiItem(
      id: 'receivables',
      title: 'Customer Dues',
      icon: Icons.call_received_outlined,
    ),
    UiItem(
      id: 'payables',
      title: 'Supplier Dues',
      icon: Icons.call_made_outlined,
    ),
    UiItem(
      id: 'settlements',
      title: 'Settlement History',
      icon: Icons.check_circle_outline,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _sub = AppDataProvider.shared.catalogChanges.listen((_) => _refresh());
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _refresh() {
    if (!mounted) return;
    setState(() {
      _snapshot = _service.load();
    });
  }

  List<UiItem<void>> _visibleTabs(ModulePolicySnapshot p) => [
    if (p.can(CreditDuesFunctionKeys.overviewOpen)) _tabs[0],
    if (p.canAny([
      CreditDuesFunctionKeys.accountsOpen,
      CreditDuesFunctionKeys.customerOutstanding,
    ]))
      _tabs[1],
    if (p.canAny([
      CreditDuesFunctionKeys.supplierDuesOpen,
      CreditDuesFunctionKeys.supplierOutstanding,
    ]))
      _tabs[2],
    if (p.canAny([
      CreditDuesFunctionKeys.settlementsOpen,
      CreditDuesFunctionKeys.collectionsOpen,
    ]))
      _tabs[3],
  ];
  Future<void> _openCreateDialog(
    CreditDuesSnapshot data,
    String direction,
  ) async {
    if (data.parties.isEmpty) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ObligationDialog(
        parties: data.parties,
        direction: direction,
        service: _service,
      ),
    );
    if (saved == true && mounted) _refresh();
  }

  Future<void> _requestCollection(Map<String, Object?> ob) async {
    final open = ModuleFoundation.number(ob['outstanding_paise']);
    if (open <= 0) return;
    try {
      await _service.settleObligation(
        obligationUid: '${ob['record_uid']}',
        partyUid: '${ob['party_uid']}',
        direction: '${ob['side']}',
        amountPaise: open,
        method: 'CASH',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Collection request saved. Confirm payment in Cash/Sales, then allocate.',
          ),
        ),
      );
      _refresh();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _allocatePayment(Map<String, Object?> ob) async {
    final open = ModuleFoundation.number(ob['outstanding_paise']);
    if (open <= 0) return;
    final decision = await showModuleDecision(
      context,
      title: 'Allocate confirmed payment',
      confirmLabel: 'Allocate',
      fieldLabel: 'Confirmed payment UID *',
    );
    if (decision == null || !mounted) return;
    try {
      await _service.allocateConfirmedPayment(
        obligationUid: '${ob['record_uid']}',
        paymentUid: decision.reason.trim(),
        amountPaise: open,
        supplier: ob['side'] == 'PAYABLE',
      );
      _refresh();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<CreditDuesSnapshot>(
    future: _snapshot,
    builder: (context, result) {
      if (result.hasError) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Unable to load workspace: ${result.error}'),
              TextButton(onPressed: _refresh, child: const Text('Retry')),
            ],
          ),
        );
      }
      if (result.connectionState != ConnectionState.done || !result.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final data = result.requireData;
      final p = data.policy;
      if (p.deviceLocked || !p.moduleEnabled || p.accessError != null) {
        return ModuleBlockedView(policy: p, onRetry: _refresh);
      }
      final visible = _visibleTabs(p);
      if (visible.isEmpty)
        return const Center(
          child: Text('No Credit & Dues submodules enabled.'),
        );
      final activeId = visible.any((t) => t.id == _selectedId)
          ? _selectedId
          : visible.first.id;
      return LayoutBuilder(
        builder: (context, c) => UiSubModuleNavigation<void>(
          key: const ValueKey('credit-submodules'),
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

  Widget _buildTab(CreditDuesSnapshot data, String id) {
    final p = data.policy;
    switch (id) {
      case 'overview':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Text(
              'Credit & Dues Overview',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                ModuleKpiCard(
                  title: 'Receivables',
                  value: ModuleFoundation.rupees(data.totalReceivablePaise),
                  subtitle: '${data.receivables.length} accounts',
                  icon: Icons.call_received_outlined,
                  onTap: () => setState(() => _selectedId = 'receivables'),
                ),
                ModuleKpiCard(
                  title: 'Payables',
                  value: ModuleFoundation.rupees(data.totalPayablePaise),
                  subtitle: '${data.payables.length} bills',
                  icon: Icons.call_made_outlined,
                  onTap: () => setState(() => _selectedId = 'payables'),
                ),
                ModuleKpiCard(
                  title: 'Settlements',
                  value: '${data.settlements.length}',
                  subtitle: p.branchName,
                  icon: Icons.check_circle_outline,
                  onTap: () => setState(() => _selectedId = 'settlements'),
                ),
              ],
            ),
          ],
        );
      case 'receivables':
      case 'payables':
        final isRec = id == 'receivables';
        final list = isRec ? data.receivables : data.payables;
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    isRec
                        ? 'Customer Receivables (${list.length})'
                        : 'Supplier Payables (${list.length})',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (isRec &&
                    p.can(CreditDuesFunctionKeys.accountsOpen) &&
                    data.parties.isNotEmpty)
                  FilledButton.tonalIcon(
                    onPressed: () => _openCreateDialog(data, 'RECEIVABLE'),
                    icon: const Icon(Icons.add),
                    label: const Text('Capture Due'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (list.isEmpty)
              const ListTile(title: Text('No dues recorded.'))
            else
              for (final ob in list)
                Builder(
                  builder: (_) {
                    final open = ModuleFoundation.number(
                      ob['outstanding_paise'],
                    );
                    final principal = ModuleFoundation.number(
                      ob['principal_paise'],
                    );
                    final canAllocate = isRec
                        ? p.can(CreditDuesFunctionKeys.allocateCustomerPayment)
                        : p.can(CreditDuesFunctionKeys.allocateSupplierPayment);
                    return Card(
                      child: ListTile(
                        title: Text('${ob['source_uid']} · ${ob['state']}'),
                        subtitle: Text(
                          'Outstanding: ${ModuleFoundation.rupees(open)} · '
                          'Original: ${ModuleFoundation.rupees(principal)}',
                        ),
                        trailing: open > 0
                            ? Wrap(
                                spacing: 6,
                                children: [
                                  if (isRec &&
                                      p.can(
                                        CreditDuesFunctionKeys
                                            .recordCustomerCollection,
                                      ))
                                    OutlinedButton(
                                      onPressed: () => _requestCollection(ob),
                                      child: const Text('Collect'),
                                    ),
                                  if (canAllocate)
                                    FilledButton.tonal(
                                      onPressed: () => _allocatePayment(ob),
                                      child: const Text('Allocate'),
                                    ),
                                ],
                              )
                            : const Icon(Icons.check_circle_outline),
                      ),
                    );
                  },
                ),
          ],
        );
      case 'settlements':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Text(
              'Settlement History (${data.settlements.length})',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            if (data.settlements.isEmpty)
              const ListTile(title: Text('No settlements yet.'))
            else
              for (final s in data.settlements)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.check_circle_outline),
                    title: Text('${s['method']} · ${s['direction']}'),
                    subtitle: Text(
                      '${s['reference_code'] ?? ''} · ${ModuleFoundation.formatDate(ModuleFoundation.number(s['confirmed_ms']))}',
                    ),
                    trailing: Text(
                      ModuleFoundation.rupees(
                        ModuleFoundation.number(s['amount_paise']),
                      ),
                    ),
                  ),
                ),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

class _ObligationDialog extends StatefulWidget {
  const _ObligationDialog({
    required this.parties,
    required this.direction,
    required this.service,
  });
  final List<Map<String, Object?>> parties;
  final String direction;
  final CreditDuesService service;
  @override
  State<_ObligationDialog> createState() => _ObligationDialogState();
}

class _ObligationDialogState extends State<_ObligationDialog> {
  late String _partyUid = '${widget.parties.first['party_uid']}';
  final _amt = TextEditingController(text: '500');
  final _ref = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _amt.dispose();
    _ref.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.direction == 'RECEIVABLE'
          ? 'Add Customer Due'
          : 'Add Supplier Payable',
    ),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DropdownButtonFormField<String>(
          initialValue: _partyUid,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Party *'),
          items: [
            for (final p in widget.parties)
              DropdownMenuItem(
                value: '${p['party_uid']}',
                child: Text('${p['party_name']}'),
              ),
          ],
          onChanged: (v) {
            if (v != null) setState(() => _partyUid = v);
          },
        ),
        TextField(
          controller: _amt,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Amount ₹ *'),
        ),
        TextField(
          controller: _ref,
          decoration: const InputDecoration(
            labelText: 'Bill / Reference (optional)',
          ),
        ),
        if (_error != null)
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _saving
            ? null
            : () async {
                setState(() {
                  _saving = true;
                  _error = null;
                });
                try {
                  await widget.service.createObligation(
                    partyUid: _partyUid,
                    direction: widget.direction,
                    totalPaise: ModuleFoundation.parsePaise(_amt.text),
                    sourceRef: _ref.text,
                  );
                  if (context.mounted) Navigator.pop(context, true);
                } catch (e) {
                  if (mounted)
                    setState(() {
                      _error = '$e';
                      _saving = false;
                    });
                }
              },
        child: const Text('Save'),
      ),
    ],
  );
}
