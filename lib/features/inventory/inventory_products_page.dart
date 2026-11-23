import 'package:flutter/material.dart';

import 'inventory_service.dart';

/// Inventory Products covering all 6 canonical `inventory.products.*` functions:
/// list_products, product_lookup, create_product, selling_price, cost_price,
/// and product_lifecycle.
class InventoryProductsPage extends StatefulWidget {
  const InventoryProductsPage({
    super.key,
    required this.snapshot,
    required this.service,
    required this.onSaved,
    this.focusItemId,
  });

  final InventorySnapshot snapshot;
  final InventoryService service;
  final VoidCallback onSaved;
  final int? focusItemId;

  @override
  State<InventoryProductsPage> createState() => _InventoryProductsPageState();
}

class _InventoryProductsPageState extends State<InventoryProductsPage> {
  String _search = '';
  String _statusFilter = 'active';
  String _categoryFilter = '';
  final _barcodeLookup = TextEditingController();
  String? _lookupMessage;
  int? _handledFocusId;

  @override
  void dispose() {
    _barcodeLookup.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant InventoryProductsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _maybeOpenFocusedPrice();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeOpenFocusedPrice());
  }

  void _maybeOpenFocusedPrice() {
    final targetId = widget.focusItemId;
    if (targetId == null || targetId == _handledFocusId) return;
    final match = widget.snapshot.products
        .where((p) => InventoryService.number(p['item_id']) == targetId)
        .firstOrNull;
    if (match != null && mounted) {
      _handledFocusId = targetId;
      _editPrice(match);
    }
  }

  Future<void> _runBarcodeLookup() async {
    final code = _barcodeLookup.text.trim();
    if (code.isEmpty) {
      setState(() => _lookupMessage = null);
      return;
    }
    try {
      final exact = await widget.service.lookupProducts(
        barcode: code,
        activeOnly: false,
      );
      final matches = exact.isNotEmpty
          ? exact
          : await widget.service.lookupProducts(query: code, activeOnly: false);
      if (!mounted) return;
      if (matches.isEmpty) {
        setState(() => _lookupMessage = 'No product matched "$code".');
      } else {
        final top = matches.first;
        setState(() {
          _lookupMessage =
              'Found: ${top['item_name']} (${top['item_code']}) · '
              'Sell ${InventoryService.rupees(InventoryService.number(top['selling_price_paise']))} · '
              'On-hand ${InventoryService.quantity(InventoryService.number(top['qty_milli']))} ${top['unit_code']}';
          _search = code;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _lookupMessage = 'Lookup error: $e');
    }
  }

  Future<void> _editProduct([Map<String, Object?>? product]) async {
    final code = TextEditingController(text: '${product?['item_code'] ?? ''}');
    final name = TextEditingController(text: '${product?['item_name'] ?? ''}');
    final barcode = TextEditingController(text: '${product?['barcode'] ?? ''}');
    final description = TextEditingController(
      text: '${product?['description'] ?? ''}',
    );
    final activeUnits = widget.snapshot.units
        .where((u) => InventoryService.number(u['is_active'] ?? 1) == 1)
        .toList();
    final savedUnit = '${product?['unit_code'] ?? ''}';
    final savedCategory = '${product?['category_code'] ?? ''}';
    var unit = activeUnits.any((row) => row['unit_code'] == savedUnit)
        ? savedUnit
        : (activeUnits.isNotEmpty ? '${activeUnits.first['unit_code']}' : '');
    var category = widget.snapshot.categories.any(
      (row) => row['category_code'] == savedCategory,
    )
        ? savedCategory
        : '';
    String? error;
    var saving = false;
    try {
      await showDialog<void>(
        context: context,
        builder: (dialog) => StatefulBuilder(
          builder: (dialog, update) => AlertDialog(
            title: Text(product == null ? 'Add product' : 'Edit product'),
            content: SingleChildScrollView(
              child: SizedBox(
                width: 440,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: code,
                      readOnly: product != null,
                      decoration: const InputDecoration(
                        labelText: 'Product code *',
                      ),
                    ),
                    TextField(
                      controller: name,
                      decoration: const InputDecoration(
                        labelText: 'Product name *',
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: unit.isEmpty ? null : unit,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Unit *'),
                      items: [
                        for (final row in activeUnits)
                          DropdownMenuItem(
                            value: '${row['unit_code']}',
                            child: Text(
                              '${row['unit_name']} (${row['unit_code']}, ${row['decimal_precision']} dec)',
                            ),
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
                        const DropdownMenuItem(
                          value: '',
                          child: Text('Uncategorized'),
                        ),
                        for (final row in widget.snapshot.categories)
                          if (InventoryService.number(row['is_active'] ?? 1) ==
                              1)
                            DropdownMenuItem(
                              value: '${row['category_code']}',
                              child: Text(
                                row['parent_name'] != null
                                    ? '${row['parent_name']} / ${row['name']}'
                                    : '${row['name']}',
                              ),
                            ),
                      ],
                      onChanged: (value) =>
                          update(() => category = value ?? ''),
                    ),
                    TextField(
                      controller: barcode,
                      decoration: const InputDecoration(
                        labelText: 'Barcode / QR text',
                      ),
                    ),
                    TextField(
                      controller: description,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                      ),
                    ),
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          error!,
                          style: TextStyle(
                            color: Theme.of(dialog).colorScheme.error,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(dialog),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        update(() {
                          saving = true;
                          error = null;
                        });
                        try {
                          await widget.service.saveProduct(
                            itemId: product == null
                                ? null
                                : InventoryService.number(product['item_id']),
                            itemCode: code.text.trim(),
                            itemName: name.text.trim(),
                            unitCode: unit,
                            categoryCode: category,
                            barcode: barcode.text.trim(),
                            description: description.text.trim(),
                          );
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
          ),
        ),
      );
    } finally {
      code.dispose();
      name.dispose();
      barcode.dispose();
      description.dispose();
    }
  }

  Future<void> _editPrice(Map<String, Object?> product) async {
    final policy = widget.snapshot.policy;
    final canSell = policy.can(InventoryFunctionKeys.productsSellingPrice);
    final canCost = policy.can(InventoryFunctionKeys.productsCostPrice);
    final canThreshold =
        policy.can(InventoryFunctionKeys.alertsEditThresholdHandoff) || canSell;
    if (!canSell && !canCost && !canThreshold) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No pricing or reorder threshold permission granted.'),
        ),
      );
      return;
    }

    String money(Object? value) =>
        (InventoryService.number(value) / 100).toStringAsFixed(2);
    final sale = TextEditingController(
      text: money(product['selling_price_paise']),
    );
    final cost = TextEditingController(
      text: money(product['cost_price_paise']),
    );
    final reorder = TextEditingController(
      text: InventoryService.quantity(
        InventoryService.number(product['reorder_level_milli']),
      ),
    );
    final opening = TextEditingController();
    var available = InventoryService.number(product['is_available'] ?? 1) == 1;
    var saving = false;
    String? error;
    final newBranchItem = product['branch_item_id'] == null;
    try {
      await showDialog<void>(
        context: context,
        builder: (dialog) => StatefulBuilder(
          builder: (dialog, update) => AlertDialog(
            title: Text('Branch pricing · ${product['item_name']}'),
            content: SingleChildScrollView(
              child: SizedBox(
                width: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: sale,
                      enabled: canSell,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Selling price ₹ *',
                        helperText: canSell ? null : 'Permission denied',
                      ),
                    ),
                    TextField(
                      controller: cost,
                      enabled: canCost,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Cost price ₹ *',
                        helperText: canCost ? null : 'Permission denied',
                      ),
                    ),
                    TextField(
                      controller: reorder,
                      enabled: canThreshold,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Reorder level *',
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Available for sale in branch'),
                      value: available,
                      onChanged: canSell
                          ? (v) => update(() => available = v)
                          : null,
                    ),
                    if (newBranchItem &&
                        policy.can(InventoryFunctionKeys.countPostAdjustment))
                      TextField(
                        controller: opening,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Opening quantity (optional, once)',
                        ),
                      ),
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          error!,
                          style: TextStyle(
                            color: Theme.of(dialog).colorScheme.error,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(dialog),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        update(() {
                          saving = true;
                          error = null;
                        });
                        try {
                          final openText = opening.text.trim();
                          await widget.service.saveBranchPricing(
                            itemId: InventoryService.number(product['item_id']),
                            sellingPricePaise: canSell
                                ? InventoryService.parsePaise(sale.text)
                                : null,
                            costPricePaise: canCost
                                ? InventoryService.parsePaise(cost.text)
                                : null,
                            reorderLevelMilli: canThreshold
                                ? InventoryService.parseMilli(reorder.text)
                                : null,
                            isAvailable: canSell ? available : null,
                            openingQtyMilli:
                                (newBranchItem && openText.isNotEmpty)
                                ? InventoryService.parseMilli(openText)
                                : null,
                          );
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
          ),
        ),
      );
    } finally {
      sale.dispose();
      cost.dispose();
      reorder.dispose();
      opening.dispose();
    }
  }

  Future<void> _toggleLifecycle(Map<String, Object?> product) async {
    final currentlyActive = InventoryService.number(product['is_active'] ?? 1) == 1;
    try {
      await widget.service.setProductActive(
        itemId: InventoryService.number(product['item_id']),
        isActive: !currentlyActive,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${product['item_name']} ${currentlyActive ? 'deactivated' : 'reactivated'}.',
          ),
        ),
      );
      widget.onSaved();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lifecycle update failed: $e')),
      );
    }
  }

  Future<void> _showBarcodeLabel(Map<String, Object?> product) async {
    final preview = widget.service.buildBarcodeLabelPreview(
      product,
      widget.snapshot.policy,
    );
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Barcode Label Preview'),
        content: Container(
          width: 300,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            border: Border.all(color: Theme.of(dialog).colorScheme.outline),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${preview['branch_name']}',
                style: Theme.of(dialog).textTheme.labelSmall,
              ),
              const SizedBox(height: 4),
              Text(
                '${preview['item_name']}',
                style: Theme.of(dialog).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                '||||| ${preview['barcode']} |||||',
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${preview['selling_price']} / ${preview['unit_code']}',
                style: Theme.of(dialog).textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              Text(
                'Profile: ${preview['profile']}',
                style: Theme.of(dialog).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final policy = widget.snapshot.policy;
    final canCreate = policy.can(InventoryFunctionKeys.productsCreate);
    final canSell = policy.can(InventoryFunctionKeys.productsSellingPrice);
    final canCost = policy.can(InventoryFunctionKeys.productsCostPrice);
    final canLifecycle = policy.can(InventoryFunctionKeys.productsLifecycle);
    final canLookup = policy.can(InventoryFunctionKeys.productsLookup);
    final productLimit = policy.planLimits['products'];

    final products = widget.snapshot.products.where((row) {
      final isActive = InventoryService.number(row['is_active'] ?? 1) == 1;
      if (_statusFilter == 'active' && !isActive) return false;
      if (_statusFilter == 'inactive' && isActive) return false;
      if (_categoryFilter.isNotEmpty &&
          '${row['category_code'] ?? ''}' != _categoryFilter) {
        return false;
      }
      final query = _search.toLowerCase();
      return '${row['item_name']} ${row['item_code']} ${row['barcode'] ?? ''} ${row['category_name'] ?? ''}'
          .toLowerCase()
          .contains(query);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      onChanged: (text) => setState(() => _search = text),
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Filter products by name / code / barcode',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (canCreate)
                    FilledButton.icon(
                      onPressed: widget.snapshot.units.isEmpty
                          ? null
                          : () => _editProduct(),
                      icon: const Icon(Icons.add),
                      label: const Text('Add'),
                    ),
                ],
              ),
              if (canLookup) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _barcodeLookup,
                        onSubmitted: (_) => _runBarcodeLookup(),
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.qr_code_scanner_outlined),
                          hintText: 'Canonical product / barcode lookup',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: _runBarcodeLookup,
                      child: const Text('Lookup'),
                    ),
                  ],
                ),
                if (_lookupMessage != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _lookupMessage!,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 6),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final opt in const [
                      ('active', 'Active'),
                      ('inactive', 'Inactive'),
                      ('all', 'All'),
                    ]) ...[
                      ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(opt.$2),
                        selected: _statusFilter == opt.$1,
                        onSelected: (_) =>
                            setState(() => _statusFilter = opt.$1),
                      ),
                      const SizedBox(width: 6),
                    ],
                    if (widget.snapshot.categories.isNotEmpty)
                      DropdownButton<String>(
                        value: _categoryFilter,
                        isDense: true,
                        items: [
                          const DropdownMenuItem(
                            value: '',
                            child: Text('All categories'),
                          ),
                          for (final c in widget.snapshot.categories)
                            DropdownMenuItem(
                              value: '${c['category_code']}',
                              child: Text('${c['name']}'),
                            ),
                        ],
                        onChanged: (v) =>
                            setState(() => _categoryFilter = v ?? ''),
                      ),
                    if (productLimit != null) ...[
                      const SizedBox(width: 10),
                      Text(
                        'Quota: ${widget.snapshot.products.length}/$productLimit',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        if (widget.snapshot.units.isEmpty)
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              'Create a Unit in Categories & Units before adding products.',
            ),
          ),
        Expanded(
          child: products.isEmpty
              ? const Center(child: Text('No matching products in this tenant.'))
              : ListView.builder(
                  itemCount: products.length,
                  itemBuilder: (context, index) {
                    final row = products[index];
                    final isActive =
                        InventoryService.number(row['is_active'] ?? 1) == 1;
                    final price = row['branch_item_id'] == null
                        ? 'Branch price not set'
                        : '${canSell ? 'Sell ${InventoryService.rupees(InventoryService.number(row['selling_price_paise']))}' : 'Sell hidden'}'
                              ' · ${canCost ? 'Cost ${InventoryService.rupees(InventoryService.number(row['cost_price_paise']))}' : 'Cost hidden'}';
                    return Card(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      child: ListTile(
                        leading: Icon(
                          isActive
                              ? Icons.inventory_2_outlined
                              : Icons.archive_outlined,
                          color: isActive
                              ? null
                              : Theme.of(context).colorScheme.outline,
                        ),
                        title: Text(
                          '${row['item_name']}${isActive ? '' : ' (Inactive)'}',
                        ),
                        subtitle: Text(
                          '${row['item_code']} · ${row['category_name'] ?? 'Uncategorized'}'
                          ' · ${row['unit_code']}\n$price'
                          '${row['barcode'] == null ? '' : '\nBarcode: ${row['barcode']}'}',
                        ),
                        isThreeLine: true,
                        trailing: PopupMenuButton<String>(
                          tooltip: 'Manage product',
                          onSelected: (choice) {
                            if (choice == 'details') _editProduct(row);
                            if (choice == 'price') _editPrice(row);
                            if (choice == 'lifecycle') _toggleLifecycle(row);
                            if (choice == 'label') _showBarcodeLabel(row);
                          },
                          itemBuilder: (_) => [
                            if (canCreate)
                              const PopupMenuItem(
                                value: 'details',
                                child: Text('Edit product'),
                              ),
                            if (canSell || canCost)
                              const PopupMenuItem(
                                value: 'price',
                                child: Text('Price / reorder level'),
                              ),
                            const PopupMenuItem(
                              value: 'label',
                              child: Text('Barcode label preview'),
                            ),
                            if (canLifecycle)
                              PopupMenuItem(
                                value: 'lifecycle',
                                child: Text(
                                  isActive
                                      ? 'Deactivate product'
                                      : 'Reactivate product',
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
