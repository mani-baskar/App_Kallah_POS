import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/common/app_data_provider.dart';
import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/dropdown_suggestion/dropdown_suggestion_engine.dart';
import '../../core/common/image_process/image_process_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';
import '../../ui_kit/ui_kit.dart';
import 'expenses_service.dart';

class ExpensesPage extends StatefulWidget {
  const ExpensesPage({super.key, required this.database, this.controller});
  final AppDatabase database;
  final ControllingEngine? controller;

  @override
  State<ExpensesPage> createState() => _ExpensesPageState();
}

class _ExpensesPageState extends State<ExpensesPage> {
  late final ExpensesService _service = ExpensesService(
    widget.database,
    controller: widget.controller,
  );
  late Future<ExpensesSnapshot> _snapshot = _service.load();
  String _selectedId = 'overview';
  StreamSubscription<void>? _sub;

  static const _tabs = <UiItem<void>>[
    UiItem(id: 'overview', title: 'Overview', icon: Icons.dashboard_outlined),
    UiItem(
      id: 'entries',
      title: 'Expense Entry',
      icon: Icons.receipt_long_outlined,
    ),
    UiItem(id: 'budgets', title: 'Budgets', icon: Icons.pie_chart_outline),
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
    if (p.can(ExpensesFunctionKeys.overviewOpen)) _tabs[0],
    if (p.canAny([
      ExpensesFunctionKeys.createExpense,
      ExpensesFunctionKeys.recognizeCost,
    ]))
      _tabs[1],
    if (p.canAny([
      ExpensesFunctionKeys.createCategoryBudget,
      ExpensesFunctionKeys.actualVsBudget,
    ]))
      _tabs[2],
    if (p.can(ExpensesFunctionKeys.approveExpense)) _tabs[3],
  ];

  Future<void> _openExpenseDialog() async {
    try {
      await _service.foundation.authorize(ExpensesFunctionKeys.createExpense);
      final policy = await _service.foundation.loadPolicy();
      final uid = await _service.foundation.newUid(
        await widget.database.open(),
        'exp',
      );
      if (!mounted) return;
      final saved = await showDialog<bool>(
        context: context,
        builder: (_) =>
            _ExpenseDialog(service: _service, expenseUid: uid, policy: policy),
      );
      if (saved == true && mounted) _refresh();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _recognize(String uid) async {
    try {
      await _service.recognizeExpense(uid);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
    _refresh();
  }

  Future<void> _review(Map<String, Object?> request) async {
    final reason = TextEditingController();
    final decision = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Review ${request['expense_no']}'),
        content: TextField(
          controller: reason,
          maxLength: 1000,
          decoration: const InputDecoration(labelText: 'Review reason *'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Reject'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Approve'),
          ),
        ],
      ),
    );
    final note = reason.text;
    reason.dispose();
    if (decision == null || !mounted) return;
    try {
      await _service.reviewExpense(
        requestUid: '${request['record_uid']}',
        expectedVersion: ModuleFoundation.number(request['record_version']),
        approve: decision,
        reason: note,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
    _refresh();
  }

  Future<void> _openBudgetDialog() async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _BudgetDialog(service: _service),
    );
    if (saved == true && mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<ExpensesSnapshot>(
    future: _snapshot,
    builder: (context, result) {
      if (result.hasError) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Unable to load Expenses: ${result.error}'),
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
      if (visible.isEmpty) {
        return const Center(child: Text('No Expenses submodules enabled.'));
      }
      final activeId = visible.any((t) => t.id == _selectedId)
          ? _selectedId
          : visible.first.id;
      return LayoutBuilder(
        builder: (context, c) => UiSubModuleNavigation<void>(
          key: const ValueKey('expenses-submodules'),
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

  Widget _buildTab(ExpensesSnapshot data, String id) {
    final p = data.policy;
    switch (id) {
      case 'overview':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Text(
              'Expenses Overview',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                if (p.can(ExpensesFunctionKeys.branchExpenseSummary))
                  ModuleKpiCard(
                    title: 'Recognized Expenses',
                    value: ModuleFoundation.rupees(data.totalPaise),
                    subtitle: 'All local recognized operating costs',
                    icon: Icons.receipt_long_outlined,
                    onTap: () => setState(() => _selectedId = 'entries'),
                  ),
                if (p.canAny([
                  ExpensesFunctionKeys.createCategoryBudget,
                  ExpensesFunctionKeys.actualVsBudget,
                ]))
                  ModuleKpiCard(
                    title: 'Category Budgets',
                    value: '${data.budgets.length}',
                    subtitle: p.branchName,
                    icon: Icons.pie_chart_outline,
                    onTap: () => setState(() => _selectedId = 'budgets'),
                  ),
              ],
            ),
          ],
        );
      case 'entries':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Expenses (${data.expenses.length})',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (p.can(ExpensesFunctionKeys.createExpense))
                  FilledButton.icon(
                    onPressed: _openExpenseDialog,
                    icon: const Icon(Icons.add),
                    label: const Text('Add Expense'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (data.expenses.isEmpty)
              const ListTile(title: Text('No expenses recorded yet.'))
            else
              for (final e in data.expenses)
                Card(
                  child: ListTile(
                    leading: p.can(ExpensesFunctionKeys.attachReceipt)
                        ? EntityImageAvatar(
                            entityKind: 'expense',
                            entityUid: '${e['expense_uid'] ?? ''}',
                            label: '${e['category_name'] ?? ''}',
                          )
                        : const Icon(Icons.receipt_long_outlined),
                    title: Text('${e['category_name']} · ${e['expense_no']}'),
                    subtitle: Text(
                      '${e['status']} · ${e['approval_state'] ?? 'No approval'} · ${e['description'] ?? ''} · ${ModuleFoundation.formatDate(ModuleFoundation.number(e['occurred_at_ms']))}',
                    ),
                    trailing: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          ModuleFoundation.rupees(
                            ModuleFoundation.number(e['amount_paise']),
                          ),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        if (e['status'] == 'DRAFT' &&
                            e['approval_state'] == 'APPROVED' &&
                            p.can(ExpensesFunctionKeys.recognizeCost))
                          TextButton(
                            onPressed: () => _recognize('${e['expense_uid']}'),
                            child: const Text('Recognize cost'),
                          ),
                      ],
                    ),
                    isThreeLine:
                        e['status'] == 'DRAFT' &&
                        e['approval_state'] == 'APPROVED',
                  ),
                ),
          ],
        );
      case 'budgets':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Budgets (${data.budgets.length})',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (p.can(ExpensesFunctionKeys.createCategoryBudget))
                  FilledButton.tonalIcon(
                    onPressed: _openBudgetDialog,
                    icon: const Icon(Icons.add),
                    label: const Text('Set Budget'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (data.budgets.isEmpty)
              const ListTile(title: Text('No budgets configured yet.'))
            else
              for (final b in data.budgets)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.pie_chart_outline),
                    title: Text('${b['category_code']} (${b['state']})'),
                    subtitle: Text(
                      '${ModuleFoundation.formatDate(ModuleFoundation.number(b['start_ms']))} – '
                      '${ModuleFoundation.formatDate(ModuleFoundation.number(b['end_ms']))}'
                      '${b['actual_paise'] != null ? '\nRecognized: ${ModuleFoundation.rupees(ModuleFoundation.number(b['actual_paise']))}' : ''}',
                    ),
                    trailing: Text(
                      ModuleFoundation.rupees(
                        ModuleFoundation.number(b['amount_paise']),
                      ),
                    ),
                  ),
                ),
          ],
        );
      case 'approvals':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Text(
              'Pending Expense Reviews',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const Text(
              'A different authorized reviewer must decide. Approval does not pay the expense.',
            ),
            if (data.approvals.isEmpty)
              const ListTile(title: Text('No pending reviews.')),
            for (final request in data.approvals)
              Card(
                child: ListTile(
                  title: Text(
                    '${request['expense_no']} · ${request['category_name']}',
                  ),
                  subtitle: Text(
                    '${ModuleFoundation.rupees(ModuleFoundation.number(request['amount_paise']))} · '
                    '${request['requested_by'] == '${p.actorUserId}' ? 'Requires another reviewer' : 'Awaiting review'}',
                  ),
                  trailing:
                      p.isSupervisor &&
                          request['requested_by'] != '${p.actorUserId}'
                      ? TextButton(
                          onPressed: () => _review(request),
                          child: const Text('Review'),
                        )
                      : null,
                ),
              ),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

class _ExpenseDialog extends StatefulWidget {
  const _ExpenseDialog({
    required this.service,
    required this.expenseUid,
    required this.policy,
  });
  final ExpensesService service;
  final String expenseUid;
  final ModulePolicySnapshot policy;
  @override
  State<_ExpenseDialog> createState() => _ExpenseDialogState();
}

class _ExpenseDialogState extends State<_ExpenseDialog> {
  final _cat = TextEditingController();
  final _amt = TextEditingController();
  final _desc = TextEditingController();
  String _method = 'CASH';
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _cat.dispose();
    _amt.dispose();
    _desc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Add Expense'),
    content: SingleChildScrollView(
      child: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SmartSuggestionField(
              controller: _cat,
              kind: 'expense',
              labelText: 'Expense category *',
              autofocus: true,
            ),
            const SizedBox(height: 10),
            if (widget.policy.can(ExpensesFunctionKeys.attachReceipt))
              EntityImagePickerField(
                entityKind: 'expense',
                entityUid: widget.expenseUid,
                authorize: () => widget.service.foundation.authorize(
                  ExpensesFunctionKeys.attachReceipt,
                ),
                label: _cat.text,
                labelController: _cat,
                onChanged: (_) {},
              ),
            TextField(
              controller: _amt,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Amount ₹ *'),
            ),
            DropdownButtonFormField<String>(
              initialValue: _method,
              decoration: const InputDecoration(
                labelText: 'Intended payment route',
              ),
              items: const [
                DropdownMenuItem(value: 'CASH', child: Text('Cash')),
                DropdownMenuItem(value: 'UPI', child: Text('UPI')),
                DropdownMenuItem(value: 'BANK', child: Text('Bank')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _method = v);
              },
            ),
            const Text(
              'Creates a draft for independent review. Cash confirms payment separately.',
            ),
            TextField(
              controller: _desc,
              decoration: const InputDecoration(labelText: 'Notes / Bill Ref'),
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
                  await widget.service.saveExpense(
                    categoryName: _cat.text,
                    expenseUid: widget.expenseUid,
                    amountPaise: ModuleFoundation.parsePaise(_amt.text),
                    description: _desc.text,
                    method: _method,
                  );
                  if (context.mounted) Navigator.pop(context, true);
                } catch (e) {
                  if (mounted) {
                    setState(() {
                      _error = '$e';
                      _saving = false;
                    });
                  }
                }
              },
        child: const Text('Save Draft'),
      ),
    ],
  );
}

class _BudgetDialog extends StatefulWidget {
  const _BudgetDialog({required this.service});
  final ExpensesService service;
  @override
  State<_BudgetDialog> createState() => _BudgetDialogState();
}

class _BudgetDialogState extends State<_BudgetDialog> {
  final _cat = TextEditingController();
  final _limit = TextEditingController(text: '10000');
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _cat.dispose();
    _limit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Set Monthly Budget'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SmartSuggestionField(
          controller: _cat,
          kind: 'expense',
          labelText: 'Category *',
          autofocus: true,
        ),
        TextField(
          controller: _limit,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Monthly Limit ₹ *'),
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
                  await widget.service.saveBudget(
                    categoryName: _cat.text,
                    limitPaise: ModuleFoundation.parsePaise(_limit.text),
                  );
                  if (context.mounted) Navigator.pop(context, true);
                } catch (e) {
                  if (mounted) {
                    setState(() {
                      _error = '$e';
                      _saving = false;
                    });
                  }
                }
              },
        child: const Text('Save'),
      ),
    ],
  );
}
