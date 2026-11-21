import 'package:flutter/material.dart';

import 'inventory_service.dart';

class InventoryStockBalancePage extends StatefulWidget {
  const InventoryStockBalancePage({super.key, required this.snapshot});

  final InventorySnapshot snapshot;

  @override
  State<InventoryStockBalancePage> createState() =>
      _InventoryStockBalancePageState();
}

class _InventoryStockBalancePageState extends State<InventoryStockBalancePage> {
  String _search = '';
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final products = widget.snapshot.stocked.where((item) {
      final qty = InventoryService.number(item['qty_milli']);
      final level = InventoryService.number(item['reorder_level_milli']);
      final matches = '${item['item_code']} ${item['item_name']} ${item['barcode'] ?? ''}'
        .toLowerCase().contains(_search.toLowerCase());
      return matches && (switch (_filter) {
        'out' => qty <= 0,
        'low' => qty > 0 && level > 0 && qty <= level,
        'available' => qty > 0,
        _ => true,
      });
    }).toList();
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        child: Column(children: [
          TextField(
            onChanged: (v) => setState(() => _search = v),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search stock / barcode',
              border: OutlineInputBorder(), isDense: true,
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(
            children: [
              for (final option in const [
                ('all', 'All'), ('available', 'In stock'),
                ('low', 'Low'), ('out', 'Out'),
              ]) ...[
                ChoiceChip(
                  label: Text(option.$2),
                  selected: _filter == option.$1,
                  onSelected: (_) => setState(() => _filter = option.$1),
                ),
                const SizedBox(width: 7),
              ],
            ],
          )),
        ]),
      ),
      Expanded(child: products.isEmpty
        ? const Center(child: Text('No matching stock in this branch.'))
        : ListView.builder(
          itemCount: products.length,
          itemBuilder: (context, index) {
            final row = products[index];
            final qty = InventoryService.number(row['qty_milli']);
            final reorder = InventoryService.number(row['reorder_level_milli']);
            final alert = qty <= 0 || (reorder > 0 && qty <= reorder);
            return Card(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: ListTile(
                leading: Icon(
                  alert ? Icons.warning_amber_outlined : Icons.inventory_outlined,
                  color: alert
                    ? Theme.of(context).colorScheme.error
                    : Theme.of(context).colorScheme.primary,
                ),
                title: Text('${row['item_name']}'),
                subtitle: Text('${row['item_code']} · ${row['unit_code']}'
                  ' · Min ${InventoryService.quantity(reorder)}'
                  '\nCost ${InventoryService.rupees(InventoryService.number(row['cost_price_paise']))}'
                  ' · Sell ${InventoryService.rupees(InventoryService.number(row['selling_price_paise']))}'),
                isThreeLine: true,
                trailing: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(InventoryService.quantity(qty),
                      style: Theme.of(context).textTheme.titleMedium),
                    Text(qty <= 0 ? 'Out' : alert ? 'Low' : 'Available',
                      style: Theme.of(context).textTheme.labelSmall),
                  ],
                ),
              ),
            );
          },
        )),
    ]);
  }
}
