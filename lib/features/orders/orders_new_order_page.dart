import 'package:flutter/material.dart';

import '../../core/common/image_process/image_process_engine.dart';
import 'orders_service.dart';

class OrdersNewOrderPage extends StatefulWidget {
  const OrdersNewOrderPage({
    super.key, required this.snapshot, required this.service,
    required this.onSaved, required this.onCancelEdit,
    this.editingOrderId, this.editingVersion, this.editingTableId,
  });

  final OrdersSnapshot snapshot;
  final OrdersService service;
  final int? editingOrderId;
  final int? editingVersion;
  final int? editingTableId;
  final VoidCallback onSaved;
  final VoidCallback onCancelEdit;

  @override
  State<OrdersNewOrderPage> createState() => _OrdersNewOrderPageState();
}

class _OrdersNewOrderPageState extends State<OrdersNewOrderPage> {
  final Map<int, int> _quantities = {};
  final TextEditingController _search = TextEditingController();
  int? _tableId;
  bool _busy = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _tableId = widget.editingTableId;
    if (widget.editingOrderId != null) _loadExisting();
  }

  Future<void> _loadExisting() async {
    setState(() => _loading = true);
    try {
      final lines = await widget.service.orderLines(widget.editingOrderId!);
      if (!mounted) return;
      setState(() {
        for (final line in lines) {
          final id = OrdersService.number(line['item_id']);
          final quantity = OrdersService.number(line['qty_milli']);
          _quantities[id] = (_quantities[id] ?? 0) + quantity;
        }
      });
    } catch (e) {
      if (mounted) _message(e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(value)));
  }

  void _change(int itemId, int deltaMilli) {
    setState(() {
      final value = (_quantities[itemId] ?? 0) + deltaMilli;
      if (value <= 0) {
        _quantities.remove(itemId);
      } else {
        _quantities[itemId] = value;
      }
    });
  }

  Future<void> _save() async {
    if (_quantities.isEmpty) {
      _message('Choose at least one item.');
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.service.saveOrder(
        items: [
          for (final entry in _quantities.entries)
            OrderItemInput(itemId: entry.key,
              quantityMilli: entry.value),
        ],
        tableId: _tableId,
        orderId: widget.editingOrderId,
        expectedVersion: widget.editingVersion,
      );
      if (!mounted) return;
      _message('Running order saved locally.');
      widget.onSaved();
    } catch (e) {
      if (mounted) _message(e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final availableTables = widget.snapshot.tables.where((table) =>
        table['status'] == 'ACTIVE' &&
        (table['open_sale_id'] == null ||
          table['resource_id'] == widget.editingTableId)).toList();
    final searchText = _search.text.trim().toLowerCase();
    final products = widget.snapshot.products.where((product) =>
      searchText.isEmpty ||
      product['item_name'].toString().toLowerCase().contains(searchText) ||
      product['item_code'].toString().toLowerCase().contains(searchText),
    ).toList();
    var total = 0;
    for (final item in widget.snapshot.products) {
      total += ((OrdersService.number(item['selling_price_paise']) *
          (_quantities[OrdersService.number(item['item_id'])] ?? 0)) + 500) ~/
          1000;
    }

    return ListView(padding: const EdgeInsets.all(16), children: [
      Text(widget.editingOrderId == null ? 'New Order' : 'Edit Running Order',
        style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      const Text('Dine-in tables or parcel/takeaway. Prices and quantities save in your local branch database.'),
      const SizedBox(height: 14),
      DropdownButtonFormField<int?>(
        value: _tableId,
        decoration: const InputDecoration(
          labelText: 'Table / Order type',
          border: OutlineInputBorder()),
        items: [
          const DropdownMenuItem<int?>(value: null,
            child: Text('No table • Parcel / takeaway')),
          for (final table in availableTables)
            DropdownMenuItem<int?>(
              value: OrdersService.number(table['resource_id']),
              child: Text(table['resource_name'].toString() +
                ' • ' + OrdersService.tableArea(table)),
            ),
        ],
        onChanged: _busy ? null : (value) =>
            setState(() => _tableId = value),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _search,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(
          labelText: 'Find product',
          prefixIcon: Icon(Icons.search),
          border: OutlineInputBorder()),
      ),
      const SizedBox(height: 10),
      if (_loading) const LinearProgressIndicator(),
      for (final product in products)
        Card(child: ListTile(
          leading: EntityImageAvatar(
            entityKind: 'product',
            entityUid: '${product['item_uid'] ?? ''}',
            label: '${product['item_name'] ?? ''} ${product['category_name'] ?? ''}',
            size: 42,
          ),
          title: Text(product['item_name'].toString()),
          subtitle: Text(OrdersService.money(
              OrdersService.number(product['selling_price_paise'])) +
              ' / ' + product['unit_code'].toString()),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(
              tooltip: 'Remove one',
              onPressed: _busy ? null : () => _change(
                OrdersService.number(product['item_id']), -1000),
              icon: const Icon(Icons.remove_circle_outline)),
            Text(OrdersService.quantity(_quantities[
                OrdersService.number(product['item_id'])] ?? 0)),
            IconButton(
              tooltip: 'Add one',
              onPressed: _busy ? null : () => _change(
                OrdersService.number(product['item_id']), 1000),
              icon: const Icon(Icons.add_circle_outline)),
          ]),
        )),
      const SizedBox(height: 12),
      Text('Items: ' + _quantities.length.toString() +
          '     Estimated total: ' + OrdersService.money(total),
        style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 12),
      Wrap(spacing: 10, runSpacing: 8, children: [
        FilledButton.icon(
          onPressed: _busy || _loading ? null : _save,
          icon: const Icon(Icons.save_outlined),
          label: Text(widget.editingOrderId == null
              ? 'Save Open Order' : 'Update Order')),
        if (widget.editingOrderId != null)
          OutlinedButton(onPressed: _busy ? null : widget.onCancelEdit,
            child: const Text('Cancel editing')),
      ]),
    ]);
  }
}
