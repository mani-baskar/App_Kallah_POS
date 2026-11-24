import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/common/app_data_provider.dart';
import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/image_process/image_process_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';
import '../../ui_kit/ui_kit.dart';
import 'employees_service.dart';

class EmployeesPage extends StatefulWidget {
  const EmployeesPage({super.key, required this.database, this.controller});
  final AppDatabase database;
  final ControllingEngine? controller;

  @override
  State<EmployeesPage> createState() => _EmployeesPageState();
}

class _EmployeesPageState extends State<EmployeesPage> {
  late final EmployeesService _service = EmployeesService(
    widget.database,
    controller: widget.controller,
  );
  late Future<EmployeesSnapshot> _snapshot = _service.load();
  EmployeesSnapshot? _lastData;
  String _selectedId = 'overview';
  StreamSubscription<void>? _sub;

  static const _tabs = <UiItem<void>>[
    UiItem(id: 'overview', title: 'Overview', icon: Icons.dashboard_outlined),
    UiItem(id: 'directory', title: 'Staff', icon: Icons.badge_outlined),
    UiItem(id: 'attendance', title: 'Attendance', icon: Icons.fingerprint_outlined),
    UiItem(id: 'leave', title: 'Leave', icon: Icons.event_busy_outlined),
    UiItem(id: 'payroll', title: 'Payroll', icon: Icons.payments_outlined),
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
        if (p.can(EmployeesFunctionKeys.overviewOpen)) _tabs[0],
        if (p.can(EmployeesFunctionKeys.directoryList)) _tabs[1],
        if (p.can(EmployeesFunctionKeys.attendanceList)) _tabs[2],
        if (p.can(EmployeesFunctionKeys.leaveList)) _tabs[3],
        if (p.can(EmployeesFunctionKeys.payrollList)) _tabs[4],
      ];

  Future<void> _punch(String staffUid, String kind) async {
    await _service.recordPunch(staffUid: staffUid, punchKind: kind);
    _refresh();
  }

  Future<void> _openSalaryDialog(List<Map<String, Object?>> users) async {
    if (users.isEmpty) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _SalaryDialog(users: users, service: _service),
    );
    if (saved == true && mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<EmployeesSnapshot>(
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
          if (visible.isEmpty) return const Center(child: Text('No Employees submodules enabled.'));
          final activeId = visible.any((t) => t.id == _selectedId) ? _selectedId : visible.first.id;
          return LayoutBuilder(
            builder: (context, c) => UiSubModuleNavigation<void>(
              key: const ValueKey('employees-submodules'),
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

  Widget _buildTab(EmployeesSnapshot data, String id) {
    final p = data.policy;
    switch (id) {
      case 'overview':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Text('Employees Overview', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                ModuleKpiCard(
                  title: 'Staff Roster',
                  value: '${data.users.length}',
                  subtitle: p.branchName,
                  icon: Icons.badge_outlined,
                  onTap: () => setState(() => _selectedId = 'directory'),
                ),
                ModuleKpiCard(
                  title: 'Punches',
                  value: '${data.punches.length}',
                  subtitle: 'Check-in / Check-out',
                  icon: Icons.fingerprint_outlined,
                  onTap: () => setState(() => _selectedId = 'attendance'),
                ),
                ModuleKpiCard(
                  title: 'Payroll Lines',
                  value: '${data.payLines.length}',
                  subtitle: 'Salary & Incentives',
                  icon: Icons.payments_outlined,
                  onTap: () => setState(() => _selectedId = 'payroll'),
                ),
              ],
            ),
          ],
        );
      case 'directory':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Text('Staff Directory (${data.users.length})', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final u in data.users)
              Card(
                child: ListTile(
                  leading: EntityImageAvatar(
                    entityKind: 'employee',
                    label: '${u['full_name'] ?? u['username'] ?? ''}',
                  ),
                  title: Text('${u['full_name'] ?? u['username']}'),
                  subtitle: Text('${u['role_code'] ?? ''} · ${u['username'] ?? ''}'),
                  trailing: p.can(EmployeesFunctionKeys.attendancePunch)
                      ? Wrap(
                          spacing: 6,
                          children: [
                            OutlinedButton(
                              onPressed: () => _punch('${u['user_id']}', 'IN'),
                              child: const Text('In'),
                            ),
                            OutlinedButton(
                              onPressed: () => _punch('${u['user_id']}', 'OUT'),
                              child: const Text('Out'),
                            ),
                          ],
                        )
                      : null,
                ),
              ),
          ],
        );
      case 'attendance':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Text('Attendance Punches (${data.punches.length})', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (data.punches.isEmpty)
              const ListTile(title: Text('No attendance punches recorded yet.'))
            else
              for (final punch in data.punches)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.fingerprint_outlined),
                    title: Text('Staff #${punch['staff_uid']} · ${punch['punch_kind']}'),
                    subtitle: Text(ModuleFoundation.formatDate(ModuleFoundation.number(punch['punched_ms']))),
                  ),
                ),
          ],
        );
      case 'leave':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Text('Leave Requests (${data.leaves.length})', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (data.leaves.isEmpty)
              const ListTile(title: Text('No leave entries yet.'))
            else
              for (final l in data.leaves)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.event_busy_outlined),
                    title: Text('Staff #${l['staff_uid']} · ${l['leave_kind']} (${l['state']})'),
                    subtitle: Text('${l['reason'] ?? ''}'),
                  ),
                ),
          ],
        );
      case 'payroll':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Row(
              children: [
                Expanded(child: Text('Salary & Incentives (${data.payLines.length})', style: Theme.of(context).textTheme.titleMedium)),
                if (p.can(EmployeesFunctionKeys.payrollPost))
                  FilledButton.tonalIcon(
                    onPressed: () => _openSalaryDialog(data.users),
                    icon: const Icon(Icons.add),
                    label: const Text('Post Pay'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (data.payLines.isEmpty)
              const ListTile(title: Text('No payroll lines posted yet.'))
            else
              for (final pl in data.payLines)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.payments_outlined),
                    title: Text('Staff #${pl['staff_uid']} · ${pl['line_kind']} (${pl['period_key']})'),
                    trailing: Text(ModuleFoundation.rupees(ModuleFoundation.number(pl['amount_paise']))),
                  ),
                ),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

class _SalaryDialog extends StatefulWidget {
  const _SalaryDialog({required this.users, required this.service});
  final List<Map<String, Object?>> users;
  final EmployeesService service;
  @override
  State<_SalaryDialog> createState() => _SalaryDialogState();
}

class _SalaryDialogState extends State<_SalaryDialog> {
  late String _staffUid = '${widget.users.first['user_id']}';
  String _kind = 'SALARY';
  final _amt = TextEditingController(text: '15000');
  bool _saving = false;
  String? _error;

  @override
  void dispose() { _amt.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Post Salary / Incentive'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _staffUid,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Staff *'),
              items: [for (final u in widget.users) DropdownMenuItem(value: '${u['user_id']}', child: Text('${u['full_name'] ?? u['username']}'))],
              onChanged: (v) { if (v != null) setState(() => _staffUid = v); },
            ),
            DropdownButtonFormField<String>(
              initialValue: _kind,
              decoration: const InputDecoration(labelText: 'Type'),
              items: const [
                DropdownMenuItem(value: 'SALARY', child: Text('Salary')),
                DropdownMenuItem(value: 'INCENTIVE', child: Text('Incentive / Bonus')),
                DropdownMenuItem(value: 'ADVANCE', child: Text('Advance')),
              ],
              onChanged: (v) { if (v != null) setState(() => _kind = v); },
            ),
            TextField(controller: _amt, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Amount ₹ *')),
            if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ),
        actions: [
          TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: _saving ? null : () async {
              setState(() { _saving = true; _error = null; });
              try {
                await widget.service.postSalaryLine(
                  staffUid: _staffUid,
                  amountPaise: ModuleFoundation.parsePaise(_amt.text),
                  payKind: _kind,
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
