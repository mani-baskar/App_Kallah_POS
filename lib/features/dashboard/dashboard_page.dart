import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/common/app_data_provider.dart';

// Dashboard reads the existing provider snapshot. This page never reads JSON
// assets or SQLite tables directly and does not invent financial calculations.
class DashboardPage extends StatefulWidget {
  const DashboardPage({
    super.key,
    this.privacyUnlocked = false,
    this.privacyAuthenticating = false,
    this.onPrivacyToggle,
  });

  @visibleForTesting
  const DashboardPage.testing({super.key})
      : privacyUnlocked = true,
        privacyAuthenticating = false,
        onPrivacyToggle = null;

  final bool privacyUnlocked;
  final bool privacyAuthenticating;
  final VoidCallback? onPrivacyToggle;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  Map<String, dynamic>? _config;
  String? _period;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final decoded = await AppDataProvider.shared.read('dashboard');
      if (decoded is! Map<String, dynamic> ||
          decoded['dashboard'] is! Map<String, dynamic>) {
        throw const FormatException('dashboard object missing in provider result');
      }
      final config = decoded['dashboard'] as Map<String, dynamic>;
      final periods = config['periods'];
      if (periods is! Map<String, dynamic> || periods.isEmpty) {
        throw const FormatException('dashboard.periods missing in provider result');
      }
      final requested = _period ?? config['defaultPeriod'];
      final selected = requested is String && periods.containsKey(requested)
          ? requested
          : periods.keys.first;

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

  Widget _periodPicker(
    BuildContext context,
    Map<String, dynamic> periods,
    String caption,
    bool wide,
    bool privacyUnlocked,
    bool privacyAuthenticating,
    VoidCallback? onPrivacyToggle,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final selector = DropdownButtonFormField<String>(
      key: ValueKey('dashboard-period-${_period!}'),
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SizedBox(width: wide ? 245 : null, child: wide ? selector : null),
            if (!wide) Expanded(child: selector),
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
              tooltip: privacyAuthenticating
                  ? 'Authenticating'
                  : privacyUnlocked
                      ? 'Hide financial details'
                      : 'Unlock financial details',
              onPressed: privacyAuthenticating ? null : onPrivacyToggle,
              icon: privacyAuthenticating
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      privacyUnlocked
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
            ),
            IconButton.filledTonal(
              key: const ValueKey('dashboard-refresh'),
              tooltip: 'Refresh dashboard',
              onPressed: _loadData,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        if (!wide) ...[
          const SizedBox(height: 8),
          Text(
            caption,
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SelectableText('Dashboard data error: ${_error!}'),
        ),
      );
    }

    final periods = _config!['periods'] as Map<String, dynamic>;
    final current = periods[_period] as Map<String, dynamic>;
    final cards = (current['kpis'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList(growable: false);
    final highlighted = cards.where((item) => item['highlight'] == true).toList();
    final hero = highlighted.isEmpty ? null : highlighted.first;
    final cashCards =
        cards.where((item) => item['title'] == 'Cash drawer').toList();
    final cash = cashCards.isEmpty ? null : cashCards.first;
    final otherCards = cards
        .where((item) => !identical(item, hero) && !identical(item, cash))
        .toList(growable: false);
    final summaryTitles = const ['Sales Bills', 'Collections', 'Cash drawer'];
    final summaries = <Map<String, dynamic>>[
      for (final title in summaryTitles)
        ...cards.where((item) => item['title'] == title).take(1),
    ];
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
              _FeaturedKpiCard(data: hero),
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
                    _KpiCard(data: otherCards[index]),
              ),
            ],
            if (cash != null) ...[
              const SizedBox(height: 10),
              _CashCard(data: cash),
            ],
            if (chart != null) ...[
              const SizedBox(height: 18),
              _TrendCard(
                key: ValueKey('dashboard-trend-${_period!}'),
                data: chart,
              ),
            ],
            if (summaries.isNotEmpty) ...[
              const SizedBox(height: 14),
              _QuickSummary(items: summaries),
            ],
          ],
        );
        return RefreshIndicator(
          onRefresh: _loadData,
          child: ListView(
            key: const ValueKey('dashboard-list'),
            padding: EdgeInsets.fromLTRB(padding, 13, padding, 28),
            children: [
              _periodPicker(
                context,
                periods,
                caption,
                wide,
                widget.privacyUnlocked,
                widget.privacyAuthenticating,
                widget.onPrivacyToggle,
              ),
              Stack(
                fit: StackFit.passthrough,
                children: [
                  IgnorePointer(
                    ignoring: !widget.privacyUnlocked,
                    child: ExcludeSemantics(
                      key: const ValueKey('dashboard-sensitive-content'),
                      excluding: !widget.privacyUnlocked,
                      child: sensitiveContent,
                    ),
                  ),
                  if (!widget.privacyUnlocked)
                    Positioned.fill(
                      child: ColoredBox(
                        key: const ValueKey('dashboard-privacy-mask'),
                        color: Theme.of(context).scaffoldBackgroundColor,
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.lock_outline_rounded,
                                  color: scheme.primary,
                                  size: 42,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Financial details are hidden',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Unlock to view KPI values, counts and sales trends.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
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
  const _FeaturedKpiCard({required this.data});
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = scheme.primary;
    return Container(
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
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({required this.data});
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final name = data['icon']?.toString();
    final accent = _accent(context, name);
    return Container(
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
    );
  }
}

class _CashCard extends StatelessWidget {
  const _CashCard({required this.data});
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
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
    );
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
  const _TrendCard({super.key, required this.data});
  final Map<String, dynamic> data;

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
