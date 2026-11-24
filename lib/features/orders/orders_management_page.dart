import 'package:flutter/material.dart';

import 'orders_service.dart';

/// Complete Order Management: Table Transfer, Merge Open Orders, and Audited Cancel.
class OrdersManagementPage extends StatefulWidget {
  const OrdersManagementPage({
    super.key,
    required this.snapshot,
    required this.service,
    required this.onChanged,
  });

  final OrdersSnapshot snapshot;
  final OrdersService service;
  final VoidCallback onChanged;

  @override
  State<OrdersManagementPage> createState() => _OrdersManagementPageState();
}

class _OrdersManagementPageState extends State<OrdersManagementPage> {
  bool _busy = false;

  Future<void> _transfer(Map<String, Object?> order) async {
    final options = widget.snapshot.tables
        .where(
          (table) =>
              table['status'] == 'ACTIVE' &&
              (table['open_sale_id'] == null ||
                  table['resource_id'] == order['resource_id']),
        )
        .toList();
    final selected = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Transfer / unassign table'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, -1),
            child: const Text('Parcel / no table'),
          ),
          for (final table in options)
            SimpleDialogOption(
              onPressed: () =>
                  Navigator.pop(ctx, OrdersService.number(table['resource_id'])),
              child: Text(
                '${table['resource_name']} • ${OrdersService.tableArea(table)}',
              ),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    if (selected == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.service.transferOrder(
        orderId: OrdersService.number(order['sale_id']),
        expectedVersion: OrdersService.number(order['row_version']),
        tableId: selected == -1 ? null : selected,
      );
      widget.onChanged();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Table transfer saved & queued for sync.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _merge(Map<String, Object?> sourceOrder) async {
    final srcId = OrdersService.number(sourceOrder['sale_id']);
    final targets = widget.snapshot.open
        .where((o) => OrdersService.number(o['sale_id']) != srcId)
        .toList();
    if (targets.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Need at least two open orders to merge.')),
      );
      return;
    }
    final targetId = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('Merge ${sourceOrder['sale_no']} into...'),
        children: [
          for (final t in targets)
            SimpleDialogOption(
              onPressed: () =>
                  Navigator.pop(ctx, OrdersService.number(t['sale_id'])),
              child: Text(
                '${t['sale_no']} · ${t['table_name'] ?? 'Parcel'} '
                '(${OrdersService.money(OrdersService.number(t['total_paise']))})',
              ),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    if (targetId == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.service.mergeOrders(
        sourceOrderId: srcId,
        targetOrderId: targetId,
      );
      widget.onChanged();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Orders merged atomically with audit log.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel(Map<String, Object?> order) async {
    final done = await showDialog<bool>(
      context: context,
      builder: (_) => _CancelOrderDialog(
        order: order,
        service: widget.service,
      ),
    );
    if (done == true && mounted) {
      widget.onChanged();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${order['sale_no']} cancelled with audit reason.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.snapshot.policy;
    final canTransfer = p.can(OrdersFunctionKeys.mgmtTransfer);
    final canMerge = p.can(OrdersFunctionKeys.mgmtMerge);
    final canCancel = p.can(OrdersFunctionKeys.mgmtCancel);

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Text('Order Management', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 6),
        const Text(
          'Transfer running orders between tables, merge open orders, or cancel with an audit reason.',
        ),
        const SizedBox(height: 12),
        if (widget.snapshot.open.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.swap_horiz_outlined),
              title: Text('No open orders to manage'),
            ),
          ),
        for (final order in widget.snapshot.open)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${order['sale_no']} · ${order['table_name'] ?? 'Parcel / takeaway'}',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      Text(
                        OrdersService.money(
                          OrdersService.number(order['total_paise']),
                        ),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (canTransfer)
                        OutlinedButton.icon(
                          onPressed: _busy ? null : () => _transfer(order),
                          icon: const Icon(Icons.swap_horiz, size: 18),
                          label: const Text('Transfer Table'),
                        ),
                      if (canMerge && widget.snapshot.open.length >= 2)
                        OutlinedButton.icon(
                          onPressed: _busy ? null : () => _merge(order),
                          icon: const Icon(Icons.merge_type, size: 18),
                          label: const Text('Merge'),
                        ),
                      if (canCancel)
                        TextButton.icon(
                          onPressed: _busy ? null : () => _cancel(order),
                          icon: const Icon(Icons.cancel_outlined, size: 18),
                          label: const Text('Cancel Order'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _CancelOrderDialog extends StatefulWidget {
  const _CancelOrderDialog({required this.order, required this.service});
  final Map<String, Object?> order;
  final OrdersService service;

  @override
  State<_CancelOrderDialog> createState() => _CancelOrderDialogState();
}

class _CancelOrderDialogState extends State<_CancelOrderDialog> {
  final _reason = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.cancelOrder(
        orderId: OrdersService.number(widget.order['sale_id']),
        reason: _reason.text,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Cancel ${widget.order['sale_no']}?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _reason,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Cancellation reason *',
                hintText: 'e.g. Customer changed order',
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context, false),
            child: const Text('Keep Order'),
          ),
          FilledButton(
            onPressed: _saving ? null : _confirm,
            child: Text(_saving ? 'Cancelling...' : 'Confirm Cancel'),
          ),
        ],
      );
}
