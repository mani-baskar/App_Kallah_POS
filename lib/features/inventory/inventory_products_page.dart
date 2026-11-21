import 'package:flutter/material.dart';

import '../administration/data_import_service.dart';
import 'inventory_service.dart';

class InventoryProductsPage extends StatefulWidget {
  const InventoryProductsPage({
    super.key, required this.snapshot, required this.service,
    required this.onSaved,
  });
  final InventorySnapshot snapshot;
  final InventoryService service;
  final VoidCallback onSaved;

  @override
  State<InventoryProductsPage> createState() => _InventoryProductsPageState();
}

class _InventoryProductsPageState extends State<InventoryProductsPage> {
  String _search = '';

  Future<void> _editProduct([Map<String, Object?>? product]) async {
    final code = TextEditingController(text: '${product?['item_code'] ?? ''}');
    final name = TextEditingController(text: '${product?['item_name'] ?? ''}');
    final barcode = TextEditingController(text: '${product?['barcode'] ?? ''}');
    final savedUnit = '${product?['unit_code'] ?? ''}';
    final savedCategory = '${product?['category_code'] ?? ''}';
    var unit = widget.snapshot.units.any((row) => row['unit_code'] == savedUnit)
        ? savedUnit : '';
    var category = widget.snapshot.categories.any(
      (row) => row['category_code'] == savedCategory,
    ) ? savedCategory : '';
    String? error;
    var saving = false;
    try {
      await showDialog<void>(context: context, builder: (dialog) =>
        StatefulBuilder(builder: (dialog, update) => AlertDialog(
          title: Text(product == null ? 'Add product' : 'Edit product'),
          content: SingleChildScrollView(child: SizedBox(
            width: 430, child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: code, readOnly: product != null,
                decoration: const InputDecoration(labelText: 'Product code *')),
              TextField(controller: name,
                decoration: const InputDecoration(labelText: 'Product name *')),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: unit.isEmpty ? null : unit,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Unit *'),
                items: [
                  for (final row in widget.snapshot.units)
                    DropdownMenuItem(
                      value: '${row['unit_code']}',
                      child: Text('${row['unit_name']} (${row['unit_code']})'),
                    ),
                ],
                onChanged: (value) => update(() => unit = value ?? ''),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: category,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Category'),
                items: [
                  const DropdownMenuItem(value: '', child: Text('Uncategorized')),
                  for (final row in widget.snapshot.categories)
                    DropdownMenuItem(
                      value: '${row['category_code']}',
                      child: Text('${row['name']}'),
                    ),
                ],
                onChanged: (value) => update(() => category = value ?? ''),
              ),
              TextField(controller: barcode,
                decoration: const InputDecoration(labelText: 'Barcode / QR text')),
              if (error != null) Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(error!, style: TextStyle(
                  color: Theme.of(dialog).colorScheme.error,
                )),
              ),
            ]),
          )),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialog),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving ? null : () async {
                update(() { saving = true; error = null; });
                try {
                  await widget.service.saveMaster(ImportType.products, {
                    'item_code': code.text.trim(),
                    'item_name': name.text.trim(),
                    'unit_code': unit,
                    'category_code': category,
                    'barcode': barcode.text.trim(),
                  });
                  if (dialog.mounted) Navigator.pop(dialog);
                  widget.onSaved();
                } catch (e) {
                  if (dialog.mounted) update(() => error = e.toString());
                } finally {
                  if (dialog.mounted) update(() => saving = false);
                }
              },
              child: Text(saving ? 'Saving...' : 'Save product'),
            ),
          ],
        )),
      );
    } finally {
      code.dispose(); name.dispose(); barcode.dispose();
    }
  }

  Future<void> _editPrice(Map<String, Object?> product) async {
    String money(Object? value) =>
        (InventoryService.number(value) / 100).toStringAsFixed(2);
    final sale = TextEditingController(text: money(product['selling_price_paise']));
    final cost = TextEditingController(text: money(product['cost_price_paise']));
    final reorder = TextEditingController(text: InventoryService.quantity(
      InventoryService.number(product['reorder_level_milli'])));
    final opening = TextEditingController();
    var saving = false;
    String? error;
    final newBranchItem = product['branch_item_id'] == null;
    try {
      await showDialog<void>(context: context, builder: (dialog) =>
        StatefulBuilder(builder: (dialog, update) => AlertDialog(
          title: Text('Branch pricing · ${product['item_name']}'),
          content: SingleChildScrollView(child: SizedBox(
            width: 420, child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: sale,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Selling price ₹ *')),
              TextField(controller: cost,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Cost price ₹ *')),
              TextField(controller: reorder,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Reorder level *')),
              if (newBranchItem)
                TextField(controller: opening,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Opening quantity (optional, once)',
                  )),
              if (error != null) Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(error!, style: TextStyle(
                  color: Theme.of(dialog).colorScheme.error,
                )),
              ),
            ]),
          )),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialog),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving ? null : () async {
                update(() { saving = true; error = null; });
                try {
                  await widget.service.saveMaster(ImportType.prices, {
                    'item_code': '${product['item_code']}',
                    'selling_price': sale.text.trim(),
                    'cost_price': cost.text.trim(),
                    'reorder_level': reorder.text.trim(),
                    'opening_qty': newBranchItem ? opening.text.trim() : '',
                  });
                  if (dialog.mounted) Navigator.pop(dialog);
                  widget.onSaved();
                } catch (e) {
                  if (dialog.mounted) update(() => error = e.toString());
                } finally {
                  if (dialog.mounted) update(() => saving = false);
                }
              },
              child: Text(saving ? 'Saving...' : 'Save price'),
            ),
          ],
        )),
      );
    } finally {
      sale.dispose(); cost.dispose(); reorder.dispose(); opening.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final products = widget.snapshot.products.where((row) {
      final query = _search.toLowerCase();
      return '${row['item_name']} ${row['item_code']} ${row['barcode'] ?? ''}'
          .toLowerCase().contains(query);
    }).toList();
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
        child: Row(children: [
          Expanded(child: TextField(
            onChanged: (text) => setState(() => _search = text),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search), hintText: 'Search product / barcode',
              isDense: true, border: OutlineInputBorder(),
            ),
          )),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: widget.snapshot.units.isEmpty
                ? null : () => _editProduct(),
            icon: const Icon(Icons.add), label: const Text('Add'),
          ),
        ]),
      ),
      if (widget.snapshot.units.isEmpty)
        const Padding(padding: EdgeInsets.all(8),
          child: Text('Create a Unit in Categories & Units before adding products.')),
      Expanded(child: products.isEmpty
        ? const Center(child: Text('No matching products in this tenant.'))
        : ListView.builder(
            itemCount: products.length,
            itemBuilder: (context, index) {
              final row = products[index];
              final price = row['branch_item_id'] == null
                  ? 'Branch price not set'
                  : 'Sell ${InventoryService.rupees(InventoryService.number(row['selling_price_paise']))}'
                    ' · Cost ${InventoryService.rupees(InventoryService.number(row['cost_price_paise']))}';
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: ListTile(
                  leading: const Icon(Icons.inventory_2_outlined),
                  title: Text('${row['item_name']}'),
                  subtitle: Text('${row['item_code']} · ${row['category_name'] ?? 'Uncategorized'}'
                    ' · ${row['unit_code']}\n$price'
                    '${row['barcode'] == null ? '' : '\nBarcode: ${row['barcode']}'}'),
                  isThreeLine: true,
                  trailing: PopupMenuButton<String>(
                    tooltip: 'Manage product',
                    onSelected: (choice) => choice == 'details'
                        ? _editProduct(row) : _editPrice(row),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'details', child: Text('Edit product')),
                      PopupMenuItem(value: 'price', child: Text('Price / reorder level')),
                    ],
                  ),
                ),
              );
            },
          )),
    ]);
  }
}
