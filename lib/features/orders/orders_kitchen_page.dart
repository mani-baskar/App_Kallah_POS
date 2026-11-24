import 'package:flutter/material.dart';

import 'orders_service.dart';
import '../../core/common/print/print_engine.dart';

/// Persistent Kitchen / KOT board backed by `ops_document_steps` (`step_kind='KOT'`)
/// with station routing (`Kitchen`, `Bakery`, `Beverage`) and live stage updates.
class OrdersKitchenPage extends StatefulWidget {
  const OrdersKitchenPage({
    super.key,
    required this.snapshot,
    required this.service,
    required this.onChanged,
  });

  final OrdersSnapshot snapshot;
  final OrdersService service;
  final VoidCallback onChanged;

  @override
  State<OrdersKitchenPage> createState() => _OrdersKitchenPageState();
}

class _OrdersKitchenPageState extends State<OrdersKitchenPage> {
  String _stageFilter = 'ALL';
  bool _busy = false;

  Future<void> _setStage(
    Map<String, Object?> order,
    String stage, {
    String? station,
  }) async {
    setState(() => _busy = true);
    try {
      await widget.service.updateKotStage(
        saleUid: '${order['sale_uid']}',
        saleNo: '${order['sale_no']}',
        stage: stage,
        station: station ?? widget.snapshot.kotStationFor(order),
      );
      if (mounted) widget.onChanged();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handoff(Map<String, Object?> order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Food ready for billing?'),
        content: const Text(
          'Send this order to Sales & Billing as a held draft bill?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Send to Billing'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.service.sendToBilling(
        OrdersService.number(order['sale_id']),
        OrdersService.number(order['row_version']),
      );
      if (mounted) widget.onChanged();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _printOrder(Map<String, Object?> order) async {
    if (_busy) return;
    setState(() => _busy = true);
    Future<void> authorize() async {
      final policy = await widget.service.foundation.loadPolicy();
      if (!policy.can('orders.kitchen.generate_kot')) {
        throw StateError('Kitchen printing access denied');
      }
    }

    try {
      await authorize();
      final lines = await widget.service.orderLines(
        OrdersService.number(order['sale_id']),
      );
      final bytes = await PrintEngine.tablePdf(
        title: 'Kitchen order ${order['sale_no']}',
        details: [
          'Station ${widget.snapshot.kotStationFor(order)}',
          'Current order copy',
        ],
        headers: ['Item', 'Quantity'],
        rows: [
          for (final line in lines)
            [
              line['item_name_snapshot'].toString(),
              OrdersService.quantity(OrdersService.number(line['qty_milli'])),
            ],
        ],
      );
      await PrintEngine.printPdf(
        bytes: bytes,
        name: 'Kitchen_${order['sale_no']}',
        authorize: authorize,
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Color _stageColor(ColorScheme colors, String stage) => switch (stage) {
    'PREPARING' => colors.tertiary,
    'READY' => Colors.green,
    'SERVED' => colors.outline,
    _ => colors.primary,
  };

  @override
  Widget build(BuildContext context) {
    final canStage = widget.snapshot.policy.can(
      OrdersFunctionKeys.kitchenStage,
    );
    final canHandoff = widget.snapshot.policy.can(
      OrdersFunctionKeys.liveOrdersHandoff,
    );
    final colors = Theme.of(context).colorScheme;
    final openOrders = widget.snapshot.open.where((o) {
      if (_stageFilter == 'ALL') return true;
      return widget.snapshot.kotStageFor(o) == _stageFilter;
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Text(
          'Kitchen / KOT Display',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final s in const [
              'ALL',
              'NEW',
              'PREPARING',
              'READY',
              'SERVED',
            ])
              ChoiceChip(
                label: Text(s),
                selected: _stageFilter == s,
                onSelected: (_) => setState(() => _stageFilter = s),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (openOrders.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.soup_kitchen_outlined),
              title: Text('No kitchen tickets in this stage'),
            ),
          ),
        for (final order in openOrders)
          Builder(
            builder: (_) {
              final stage = widget.snapshot.kotStageFor(order);
              final station = widget.snapshot.kotStationFor(order);
              return Card(
                child: ExpansionTile(
                  leading: CircleAvatar(
                    backgroundColor: _stageColor(
                      colors,
                      stage,
                    ).withValues(alpha: 0.16),
                    child: Icon(
                      Icons.restaurant_outlined,
                      color: _stageColor(colors, stage),
                    ),
                  ),
                  title: Text('${order['sale_no']} · $stage'),
                  subtitle: Text(
                    '${order['table_name'] ?? 'Parcel / takeaway'} · Station: $station',
                  ),
                  children: [
                    FutureBuilder<List<Map<String, Object?>>>(
                      future: widget.service.orderLines(
                        OrdersService.number(order['sale_id']),
                      ),
                      builder: (context, result) {
                        if (result.hasError) {
                          return Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text('${result.error}'),
                          );
                        }
                        if (!result.hasData) {
                          return const LinearProgressIndicator();
                        }
                        return Column(
                          children: [
                            for (final line in result.requireData)
                              ListTile(
                                dense: true,
                                leading: const Icon(
                                  Icons.soup_kitchen_outlined,
                                ),
                                title: Text('${line['item_name_snapshot']}'),
                                trailing: Text(
                                  '${OrdersService.quantity(OrdersService.number(line['qty_milli']))} '
                                  '${line['unit_code_snapshot']}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (canStage) ...[
                            if (stage == 'NEW')
                              OutlinedButton.icon(
                                onPressed: _busy
                                    ? null
                                    : () => _setStage(order, 'PREPARING'),
                                icon: const Icon(
                                  Icons.local_fire_department_outlined,
                                ),
                                label: const Text('Start Preparing'),
                              ),
                            if (stage == 'NEW' || stage == 'PREPARING')
                              FilledButton.tonalIcon(
                                onPressed: _busy
                                    ? null
                                    : () => _setStage(order, 'READY'),
                                icon: const Icon(Icons.check_circle_outline),
                                label: const Text('Mark Ready'),
                              ),
                            if (stage == 'READY')
                              OutlinedButton.icon(
                                onPressed: _busy
                                    ? null
                                    : () => _setStage(order, 'SERVED'),
                                icon: const Icon(Icons.room_service_outlined),
                                label: const Text('Mark Served'),
                              ),
                            PopupMenuButton<String>(
                              tooltip: 'Route Station',
                              onSelected: (st) =>
                                  _setStage(order, stage, station: st),
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'Kitchen',
                                  child: Text('Station: Kitchen'),
                                ),
                                PopupMenuItem(
                                  value: 'Bakery',
                                  child: Text('Station: Bakery'),
                                ),
                                PopupMenuItem(
                                  value: 'Beverage',
                                  child: Text('Station: Beverage'),
                                ),
                              ],
                              child: Chip(
                                avatar: const Icon(
                                  Icons.route_outlined,
                                  size: 16,
                                ),
                                label: Text(station),
                              ),
                            ),
                          ],
                          if (widget.snapshot.policy.can(
                            'orders.kitchen.generate_kot',
                          ))
                            OutlinedButton.icon(
                              onPressed: _busy
                                  ? null
                                  : () => _printOrder(order),
                              icon: const Icon(Icons.print_outlined),
                              label: const Text('Print current order'),
                            ),
                          if (canHandoff)
                            FilledButton.icon(
                              onPressed: _busy ? null : () => _handoff(order),
                              icon: const Icon(Icons.receipt_long_outlined),
                              label: const Text('Send to Billing'),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}
