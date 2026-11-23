import 'package:flutter/material.dart';

import 'inventory_service.dart';

/// Stock Balance covering all 6 canonical `inventory.stock_balance.*` functions:
/// open, on_hand_quantity, sale_availability_check, negative_balance_attention,
/// available_to_transfer, and reserved_available_quantity.
class InventoryStockBalancePage extends StatefulWidget {
  const InventoryStockBalancePage({
    super.key,
    required this.snapshot,
    this.service,
    this.onSaved,
    this.onNavigateTab,
  });

  final InventorySnapshot snapshot;
  final InventoryService? service;
  final VoidCallback? onSaved;
  final void Function(String tabId, {int? itemId})? onNavigateTab;

  @override
  State<InventoryStockBalancePage> createState() =>
      _InventoryStockBalancePageState();
}

class _InventoryStockBalancePageState extends State<InventoryStockBalancePage> {
  String _search = '';
  String _filter = 'all';

  Future<void> _showAvailabilityCheck({required bool forTransfer}) async {
    final svc = widget.service;
    final stocked = widget.snapshot.stocked;
    if (svc == null || stocked.isEmpty) return;
    await showDialog<void>(
      context: context,
      builder: (_) => _AvailabilityCheckDialog(
        forTransfer: forTransfer,
        stocked: stocked,
        service: svc,
      ),
    );
  }

  Future<void> _createReservation() async {
    final svc = widget.service;
    final stocked = widget.snapshot.stocked;
    if (svc == null || stocked.isEmpty) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ReservationDialog(stocked: stocked, service: svc),
    );
    if (saved == true && mounted) {
      widget.onSaved?.call();
    }
  }

  Future<void> _updateReservation(String uid, String state) async {
    final svc = widget.service;
    if (svc == null) return;
    try {
      await svc.updateReservationState(recordUid: uid, state: state);
      widget.onSaved?.call();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Reservation update failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final policy = widget.snapshot.policy;
    final canSaleCheck = policy.can(
      InventoryFunctionKeys.balanceSaleAvailability,
    );
    final canTransferCheck = policy.can(
      InventoryFunctionKeys.balanceAvailableToTransfer,
    );
    final canReserve = policy.can(
      InventoryFunctionKeys.balanceReservedAvailable,
    );
    final canNegative = policy.can(
      InventoryFunctionKeys.balanceNegativeAttention,
    );

    final negativeItems = widget.snapshot.negativeStock;
    final activeReservations = widget.snapshot.reservations
        .where((r) => (r['state']?.toString().toUpperCase() ?? '') == 'ACTIVE')
        .toList();

    final products = widget.snapshot.stocked.where((item) {
      final qty = InventoryService.number(item['qty_milli']);
      final level = InventoryService.number(item['reorder_level_milli']);
      final matches =
          '${item['item_code']} ${item['item_name']} ${item['barcode'] ?? ''}'
              .toLowerCase()
              .contains(_search.toLowerCase());
      return matches &&
          (switch (_filter) {
            'negative' => qty < 0,
            'out' => qty <= 0,
            'low' => qty > 0 && level > 0 && qty <= level,
            'available' => qty > 0,
            _ => true,
          });
    }).toList();

    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(15, 17, 15, 28),
      children: [
        TextField(
          onChanged: (v) => setState(() => _search = v),
          decoration: InputDecoration(
             prefixIcon: Icon(Icons.search, color: colors.primary),
             hintText: 'Search stock balance / barcode',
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
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final option in [
              ('all', 'All'),
              ('available', 'In stock'),
              ('low', 'Low'),
              ('out', 'Out'),
              if (canNegative) ('negative', 'Negative (${negativeItems.length})'),
            ])
              ChoiceChip(
                visualDensity: VisualDensity.comfortable,
                 label: Text(option.$2),
                 labelStyle: theme.textTheme.labelMedium?.copyWith(
                   fontWeight: FontWeight.w800,
                 ),
                 shape: RoundedRectangleBorder(
                   borderRadius: BorderRadius.circular(14),
                 ),
                 side: BorderSide(color: colors.outlineVariant),
                 selected: _filter == option.$1,
                onSelected: (_) => setState(() => _filter = option.$1),
              ),
          ],
        ),
        if (widget.service != null &&
            (canSaleCheck || canTransferCheck || canReserve)) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (canSaleCheck)
                OutlinedButton.icon(
                  onPressed: () => _showAvailabilityCheck(forTransfer: false),
                  icon: const Icon(Icons.point_of_sale_outlined, size: 18),
                  label: const Text('Sale Availability'),
                   style: OutlinedButton.styleFrom(
                     minimumSize: const Size(0, 49),
                     shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
                   ),
                ),
              if (canTransferCheck)
                OutlinedButton.icon(
                  onPressed: () => _showAvailabilityCheck(forTransfer: true),
                  icon: const Icon(Icons.local_shipping_outlined, size: 18),
                  label: const Text('Transfer Check'),
                   style: OutlinedButton.styleFrom(
                     minimumSize: const Size(0, 49),
                     shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
                   ),
                ),
              if (canReserve)
                FilledButton.tonalIcon(
                  onPressed: _createReservation,
                  icon: const Icon(Icons.lock_clock_outlined, size: 18),
                  label: const Text('Reserve Stock'),
                   style: FilledButton.styleFrom(
                     minimumSize: const Size(0, 49),
                     shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
                   ),
                ),
            ],
          ),
        ],
        if (canNegative && negativeItems.isNotEmpty) ...[
          const SizedBox(height: 8),
          Card(
            color: theme.colorScheme.errorContainer,
            child: ListTile(
              dense: true,
              leading: Icon(
                Icons.report_problem_outlined,
                color: theme.colorScheme.onErrorContainer,
              ),
              title: Text(
                '${negativeItems.length} item(s) have negative stock balance',
                style: TextStyle(color: theme.colorScheme.onErrorContainer),
              ),
              subtitle: Text(
                'Reconcile via physical count or missing purchase receipts.',
                style: TextStyle(color: theme.colorScheme.onErrorContainer),
              ),
              trailing: TextButton(
                onPressed: () => setState(() => _filter = 'negative'),
                child: const Text('View'),
              ),
            ),
          ),
        ],
        const SizedBox(height: 8),
        if (products.isEmpty)
          Container(
            constraints: const BoxConstraints(minHeight: 265),
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  colors.surfaceContainerLow,
                  colors.primaryContainer.withValues(alpha: 0.44),
                ],
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: colors.outlineVariant),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.inventory_2_outlined,
                    size: 56, color: colors.primary),
                const SizedBox(height: 17),
                Text(
                  'No matching stock in this branch.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          )
        else
          for (final row in products)
            () {
              final qty = InventoryService.number(row['qty_milli']);
              final reserved = InventoryService.number(row['reserved_milli']);
              final sellable = qty - reserved;
              final reorder = InventoryService.number(
                row['reorder_level_milli'],
              );
              final alert = qty <= 0 || (reorder > 0 && qty <= reorder);
              return Card(
                 margin: const EdgeInsets.symmetric(vertical: 6),
                 elevation: 1.2,
                 shadowColor: colors.primary.withValues(alpha: 0.1),
                 color: alert
                     ? colors.errorContainer.withValues(alpha: 0.2)
                     : colors.primaryContainer.withValues(alpha: 0.22),
                 shape: RoundedRectangleBorder(
                   borderRadius: BorderRadius.circular(21),
                   side: BorderSide(color: colors.outlineVariant),
                 ),
                 child: ListTile(
                   contentPadding: const EdgeInsets.symmetric(
                     horizontal: 15, vertical: 9,
                   ),
                  leading: Icon(
                    qty < 0
                        ? Icons.error_outline
                        : alert
                        ? Icons.warning_amber_outlined
                        : Icons.inventory_outlined,
                    color: alert
                        ? theme.colorScheme.error
                        : theme.colorScheme.primary,
                  ),
                  title: Text('${row['item_name']}'),
                  subtitle: Text(
                    '${row['item_code']} · ${row['unit_code']} · Min ${InventoryService.quantity(reorder)}'
                    '\nOn-hand ${InventoryService.quantity(qty)}'
                    ' · Reserved ${InventoryService.quantity(reserved)}'
                    ' · Sellable ${InventoryService.quantity(sellable)}'
                    '\nSell ${InventoryService.rupees(InventoryService.number(row['selling_price_paise']))}',
                  ),
                  isThreeLine: true,
                  trailing: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        InventoryService.quantity(sellable),
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                       ),
                       Text(
                         qty < 0
                            ? 'Negative'
                            : qty == 0
                            ? 'Out'
                            : alert
                            ? 'Low'
                            : 'Sellable',
                        style: theme.textTheme.labelSmall,
                      ),
                      if (qty < 0 && widget.onNavigateTab != null)
                        InkWell(
                          onTap: () => widget.onNavigateTab!(
                            'count',
                            itemId: InventoryService.number(row['item_id']),
                          ),
                          child: Text(
                            'Recount',
                            style: TextStyle(
                              fontSize: 11,
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }(),
        if (canReserve && activeReservations.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            'Active Reservations & Holds (${activeReservations.length})',
            style: theme.textTheme.titleMedium,
          ),
          for (final r in activeReservations)
            Card(
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.lock_outline),
                title: Text(
                  '${r['item_name']} · ${InventoryService.quantity(InventoryService.number(r['qty_milli']))} ${r['unit_code']}',
                ),
                subtitle: Text('${r['bucket']} · Ref: ${r['source_line_uid']}'),
                trailing: widget.service == null
                    ? null
                    : Wrap(
                        spacing: 4,
                        children: [
                          TextButton(
                            onPressed: () => _updateReservation(
                              '${r['record_uid']}',
                              'RELEASED',
                            ),
                            child: const Text('Release'),
                          ),
                          TextButton(
                            onPressed: () => _updateReservation(
                              '${r['record_uid']}',
                              'CONSUMED',
                            ),
                            child: const Text('Consume'),
                          ),
                        ],
                      ),
              ),
            ),
        ],
      ],
    );
  }
}

class _AvailabilityCheckDialog extends StatefulWidget {
  const _AvailabilityCheckDialog({
    required this.forTransfer,
    required this.stocked,
    required this.service,
  });

  final bool forTransfer;
  final List<Map<String, Object?>> stocked;
  final InventoryService service;

  @override
  State<_AvailabilityCheckDialog> createState() =>
      _AvailabilityCheckDialogState();
}

class _AvailabilityCheckDialogState extends State<_AvailabilityCheckDialog> {
  late int _itemId = InventoryService.number(widget.stocked.first['item_id']);
  final _qtyCtrl = TextEditingController(text: '1');
  StockAvailabilityResult? _result;
  String? _error;

  @override
  void dispose() {
    _qtyCtrl.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    setState(() {
      _error = null;
      _result = null;
    });
    try {
      final qty = InventoryService.parseMilli(_qtyCtrl.text);
      final res = widget.forTransfer
          ? await widget.service.checkAvailableToTransfer(
              itemId: _itemId,
              requestedQtyMilli: qty,
            )
          : await widget.service.checkSaleAvailability(
              itemId: _itemId,
              requestedQtyMilli: qty,
            );
      if (!mounted) return;
      setState(() => _result = res);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.forTransfer
          ? 'Available-to-Transfer Check'
          : 'Sale Availability Check',
    ),
    content: SingleChildScrollView(
      child: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButtonFormField<int>(
              initialValue: _itemId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Product *'),
              items: [
                for (final p in widget.stocked)
                  DropdownMenuItem(
                    value: InventoryService.number(p['item_id']),
                    child: Text(
                      '${p['item_name']} · '
                      'Sellable ${InventoryService.quantity(InventoryService.number(p['sellable_milli']))}',
                    ),
                  ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _itemId = v);
              },
            ),
            TextField(
              controller: _qtyCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Requested quantity *',
              ),
            ),
            const SizedBox(height: 10),
            if (_result != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _result!.allowed ? 'ALLOWED' : 'BLOCKED',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: _result!.allowed
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).colorScheme.error,
                        ),
                      ),
                      Text(_result!.message),
                      Text(
                        'On-hand: ${InventoryService.quantity(_result!.onHandMilli)} · '
                        'Reserved: ${InventoryService.quantity(_result!.reservedMilli)} · '
                        'Sellable: ${InventoryService.quantity(_result!.sellableMilli)} ${_result!.unitCode}',
                      ),
                    ],
                  ),
                ),
              ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Close'),
      ),
      FilledButton(onPressed: _check, child: const Text('Check')),
    ],
  );
}

class _ReservationDialog extends StatefulWidget {
  const _ReservationDialog({required this.stocked, required this.service});

  final List<Map<String, Object?>> stocked;
  final InventoryService service;

  @override
  State<_ReservationDialog> createState() => _ReservationDialogState();
}

class _ReservationDialogState extends State<_ReservationDialog> {
  late int _itemId = InventoryService.number(widget.stocked.first['item_id']);
  String _bucket = 'ORDER_HOLD';
  final _qtyCtrl = TextEditingController(text: '1');
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _qtyCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.createReservation(
        itemId: _itemId,
        bucket: _bucket,
        qtyMilli: InventoryService.parseMilli(_qtyCtrl.text),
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
    title: const Text('Create Stock Reservation'),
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
                for (final p in widget.stocked)
                  DropdownMenuItem(
                    value: InventoryService.number(p['item_id']),
                    child: Text('${p['item_name']}'),
                  ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _itemId = v);
              },
            ),
            DropdownButtonFormField<String>(
              initialValue: _bucket,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Bucket *'),
              items: const [
                DropdownMenuItem(value: 'ORDER_HOLD', child: Text('Order Hold')),
                DropdownMenuItem(
                  value: 'QUARANTINE',
                  child: Text('Quarantine / Damaged'),
                ),
                DropdownMenuItem(
                  value: 'TRANSFER_LOCK',
                  child: Text('Transfer Lock'),
                ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _bucket = v);
              },
            ),
            TextField(
              controller: _qtyCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Reserved quantity *',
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
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _saving ? null : _save,
        child: Text(_saving ? 'Saving...' : 'Reserve'),
      ),
    ],
  );
}
