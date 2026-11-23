import 'package:flutter/material.dart';

import 'inventory_service.dart';

/// Categories, Units & Rational Unit Conversions covering all 4 canonical
/// `inventory.categories_units.*` functions: list_categories, list_units,
/// master_lookup, and unit_conversion.
class InventoryCategoriesUnitsPage extends StatefulWidget {
  const InventoryCategoriesUnitsPage({
    super.key,
    required this.snapshot,
    required this.service,
    required this.onSaved,
  });

  final InventorySnapshot snapshot;
  final InventoryService service;
  final VoidCallback onSaved;

  @override
  State<InventoryCategoriesUnitsPage> createState() =>
      _InventoryCategoriesUnitsPageState();
}

class _InventoryCategoriesUnitsPageState
    extends State<InventoryCategoriesUnitsPage> {
  String _lookupQuery = '';

  Future<void> _editCategory([Map<String, Object?>? existing]) async {
    final codeField = TextEditingController(
      text: '${existing?['category_code'] ?? ''}',
    );
    final nameField = TextEditingController(text: '${existing?['name'] ?? ''}');
    final sortField = TextEditingController(
      text: '${existing?['sort_order'] ?? 0}',
    );
    final selfId = existing == null
        ? null
        : InventoryService.number(existing['category_id']);
    int? parentId = existing?['parent_category_id'] as int?;
    var isActive = InventoryService.number(existing?['is_active'] ?? 1) == 1;
    String? error;
    var saving = false;
    try {
      await showDialog<void>(
        context: context,
        builder: (dialog) => StatefulBuilder(
          builder: (dialog, update) => AlertDialog(
            title: Text(existing == null ? 'Add category' : 'Edit category'),
            content: SingleChildScrollView(
              child: SizedBox(
                width: 400,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: codeField,
                      readOnly: existing != null,
                      decoration: const InputDecoration(labelText: 'Code *'),
                    ),
                    TextField(
                      controller: nameField,
                      decoration: const InputDecoration(labelText: 'Name *'),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<int?>(
                      initialValue: parentId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Parent category (optional)',
                      ),
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('Top-level category'),
                        ),
                        for (final c in widget.snapshot.categories)
                          if (InventoryService.number(c['category_id']) !=
                              selfId)
                            DropdownMenuItem<int?>(
                              value: InventoryService.number(c['category_id']),
                              child: Text('${c['name']} (${c['category_code']})'),
                            ),
                      ],
                      onChanged: (v) => update(() => parentId = v),
                    ),
                    TextField(
                      controller: sortField,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Sort order'),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Active'),
                      value: isActive,
                      onChanged: (v) => update(() => isActive = v),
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
                          await widget.service.saveCategory(
                            categoryId: selfId,
                            categoryCode: codeField.text.trim(),
                            name: nameField.text.trim(),
                            parentCategoryId: parentId,
                            sortOrder: int.tryParse(sortField.text.trim()) ?? 0,
                            isActive: isActive,
                          );
                          if (dialog.mounted) Navigator.pop(dialog);
                          widget.onSaved();
                        } catch (e) {
                          if (dialog.mounted) update(() => error = e.toString());
                        } finally {
                          if (dialog.mounted) update(() => saving = false);
                        }
                      },
                child: Text(saving ? 'Saving...' : 'Save'),
              ),
            ],
          ),
        ),
      );
    } finally {
      codeField.dispose();
      nameField.dispose();
      sortField.dispose();
    }
  }

  Future<void> _editUnit([Map<String, Object?>? existing]) async {
    final codeField = TextEditingController(
      text: '${existing?['unit_code'] ?? ''}',
    );
    final nameField = TextEditingController(
      text: '${existing?['unit_name'] ?? ''}',
    );
    var precision = InventoryService.number(existing?['decimal_precision'] ?? 3);
    var isActive = InventoryService.number(existing?['is_active'] ?? 1) == 1;
    String? error;
    var saving = false;
    try {
      await showDialog<void>(
        context: context,
        builder: (dialog) => StatefulBuilder(
          builder: (dialog, update) => AlertDialog(
            title: Text(existing == null ? 'Add unit' : 'Edit unit'),
            content: SizedBox(
              width: 390,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: codeField,
                    readOnly: existing != null,
                    decoration: const InputDecoration(labelText: 'Code *'),
                  ),
                  TextField(
                    controller: nameField,
                    decoration: const InputDecoration(labelText: 'Name *'),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<int>(
                    initialValue: precision,
                    decoration: const InputDecoration(
                      labelText: 'Decimal precision (0–3)',
                    ),
                    items: const [
                      DropdownMenuItem(value: 0, child: Text('0 (Whole units)')),
                      DropdownMenuItem(value: 1, child: Text('1 decimal')),
                      DropdownMenuItem(value: 2, child: Text('2 decimals')),
                      DropdownMenuItem(value: 3, child: Text('3 decimals')),
                    ],
                    onChanged: (v) => update(() => precision = v ?? 3),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active'),
                    value: isActive,
                    onChanged: (v) => update(() => isActive = v),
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
                          await widget.service.saveUnit(
                            unitId: existing == null
                                ? null
                                : InventoryService.number(existing['unit_id']),
                            unitCode: codeField.text.trim(),
                            unitName: nameField.text.trim(),
                            decimalPrecision: precision,
                            isActive: isActive,
                          );
                          if (dialog.mounted) Navigator.pop(dialog);
                          widget.onSaved();
                        } catch (e) {
                          if (dialog.mounted) update(() => error = e.toString());
                        } finally {
                          if (dialog.mounted) update(() => saving = false);
                        }
                      },
                child: Text(saving ? 'Saving...' : 'Save'),
              ),
            ],
          ),
        ),
      );
    } finally {
      codeField.dispose();
      nameField.dispose();
    }
  }

  Future<void> _addConversion() async {
    if (widget.snapshot.products.isEmpty || widget.snapshot.units.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Need at least 1 product and 2 units for conversions.'),
        ),
      );
      return;
    }
    var itemId = InventoryService.number(widget.snapshot.products.first['item_id']);
    var fromUid = '${widget.snapshot.units.first['unit_uid']}';
    var toUid = '${widget.snapshot.units[1]['unit_uid']}';
    final numField = TextEditingController(text: '12');
    final denField = TextEditingController(text: '1');
    String? error;
    var saving = false;
    try {
      await showDialog<void>(
        context: context,
        builder: (dialog) => StatefulBuilder(
          builder: (dialog, update) => AlertDialog(
            title: const Text('Add unit conversion'),
            content: SingleChildScrollView(
              child: SizedBox(
                width: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<int>(
                      initialValue: itemId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Product *'),
                      items: [
                        for (final p in widget.snapshot.products)
                          DropdownMenuItem(
                            value: InventoryService.number(p['item_id']),
                            child: Text('${p['item_name']} (${p['item_code']})'),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) update(() => itemId = v);
                      },
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: fromUid,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'From unit (e.g. BOX) *',
                      ),
                      items: [
                        for (final u in widget.snapshot.units)
                          DropdownMenuItem(
                            value: '${u['unit_uid']}',
                            child: Text('${u['unit_name']} (${u['unit_code']})'),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) update(() => fromUid = v);
                      },
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: toUid,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'To base unit (e.g. PCS) *',
                      ),
                      items: [
                        for (final u in widget.snapshot.units)
                          DropdownMenuItem(
                            value: '${u['unit_uid']}',
                            child: Text('${u['unit_name']} (${u['unit_code']})'),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) update(() => toUid = v);
                      },
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: numField,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Numerator *',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: denField,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Denominator *',
                            ),
                          ),
                        ),
                      ],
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
                          await widget.service.saveUnitConversion(
                            itemId: itemId,
                            fromUnitUid: fromUid,
                            toUnitUid: toUid,
                            numerator: int.parse(numField.text.trim()),
                            denominator: int.parse(denField.text.trim()),
                          );
                          if (dialog.mounted) Navigator.pop(dialog);
                          widget.onSaved();
                        } catch (e) {
                          if (dialog.mounted) update(() => error = e.toString());
                        } finally {
                          if (dialog.mounted) update(() => saving = false);
                        }
                      },
                child: Text(saving ? 'Saving...' : 'Save rule'),
              ),
            ],
          ),
        ),
      );
    } finally {
      numField.dispose();
      denField.dispose();
    }
  }

  Future<void> _archiveConversion(Map<String, Object?> conv) async {
    try {
      await widget.service.saveUnitConversion(
        recordUid: '${conv['record_uid']}',
        itemId: InventoryService.number(conv['item_id']),
        fromUnitUid: '${conv['from_unit_uid']}',
        toUnitUid: '${conv['to_unit_uid']}',
        numerator: InventoryService.number(conv['numerator']),
        denominator: InventoryService.number(conv['denominator']),
        archive: true,
      );
      widget.onSaved();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not archive rule: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final policy = widget.snapshot.policy;
    final canCat = policy.can(InventoryFunctionKeys.categoriesList);
    final canUnit = policy.can(InventoryFunctionKeys.unitsList);
    final canConv = policy.can(InventoryFunctionKeys.unitConversion);
    final canLookup = policy.can(InventoryFunctionKeys.masterLookup);

    final q = _lookupQuery.trim().toLowerCase();
    final categories = widget.snapshot.categories
        .where(
          (c) =>
              q.isEmpty ||
              '${c['name']} ${c['category_code']} ${c['parent_name'] ?? ''}'
                  .toLowerCase()
                  .contains(q),
        )
        .toList();
    final units = widget.snapshot.units
        .where(
          (u) =>
              q.isEmpty ||
              '${u['unit_name']} ${u['unit_code']}'.toLowerCase().contains(q),
        )
        .toList();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        if (canLookup) ...[
          TextField(
            onChanged: (v) => setState(() => _lookupQuery = v),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Master lookup (categories & units)',
              isDense: true,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (canCat) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  'Categories (${categories.length})',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: () => _editCategory(),
                icon: const Icon(Icons.add),
                label: const Text('Category'),
              ),
            ],
          ),
          const SizedBox(height: 5),
          if (categories.isEmpty)
            const ListTile(title: Text('No categories yet'))
          else
            for (final category in categories)
              Card(
                child: ListTile(
                  leading: Icon(
                    category['parent_category_id'] != null
                        ? Icons.subdirectory_arrow_right
                        : Icons.category_outlined,
                  ),
                  title: Text(
                    '${category['name']}'
                    '${InventoryService.number(category['is_active'] ?? 1) == 1 ? '' : ' (Inactive)'}',
                  ),
                  subtitle: Text(
                    '${category['category_code']}'
                    '${category['parent_name'] != null ? ' · Parent: ${category['parent_name']}' : ''}'
                    ' · Order ${category['sort_order'] ?? 0}',
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    tooltip: 'Edit category',
                    onPressed: () => _editCategory(category),
                  ),
                ),
              ),
          const SizedBox(height: 16),
        ],
        if (canUnit) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  'Units (${units.length})',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: () => _editUnit(),
                icon: const Icon(Icons.add),
                label: const Text('Unit'),
              ),
            ],
          ),
          const SizedBox(height: 5),
          if (units.isEmpty)
            const ListTile(title: Text('No units yet'))
          else
            for (final unit in units)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.straighten_outlined),
                  title: Text(
                    '${unit['unit_name']}'
                    '${InventoryService.number(unit['is_active'] ?? 1) == 1 ? '' : ' (Inactive)'}',
                  ),
                  subtitle: Text(
                    '${unit['unit_code']} · up to ${unit['decimal_precision']} decimals',
                  ),
                  trailing: IconButton(
                    tooltip: 'Edit unit',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _editUnit(unit),
                  ),
                ),
              ),
          const SizedBox(height: 16),
        ],
        if (canConv) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  'Unit Conversions (${widget.snapshot.unitConversions.length})',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: _addConversion,
                icon: const Icon(Icons.swap_horiz),
                label: const Text('Conversion'),
              ),
            ],
          ),
          const SizedBox(height: 5),
          if (widget.snapshot.unitConversions.isEmpty)
            const ListTile(
              title: Text('No unit conversion rules configured yet.'),
            )
          else
            for (final conv in widget.snapshot.unitConversions)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.compare_arrows_outlined),
                  title: Text(
                    '${conv['item_name']} (${conv['item_code']})',
                  ),
                  subtitle: Text(
                    '1 ${conv['from_unit_code']} = '
                    '${conv['numerator']}/${conv['denominator']} ${conv['to_unit_code']} '
                    '(1000 milli → ${InventoryService.quantity(InventoryService.convertQuantityMilli(qtyMilli: 1000, numerator: InventoryService.number(conv['numerator']), denominator: InventoryService.number(conv['denominator'])))} ${conv['to_unit_code']})',
                  ),
                  trailing: IconButton(
                    tooltip: 'Archive conversion rule',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _archiveConversion(conv),
                  ),
                ),
              ),
        ],
      ],
    );
  }
}
