import 'package:flutter/material.dart';

import 'inventory_service.dart';

/// Stock Ledger covering all 9 canonical `inventory.stock_ledger.*` functions:
/// recent_movements (with pagination beyond 200), record_sale_post,
/// record_purchase_receipt, record_sale_return, record_purchase_return,
/// record_transfer_out, record_transfer_in, open_source_document, and
/// idempotent_posting.
class InventoryStockLedgerPage extends StatefulWidget {
  const InventoryStockLedgerPage({
    super.key,
    required this.snapshot,
    this.service,
    this.onSaved,
  });

  final InventorySnapshot snapshot;
  final InventoryService? service;
  final VoidCallback? onSaved;

  @override
  State<InventoryStockLedgerPage> createState() =>
      _InventoryStockLedgerPageState();
}

class _InventoryStockLedgerPageState extends State<InventoryStockLedgerPage> {
  String _reason = 'ALL';
  int? _itemIdFilter;
  int _offset = 0;
  static const _pageSize = 50;
  LedgerPageResult? _paged;
  bool _loadingPage = false;

  Future<void> _fetchPage({int offset = 0}) async {
    final svc = widget.service;
    if (svc == null) return;
    setState(() => _loadingPage = true);
    try {
      final page = await svc.loadLedgerPage(
        reason: _reason,
        itemId: _itemIdFilter,
        limit: _pageSize,
        offset: offset,
      );
      if (mounted) {
        setState(() {
          _paged = page;
          _offset = offset;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ledger load failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingPage = false);
    }
  }

  Future<void> _openSourceDetail(String movementUid) async {
    final svc = widget.service;
    if (svc == null) return;
    try {
      final detail = await svc.loadMovementSourceDocument(movementUid);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text('Source Document · ${detail.sourceType}'),
          content: SingleChildScrollView(
            child: SizedBox(
              width: 440,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Movement UID: ${detail.movement['movement_uid']}'),
                  Text(
                    'Product: ${detail.movement['item_name']} (${detail.movement['item_code']})',
                  ),
                  Text('Summary: ${detail.sourceSummary}'),
                  if (detail.documentHeader != null) ...[
                    const Divider(),
                    Text(
                      'Header: ${detail.documentHeader}',
                      style: Theme.of(dialog).textTheme.bodySmall,
                    ),
                  ],
                  if (detail.costEntries.isNotEmpty) ...[
                    const Divider(),
                    const Text(
                      'Cost Layers (inv_stock_cost_entries):',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    for (final c in detail.costEntries)
                      Text(
                        '· ${c['layer_ref']} · Qty ${InventoryService.quantity(InventoryService.number(c['qty_delta_milli']))}'
                        ' · Value ${InventoryService.rupees(InventoryService.number(c['value_delta_paise']))}',
                      ),
                  ],
                  if (detail.auditEvents.isNotEmpty) ...[
                    const Divider(),
                    const Text(
                      'Local Audit Events:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    for (final a in detail.auditEvents.take(5))
                      Text('· ${a['action']} (${a['audit_uid']})'),
                  ],
                ],
              ),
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
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open source document: $e')),
      );
    }
  }

  Future<void> _showPostMovementDialog() async {
    final svc = widget.service;
    final stocked = widget.snapshot.stocked;
    final policy = widget.snapshot.policy;
    if (svc == null || stocked.isEmpty) return;

    final allowedKinds = <(String, String)>[
      if (policy.can(InventoryFunctionKeys.ledgerRecordPurchaseReceipt))
        ('PURCHASE', 'Purchase Receipt (+)'),
      if (policy.can(InventoryFunctionKeys.ledgerRecordSalePost))
        ('SALE', 'Sale Post (-)'),
      if (policy.can(InventoryFunctionKeys.ledgerRecordSaleReturn))
        ('SALE_RETURN', 'Sale Return (+)'),
      if (policy.can(InventoryFunctionKeys.ledgerRecordPurchaseReturn))
        ('PURCHASE_RETURN', 'Purchase Return (-)'),
      if (policy.can(InventoryFunctionKeys.ledgerRecordTransferOut))
        ('TRANSFER_OUT', 'Branch Transfer Out (-)'),
      if (policy.can(InventoryFunctionKeys.ledgerRecordTransferIn))
        ('TRANSFER_IN', 'Branch Transfer In (+)'),
    ];
    if (allowedKinds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No ledger posting actions permitted.')),
      );
      return;
    }

    var kind = allowedKinds.first.$1;
    var itemId = InventoryService.number(stocked.first['item_id']);
    final qtyCtrl = TextEditingController(text: '1');
    final costCtrl = TextEditingController(text: '0.00');
    final peerCtrl = TextEditingController(text: 'BR-2');
    final idempCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String? error;
    var saving = false;

    try {
      await showDialog<void>(
        context: context,
        builder: (dialog) => StatefulBuilder(
          builder: (dialog, update) => AlertDialog(
            title: const Text('Post Idempotent Stock Movement'),
            content: SingleChildScrollView(
              child: SizedBox(
                width: 440,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: kind,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Movement Type *',
                      ),
                      items: [
                        for (final k in allowedKinds)
                          DropdownMenuItem(value: k.$1, child: Text(k.$2)),
                      ],
                      onChanged: (v) {
                        if (v != null) update(() => kind = v);
                      },
                    ),
                    const SizedBox(height: 8),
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
                    TextField(
                      controller: qtyCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Quantity *',
                      ),
                    ),
                    if (kind == 'PURCHASE' || kind == 'TRANSFER_IN')
                      TextField(
                        controller: costCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Unit cost ₹ (for cost layer)',
                        ),
                      ),
                    if (kind == 'TRANSFER_OUT' || kind == 'TRANSFER_IN')
                      TextField(
                        controller: peerCtrl,
                        decoration: InputDecoration(
                          labelText: kind == 'TRANSFER_OUT'
                              ? 'Destination branch code *'
                              : 'Source branch code *',
                        ),
                      ),
                    TextField(
                      controller: idempCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Idempotency movement UID (optional)',
                      ),
                    ),
                    TextField(
                      controller: notesCtrl,
                      decoration: const InputDecoration(labelText: 'Notes'),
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
                          final qty = InventoryService.parseMilli(qtyCtrl.text);
                          final mvUid = idempCtrl.text.trim().isEmpty
                              ? null
                              : idempCtrl.text.trim();
                          final note = notesCtrl.text.trim().isEmpty
                              ? null
                              : notesCtrl.text.trim();
                          switch (kind) {
                            case 'PURCHASE':
                              await svc.recordPurchaseReceipt(
                                itemId: itemId,
                                qtyMilli: qty,
                                unitCostPaise: InventoryService.parsePaise(
                                  costCtrl.text.trim().isEmpty
                                      ? '0'
                                      : costCtrl.text,
                                ),
                                movementUid: mvUid,
                                notes: note,
                              );
                            case 'SALE':
                              await svc.recordSalePost(
                                itemId: itemId,
                                qtyMilli: qty,
                                movementUid: mvUid,
                                notes: note,
                              );
                            case 'SALE_RETURN':
                              await svc.recordSaleReturn(
                                itemId: itemId,
                                qtyMilli: qty,
                                movementUid: mvUid,
                                notes: note,
                              );
                            case 'PURCHASE_RETURN':
                              await svc.recordPurchaseReturn(
                                itemId: itemId,
                                qtyMilli: qty,
                                movementUid: mvUid,
                                notes: note,
                              );
                            case 'TRANSFER_OUT':
                              await svc.recordTransferOut(
                                itemId: itemId,
                                qtyMilli: qty,
                                targetBranchRef: peerCtrl.text.trim(),
                                movementUid: mvUid,
                                notes: note,
                              );
                            case 'TRANSFER_IN':
                              await svc.recordTransferIn(
                                itemId: itemId,
                                qtyMilli: qty,
                                sourceBranchRef: peerCtrl.text.trim(),
                                unitCostPaise: InventoryService.parsePaise(
                                  costCtrl.text.trim().isEmpty
                                      ? '0'
                                      : costCtrl.text,
                                ),
                                movementUid: mvUid,
                                notes: note,
                              );
                          }
                          if (dialog.mounted) Navigator.pop(dialog);
                          setState(() => _paged = null);
                          widget.onSaved?.call();
                        } catch (e) {
                          if (dialog.mounted) update(() => error = e.toString());
                        } finally {
                          if (dialog.mounted) update(() => saving = false);
                        }
                      },
                child: Text(saving ? 'Posting...' : 'Post'),
              ),
            ],
          ),
        ),
      );
    } finally {
      qtyCtrl.dispose();
      costCtrl.dispose();
      peerCtrl.dispose();
      idempCtrl.dispose();
      notesCtrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final policy = widget.snapshot.policy;
    final canOpenSource = policy.can(
      InventoryFunctionKeys.ledgerOpenSourceDocument,
    );
    final canPostAny = policy.can(InventoryFunctionKeys.ledgerRecordSalePost) ||
        policy.can(InventoryFunctionKeys.ledgerRecordPurchaseReceipt) ||
        policy.can(InventoryFunctionKeys.ledgerRecordSaleReturn) ||
        policy.can(InventoryFunctionKeys.ledgerRecordPurchaseReturn) ||
        policy.can(InventoryFunctionKeys.ledgerRecordTransferOut) ||
        policy.can(InventoryFunctionKeys.ledgerRecordTransferIn);

    final records = _paged != null
        ? _paged!.rows
        : widget.snapshot.movements.where((row) {
            if (_itemIdFilter != null &&
                InventoryService.number(row['item_id']) != _itemIdFilter) {
              return false;
            }
            if (_reason == 'ALL') return true;
            if (_reason == 'TRANSFER_OUT' || _reason == 'TRANSFER_IN') {
              return (row['notes']?.toString() ?? '').startsWith('[$_reason]');
            }
            return row['reason'] == _reason;
          }).toList();

    final totalCount = _paged?.totalCount ?? widget.snapshot.totalMovementCount;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 5),
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Stock Ledger ($totalCount)',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              DropdownButton<String>(
                value: _reason,
                isDense: true,
                items: const [
                  DropdownMenuItem(value: 'ALL', child: Text('All types')),
                  DropdownMenuItem(value: 'OPENING', child: Text('Opening')),
                  DropdownMenuItem(value: 'PURCHASE', child: Text('Purchase')),
                  DropdownMenuItem(value: 'SALE', child: Text('Sale')),
                  DropdownMenuItem(
                    value: 'SALE_RETURN',
                    child: Text('Sale return'),
                  ),
                  DropdownMenuItem(
                    value: 'PURCHASE_RETURN',
                    child: Text('Purchase return'),
                  ),
                  DropdownMenuItem(
                    value: 'TRANSFER_OUT',
                    child: Text('Transfer out'),
                  ),
                  DropdownMenuItem(
                    value: 'TRANSFER_IN',
                    child: Text('Transfer in'),
                  ),
                  DropdownMenuItem(
                    value: 'ADJUSTMENT',
                    child: Text('Adjustment'),
                  ),
                ],
                onChanged: (reason) {
                  if (reason != null) {
                    setState(() {
                      _reason = reason;
                      _offset = 0;
                    });
                    if (widget.service != null) _fetchPage(offset: 0);
                  }
                },
              ),
              if (widget.snapshot.stocked.isNotEmpty)
                DropdownButton<int?>(
                  value: _itemIdFilter,
                  isDense: true,
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('All products'),
                    ),
                    for (final p in widget.snapshot.stocked)
                      DropdownMenuItem<int?>(
                        value: InventoryService.number(p['item_id']),
                        child: Text('${p['item_code']}'),
                      ),
                  ],
                  onChanged: (id) {
                    setState(() {
                      _itemIdFilter = id;
                      _offset = 0;
                    });
                    if (widget.service != null) _fetchPage(offset: 0);
                  },
                ),
              if (widget.service != null && canPostAny)
                FilledButton.tonalIcon(
                  onPressed: widget.snapshot.stocked.isEmpty
                      ? null
                      : _showPostMovementDialog,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Post Movement'),
                ),
            ],
          ),
        ),
        if (_loadingPage) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: records.isEmpty
              ? const Center(child: Text('No stock movements for this filter.'))
              : ListView.builder(
                  itemCount: records.length,
                  itemBuilder: (context, index) {
                    final row = records[index];
                    final delta = InventoryService.number(
                      row['qty_delta_milli'],
                    );
                    final date = DateTime.fromMillisecondsSinceEpoch(
                      InventoryService.number(row['movement_at_ms']),
                    );
                    String two(int n) => n.toString().padLeft(2, '0');
                    final dateText =
                        '${two(date.day)}/${two(date.month)}/${date.year}'
                        ' ${two(date.hour)}:${two(date.minute)}';
                    return Card(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      child: ListTile(
                        onTap: (canOpenSource && widget.service != null)
                            ? () => _openSourceDetail('${row['movement_uid']}')
                            : null,
                        leading: Icon(
                          delta > 0
                              ? Icons.add_circle_outline
                              : Icons.remove_circle_outline,
                          color: delta > 0
                              ? Theme.of(context).colorScheme.primary
                              : Theme.of(context).colorScheme.error,
                        ),
                        title: Text('${row['item_name']}'),
                        subtitle: Text(
                          '${row['reason']} · $dateText'
                          '${row['notes'] == null ? '' : '\n${row['notes']}'}',
                        ),
                        isThreeLine: row['notes'] != null,
                        trailing: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${delta > 0 ? '+' : ''}${InventoryService.quantity(delta)}'
                              ' ${row['unit_code']}',
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                            if (canOpenSource && widget.service != null)
                              Text(
                                'Source →',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        if (widget.service != null && totalCount > _pageSize)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                OutlinedButton(
                  onPressed: _offset > 0 && !_loadingPage
                      ? () => _fetchPage(
                            offset: (_offset - _pageSize).clamp(0, totalCount),
                          )
                      : null,
                  child: const Text('Previous'),
                ),
                Text(
                  'Showing ${_offset + 1}–${(_offset + records.length).clamp(0, totalCount)} of $totalCount',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                OutlinedButton(
                  onPressed: (_offset + _pageSize < totalCount) && !_loadingPage
                      ? () => _fetchPage(offset: _offset + _pageSize)
                      : null,
                  child: const Text('Next'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
