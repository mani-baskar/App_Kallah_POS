import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/common/app_data_provider.dart';
import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/image_process/image_process_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';
import '../../ui_kit/ui_kit.dart';
import 'branches_service.dart';

class BranchesPage extends StatefulWidget {
  const BranchesPage({super.key, required this.database, this.controller});
  final AppDatabase database;
  final ControllingEngine? controller;

  @override
  State<BranchesPage> createState() => _BranchesPageState();
}

class _BranchesPageState extends State<BranchesPage> {
  late final BranchesService _service = BranchesService(
    widget.database,
    controller: widget.controller,
  );
  late Future<BranchesSnapshot> _snapshot = _service.load();
  String _selectedId = 'overview';
  StreamSubscription<void>? _sub;

  static const _tabs = <UiItem<void>>[
    UiItem(id: 'overview', title: 'Overview', icon: Icons.dashboard_outlined),
    UiItem(id: 'branches', title: 'Current Branch', icon: Icons.store_outlined),
    UiItem(
      id: 'transfers',
      title: 'Transfers',
      icon: Icons.local_shipping_outlined,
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
    if (p.can(BranchesFunctionKeys.currentBranchIdentity)) _tabs[0],
    if (p.canAny([
      BranchesFunctionKeys.profileView,
      BranchesFunctionKeys.contactSummary,
    ]))
      _tabs[1],
    if (p.canAny([
      BranchesFunctionKeys.statusTimeline,
      BranchesFunctionKeys.inboundInbox,
      BranchesFunctionKeys.receiptDiscrepancy,
    ]))
      _tabs[2],
  ];
  @override
  Widget build(BuildContext context) => FutureBuilder<BranchesSnapshot>(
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
        return const Center(child: Text('No Branches submodules enabled.'));
      final activeId = visible.any((t) => t.id == _selectedId)
          ? _selectedId
          : visible.first.id;
      return LayoutBuilder(
        builder: (context, c) => UiSubModuleNavigation<void>(
          key: const ValueKey('branches-submodules'),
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

  Widget _buildTab(BranchesSnapshot data, String id) {
    final p = data.policy;
    switch (id) {
      case 'overview':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Text(
              'Branches Overview',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                ModuleKpiCard(
                  title: 'Active Branch',
                  value: p.branchName,
                  subtitle: 'Active: ${p.branchName}',
                  icon: Icons.storefront_outlined,
                  onTap: () => setState(() => _selectedId = 'branches'),
                ),
                if (p.can(BranchesFunctionKeys.currentRoster))
                  ModuleKpiCard(
                    title: 'Staff Allocated',
                    value: '${data.staffCount}',
                    subtitle: p.planName,
                    icon: Icons.badge_outlined,
                  ),
                if (p.can(BranchesFunctionKeys.statusTimeline))
                  ModuleKpiCard(
                    title: 'Stock Transfers',
                    value: '${data.transfers.length}',
                    subtitle: 'Inter-branch',
                    icon: Icons.local_shipping_outlined,
                    onTap: () => setState(() => _selectedId = 'transfers'),
                  ),
              ],
            ),
          ],
        );
      case 'branches':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Text(
              'Current Branch (${data.branches.length})',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            for (final b in data.branches)
              Card(
                child: ListTile(
                  leading: EntityImageAvatar(
                    entityKind: 'branch',
                    label: '${b['name'] ?? ''}',
                  ),
                  title: Text('${b['name']} (${b['branch_code']})'),
                  subtitle: Text(
                    ModuleFoundation.number(b['is_active'] ?? 1) == 1
                        ? 'Active'
                        : 'Inactive',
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
                Expanded(
                  child: Text(
                    'Branch Transfers (${data.transfers.length})',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (data.transfers.isEmpty)
              const ListTile(
                title: Text('No inter-branch stock transfers yet.'),
              )
            else
              for (final t in data.transfers)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.local_shipping_outlined),
                    title: Text(
                      '${t['document_no']} → ${t['counterparty_ref']} (${t['state']})',
                    ),
                    subtitle: Text('${t['note'] ?? ''}'),
                  ),
                ),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }
}
