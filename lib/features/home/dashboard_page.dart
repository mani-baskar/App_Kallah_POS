import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// Dashboard.json மட்டுமே data source. SQLite, API, totals calculation கிடையாது.
// JSON-ல் உள்ள காலங்கள், cards, descriptions, chart points அப்படியே render ஆகும்.
const dashboardAsset =
    'lib/core/database/Data Inject/Modules/Dashboard.json';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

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
    _loadJson();
  }

  // bundled JSON-ஐ மட்டும் வாசிக்கிறோம். File-ஐ மாற்றினால் app rebuild வேண்டும்.
  Future<void> _loadJson() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final decoded = jsonDecode(await rootBundle.loadString(dashboardAsset));
      if (decoded is! Map<String, dynamic> ||
          decoded['dashboard'] is! Map<String, dynamic>) {
        throw const FormatException('dashboard object missing in JSON');
      }
      final config = decoded['dashboard'] as Map<String, dynamic>;
      final periods = config['periods'];
      if (periods is! Map<String, dynamic> || periods.isEmpty) {
        throw const FormatException('dashboard.periods missing in JSON');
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

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SelectableText('Dashboard JSON error: ' + _error!),
        ),
      );
    }

    final periods = _config!['periods'] as Map<String, dynamic>;
    final current = periods[_period] as Map<String, dynamic>;
    final cards = (current['kpis'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList(growable: false);
    final chartData = current['salesTrend'];
    final chart = chartData is Map<String, dynamic> ? chartData : null;

    return LayoutBuilder(
      builder: (context, limits) {
        final columns = limits.maxWidth >= 780 ? 4 : 2;
        return RefreshIndicator(
          onRefresh: _loadJson,
          child: ListView(
            key: const ValueKey('dashboard-list'),
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 24),
            children: [
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      key: ValueKey('dashboard-period-' + _period!),
                      initialValue: _period,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        isDense: true,
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                      ),
                      items: [
                        for (final entry in periods.entries)
                          DropdownMenuItem<String>(
                            value: entry.key,
                            child: Text(
                              (entry.value as Map<String, dynamic>)['label']
                                      ?.toString() ??
                                  entry.key,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (id) {
                        if (id != null) setState(() => _period = id);
                      },
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh dashboard JSON',
                    onPressed: _loadJson,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                current['caption']?.toString() ?? '',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: cards.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  mainAxisExtent: 137,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                ),
                itemBuilder: (context, i) => _KpiCard(data: cards[i]),
              ),
              if (chart != null) ...[
                const SizedBox(height: 16),
                _TrendCard(
                  key: ValueKey('dashboard-trend-' + _period!),
                  data: chart,
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

IconData _icon(String? name) => switch (name) {
  'show_chart' => Icons.show_chart_outlined,
  'qr_code' => Icons.qr_code_outlined,
  'warning' => Icons.warning_amber_outlined,
  'payments' => Icons.payments_outlined,
  'receipt' => Icons.receipt_long_outlined,
  'list' => Icons.list_alt_outlined,
  'shopping_bag' => Icons.shopping_bag_outlined,
  'wallet' => Icons.account_balance_wallet_outlined,
  _ => Icons.dashboard_outlined,
};

class _KpiCard extends StatelessWidget {
  const _KpiCard({required this.data});
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final highlight = data['highlight'] == true;
    return Card(
      key: ValueKey('dashboard-kpi-' + (data['title']?.toString() ?? '')),
      margin: EdgeInsets.zero,
      elevation: 0,
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: highlight ? colors.primary : colors.outlineVariant,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    data['title']?.toString() ?? '',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
                Icon(
                  _icon(data['icon']?.toString()),
                  size: 16,
                  color: highlight ? colors.primary : colors.onSurfaceVariant,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              data['value']?.toString() ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const Spacer(),
            Text(
              data['description']?.toString() ?? '',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.onSurfaceVariant,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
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
    final source = widget.data['points'];
    final points = source is List
        ? source.whereType<Map<String, dynamic>>().map(_TrendPoint.fromJson).toList()
        : <_TrendPoint>[];
    final index = points.isEmpty
        ? 0
        : (_selected ?? points.length - 1).clamp(0, points.length - 1);
    final active = points.isEmpty ? null : points[index];
    final colors = Theme.of(context).colorScheme;

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.data['title']?.toString() ?? '',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
            ),
            if (active == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Text('No chart points in JSON'),
              )
            else ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          active.label,
                          style: TextStyle(
                            color: colors.onSurfaceVariant,
                            fontSize: 11,
                          ),
                        ),
                        Text(
                          active.display,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Previous trend point',
                    icon: const Icon(Icons.chevron_left),
                    onPressed: index == 0
                        ? null
                        : () => setState(() => _selected = index - 1),
                  ),
                  IconButton(
                    tooltip: 'Next trend point',
                    icon: const Icon(Icons.chevron_right),
                    onPressed: index == points.length - 1
                        ? null
                        : () => setState(() => _selected = index + 1),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 185,
                child: LayoutBuilder(
                  builder: (context, bounds) {
                    return GestureDetector(
                      onTapDown: (details) {
                        final x = (details.localPosition.dx /
                                math.max(1.0, bounds.maxWidth))
                            .clamp(0.0, 1.0);
                        setState(() {
                          _selected = (x * (points.length - 1)).round();
                        });
                      },
                      child: CustomPaint(
                        key: const ValueKey('dashboard-trend-plot'),
                        size: Size(bounds.maxWidth, bounds.maxHeight),
                        painter: _LinePainter(
                          values: points.map((p) => p.value).toList(),
                          chosen: index,
                          stroke: colors.primary,
                          grid: colors.outlineVariant,
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 3),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    points.first.label,
                    style: TextStyle(
                      fontSize: 10,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  if (points.length > 1)
                    Text(
                      points.last.label,
                      style: TextStyle(
                        fontSize: 10,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// Chart drawing-க்கான screen coordinates மட்டுமே calculate செய்கிறோம்.
// Revenue/date/financial totals எதுவும் இங்கே calculate செய்யப்படாது.
class _LinePainter extends CustomPainter {
  const _LinePainter({
    required this.values,
    required this.chosen,
    required this.stroke,
    required this.grid,
  });

  final List<double> values;
  final int chosen;
  final Color stroke;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.width <= 0 || size.height <= 0) return;
    const margin = 10.0;
    final width = math.max(1.0, size.width - 2 * margin);
    final height = math.max(1.0, size.height - 2 * margin);
    final maximum = math.max(1.0, values.reduce(math.max));
    final background = Paint()
      ..color = grid
      ..strokeWidth = 1;

    for (var i = 0; i < 3; i++) {
      final y = margin + height * i / 2;
      canvas.drawLine(
        Offset(margin, y),
        Offset(size.width - margin, y),
        background,
      );
    }

    final dots = <Offset>[
      for (var i = 0; i < values.length; i++)
        Offset(
          margin + width * (values.length == 1 ? 0.5 : i / (values.length - 1)),
          margin + height * (1 - values[i].clamp(0, maximum) / maximum),
        ),
    ];
    final path = Path()..moveTo(dots.first.dx, dots.first.dy);
    for (final dot in dots.skip(1)) {
      path.lineTo(dot.dx, dot.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = stroke
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(dots[chosen], 5, Paint()..color = stroke);
    canvas.drawCircle(dots[chosen], 2.5, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _LinePainter other) =>
      chosen != other.chosen ||
      stroke != other.stroke ||
      grid != other.grid ||
      !listEquals(values, other.values);
}
