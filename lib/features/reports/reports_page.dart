import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/common/app_data_provider.dart';
import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';
import '../../ui_kit/ui_kit.dart';
import 'reports_service.dart';
import '../../core/common/print/print_engine.dart';
import '../../core/common/document_share/document_share_engine.dart';

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key, required this.database, this.controller});
  final AppDatabase database;
  final ControllingEngine? controller;

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  late final ReportsService _service = ReportsService(
    widget.database,
    controller: widget.controller,
  );
  late Future<ReportsSnapshot> _snapshot = _service.load();
  ReportsSnapshot? _lastData;
  String _selectedId = 'overview';
  StreamSubscription<void>? _sub;

  static const _tabs = <UiItem<void>>[
    UiItem(id: 'overview', title: 'Overview', icon: Icons.dashboard_outlined),
    UiItem(
      id: 'sales',
      title: 'Sales & Profit',
      icon: Icons.trending_up_outlined,
    ),
    UiItem(
      id: 'inventory',
      title: 'Stock & Purchase',
      icon: Icons.inventory_2_outlined,
    ),
    UiItem(
      id: 'financial',
      title: 'Financial & Tax',
      icon: Icons.account_balance_outlined,
    ),
    UiItem(id: 'studio', title: 'Report Studio', icon: Icons.tune_outlined),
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
    if (p.can(ReportsFunctionKeys.overviewOpen)) _tabs[0],
    if (p.can(ReportsFunctionKeys.salesProfit)) _tabs[1],
    if (p.can(ReportsFunctionKeys.inventoryPurchase)) _tabs[2],
    if (p.can(ReportsFunctionKeys.financialTax)) _tabs[3],
    if (p.can(ReportsFunctionKeys.studioManage)) _tabs[4],
  ];

  Future<void> _exportCsv(ReportsSnapshot data) async {
    try {
      final path = await _service.exportSummaryCsv(data);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('CSV saved: $path')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Export failed: $e')));
    }
  }

  Future<void> _pdf({required bool share}) async {
    Future<void> authorize() async {
      final policy = await _service.foundation.loadPolicy();
      if (!policy.can(ReportsFunctionKeys.studioExport)) {
        throw StateError('Report export access denied');
      }
    }

    try {
      await authorize();
      final data = await _service.load();
      final rows = <List<String>>[
        if (data.policy.can(ReportsFunctionKeys.salesProfit))
          [
            'Posted sales',
            ModuleFoundation.rupees(data.salesTotalPaise)
                .replaceAll('₹', 'INR '),
          ],
        if (data.policy.can(ReportsFunctionKeys.inventoryPurchase))
          [
            'Estimated stock value',
            ModuleFoundation.rupees(data.stockValuePaise)
                .replaceAll('₹', 'INR '),
          ],
        if (data.policy.can(ReportsFunctionKeys.financialTax))
          [
            'Posted expenses',
            ModuleFoundation.rupees(data.expenseTotalPaise)
                .replaceAll('₹', 'INR '),
          ],
      ];
      final bytes = await PrintEngine.tablePdf(
        title: '${data.policy.branchName} summary',
        headers: ['Metric', 'Value'],
        rows: rows,
        details: ['Available local records · reviewed export'],
      );
      if (share) {
        await DocumentShareEngine.share(
          bytes: bytes,
          name: 'KALLAH_Branch_Report',
          mimeType: 'application/pdf',
          destination: ShareDestination.system,
          authorize: authorize,
        );
      } else {
        if (!mounted) return;
        await PrintEngine.preview(
          context: context,
          bytes: bytes,
          name: 'Branch report',
          authorize: authorize,
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<ReportsSnapshot>(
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
      if (visible.isEmpty) {
        return const Center(child: Text('No Reports submodules enabled.'));
      }
      final activeId = visible.any((t) => t.id == _selectedId)
          ? _selectedId
          : visible.first.id;
      return LayoutBuilder(
        builder: (context, c) => UiSubModuleNavigation<void>(
          key: const ValueKey('reports-submodules'),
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

  Widget _buildTab(ReportsSnapshot data, String id) {
    final p = data.policy;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${p.branchName} · Business Reports',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            if (p.can(ReportsFunctionKeys.studioExport)) ...[
              IconButton(
                tooltip: 'PDF preview and print',
                icon: const Icon(Icons.print_outlined),
                onPressed: () => _pdf(share: false),
              ),
              IconButton(
                tooltip: 'Share PDF',
                icon: const Icon(Icons.share_outlined),
                onPressed: () => _pdf(share: true),
              ),
            ],
            if (p.can(ReportsFunctionKeys.studioExport))
              FilledButton.tonalIcon(
                onPressed: () => _exportCsv(data),
                icon: const Icon(Icons.download_outlined),
                label: const Text('Export CSV'),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            if (p.can(ReportsFunctionKeys.salesProfit))
              ModuleKpiCard(
                title: 'Sales Revenue',
                value: ModuleFoundation.rupees(data.salesTotalPaise),
                subtitle: '${data.salesCount} posted bills',
                icon: Icons.trending_up_outlined,
              ),
            if (p.can(ReportsFunctionKeys.inventoryPurchase))
              ModuleKpiCard(
                title: 'Purchase Spend',
                value: ModuleFoundation.rupees(data.purchaseTotalPaise),
                subtitle: 'Received GRNs',
                icon: Icons.shopping_bag_outlined,
              ),
            if (p.can(ReportsFunctionKeys.financialTax))
              ModuleKpiCard(
                title: 'Expenses',
                value: ModuleFoundation.rupees(data.expenseTotalPaise),
                subtitle: 'Posted vouchers',
                icon: Icons.receipt_long_outlined,
              ),
            if (p.can(ReportsFunctionKeys.salesProfit) &&
                p.can(ReportsFunctionKeys.inventoryPurchase) &&
                p.can(ReportsFunctionKeys.financialTax))
              ModuleKpiCard(
                title: 'Sales less spend',
                value: ModuleFoundation.rupees(data.netProfitPaise),
                subtitle: 'Sales less purchases and expenses',
                icon: Icons.account_balance_outlined,
              ),
            if (p.can(ReportsFunctionKeys.salesProfit))
              ModuleKpiCard(
                title: 'Tax Collected',
                value: ModuleFoundation.rupees(data.taxTotalPaise),
                subtitle: 'GST / Sales Tax',
                icon: Icons.percent_outlined,
              ),
            if (p.can(ReportsFunctionKeys.inventoryPurchase))
              ModuleKpiCard(
                title: 'Stock Valuation',
                value: ModuleFoundation.rupees(data.stockValuePaise),
                subtitle: 'Branch on-hand value',
                icon: Icons.inventory_2_outlined,
              ),
          ],
        ),
        if (id == 'studio') ...[
          const SizedBox(height: 16),
          Text(
            'Saved Report Views (${data.savedReports.length})',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          for (final r in data.savedReports)
            Card(
              child: ListTile(
                leading: const Icon(Icons.tune_outlined),
                title: Text('${r['title']}'),
                subtitle: Text('${r['report_kind']} · ${r['state']}'),
              ),
            ),
        ],
      ],
    );
  }
}
