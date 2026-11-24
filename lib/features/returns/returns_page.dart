import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/common/app_data_provider.dart';
import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';
import '../../ui_kit/ui_kit.dart';
import 'returns_service.dart';

class ReturnsPage extends StatefulWidget {
  const ReturnsPage({super.key, required this.database, this.controller});
  final AppDatabase database;
  final ControllingEngine? controller;

  @override
  State<ReturnsPage> createState() => _ReturnsPageState();
}

class _ReturnsPageState extends State<ReturnsPage> {
  late final ReturnsService _service = ReturnsService(
    widget.database,
    controller: widget.controller,
  );
  late Future<ReturnsSnapshot> _snapshot = _service.load();
  String _selectedId = 'overview';
  StreamSubscription<void>? _sub;

  static const _tabs = <UiItem<void>>[
    UiItem(id: 'overview', title: 'Overview', icon: Icons.dashboard_outlined),
    UiItem(
      id: 'returns',
      title: 'Sales Returns',
      icon: Icons.assignment_return_outlined,
    ),
    UiItem(
      id: 'refunds',
      title: 'Refund Evidence',
      icon: Icons.currency_rupee_outlined,
    ),
    UiItem(
      id: 'damaged',
      title: 'Physical Inspection',
      icon: Icons.inventory_outlined,
    ),
    UiItem(
      id: 'approvals',
      title: 'Approvals',
      icon: Icons.fact_check_outlined,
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
    if (p.can(ReturnsFunctionKeys.overviewOpen)) _tabs[0],
    if (p.can(ReturnsFunctionKeys.submitReturnRequest)) _tabs[1],
    if (p.can(ReturnsFunctionKeys.calculateRefundableBalance)) _tabs[2],
    if (p.canAny([
      ReturnsFunctionKeys.approveSellableRestock,
      ReturnsFunctionKeys.quarantineReturn,
    ]))
      _tabs[3],
    if (p.can(ReturnsFunctionKeys.evaluateApprovalAuthority)) _tabs[4],
  ];
  Future<void> _openReturnDialog(ReturnsSnapshot data) async {
    if (data.sales.isEmpty) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _SaleReturnDialog(sales: data.sales, service: _service),
    );
    if (saved == true && mounted) _refresh();
  }

  Future<void> _review(Map<String, Object?> row, bool approve) async {
    final decision = await showModuleDecision(
      context,
      title: approve ? 'Review return request' : 'Reject return request',
      confirmLabel: approve ? 'Approve return' : 'Reject return',
    );
    if (decision == null || !mounted) return;
    try {
      await _service.reviewReturn(
        row['return_uid'] as String,
        approve: approve,
        expectedVersion: ModuleFoundation.number(row['row_version']),
        reason: decision.reason,
      );
      _refresh();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _inspect(Map<String, Object?> row, String condition) async {
    final decision = await showModuleDecision(
      context,
      title: 'Inspect returned goods: $condition',
      confirmLabel: 'Confirm inspection',
      physical: true,
    );
    if (decision == null || !mounted) return;
    try {
      await _service.inspectReturn(
        row['return_uid'] as String,
        condition: condition,
        physicallyReceived: decision.physicallyVerified,
        reason: decision.reason,
      );
      _refresh();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<ReturnsSnapshot>(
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
        return const Center(child: Text('No Returns submodules enabled.'));
      final activeId = visible.any((t) => t.id == _selectedId)
          ? _selectedId
          : visible.first.id;
      return LayoutBuilder(
        builder: (context, c) => UiSubModuleNavigation<void>(
          key: const ValueKey('returns-submodules'),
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

  Widget _buildTab(ReturnsSnapshot data, String id) {
    final p = data.policy;
    if (id == 'overview')
      return ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Text(
            'Returns · ${p.branchName}',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (p.can(ReturnsFunctionKeys.calculateRefundableBalance))
            ModuleKpiCard(
              title: 'Confirmed refund payouts',
              value: ModuleFoundation.rupees(data.totalRefundedPaise),
              subtitle: 'Confirmed payment evidence only',
              icon: Icons.payments_outlined,
              onTap: () => setState(() => _selectedId = 'refunds'),
            ),
          const ListTile(
            title: Text('Request → independent approval → physical inspection'),
            subtitle: Text(
              'Approval does not confirm a refund payment. Sellable stock is added only after physical inspection.',
            ),
          ),
        ],
      );
    if (id == 'refunds')
      return ListView(
        padding: const EdgeInsets.all(14),
        children: [
          for (final r in data.refunds)
            ListTile(
              title: Text('${r['payment_uid']} · ${r['payment_status']}'),
              subtitle: Text(
                '${r['method']} · ${ModuleFoundation.rupees(ModuleFoundation.number(r['amount_paise']))}',
              ),
            ),
          if (data.refunds.isEmpty)
            const ListTile(title: Text('No refund payment evidence.')),
        ],
      );
    final inspections = {
      for (final i in data.damagedMovements) i['source_uid']: i,
    };
    final rows = data.returns.where(
      (r) => id == 'approvals'
          ? r['status'] == 'DRAFT'
          : id == 'damaged'
          ? r['status'] == 'POSTED'
          : true,
    );
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        if (id == 'returns' &&
            [
              ReturnsFunctionKeys.submitReturnRequest,
              ReturnsFunctionKeys.lookupOriginalInvoice,
              ReturnsFunctionKeys.calculateReturnValue,
            ].every(p.can))
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: data.sales.isEmpty
                  ? null
                  : () => _openReturnDialog(data),
              icon: const Icon(Icons.add),
              label: const Text('Request return'),
            ),
          ),
        for (final r in rows)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${r['return_no']} · ${r['status']}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    ModuleFoundation.rupees(
                      ModuleFoundation.number(r['total_paise']),
                    ),
                  ),
                  if (inspections.containsKey(r['return_uid']))
                    Text(
                      'Inspection: ${inspections[r['return_uid']]!['state']}',
                    ),
                  Wrap(
                    spacing: 8,
                    children: [
                      if (r['status'] == 'DRAFT' &&
                          p.isSupervisor &&
                          r['requested_by'] != '${p.actorUserId}' &&
                          p.can(
                            ReturnsFunctionKeys.evaluateApprovalAuthority,
                          )) ...[
                        if (p.can(ReturnsFunctionKeys.postSaleReturn))
                          TextButton(
                            onPressed: () => _review(r, true),
                            child: const Text('Review / approve'),
                          ),
                        TextButton(
                          onPressed: () => _review(r, false),
                          child: const Text('Reject'),
                        ),
                      ],
                      if (r['status'] == 'POSTED' &&
                          !inspections.containsKey(r['return_uid']) &&
                          p.isSupervisor) ...[
                        if (p.can(ReturnsFunctionKeys.approveSellableRestock))
                          TextButton(
                            onPressed: () => _inspect(r, 'SELLABLE'),
                            child: const Text('Inspect sellable'),
                          ),
                        if (p.can(ReturnsFunctionKeys.quarantineReturn)) ...[
                          TextButton(
                            onPressed: () => _inspect(r, 'DAMAGED'),
                            child: const Text('Inspect damaged'),
                          ),
                          TextButton(
                            onPressed: () => _inspect(r, 'EXPIRED'),
                            child: const Text('Inspect expired'),
                          ),
                        ],
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        if (rows.isEmpty)
          const ListTile(title: Text('No returns in this view.')),
      ],
    );
  }
}

class _SaleReturnDialog extends StatefulWidget {
  const _SaleReturnDialog({required this.sales, required this.service});
  final List<Map<String, Object?>> sales;
  final ReturnsService service;
  @override
  State<_SaleReturnDialog> createState() => _SaleReturnDialogState();
}

class _SaleReturnDialogState extends State<_SaleReturnDialog> {
  late int _saleId = ModuleFoundation.number(widget.sales.first['sale_id']);
  late Future<List<Map<String, Object?>>> _quote = widget.service
      .quoteSaleReturn(_saleId);
  final _reason = TextEditingController();
  final _requestUid = 'ret-${DateTime.now().microsecondsSinceEpoch}';
  bool _saving = false;
  String? _error;
  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Request remaining invoice items'),
    content: SizedBox(
      width: 440,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<int>(
              initialValue: _saleId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Original posted bill *',
              ),
              items: [
                for (final s in widget.sales)
                  DropdownMenuItem(
                    value: ModuleFoundation.number(s['sale_id']),
                    child: Text('${s['sale_no']}'),
                  ),
              ],
              onChanged: _saving
                  ? null
                  : (v) {
                      if (v != null)
                        setState(() {
                          _saleId = v;
                          _quote = widget.service.quoteSaleReturn(v);
                        });
                    },
            ),
            FutureBuilder<List<Map<String, Object?>>>(
              future: _quote,
              builder: (context, result) {
                if (result.hasError)
                  return Text(
                    '${result.error}',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  );
                if (result.connectionState != ConnectionState.done ||
                    !result.hasData)
                  return const LinearProgressIndicator();
                final lines = result.requireData;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final l in lines)
                      ListTile(
                        title: Text('${l['item_name_snapshot']}'),
                        subtitle: Text(
                          'Remaining: ${ModuleFoundation.quantity(ModuleFoundation.number(l['return_qty_milli']))}',
                        ),
                        trailing: Text(
                          ModuleFoundation.rupees(
                            ModuleFoundation.number(l['return_value_paise']),
                          ),
                        ),
                      ),
                    const Text(
                      'This request includes all remaining items shown. Refund payout is a separate payment workflow.',
                    ),
                  ],
                );
              },
            ),
            TextField(
              controller: _reason,
              maxLength: 2000,
              decoration: const InputDecoration(labelText: 'Return reason *'),
            ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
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
        onPressed: _saving
            ? null
            : () async {
                setState(() {
                  _saving = true;
                  _error = null;
                });
                try {
                  final lines = await _quote;
                  await widget.service.postSaleReturn(
                    saleId: _saleId,
                    refundPaise: lines.fold<int>(
                      0,
                      (n, l) =>
                          n + ModuleFoundation.number(l['return_value_paise']),
                    ),
                    quantitiesBySaleLine: {
                      for (final l in lines)
                        l['sale_line_id'] as int: ModuleFoundation.number(
                          l['return_qty_milli'],
                        ),
                    },
                    method: 'CASH',
                    reason: _reason.text,
                    requestUid: _requestUid,
                  );
                  if (context.mounted) Navigator.pop(context, true);
                } catch (e) {
                  if (mounted)
                    setState(() {
                      _saving = false;
                      _error = '$e';
                    });
                }
              },
        child: const Text('Submit request'),
      ),
    ],
  );
}
