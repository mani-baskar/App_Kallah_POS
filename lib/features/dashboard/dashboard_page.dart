import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/common/app_data_provider.dart';
import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';
import '../../ui_kit/ui_kit.dart';
import '../cash/cash_service.dart';
import '../credit_dues/credit_dues_service.dart';
import '../customers/customers_service.dart';
import '../expenses/expenses_service.dart';
import '../inventory/inventory_service.dart';
import '../orders/orders_service.dart';
import '../sales/sales_service.dart';
import 'dashboard_quick_access_page.dart';

/// Quick Access is the default landing tab. Only KPI & Trends is protected by
/// the existing device-authentication privacy guard.
class DashboardPage extends StatefulWidget {
  const DashboardPage({
    super.key,
    this.database,
    this.controller,
    this.privacyUnlocked = false,
    this.privacyAuthenticating = false,
    this.onPrivacyRequest,
    this.onPrivacyLock,
    this.onQuickAction,
  }) : _testingPreview = false;

  @visibleForTesting
  const DashboardPage.testing({
    super.key,
    this.privacyUnlocked = true,
    this.privacyAuthenticating = false,
    this.onPrivacyRequest,
    this.onPrivacyLock,
    this.onQuickAction,
  })  : database = null,
        controller = null,
        _testingPreview = true;

  final AppDatabase? database;
  final ControllingEngine? controller;
  final bool privacyUnlocked;
  final bool privacyAuthenticating;
  final Future<bool> Function()? onPrivacyRequest;
  final VoidCallback? onPrivacyLock;
  final void Function(String moduleId, String actionId)? onQuickAction;
  final bool _testingPreview;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  Map<String, dynamic>? _config;
  String? _period;
  String? _error;
  String _selectedId = 'quick_access';
  bool _loading = true;
  bool _dashboardPolicyAllowsKpi = false;
  bool _canSelectPeriod = false;
  bool _canRefresh = false;
  bool _canKpiDrilldown = false;
  bool _canChartDrilldown = false;
  String _branchName = '';
  StreamSubscription<void>? _catalogSubscription;

  @override
  void initState() {
    super.initState();
    if (widget._testingPreview) {
      _selectedId = 'kpi_trends';
      _dashboardPolicyAllowsKpi = true;
      _canSelectPeriod = true;
      _canRefresh = true;
      _canKpiDrilldown = true;
      _canChartDrilldown = true;
    }
    _catalogSubscription =
        AppDataProvider.shared.catalogChanges.listen((_) => _loadData());
    _loadData();
  }

  @override
  void dispose() {
    _catalogSubscription?.cancel();
    super.dispose();
  }

  Future<T?> _safeLoad<T>(Future<T> Function() load) async {
    try {
      return await load();
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadData() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      late final Map<String, dynamic> config;
      if (widget._testingPreview) {
        final decoded = await AppDataProvider.shared.read('dashboard');
        if (decoded is! Map<String, dynamic> ||
            decoded['dashboard'] is! Map<String, dynamic>) {
          throw const FormatException('Dashboard preview payload is missing.');
        }
        config = decoded['dashboard'] as Map<String, dynamic>;
        final periods = config['periods'];
        if (periods is! Map<String, dynamic> || periods.isEmpty) {
          throw const FormatException('Dashboard preview periods are missing.');
        }
        _dashboardPolicyAllowsKpi = true;
      } else {
        final database = widget.database;
        if (database == null) {
          throw StateError('An activated local database is required.');
        }
        final policy = await ModuleFoundation(
          database,
          moduleCode: 'dashboard',
          controller: widget.controller,
        ).loadPolicy();
        if (policy.deviceLocked ||
            !policy.moduleEnabled ||
            policy.accessError != null ||
            policy.branchId <= 0 ||
            policy.branchUid != database.branchUid) {
          throw StateError(
            policy.accessError ?? 'The active branch session is unavailable.',
          );
        }
        _dashboardPolicyAllowsKpi =
            policy.can('dashboard.overview.open');
        _canSelectPeriod = policy.can('dashboard.overview.select_period');
        _canRefresh = policy.can('dashboard.overview.refresh');
        _canKpiDrilldown = policy.can('dashboard.overview.kpi_drilldown');
        _canChartDrilldown = policy.can('dashboard.overview.chart_drilldown');
        _branchName = policy.branchName;
        if (!_dashboardPolicyAllowsKpi) {
          config = <String, dynamic>{
            'defaultPeriod': 'today',
            'periods': <String, dynamic>{},
          };
        } else {
          config = await _loadLiveDashboard(database);
        }
      }

      final periods = config['periods'];
      final requested = _period ?? config['defaultPeriod'];
      final selected = periods is Map<String, dynamic> &&
              periods.isNotEmpty &&
              requested is String &&
              periods.containsKey(requested)
          ? requested
          : periods is Map<String, dynamic> && periods.isNotEmpty
              ? periods.keys.first
              : null;

      if (!mounted) return;
      setState(() {
        _config = config;
        _period = selected;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  Future<Map<String, dynamic>> _loadLiveDashboard(
    AppDatabase database,
  ) async {
    // Each domain service remains the owner of its calculations and
    // authorization. Dashboard only composes their branch-scoped snapshots.
    final snapshots = await Future.wait<Object?>([
      _safeLoad(() => SalesService(
            database,
            controller: widget.controller,
          ).load()),
      _safeLoad(() => InventoryService(
            database,
            controller: widget.controller,
          ).load()),
      _safeLoad(() => CashService(
            database,
            controller: widget.controller,
          ).load()),
      _safeLoad(() => CreditDuesService(
            database,
            controller: widget.controller,
          ).load()),
      _safeLoad(() => OrdersService(
            database,
            controller: widget.controller,
          ).load()),
      _safeLoad(() => ExpensesService(
            database,
            controller: widget.controller,
          ).load()),
      _safeLoad(() => CustomersService(
            database,
            controller: widget.controller,
          ).load()),
    ]);

    final sales = snapshots[0] as SalesSnapshot?;
    final inventory = snapshots[1] as InventorySnapshot?;
    final cash = snapshots[2] as CashSnapshot?;
    final credit = snapshots[3] as CreditDuesSnapshot?;
    final orders = snapshots[4] as OrdersSnapshot?;
    final expenses = snapshots[5] as ExpensesSnapshot?;
    final customers = snapshots[6] as CustomersSnapshot?;

    final salesReadable = sales != null &&
        sales.policy.can(SalesFunctionKeys.overviewOpen);
    final salesCapped = salesReadable && sales!.bills.length >= 500;
    final inventoryReadable = inventory != null &&
        inventory.policy.moduleEnabled &&
        !inventory.policy.deviceLocked &&
        inventory.policy.accessError == null;
    final cashReadable = cash != null &&
        cash.policy.can(CashFunctionKeys.overviewOpen);
    final creditReadable = credit != null &&
        credit.policy.moduleEnabled &&
        !credit.policy.deviceLocked &&
        credit.policy.accessError == null;
    final ordersReadable = orders != null &&
        orders.policy.can(OrdersFunctionKeys.overviewOpen);
    final expensesReadable = expenses != null &&
        expenses.policy.can(ExpensesFunctionKeys.overviewOpen);
    final customersReadable = customers != null &&
        customers.policy.moduleEnabled &&
        !customers.policy.deviceLocked &&
        customers.policy.accessError == null;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final periods = <String, dynamic>{
      'today': _buildPeriod(
        'Today',
        1,
        today,
        sales,
        salesReadable && !salesCapped,
        inventory,
        inventoryReadable,
        cash,
        cashReadable,
        credit,
        creditReadable,
        orders,
        ordersReadable,
        expenses,
        expensesReadable,
        customers,
        customersReadable,
        salesCapped,
      ),
      'last7': _buildPeriod(
        'Last 7 Days',
        7,
        today,
        sales,
        salesReadable && !salesCapped,
        inventory,
        inventoryReadable,
        cash,
        cashReadable,
        credit,
        creditReadable,
        orders,
        ordersReadable,
        expenses,
        expensesReadable,
        customers,
        customersReadable,
        salesCapped,
      ),
      'last30': _buildPeriod(
        'Last 30 Days',
        30,
        today,
        sales,
        salesReadable && !salesCapped,
        inventory,
        inventoryReadable,
        cash,
        cashReadable,
        credit,
        creditReadable,
        orders,
        ordersReadable,
        expenses,
        expensesReadable,
        customers,
        customersReadable,
        salesCapped,
      ),
    };
    return <String, dynamic>{
      'defaultPeriod': 'today',
      'periods': periods,
    };
  }

  Map<String, dynamic> _buildPeriod(
    String label,
    int days,
    DateTime today,
    SalesSnapshot? sales,
    bool salesReadable,
    InventorySnapshot? inventory,
    bool inventoryReadable,
    CashSnapshot? cash,
    bool cashReadable,
    CreditDuesSnapshot? credit,
    bool creditReadable,
    OrdersSnapshot? orders,
    bool ordersReadable,
    ExpensesSnapshot? expenses,
    bool expensesReadable,
    CustomersSnapshot? customers,
    bool customersReadable,
    bool salesCapped,
  ) {
    final start = today.subtract(Duration(days: days - 1));
    final chartDays = days == 1 ? 7 : days;
    final chartStart = today.subtract(Duration(days: chartDays - 1));
    var salesTotal = 0;
    var salesCount = 0;
    final dailyTotals = <String, int>{};
    if (salesReadable && sales != null) {
      for (var i = 0; i < chartDays; i++) {
        final date = chartStart.add(Duration(days: i));
        dailyTotals[_dateKey(date)] = 0;
      }
      for (final bill in sales.posted) {
        final postedAt = SalesService.integer(bill['posted_at_ms']);
        if (postedAt <= 0) continue;
        final localDate = DateTime.fromMillisecondsSinceEpoch(postedAt).toLocal();
        final date = DateTime(localDate.year, localDate.month, localDate.day);
        final key = _dateKey(date);
        final amount = SalesService.integer(bill['total_paise']);
        if (!date.isBefore(start) && !date.isAfter(today)) {
          salesTotal += amount;
          salesCount++;
        }
        if (dailyTotals.containsKey(key)) {
          dailyTotals[key] = (dailyTotals[key] ?? 0) + amount;
        }
      }
    }

    final cards = <Map<String, dynamic>>[];
    if (salesReadable && !salesCapped) {
      cards.add({
        'title': 'Overall Sales',
        'moduleId': 'sales',
        'value': ModuleFoundation.rupees(salesTotal),
        'description': 'Posted sales · ' + label.toLowerCase(),
        'icon': 'show_chart',
        'highlight': true,
      });
      cards.add({
        'title': 'Sales Bills',
        'moduleId': 'sales',
        'value': salesCount.toString(),
        'description': 'Posted bills · selected period',
        'icon': 'receipt',
      });
    }
    if (inventoryReadable && inventory != null) {
      if (inventory.policy.can(InventoryFunctionKeys.overviewProductCount)) {
        cards.add({
          'title': 'Products',
          'moduleId': 'inventory',
          'value': inventory.activeProducts.length.toString(),
          'description': 'Active branch products',
          'icon': 'shopping_bag',
        });
      }
      if (inventory.policy.can(InventoryFunctionKeys.overviewLowStockCount)) {
        cards.add({
          'title': 'Low Stock',
          'moduleId': 'inventory',
          'value': inventory.lowStock.length.toString(),
          'description': 'Products at or below reorder level',
          'icon': 'warning',
        });
      }
    }
    if (cashReadable && cash != null &&
        cash.policy.can(CashFunctionKeys.expectedBalance)) {
      cards.add({
        'title': 'Cash drawer',
        'moduleId': 'cash',
        'value': cash.openSession == null
            ? 'Closed'
            : ModuleFoundation.rupees(cash.drawerBalancePaise),
        'description': cash.openSession == null
            ? 'No active cash register'
            : 'Current branch register balance',
        'icon': 'wallet',
      });
    }
    if (creditReadable && credit != null) {
      if (credit.policy.can(CreditDuesFunctionKeys.totalReceivables)) {
        cards.add({
          'title': 'Customer Dues',
          'moduleId': 'credit_dues',
          'value': ModuleFoundation.rupees(credit.totalReceivablePaise),
          'description': 'Open customer receivables',
          'icon': 'payments',
        });
      }
      if (credit.policy.can(CreditDuesFunctionKeys.totalPayables)) {
        cards.add({
          'title': 'Supplier Dues',
          'moduleId': 'credit_dues',
          'value': ModuleFoundation.rupees(credit.totalPayablePaise),
          'description': 'Open supplier payables',
          'icon': 'list',
        });
      }
    }
    if (ordersReadable && orders != null && orders.orders.length < 500) {
      cards.add({
        'title': 'Active Orders',
        'moduleId': 'orders',
        'value': orders.open.length.toString(),
        'description': 'Open orders · current branch',
        'icon': 'receipt',
      });
    }
    if (expensesReadable && expenses != null &&
        expenses.policy.can(ExpensesFunctionKeys.dailyMonthlyTotals) &&
        expenses.expenses.length < 200) {
      cards.add({
        'title': 'Expenses Today',
        'moduleId': 'expenses',
        'value': ModuleFoundation.rupees(expenses.todayPaise),
        'description': 'Posted operating expenses',
        'icon': 'payments',
      });
    }
    if (customersReadable && customers != null &&
        customers.policy.can(CustomersFunctionKeys.customerCount)) {
      cards.add({
        'title': 'Customers',
        'moduleId': 'customers',
        'value': customers.customerCount.toString(),
        'description': 'Current branch customer directory',
        'icon': 'list',
      });
    }

    final trend = salesReadable && !salesCapped && sales != null
        ? _buildSalesTrend(dailyTotals, chartStart, chartDays)
        : null;
    final summaryTitles = const ['Sales Bills', 'Customer Dues', 'Cash drawer'];
    final summaries = <Map<String, dynamic>>[
      for (final title in summaryTitles)
        ...cards.where((item) => item['title'] == title).take(1),
    ];
    return <String, dynamic>{
      'label': label,
      'caption': _branchName.isEmpty
          ? 'Current authorized branch · local SQLite'
          : _branchName + ' · Current authorized branch · local SQLite',
      'kpis': cards,
      'salesTrend': trend,
      'summaries': summaries,
      'note': salesCapped
          ? 'Sales data reached the existing 500-invoice snapshot limit. Full-period sales totals and trend are withheld to avoid under-reporting.'
          : '',
    };
  }

  Map<String, dynamic> _buildSalesTrend(
    Map<String, int> dailyTotals,
    DateTime start,
    int days,
  ) {
    final points = <Map<String, dynamic>>[];
    for (var i = 0; i < days; i++) {
      final date = start.add(Duration(days: i));
      final total = dailyTotals[_dateKey(date)] ?? 0;
      final label = date.day.toString().padLeft(2, '0') +
          '/' + date.month.toString().padLeft(2, '0');
      points.add({
        'label': label,
        'value': total / 100.0,
        'display': ModuleFoundation.rupees(total),
      });
    }
    return <String, dynamic>{
      'title': 'Sales Trend · Last ' + days.toString() + ' Days',
      'points': points,
    };
  }

  String _dateKey(DateTime date) =>
      date.year.toString() + '-' +
      date.month.toString().padLeft(2, '0') + '-' +
      date.day.toString().padLeft(2, '0');

  Future<void> _selectSubmodule(String id) async {
    if (id == 'kpi_trends' && !widget.privacyUnlocked) {
      final unlocked = await widget.onPrivacyRequest?.call() ?? false;
      if (!unlocked) {
        if (mounted && !widget._testingPreview) {
          setState(() => _selectedId = 'quick_access');
        }
        return;
      }
    }
    if (id == 'quick_access' &&
        widget.privacyUnlocked) {
      widget.onPrivacyLock?.call();
    }
    if (mounted) setState(() => _selectedId = id);
  }

  Widget _lockedKpiPage(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.fingerprint_rounded,
              size: 58,
              color: scheme.primary,
            ),
            const SizedBox(height: 14),
            Text(
              'KPI & Trends is protected',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            Text(
              'Use your fingerprint or device PIN to view this branch’s financial and operational figures.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: widget.privacyAuthenticating
                  ? null
                  : () => _selectSubmodule('kpi_trends'),
              icon: widget.privacyAuthenticating
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.lock_open_rounded),
              label: Text(
                widget.privacyAuthenticating
                    ? 'Authenticating'
                    : 'Unlock KPI & Trends',
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openKpiOwner(Map<String, dynamic> item) {
    final moduleId = item['moduleId']?.toString();
    if (moduleId == null || moduleId.isEmpty) return;
    if (_canKpiDrilldown) {
      widget.onQuickAction?.call(moduleId, 'dashboard.kpi.' + moduleId);
    }
  }

  Widget _periodPicker(
    BuildContext context,
    Map<String, dynamic> periods,
    String caption,
    bool wide,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final selector = DropdownButtonFormField<String>(
      key: ValueKey('dashboard-period-' + (_period ?? 'today')),
      initialValue: _period,
      isExpanded: true,
      icon: const Icon(Icons.keyboard_arrow_down_rounded),
      decoration: InputDecoration(
        prefixIcon: Icon(Icons.calendar_month_outlined, color: scheme.primary, size: 21),
        filled: true,
        fillColor: scheme.primary.withValues(alpha: 0.055),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 13),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: scheme.primary.withValues(alpha: 0.24)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: scheme.primary),
        ),
      ),
      items: [
        for (final entry in periods.entries)
          DropdownMenuItem<String>(
            value: entry.key,
            child: Text(
              (entry.value as Map<String, dynamic>)['label']?.toString() ??
                  entry.key,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
          ),
      ],
      onChanged: (id) {
        if (id != null) setState(() => _period = id);
      },
    );

    final periodLabel =
        (periods[_period] as Map<String, dynamic>?)?['label']?.toString() ??
            _period ??
            'Period';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (_canSelectPeriod && wide)
              SizedBox(width: 245, child: selector)
            else if (_canSelectPeriod)
              Expanded(child: selector)
            else
              Expanded(
                child: Text(
                  periodLabel,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            if (wide) ...[
              const SizedBox(width: 18),
              Expanded(
                child: Text(
                  caption,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
                ),
              ),
            ],
            const SizedBox(width: 8),
            IconButton.filledTonal(
              key: const ValueKey('dashboard-privacy-toggle'),
              tooltip: 'Lock KPI & Trends',
              onPressed: widget.onPrivacyLock == null
                  ? null
                  : () {
                      widget.onPrivacyLock?.call();
                      setState(() => _selectedId = 'quick_access');
                    },
              icon: const Icon(Icons.lock_outline_rounded),
            ),
            if (_canRefresh)
              IconButton.filledTonal(
                key: const ValueKey('dashboard-refresh'),
                tooltip: 'Refresh dashboard',
                onPressed: _loadData,
                icon: const Icon(Icons.refresh_rounded),
              ),
          ],
        ),
        if (!wide)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              caption,
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
            ),
          ),
      ],
    );
  }

  Widget _buildKpiContent(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Dashboard data error: ' + _error!,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _loadData,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    final periods = _config?['periods'] as Map<String, dynamic>? ?? const {};
    if (periods.isEmpty || _period == null || !periods.containsKey(_period)) {
      return const Center(
        child: Text('KPI & Trends is not enabled for this device role or plan.'),
      );
    }
    final current = periods[_period] as Map<String, dynamic>;
    final cards = (current['kpis'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList(growable: false);
    final highlighted =
        cards.where((item) => item['highlight'] == true).toList();
    final hero = highlighted.isEmpty ? null : highlighted.first;
    final cashCards =
        cards.where((item) => item['title'] == 'Cash drawer').toList();
    final cash = cashCards.isEmpty ? null : cashCards.first;
    final otherCards = cards
        .where((item) => !identical(item, hero) && !identical(item, cash))
        .toList(growable: false);
    final summaries =
        (current['summaries'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList(growable: false);
    final rawTrend = current['salesTrend'];
    final chart = rawTrend is Map<String, dynamic> ? rawTrend : null;
    final caption = current['caption']?.toString() ?? '';

    return LayoutBuilder(
      builder: (context, limits) {
        final wide = limits.maxWidth >= 700;
        final columns = limits.maxWidth >= 1020
            ? 4
            : limits.maxWidth >= 700
                ? 3
                : 2;
        final padding = limits.maxWidth >= 700 ? 22.0 : 12.0;
        final scheme = Theme.of(context).colorScheme;
        final sensitiveContent = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hero != null) ...[
              const SizedBox(height: 16),
              _FeaturedKpiCard(
                data: hero,
                onTap: _canKpiDrilldown ? () => _openKpiOwner(hero) : null,
              ),
            ],
            if (otherCards.isNotEmpty) ...[
              const SizedBox(height: 12),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: otherCards.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  mainAxisExtent: 156,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                ),
                itemBuilder: (context, index) =>
                    _KpiCard(
                      data: otherCards[index],
                      onTap: _canKpiDrilldown
                          ? () => _openKpiOwner(otherCards[index])
                          : null,
                    ),
              ),
            ],
            if (cash != null) ...[
              const SizedBox(height: 10),
              _CashCard(
                data: cash,
                onTap: _canKpiDrilldown ? () => _openKpiOwner(cash) : null,
              ),
            ],
            if (chart != null) ...[
              const SizedBox(height: 18),
              _TrendCard(
                key: ValueKey('dashboard-trend-' + (_period ?? 'today')),
                data: chart,
                onOpen: _canChartDrilldown
                    ? () => widget.onQuickAction?.call(
                          'sales',
                          'dashboard.kpi.sales_trend',
                        )
                    : null,
              ),
            ],
            if (current['note'] is String &&
                (current['note'] as String).isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.tertiary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: scheme.tertiary.withValues(alpha: 0.25),
                  ),
                ),
                child: Text(
                  current['note'] as String,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
            if (summaries.isNotEmpty) ...[
              const SizedBox(height: 14),
              _QuickSummary(items: summaries),
            ],
            if (cards.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'No KPI values are available for the enabled modules and permissions on this branch.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ),
          ],
        );
        final list = ListView(
          key: const ValueKey('dashboard-list'),
          padding: EdgeInsets.fromLTRB(padding, 13, padding, 28),
          children: [
            _periodPicker(context, periods, caption, wide),
            ExcludeSemantics(
              key: const ValueKey('dashboard-sensitive-content'),
              child: sensitiveContent,
            ),
          ],
        );
        return _canRefresh
            ? RefreshIndicator(onRefresh: _loadData, child: list)
            : list;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = <UiItem<void>>[
      const UiItem(
        id: 'quick_access',
        title: 'Quick Access',
        icon: Icons.bolt_outlined,
      ),
      if (_dashboardPolicyAllowsKpi)
        UiItem(
          id: 'kpi_trends',
          title: 'KPI & Trends',
          icon: widget.privacyUnlocked || widget._testingPreview
              ? Icons.insights_outlined
              : Icons.lock_outline_rounded,
        ),
    ];
    final activeId = _dashboardPolicyAllowsKpi &&
            (widget.privacyUnlocked || widget._testingPreview)
        ? _selectedId
        : 'quick_access';

    return LayoutBuilder(
      builder: (context, limits) => UiSubModuleNavigation<void>(
        key: const ValueKey('dashboard-submodules'),
        items: items,
        style: UiSubModuleStyle.iconLabelTabs,
        selectedId: activeId,
        reorderable: false,
        contentHeight: limits.maxHeight.isFinite
            ? (limits.maxHeight - 56).clamp(1.0, 3000.0).toDouble()
            : 480.0,
        onChanged: (tab) => unawaited(_selectSubmodule(tab.id)),
        pageBuilder: (context, tab) {
          if (tab.id == 'quick_access') {
            final database = widget.database;
            if (database == null) {
              return const Center(
                child: Text('Quick Access requires an activated branch.'),
              );
            }
            return DashboardQuickAccessPage(
              key: const ValueKey('dashboard-quick-access'),
              database: database,
              controller: widget.controller,
              onAction: (moduleId, actionId) =>
                  widget.onQuickAction?.call(moduleId, actionId),
            );
          }
          if (!widget.privacyUnlocked) {
            return _lockedKpiPage(context);
          }
          return _buildKpiContent(context);
        },
      ),
    );
  }
}

IconData _icon(String? name) => switch (name) {
  'show_chart' => Icons.storefront_outlined,
  'qr_code' => Icons.qr_code_2_outlined,
  'warning' => Icons.warning_amber_rounded,
  'payments' => Icons.savings_outlined,
  'receipt' => Icons.receipt_long_outlined,
  'list' => Icons.account_balance_wallet_outlined,
  'shopping_bag' => Icons.shopping_cart_outlined,
  'wallet' => Icons.point_of_sale_outlined,
  _ => Icons.dashboard_outlined,
};

// Semantic accent colors come from the selected global ColorScheme.
Color _accent(BuildContext context, String? name) {
  final scheme = Theme.of(context).colorScheme;
  return switch (name) {
    'warning' => scheme.error,
    'payments' => scheme.tertiary,
    'receipt' => scheme.secondary,
    'list' => scheme.error,
    _ => scheme.primary,
  };
}

class _IconTile extends StatelessWidget {
  const _IconTile({required this.name, this.large = false});
  final String? name;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final accent = _accent(context, name);
    final side = large ? 66.0 : 62.0;
    return Container(
      width: side,
      height: side,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(large ? 17 : 12),
      ),
      child: Icon(_icon(name), color: accent, size: large ? 37 : 35),
    );
  }
}

class _FeaturedKpiCard extends StatelessWidget {
  const _FeaturedKpiCard({required this.data, this.onTap});
  final Map<String, dynamic> data;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = scheme.primary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(23),
      child: Container(
      key: ValueKey('dashboard-kpi-${data['title']?.toString() ?? ''}'),
      constraints: const BoxConstraints(minHeight: 147),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(23),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color, Color.lerp(color, scheme.secondary, 0.65)!],
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.17),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -40,
            bottom: -112,
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: 0.12), width: 28),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 19, vertical: 21),
            child: Row(
              children: [
                Container(
                  width: 55,
                  height: 61,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
                  ),
                  child: const Icon(
                    Icons.storefront_rounded,
                    color: Colors.white,
                    size: 36,
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        data['title']?.toString() ?? '',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.92),
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          data['value']?.toString() ?? '',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        data['description']?.toString() ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.86),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ));
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({required this.data, this.onTap});
  final Map<String, dynamic> data;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final name = data['icon']?.toString();
    final accent = _accent(context, name);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(19),
      child: Container(
      key: ValueKey('dashboard-kpi-${data['title']?.toString() ?? ''}'),
      decoration: BoxDecoration(
        color: Color.alphaBlend(accent.withValues(alpha: 0.035), scheme.surface),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: accent.withValues(alpha: 0.16)),
        boxShadow: [
          BoxShadow(
            color: scheme.shadow.withValues(alpha: 0.035),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: full-width title, separate from the icon and amount.
          Text(
            data['title']?.toString() ?? '',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          // Row 2: larger icon on the left, amount on the right.
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _IconTile(name: name),
              const SizedBox(width: 8),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    data['value']?.toString() ?? '',
                    maxLines: 1,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          // Row 3: full-width description at the bottom.
          Text(
            data['description']?.toString() ?? '',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 10,
              height: 1.25,
            ),
          ),
        ],
      ),
    ));
  }
}

class _CashCard extends StatelessWidget {
  const _CashCard({required this.data, this.onTap});
  final Map<String, dynamic> data;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(19),
      child: Container(
      key: ValueKey('dashboard-kpi-${data['title']?.toString() ?? ''}'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.055),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          _IconTile(name: data['icon']?.toString(), large: true),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data['title']?.toString() ?? '',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Text(
                  data['value']?.toString() ?? '',
                  style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
                ),
                Text(
                  data['description']?.toString() ?? '',
                  style: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    ));
  }
}

class _QuickSummary extends StatelessWidget {
  const _QuickSummary({required this.items});
  final List<Map<String, dynamic>> items;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final item in items)
              Container(
                key: ValueKey('dashboard-summary-${item['title']?.toString() ?? ''}'),
                width: (constraints.maxWidth - 16) / 3,
                constraints: const BoxConstraints(minHeight: 116),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 14),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _icon(item['icon']?.toString()),
                      color: _accent(context, item['icon']?.toString()),
                      size: 34,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      item['title']?.toString() ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 10),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        item['value']?.toString() ?? '',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _TrendPoint {
  const _TrendPoint(this.label, this.value, this.display);
  final String label;
  final double value;
  final String display;

  factory _TrendPoint.fromJson(Map<String, dynamic> raw) => _TrendPoint(
    raw['label']?.toString() ?? '',
    (raw['value'] as num?)?.toDouble() ?? 0.0,
    raw['display']?.toString() ?? '',
  );
}

class _TrendCard extends StatefulWidget {
  const _TrendCard({super.key, required this.data, this.onOpen});
  final Map<String, dynamic> data;
  final VoidCallback? onOpen;

  @override
  State<_TrendCard> createState() => _TrendCardState();
}

class _TrendCardState extends State<_TrendCard> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final rawPoints = widget.data['points'];
    final points = rawPoints is List
        ? rawPoints
            .whereType<Map<String, dynamic>>()
            .map(_TrendPoint.fromJson)
            .toList()
        : <_TrendPoint>[];
    final index = points.isEmpty
        ? 0
        : (_selected ?? points.length - 1).clamp(0, points.length - 1);
    final active = points.isEmpty ? null : points[index];
    final scheme = Theme.of(context).colorScheme;

    final labelIndices = points.length <= 7
        ? List<int>.generate(points.length, (i) => i)
        : <int>[
            0,
            (points.length - 1) ~/ 4,
            (points.length - 1) ~/ 2,
            ((points.length - 1) * 3) ~/ 4,
            points.length - 1,
          ];

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: scheme.shadow.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(13, 17, 13, 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.bar_chart_rounded, color: scheme.primary, size: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.data['title']?.toString() ?? '',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
              ),
              if (widget.onOpen != null)
                IconButton(
                  tooltip: 'Open Sales',
                  onPressed: widget.onOpen,
                  icon: const Icon(Icons.open_in_new_rounded),
                ),
            ],
          ),
          if (active == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text('No chart points'),
            )
          else ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        active.display,
                        style: TextStyle(
                          color: scheme.primary,
                          fontSize: 23,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        active.label,
                        style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Previous trend point',
                  icon: const Icon(Icons.chevron_left_rounded),
                  onPressed: index == 0
                      ? null
                      : () => setState(() => _selected = index - 1),
                ),
                IconButton(
                  tooltip: 'Next trend point',
                  icon: const Icon(Icons.chevron_right_rounded),
                  onPressed: index == points.length - 1
                      ? null
                      : () => setState(() => _selected = index + 1),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 185,
              child: LayoutBuilder(
                builder: (context, bounds) {
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (details) {
                      final x = ((details.localPosition.dx - 34) /
                              math.max(1.0, bounds.maxWidth - 46))
                          .clamp(0.0, 1.0);
                      setState(() {
                        _selected = (x * (points.length - 1))
                            .round()
                            .clamp(0, points.length - 1);
                      });
                    },
                    child: CustomPaint(
                      key: const ValueKey('dashboard-trend-plot'),
                      size: Size(bounds.maxWidth, bounds.maxHeight),
                      painter: _LinePainter(
                        values: points.map((point) => point.value).toList(),
                        chosen: index,
                        stroke: scheme.primary,
                        grid: scheme.outlineVariant,
                        axisText: scheme.onSurfaceVariant,
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 5),
            Padding(
              padding: const EdgeInsets.only(left: 34, right: 9),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final i in labelIndices)
                    Flexible(
                      child: Text(
                        points[i].label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 9, color: scheme.onSurfaceVariant),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// Existing CustomPainter is reused: grid, shaded area, datapoints and
// tap/arrow selection are display-only. Totals still come from the provider.
class _LinePainter extends CustomPainter {
  const _LinePainter({
    required this.values,
    required this.chosen,
    required this.stroke,
    required this.grid,
    required this.axisText,
  });

  final List<double> values;
  final int chosen;
  final Color stroke;
  final Color grid;
  final Color axisText;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.width <= 46 || size.height <= 20) return;
    const left = 34.0;
    const right = 12.0;
    const top = 13.0;
    const bottom = 10.0;
    final width = math.max(1.0, size.width - left - right);
    final height = math.max(1.0, size.height - top - bottom);
    final peak = math.max(0.0, values.reduce(math.max));
    final ceiling = peak <= 0 ? 500.0 : math.max(500.0, (peak / 500).ceil() * 500.0);

    for (var row = 0; row <= 4; row++) {
      final y = top + height * row / 4;
      final amount = ceiling * (4 - row) / 4;
      final label = amount >= 1000
          ? '${(amount / 1000).toStringAsFixed(amount % 1000 == 0 ? 0 : 1)}K'
          : amount.toStringAsFixed(0);
      final tp = TextPainter(
        text: TextSpan(text: label, style: TextStyle(fontSize: 9, color: axisText)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, y - tp.height / 2));

      final paint = Paint()
        ..color = grid.withValues(alpha: 0.82)
        ..strokeWidth = 0.8;
      for (var x = left; x < size.width - right; x += 10) {
        canvas.drawLine(
          Offset(x, y),
          Offset(math.min(x + 5, size.width - right), y),
          paint,
        );
      }
    }

    final dots = <Offset>[
      for (var i = 0; i < values.length; i++)
        Offset(
          left + width * (values.length == 1 ? 0.5 : i / (values.length - 1)),
          top + height * (1 - values[i].clamp(0, ceiling) / ceiling),
        ),
    ];
    final path = Path()..moveTo(dots.first.dx, dots.first.dy);
    for (final dot in dots.skip(1)) {
      path.lineTo(dot.dx, dot.dy);
    }
    final area = Path.from(path)
      ..lineTo(dots.last.dx, top + height)
      ..lineTo(dots.first.dx, top + height)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            stroke.withValues(alpha: 0.20),
            stroke.withValues(alpha: 0.015),
          ],
        ).createShader(Rect.fromLTWH(left, top, width, height)),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = stroke
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    for (var i = 0; i < dots.length; i++) {
      canvas.drawCircle(dots[i], i == chosen ? 5.2 : 3.6, Paint()..color = stroke);
      canvas.drawCircle(dots[i], i == chosen ? 2.7 : 1.8, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(covariant _LinePainter other) =>
      chosen != other.chosen ||
      stroke != other.stroke ||
      grid != other.grid ||
      axisText != other.axisText ||
      !listEquals(values, other.values);
}
