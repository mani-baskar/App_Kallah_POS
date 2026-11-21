import 'package:flutter/material.dart';

import 'inventory_service.dart';

class InventoryStockLedgerPage extends StatefulWidget {
  const InventoryStockLedgerPage({super.key, required this.snapshot});

  final InventorySnapshot snapshot;

  @override
  State<InventoryStockLedgerPage> createState() =>
      _InventoryStockLedgerPageState();
}

class _InventoryStockLedgerPageState extends State<InventoryStockLedgerPage> {
  String _reason = 'ALL';

  @override
  Widget build(BuildContext context) {
    final records = widget.snapshot.movements.where(
      (row) => _reason == 'ALL' || row['reason'] == _reason,
    ).toList();
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 5),
        child: Row(children: [
          Expanded(child: Text('Recent stock ledger',
            style: Theme.of(context).textTheme.titleMedium)),
          DropdownButton<String>(
            value: _reason,
            items: const [
              DropdownMenuItem(value: 'ALL', child: Text('All')),
              DropdownMenuItem(value: 'OPENING', child: Text('Opening')),
              DropdownMenuItem(value: 'PURCHASE', child: Text('Purchase')),
              DropdownMenuItem(value: 'SALE', child: Text('Sale')),
              DropdownMenuItem(value: 'SALE_RETURN', child: Text('Sale return')),
              DropdownMenuItem(value: 'PURCHASE_RETURN', child: Text('Purchase return')),
              DropdownMenuItem(value: 'ADJUSTMENT', child: Text('Adjustment')),
            ],
            onChanged: (reason) {
              if (reason != null) setState(() => _reason = reason);
            },
          ),
        ]),
      ),
      Expanded(child: records.isEmpty
        ? const Center(child: Text('No stock movements for this filter.'))
        : ListView.builder(
          itemCount: records.length,
          itemBuilder: (context, index) {
            final row = records[index];
            final delta = InventoryService.number(row['qty_delta_milli']);
            final date = DateTime.fromMillisecondsSinceEpoch(
              InventoryService.number(row['movement_at_ms']));
            String two(int n) => n.toString().padLeft(2, '0');
            final dateText = '${two(date.day)}/${two(date.month)}/${date.year}'
                ' ${two(date.hour)}:${two(date.minute)}';
            return Card(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: ListTile(
                leading: Icon(
                  delta > 0 ? Icons.add_circle_outline : Icons.remove_circle_outline,
                  color: delta > 0
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.error,
                ),
                title: Text('${row['item_name']}'),
                subtitle: Text('${row['reason']} · $dateText'
                  '${row['notes'] == null ? '' : '\n${row['notes']}'}'),
                isThreeLine: row['notes'] != null,
                trailing: Text(
                  '${delta > 0 ? '+' : ''}${InventoryService.quantity(delta)}'
                  ' ${row['unit_code']}',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
            );
          },
        )),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 3, 12, 8),
        child: Text('Shows the 200 latest local branch movements. '
            'Posted sales, purchases and returns will appear here when their '
            'own modules write to this shared ledger.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall),
      ),
    ]);
  }
}
