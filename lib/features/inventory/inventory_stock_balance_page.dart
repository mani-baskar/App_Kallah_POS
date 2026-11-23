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
    var itemId = InventoryService.number(stocked.first['item_id']);
    final qtyCtrl = TextEditingController(text: '1');
    StockAvailabilityResult? result;
    String? error;
    try {
      await showDialog<void>(
        context: context,
        builder: (dialog) => StatefulBuilder(
          builder: (dialog, update) => AlertDialog(
            title: Text(
              forTransfer
                  ? 'Available-to-Transfer Check'
                  : 'Sale Availability Check',
            ),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<int>(
                    initialValue: itemId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Product *'),
                    items: [
                      for (final p in stocked)
                        DropdownMenuItem(
                          value: InventoryService.number(p['item_id']),
                          child: Text(
                            '${p['item_name']} (${p['item_code']}) · '
                            'Sellable ${InventoryService.quantity(InventoryService.number(p['sellable_milli']))}',
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) update(() => itemId = v);
                    },
                  ),
                  TextField(
                    controller: qtyCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Requested quantity *',
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (result != null)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              result!.allowed ? 'ALLOWED' : 'BLOCKED',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: result!.allowed
                                    ? Theme.of(dialog).colorScheme.primary
                                    : Theme.of(dialog).colorScheme.error,
                              ),
                            ),
                            Text(result!.message),
                            Text(
                              'On-hand: ${InventoryService.quantity(result!.onHandMilli)} · '
                              'Reserved: ${InventoryService.quantity(result!.reservedMilli)} · '
                              'Sellable: ${InventoryService.quantity(result!.sellableMilli)} ${result!.unitCode}',
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (error != null)
                    Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(dialog).colorScheme.error,
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: const Text('Close'),
              ),
              FilledButton(
                onPressed: () async {
                  update(() {
                    error = null;
                    result = null;
                  });
                  try {
                    final qty = InventoryService.parseMilli(qtyCtrl.text);
                    final res = forTransfer
                        ? await svc.checkAvailableToTransfer(
                            itemId: itemId,
                            requestedQtyMilli: qty,
                          )
                        : await svc.checkSaleAvailability(
                            itemId: itemId,
                            requestedQtyMilli: qty,
                          );
                    if (dialog.mounted) update(() => result = res);
                  } catch (e) {
                    if (dialog.mounted) update(() => error = e.toString());
                  }
                },
                child: const Text('Check'),
              ),
            ],
          ),
        ),
      );
    } finally {
      qtyCtrl.dispose();
    }
  }

  Future<void> _createReservation() async {
    final svc = widget.service;
    final stocked = widget.snapshot.stocked;
    if (svc == null || stocked.isEmpty) return;
    var itemId = InventoryService.number(stocked.first['item_id']);
    var bucket = 'ORDER_HOLD';
    final srcCtrl = TextEditingController(
      text: 'ORD-${DateTime.now().millisecondsSinceEpoch}',
    );
    final qtyCtrl = TextEditingController(text: '1');
    String? error;
    var saving = false;
    try {
      await showDialog<void>(
        context: context,
        builder: (dialog) => StatefulBuilder(
          builder: (dialog, update) => AlertDialog(
            title: const Text('Create Stock Reservation'),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<int>(
                    initialValue: itemId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Product *'),
                    items: [
                      for (final p in stocked)
                        DropdownMenuItem(
                          value: InventoryService.number(p['item_id']),
                          child: Text('${p['item_name']} (${p['item_code']})'),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) update(() => itemId = v);
                    },
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: bucket,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Bucket *'),
                    items: const [
                      DropdownMenuItem(
                        value: 'ORDER_HOLD',
                        child: Text('Order Hold'),
                      ),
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
                      if (v != null) update(() => bucket = v);
                    },
                  ),
                  TextField(
                    controller: srcCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Source reference / line UID *',
                    ),
                  ),
                  TextField(
                    controller: qtyCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Reserved quantity *',
                    ),
                  ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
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
                          await svc.createReservation(
                            itemId: itemId,
                            sourceLineUid: srcCtrl.text.trim(),
                            bucket: bucket,
                            qtyMilli: InventoryService.parseMilli(qtyCtrl.text),
                          );
                          if (dialog.mounted) Navigator.pop(dialog);
                          widget.onSaved?.call();
                        } catch (e) {
                          if (dialog.mounted) update(() => error = e.toString());
                        } finally {
                          if (dialog.mounted) update(() => saving = false);
                        }
                      },
                child: Text(saving ? 'Saving...' : 'Reserve'),
              ),
            ],
          ),
        ),
      );
    } finally {
      srcCtrl.dispose();
      qtyCtrl.dispose();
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
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        TextField(
          onChanged: (v) => setState(() => _search = v),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Search stock balance / barcode',
            border: OutlineInputBorder(),
            isDense: true,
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
                visualDensity: VisualDensity.compact,
                label: Text(option.$2),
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
                ),
              if (canTransferCheck)
                OutlinedButton.icon(
                  onPressed: () => _showAvailabilityCheck(forTransfer: true),
                  icon: const Icon(Icons.local_shipping_outlined, size: 18),
                  label: const Text('Transfer Check'),
                ),
              if (canReserve)
                FilledButton.tonalIcon(
                  onPressed: _createReservation,
                  icon: const Icon(Icons.lock_clock_outlined, size: 18),
                  label: const Text('Reserve Stock'),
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
          const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: Text('No matching stock in this branch.')),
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
                margin: const EdgeInsets.symmetric(vertical: 4),
                child: ListTile(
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
                        style: theme.textTheme.titleMedium,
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
