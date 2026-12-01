import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/common/dropdown_suggestion/dropdown_suggestion_engine.dart';
import '../../core/common/image_process/image_process_engine.dart';
import 'inventory_service.dart';
import '../../core/common/barcode/barcode_engine.dart';
import '../../core/common/scan/scan_engine.dart';
import '../../core/common/document_share/document_share_engine.dart';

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
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _maybeOpenFocusedPrice(),
    );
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
      } else if (exact.length > 1) {
        setState(
          () => _lookupMessage =
              'Barcode matches multiple products. Review product assignments.',
        );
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
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ProductDialog(
        product: product,
        units: widget.snapshot.units,
        categories: widget.snapshot.categories,
        service: widget.service,
      ),
    );
    if (saved == true && mounted) {
      widget.onSaved();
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
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _BranchPricingDialog(
        product: product,
        policy: policy,
        canSell: canSell,
        canCost: canCost,
        canThreshold: canThreshold,
        service: widget.service,
      ),
    );
    if (saved == true && mounted) {
      widget.onSaved();
    }
  }

  Future<void> _toggleLifecycle(Map<String, Object?> product) async {
    final currentlyActive =
        InventoryService.number(product['is_active'] ?? 1) == 1;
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
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Lifecycle update failed: $e')));
    }
  }

  Future<void> _authorize(String key) async {
    final policy = await widget.service.loadPolicy();
    if (!policy.can(key)) throw StateError('Permission denied for $key');
  }

  Future<void> _scan() async {
    try {
      final code = await ScanEngine.scan(
        context: context,
        authorize: () => _authorize(InventoryFunctionKeys.productsLookup),
      );
      if (code == null || !mounted) return;
      _barcodeLookup.text = code;
      await _runBarcodeLookup();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  Future<void> _shareProductImage(
    Map<String, Object?> product,
    ShareDestination destination,
  ) async {
    try {
      await _authorize(InventoryFunctionKeys.productsLifecycle);
      final image = await ImageProcessEngine.instance.resolveExisting(
        entityKind: 'product',
        entityUid: product['item_uid'].toString(),
      );
      if (image == null) throw StateError('Upload a product image first');
      final bytes = await File(image.preferredThumbPath).readAsBytes();
      await DocumentShareEngine.share(
        bytes: bytes,
        name: 'Product_${product['item_id']}',
        mimeType: 'image/png',
        destination: destination,
        caption: product['item_name'].toString(),
        authorize: () => _authorize(InventoryFunctionKeys.productsLifecycle),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  Future<void> _showBarcodeLabel(Map<String, Object?> product) async {
    try {
      await _authorize(InventoryFunctionKeys.productsLifecycle);
      final preview = widget.service.buildBarcodeLabelPreview(
        product,
        widget.snapshot.policy,
      );
      if (!mounted) return;
      await BarcodeEngine.previewLabel(
        context: context,
        value: preview['barcode'].toString(),
        title: preview['item_name'].toString(),
        businessName: preview['branch_name'].toString(),
        price:
            widget.snapshot.policy.can(
              InventoryFunctionKeys.productsSellingPrice,
            )
            ? preview['selling_price'].toString().replaceAll('₹', 'INR ')
            : null,
        authorize: () => _authorize(InventoryFunctionKeys.productsLifecycle),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    }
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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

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
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Products',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      onChanged: (text) => setState(() => _search = text),
                      decoration: InputDecoration(
                        prefixIcon: Icon(Icons.search, color: colors.primary),
                        hintText: 'Filter products by name / code / barcode',
                        isDense: true,
                        filled: true,
                        fillColor: colors.surfaceContainerLow,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 15,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: BorderSide(color: colors.outlineVariant),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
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
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(78, 50),
                        padding: const EdgeInsets.symmetric(horizontal: 17),
                        shape: const StadiumBorder(),
                      ),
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
                        decoration: InputDecoration(
                          prefixIcon: Icon(
                            Icons.qr_code_scanner_outlined,
                            color: colors.primary,
                          ),
                          suffixIcon: IconButton(
                            tooltip: 'Scan barcode / QR',
                            onPressed: _scan,
                            icon: const Icon(Icons.camera_alt_outlined),
                          ),
                          hintText: 'Canonical product / barcode lookup',
                          isDense: true,
                          filled: true,
                          fillColor: colors.surfaceContainerLow,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 15,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide(
                              color: colors.outlineVariant,
                            ),
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: _runBarcodeLookup,
                      child: const Text('Lookup'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(88, 50),
                        shape: const StadiumBorder(),
                      ),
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
                        labelStyle: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        side: BorderSide(color: colors.outlineVariant),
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
              ? Center(
                  child: Container(
                    margin: const EdgeInsets.all(14),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 28,
                    ),
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: colors.primaryContainer.withValues(alpha: 0.24),
                      border: Border.all(color: colors.outlineVariant),
                      borderRadius: BorderRadius.circular(21),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.inventory_2_outlined,
                          size: 45,
                          color: colors.primary,
                        ),
                        const SizedBox(height: 12),
                        const Text('No matching products in this tenant.'),
                      ],
                    ),
                  ),
                )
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
                        horizontal: 14,
                        vertical: 6,
                      ),
                      elevation: 1.5,
                      shadowColor: colors.primary.withValues(alpha: 0.12),
                      color: index.isEven
                          ? colors.primaryContainer.withValues(alpha: 0.26)
                          : colors.tertiaryContainer.withValues(alpha: 0.22),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(21),
                        side: BorderSide(
                          color: colors.outlineVariant.withValues(alpha: 0.8),
                        ),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        leading: EntityImageAvatar(
                          entityKind: 'product',
                          entityUid: '${row['item_uid'] ?? ''}',
                          label:
                              '${row['item_name'] ?? ''} ${row['category_name'] ?? ''}',
                          size: 48,
                          inactive: !isActive,
                        ),
                        title: Text(
                          '${row['item_name']}${isActive ? '' : ' (Inactive)'}',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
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
                            if (choice == 'whatsapp') {
                              _shareProductImage(
                                row,
                                ShareDestination.whatsApp,
                              );
                            }
                            if (choice == 'instagram') {
                              _shareProductImage(
                                row,
                                ShareDestination.instagramPost,
                              );
                            }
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
                            if (canLifecycle)
                              const PopupMenuItem(
                                value: 'label',
                                child: Text('Barcode label preview'),
                              ),
                            if (canLifecycle) ...[
                              const PopupMenuItem(
                                value: 'whatsapp',
                                child: Text('WhatsApp product image'),
                              ),
                              if (Platform.isAndroid)
                                const PopupMenuItem(
                                  value: 'instagram',
                                  child: Text('Instagram product image'),
                                ),
                            ],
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

class _ProductDialog extends StatefulWidget {
  const _ProductDialog({
    required this.product,
    required this.units,
    required this.categories,
    required this.service,
  });

  final Map<String, Object?>? product;
  final List<Map<String, Object?>> units;
  final List<Map<String, Object?>> categories;
  final InventoryService service;

  @override
  State<_ProductDialog> createState() => _ProductDialogState();
}

class _ProductDialogState extends State<_ProductDialog> {
  late final TextEditingController _name = TextEditingController(
    text: '${widget.product?['item_name'] ?? ''}',
  );
  late final TextEditingController _barcode = TextEditingController(
    text: '${widget.product?['barcode'] ?? ''}',
  );
  late final TextEditingController _description = TextEditingController(
    text: '${widget.product?['description'] ?? ''}',
  );
  late final List<Map<String, Object?>> _activeUnits = widget.units
      .where((u) => InventoryService.number(u['is_active'] ?? 1) == 1)
      .toList();
  late String _unit;
  late String _category;
  late final String _imageUid =
      '${widget.product?['item_uid'] ?? 'draft_prd_${DateTime.now().microsecondsSinceEpoch}'}';
  bool _hasPickedImage = false;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name.addListener(_onNameChanged);
    final savedUnit = '${widget.product?['unit_code'] ?? ''}';
    final savedCategory = '${widget.product?['category_code'] ?? ''}';
    _unit = _activeUnits.any((row) => row['unit_code'] == savedUnit)
        ? savedUnit
        : (_activeUnits.isNotEmpty ? '${_activeUnits.first['unit_code']}' : '');
    _category =
        widget.categories.any((row) => row['category_code'] == savedCategory)
        ? savedCategory
        : '';
  }

  void _onNameChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _name.removeListener(_onNameChanged);
    _name.dispose();
    _barcode.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final savedId = await widget.service.saveProduct(
        itemId: widget.product == null
            ? null
            : InventoryService.number(widget.product!['item_id']),
        itemName: _name.text.trim(),
        unitCode: _unit,
        categoryCode: _category,
        barcode: _barcode.text.trim(),
        description: _description.text.trim(),
      );
      if (_hasPickedImage && widget.product == null) {
        final db = await widget.service.database.open();
        final rows = await db.query(
          'mst_items',
          columns: ['item_uid'],
          where: 'item_id=?',
          whereArgs: [savedId],
          limit: 1,
        );
        if (rows.isNotEmpty) {
          final realUid = '${rows.single['item_uid'] ?? ''}';
          if (realUid.isNotEmpty) {
            await ImageProcessEngine.instance.promoteDraft(
              entityKind: 'product',
              fromUid: _imageUid,
              toUid: realUid,
              entityName: _name.text.trim(),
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
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.product == null ? 'Add product' : 'Edit product'),
    content: SingleChildScrollView(
      child: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SmartSuggestionField(
              controller: _name,
              database: widget.service.database,
              kind: 'product',
              labelText: 'Product name *',
              autofocus: true,
            ),
            const SizedBox(height: 10),
            EntityImagePickerField(
              entityKind: 'product',
              entityUid: _imageUid,
              label: _name.text,
              labelController: _name,
              onChanged: (img) => _hasPickedImage = img != null,
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _unit.isEmpty ? null : _unit,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Unit *'),
              items: [
                for (final row in _activeUnits)
                  DropdownMenuItem(
                    value: '${row['unit_code']}',
                    child: Text(
                      '${row['unit_name']} (${row['unit_code']}, ${row['decimal_precision']} dec)',
                    ),
                  ),
              ],
              onChanged: (value) => setState(() => _unit = value ?? ''),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _category,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Category'),
              items: [
                const DropdownMenuItem(value: '', child: Text('Uncategorized')),
                for (final row in widget.categories)
                  if (InventoryService.number(row['is_active'] ?? 1) == 1)
                    DropdownMenuItem(
                      value: '${row['category_code']}',
                      child: Text(
                        row['parent_name'] != null
                            ? '${row['parent_name']} / ${row['name']}'
                            : '${row['name']}',
                      ),
                    ),
              ],
              onChanged: (value) => setState(() => _category = value ?? ''),
            ),
            TextField(
              controller: _barcode,
              decoration: const InputDecoration(
                labelText: 'Barcode / QR text (optional)',
              ),
            ),
            TextField(
              controller: _description,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
              ),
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
        child: Text(_saving ? 'Saving...' : 'Save product'),
      ),
    ],
  );
}

class _BranchPricingDialog extends StatefulWidget {
  const _BranchPricingDialog({
    required this.product,
    required this.policy,
    required this.canSell,
    required this.canCost,
    required this.canThreshold,
    required this.service,
  });

  final Map<String, Object?> product;
  final InventoryPolicySnapshot policy;
  final bool canSell;
  final bool canCost;
  final bool canThreshold;
  final InventoryService service;

  @override
  State<_BranchPricingDialog> createState() => _BranchPricingDialogState();
}

class _BranchPricingDialogState extends State<_BranchPricingDialog> {
  static String _money(Object? value) =>
      (InventoryService.number(value) / 100).toStringAsFixed(2);

  late final TextEditingController _sale = TextEditingController(
    text: _money(widget.product['selling_price_paise']),
  );
  late final TextEditingController _cost = TextEditingController(
    text: _money(widget.product['cost_price_paise']),
  );
  late final TextEditingController _reorder = TextEditingController(
    text: InventoryService.quantity(
      InventoryService.number(widget.product['reorder_level_milli']),
    ),
  );
  final TextEditingController _opening = TextEditingController();
  late bool _available =
      InventoryService.number(widget.product['is_available'] ?? 1) == 1;
  bool _saving = false;
  String? _error;

  bool get _newBranchItem => widget.product['branch_item_id'] == null;

  @override
  void dispose() {
    _sale.dispose();
    _cost.dispose();
    _reorder.dispose();
    _opening.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final openText = _opening.text.trim();
      await widget.service.saveBranchPricing(
        itemId: InventoryService.number(widget.product['item_id']),
        sellingPricePaise: widget.canSell
            ? InventoryService.parsePaise(_sale.text)
            : null,
        costPricePaise: widget.canCost
            ? InventoryService.parsePaise(_cost.text)
            : null,
        reorderLevelMilli: widget.canThreshold
            ? InventoryService.parseMilli(_reorder.text)
            : null,
        isAvailable: widget.canSell ? _available : null,
        openingQtyMilli: (_newBranchItem && openText.isNotEmpty)
            ? InventoryService.parseMilli(openText)
            : null,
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
    title: Text('Branch pricing · ${widget.product['item_name']}'),
    content: SingleChildScrollView(
      child: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _sale,
              enabled: widget.canSell,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Selling price ₹ *',
                helperText: widget.canSell ? null : 'Permission denied',
              ),
            ),
            TextField(
              controller: _cost,
              enabled: widget.canCost,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Cost price ₹ *',
                helperText: widget.canCost ? null : 'Permission denied',
              ),
            ),
            TextField(
              controller: _reorder,
              enabled: widget.canThreshold,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Reorder level *'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Available for sale in branch'),
              value: _available,
              onChanged: widget.canSell
                  ? (v) => setState(() => _available = v)
                  : null,
            ),
            if (_newBranchItem &&
                widget.policy.can(InventoryFunctionKeys.countPostAdjustment))
              TextField(
                controller: _opening,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Opening quantity (optional, once)',
                ),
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
        child: Text(_saving ? 'Saving...' : 'Save price'),
      ),
    ],
  );
}
