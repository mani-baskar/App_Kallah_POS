import 'package:flutter/material.dart';

import '../../core/common/dropdown_suggestion/dropdown_suggestion_engine.dart';
import '../../core/common/image_process/image_process_engine.dart';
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
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _CategoryDialog(
        existing: existing,
        categories: widget.snapshot.categories,
        service: widget.service,
      ),
    );
    if (saved == true && mounted) {
      widget.onSaved();
    }
  }

  Future<void> _editUnit([Map<String, Object?>? existing]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _UnitDialog(
        existing: existing,
        service: widget.service,
      ),
    );
    if (saved == true && mounted) {
      widget.onSaved();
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
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ConversionDialog(
        products: widget.snapshot.products,
        units: widget.snapshot.units,
        service: widget.service,
      ),
    );
    if (saved == true && mounted) {
      widget.onSaved();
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

  Future<void> _confirmAndDeleteCategory(Map<String, Object?> category) async {
    final name = '${category['name'] ?? 'this category'}';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Category?'),
        content: Text(
          'Delete "$name"? It will be hidden across all devices (products in this category will move to Uncategorized, and database records stay safe).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.service.deleteCategory(
        categoryId: InventoryService.number(category['category_id']),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Category "$name" deleted across all devices.')),
      );
      widget.onSaved();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Delete failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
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
      padding: const EdgeInsets.fromLTRB(15, 16, 15, 30),
      children: [
        if (canLookup) ...[
          TextField(
            onChanged: (v) => setState(() => _lookupQuery = v),
            decoration: InputDecoration(
               prefixIcon: Icon(Icons.search, color: colors.primary),
               hintText: 'Master lookup (categories & units)',
               isDense: true,
               filled: true,
               fillColor: colors.surfaceContainerLow,
               contentPadding: const EdgeInsets.symmetric(
                 horizontal: 15, vertical: 17,
               ),
               enabledBorder: OutlineInputBorder(
                 borderRadius: BorderRadius.circular(19),
                 borderSide: BorderSide(color: colors.outlineVariant),
               ),
               border: OutlineInputBorder(
                 borderRadius: BorderRadius.circular(19),
               ),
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
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              FilledButton.icon(
                onPressed: () => _editCategory(),
                icon: const Icon(Icons.add),
                label: const Text('Category'),
                 style: FilledButton.styleFrom(
                   shape: const StadiumBorder(),
                   minimumSize: const Size(110, 46),
                 ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          if (categories.isEmpty)
            const ListTile(title: Text('No categories yet'))
          else
            for (final category in categories)
              Card(
                margin: const EdgeInsets.only(bottom: 11),
                elevation: 1.2,
                shadowColor: colors.primary.withValues(alpha: 0.12),
                color: colors.primaryContainer.withValues(alpha: 0.25),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(21),
                  side: BorderSide(color: colors.outlineVariant),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 9,
                  ),
                  leading: EntityImageAvatar(
                    entityKind: 'category',
                    entityUid: '${category['category_uid'] ?? ''}',
                    label: '${category['name'] ?? ''}',
                    size: 49,
                    inactive: InventoryService.number(category['is_active'] ?? 1) != 1,
                  ),
                  title: Text(
                    '${category['name']}'
                    '${InventoryService.number(category['is_active'] ?? 1) == 1 ? '' : ' (Inactive)'}',
                  ),
                  subtitle: Text(
                    '${category['category_code']}'
                    '${category['parent_name'] != null ? ' · Parent: ${category['parent_name']}' : ''}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        tooltip: 'Edit category',
                        style: IconButton.styleFrom(
                          backgroundColor: colors.surfaceContainerLow,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                        onPressed: () => _editCategory(category),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        key: ValueKey(
                          'delete-category-${category['category_id']}',
                        ),
                        icon: Icon(Icons.delete_outline, color: colors.error),
                        tooltip: 'Delete category',
                        style: IconButton.styleFrom(
                          backgroundColor: colors.errorContainer.withValues(
                            alpha: 0.35,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(13),
                          ),
                        ),
                        onPressed: () => _confirmAndDeleteCategory(category),
                      ),
                    ],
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
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              FilledButton.icon(
                onPressed: () => _editUnit(),
                icon: const Icon(Icons.add),
                label: const Text('Unit'),
                 style: FilledButton.styleFrom(
                   shape: const StadiumBorder(),
                   minimumSize: const Size(90, 46),
                 ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          if (units.isEmpty)
            const ListTile(title: Text('No units yet'))
          else
            for (final unit in units)
              Card(
                margin: const EdgeInsets.only(bottom: 11),
                elevation: 1.2,
                shadowColor: colors.primary.withValues(alpha: 0.12),
                color: colors.tertiaryContainer.withValues(alpha: 0.24),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(21),
                  side: BorderSide(color: colors.outlineVariant),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 9,
                  ),
                  leading: Container(
                    width: 49,
                    height: 49,
                    decoration: BoxDecoration(
                      color: colors.tertiaryContainer,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Icon(Icons.straighten_outlined,
                        color: colors.tertiary),
                  ),
                  title: Text(
                    '${unit['unit_name']}'
                    '${InventoryService.number(unit['is_active'] ?? 1) == 1 ? '' : ' (Inactive)'}',
                  ),
                  subtitle: Text(
                    '${unit['unit_code']} · up to ${unit['decimal_precision']} decimals',
                  ),
                  trailing: IconButton(
                    tooltip: 'Edit unit',
                     style: IconButton.styleFrom(
                       backgroundColor: colors.surfaceContainerLow,
                       shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                     ),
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
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              FilledButton.icon(
                onPressed: _addConversion,
                icon: const Icon(Icons.swap_horiz),
                label: const Text('Conversion'),
                 style: FilledButton.styleFrom(
                   shape: const StadiumBorder(),
                   minimumSize: const Size(124, 46),
                 ),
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
                margin: const EdgeInsets.only(bottom: 11),
                elevation: 1.2,
                shadowColor: colors.primary.withValues(alpha: 0.12),
                color: colors.secondaryContainer.withValues(alpha: 0.24),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(21),
                  side: BorderSide(color: colors.outlineVariant),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 9,
                  ),
                  leading: Container(
                    width: 49,
                    height: 49,
                    decoration: BoxDecoration(
                      color: colors.secondaryContainer,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Icon(Icons.compare_arrows_outlined,
                        color: colors.secondary),
                  ),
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
                     style: IconButton.styleFrom(
                       backgroundColor: colors.surfaceContainerLow,
                       shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                     ),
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

class _CategoryDialog extends StatefulWidget {
  const _CategoryDialog({
    required this.existing,
    required this.categories,
    required this.service,
  });

  final Map<String, Object?>? existing;
  final List<Map<String, Object?>> categories;
  final InventoryService service;

  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  late final TextEditingController _nameField = TextEditingController(
    text: '${widget.existing?['name'] ?? ''}',
  );
  late int? _parentId = widget.existing?['parent_category_id'] as int?;
  late bool _isActive =
      InventoryService.number(widget.existing?['is_active'] ?? 1) == 1;
  late final String _imageUid =
      '${widget.existing?['category_uid'] ?? 'draft_cat_${DateTime.now().microsecondsSinceEpoch}'}';
  bool _hasPickedImage = false;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameField.addListener(_onNameChanged);
  }

  void _onNameChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _nameField.removeListener(_onNameChanged);
    _nameField.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final selfId = widget.existing == null
          ? null
          : InventoryService.number(widget.existing!['category_id']);
      final savedId = await widget.service.saveCategory(
        categoryId: selfId,
        name: _nameField.text.trim(),
        parentCategoryId: _parentId,
        isActive: _isActive,
      );
      if (_hasPickedImage && widget.existing == null) {
        final db = await widget.service.database.open();
        final rows = await db.query(
          'mst_categories',
          columns: ['category_uid'],
          where: 'category_id=?',
          whereArgs: [savedId],
          limit: 1,
        );
        if (rows.isNotEmpty) {
          final realUid = '${rows.single['category_uid'] ?? ''}';
          if (realUid.isNotEmpty) {
            await ImageProcessEngine.instance.promoteDraft(
              entityKind: 'category',
              fromUid: _imageUid,
              toUid: realUid,
            );
          }
        }
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final selfId = widget.existing == null
        ? null
        : InventoryService.number(widget.existing!['category_id']);
    return AlertDialog(
      title: Text(widget.existing == null ? 'Add category' : 'Edit category'),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SmartSuggestionField(
                controller: _nameField,
                database: widget.service.database,
                kind: 'category',
                labelText: 'Category name *',
                autofocus: true,
              ),
              const SizedBox(height: 10),
              EntityImagePickerField(
                entityKind: 'category',
                entityUid: _imageUid,
                label: _nameField.text,
                labelController: _nameField,
                onChanged: (img) => _hasPickedImage = img != null,
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<int?>(
                initialValue: _parentId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Parent category (optional)',
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('Top-level category'),
                  ),
                  for (final c in widget.categories)
                    if (InventoryService.number(c['category_id']) != selfId)
                      DropdownMenuItem<int?>(
                        value: InventoryService.number(c['category_id']),
                        child: Text('${c['name']}'),
                      ),
                ],
                onChanged: (v) => setState(() => _parentId = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Active'),
                value: _isActive,
                onChanged: (v) => setState(() => _isActive = v),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving...' : 'Save'),
        ),
      ],
    );
  }
}

class _UnitDialog extends StatefulWidget {
  const _UnitDialog({required this.existing, required this.service});

  final Map<String, Object?>? existing;
  final InventoryService service;

  @override
  State<_UnitDialog> createState() => _UnitDialogState();
}

class _UnitDialogState extends State<_UnitDialog> {
  late final TextEditingController _nameField = TextEditingController(
    text: '${widget.existing?['unit_name'] ?? ''}',
  );
  late final TextEditingController _codeField = TextEditingController(
    text: '${widget.existing?['unit_code'] ?? ''}',
  );
  late int _precision = InventoryService.number(
    widget.existing?['decimal_precision'] ?? 3,
  );
  late bool _isActive =
      InventoryService.number(widget.existing?['is_active'] ?? 1) == 1;
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _nameField.dispose();
    _codeField.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.saveUnit(
        unitId: widget.existing == null
            ? null
            : InventoryService.number(widget.existing!['unit_id']),
        unitCode: _codeField.text.trim(),
        unitName: _nameField.text.trim(),
        decimalPrecision: _precision,
        isActive: _isActive,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.existing == null ? 'Add unit' : 'Edit unit'),
    content: SingleChildScrollView(
      child: SizedBox(
        width: 390,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameField,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Unit name * (e.g. Kilogram)',
              ),
            ),
            TextField(
              controller: _codeField,
              readOnly: widget.existing != null,
              decoration: const InputDecoration(
                labelText: 'Short symbol (optional, e.g. KG)',
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<int>(
              initialValue: _precision,
              decoration: const InputDecoration(
                labelText: 'Decimal precision (0–3)',
              ),
              items: const [
                DropdownMenuItem(value: 0, child: Text('0 (Whole units)')),
                DropdownMenuItem(value: 1, child: Text('1 decimal')),
                DropdownMenuItem(value: 2, child: Text('2 decimals')),
                DropdownMenuItem(value: 3, child: Text('3 decimals')),
              ],
              onChanged: (v) => setState(() => _precision = v ?? 3),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Active'),
              value: _isActive,
              onChanged: (v) => setState(() => _isActive = v),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _saving ? null : _save,
        child: Text(_saving ? 'Saving...' : 'Save'),
      ),
    ],
  );
}

class _ConversionDialog extends StatefulWidget {
  const _ConversionDialog({
    required this.products,
    required this.units,
    required this.service,
  });

  final List<Map<String, Object?>> products;
  final List<Map<String, Object?>> units;
  final InventoryService service;

  @override
  State<_ConversionDialog> createState() => _ConversionDialogState();
}

class _ConversionDialogState extends State<_ConversionDialog> {
  late int _itemId = InventoryService.number(widget.products.first['item_id']);
  late String _fromUid = '${widget.units.first['unit_uid']}';
  late String _toUid = '${widget.units[1]['unit_uid']}';
  final _numField = TextEditingController(text: '12');
  final _denField = TextEditingController(text: '1');
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _numField.dispose();
    _denField.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.saveUnitConversion(
        itemId: _itemId,
        fromUnitUid: _fromUid,
        toUnitUid: _toUid,
        numerator: int.parse(_numField.text.trim()),
        denominator: int.parse(_denField.text.trim()),
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Add unit conversion'),
    content: SingleChildScrollView(
      child: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<int>(
              initialValue: _itemId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Product *'),
              items: [
                for (final p in widget.products)
                  DropdownMenuItem(
                    value: InventoryService.number(p['item_id']),
                    child: Text('${p['item_name']}'),
                  ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _itemId = v);
              },
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _fromUid,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'From unit (e.g. BOX) *',
              ),
              items: [
                for (final u in widget.units)
                  DropdownMenuItem(
                    value: '${u['unit_uid']}',
                    child: Text('${u['unit_name']} (${u['unit_code']})'),
                  ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _fromUid = v);
              },
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _toUid,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'To base unit (e.g. PCS) *',
              ),
              items: [
                for (final u in widget.units)
                  DropdownMenuItem(
                    value: '${u['unit_uid']}',
                    child: Text('${u['unit_name']} (${u['unit_code']})'),
                  ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _toUid = v);
              },
            ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _numField,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Numerator *'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _denField,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Denominator *',
                    ),
                  ),
                ),
              ],
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _saving ? null : _save,
        child: Text(_saving ? 'Saving...' : 'Save rule'),
      ),
    ],
  );
}
