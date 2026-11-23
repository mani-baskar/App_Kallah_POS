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

    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _PostMovementDialog(
        allowedKinds: allowedKinds,
        stocked: stocked,
        service: svc,
      ),
    );
    if (saved == true && mounted) {
      setState(() => _paged = null);
      widget.onSaved?.call();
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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(15, 17, 15, 11),
          child: Wrap(
            spacing: 11,
            runSpacing: 11,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Stock Ledger ($totalCount)',
                 style: theme.textTheme.headlineSmall?.copyWith(
                   fontWeight: FontWeight.w800,
                 ),
              ),
              DropdownButton<String>(
                value: _reason,
                 borderRadius: BorderRadius.circular(18),
                 icon: const Icon(Icons.keyboard_arrow_down_rounded),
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
                   borderRadius: BorderRadius.circular(18),
                   icon: const Icon(Icons.keyboard_arrow_down_rounded),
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
                   style: FilledButton.styleFrom(
                     minimumSize: const Size(0, 49),
                     shape: const StadiumBorder(),
                   ),
                ),
            ],
          ),
        ),
        if (_loadingPage) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: records.isEmpty
              ? Center(
                   child: Container(
                     constraints: const BoxConstraints(
                       maxWidth: 560,
                       minHeight: 280,
                     ),
                     width: double.infinity,
                     margin: const EdgeInsets.all(15),
                     padding: const EdgeInsets.all(22),
                     decoration: BoxDecoration(
                       gradient: LinearGradient(
                         colors: [
                           colors.surfaceContainerLow,
                           colors.primaryContainer.withValues(alpha: 0.42),
                         ],
                       ),
                       border: Border.all(color: colors.outlineVariant),
                       borderRadius: BorderRadius.circular(24),
                     ),
                     child: Column(
                       mainAxisSize: MainAxisSize.min,
                       mainAxisAlignment: MainAxisAlignment.center,
                       children: [
                         Icon(Icons.inventory_2_outlined,
                             size: 60, color: colors.primary),
                         const SizedBox(height: 20),
                         Text(
                           'No stock movements for this filter.',
                           textAlign: TextAlign.center,
                           style: theme.textTheme.titleMedium?.copyWith(
                             fontWeight: FontWeight.w800,
                           ),
                         ),
                       ],
                     ),
                   ),
                 )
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
                         horizontal: 14, vertical: 6,
                       ),
                       elevation: 1.2,
                       shadowColor: colors.primary.withValues(alpha: 0.1),
                       color: delta >= 0
                           ? colors.primaryContainer.withValues(alpha: 0.24)
                           : colors.errorContainer.withValues(alpha: 0.2),
                       shape: RoundedRectangleBorder(
                         borderRadius: BorderRadius.circular(20),
                         side: BorderSide(color: colors.outlineVariant),
                       ),
                       child: ListTile(
                         contentPadding: const EdgeInsets.symmetric(
                           horizontal: 15, vertical: 9,
                         ),
                        onTap: (canOpenSource && widget.service != null)
                            ? () => _openSourceDetail('${row['movement_uid']}')
                            : null,
                        leading: Container(
                           width: 45,
                           height: 45,
                           decoration: BoxDecoration(
                             color: delta >= 0
                                 ? colors.primaryContainer
                                 : colors.errorContainer,
                             borderRadius: BorderRadius.circular(14),
                           ),
                           child: Icon(
                             delta > 0
                                 ? Icons.add_circle_outline
                                 : Icons.remove_circle_outline,
                             color: delta > 0
                                 ? colors.primary
                                 : colors.error,
                           ),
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

class _PostMovementDialog extends StatefulWidget {
  const _PostMovementDialog({
    required this.allowedKinds,
    required this.stocked,
    required this.service,
  });

  final List<(String, String)> allowedKinds;
  final List<Map<String, Object?>> stocked;
  final InventoryService service;

  @override
  State<_PostMovementDialog> createState() => _PostMovementDialogState();
}

class _PostMovementDialogState extends State<_PostMovementDialog> {
  late String _kind = widget.allowedKinds.first.$1;
  late int _itemId = InventoryService.number(widget.stocked.first['item_id']);
  final _qtyCtrl = TextEditingController(text: '1');
  final _costCtrl = TextEditingController(text: '0.00');
  final _peerCtrl = TextEditingController(text: 'BR-2');
  final _notesCtrl = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _costCtrl.dispose();
    _peerCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _post() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final qty = InventoryService.parseMilli(_qtyCtrl.text);
      final note = _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim();
      switch (_kind) {
        case 'PURCHASE':
          await widget.service.recordPurchaseReceipt(
            itemId: _itemId,
            qtyMilli: qty,
            unitCostPaise: InventoryService.parsePaise(
              _costCtrl.text.trim().isEmpty ? '0' : _costCtrl.text,
            ),
            notes: note,
          );
        case 'SALE':
          await widget.service.recordSalePost(
            itemId: _itemId,
            qtyMilli: qty,
            notes: note,
          );
        case 'SALE_RETURN':
          await widget.service.recordSaleReturn(
            itemId: _itemId,
            qtyMilli: qty,
            notes: note,
          );
        case 'PURCHASE_RETURN':
          await widget.service.recordPurchaseReturn(
            itemId: _itemId,
            qtyMilli: qty,
            notes: note,
          );
        case 'TRANSFER_OUT':
          await widget.service.recordTransferOut(
            itemId: _itemId,
            qtyMilli: qty,
            targetBranchRef: _peerCtrl.text.trim(),
            notes: note,
          );
        case 'TRANSFER_IN':
          await widget.service.recordTransferIn(
            itemId: _itemId,
            qtyMilli: qty,
            sourceBranchRef: _peerCtrl.text.trim(),
            unitCostPaise: InventoryService.parsePaise(
              _costCtrl.text.trim().isEmpty ? '0' : _costCtrl.text,
            ),
            notes: note,
          );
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
    title: const Text('Post Stock Movement'),
    content: SingleChildScrollView(
      child: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _kind,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Movement Type *'),
              items: [
                for (final k in widget.allowedKinds)
                  DropdownMenuItem(value: k.$1, child: Text(k.$2)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _kind = v);
              },
            ),
            const SizedBox(height: 8),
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
            TextField(
              controller: _qtyCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Quantity *'),
            ),
            if (_kind == 'PURCHASE' || _kind == 'TRANSFER_IN')
              TextField(
                controller: _costCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Unit cost ₹ (for cost layer)',
                ),
              ),
            if (_kind == 'TRANSFER_OUT' || _kind == 'TRANSFER_IN')
              TextField(
                controller: _peerCtrl,
                decoration: InputDecoration(
                  labelText: _kind == 'TRANSFER_OUT'
                      ? 'Destination branch code *'
                      : 'Source branch code *',
                ),
              ),
            TextField(
              controller: _notesCtrl,
              decoration: const InputDecoration(labelText: 'Notes (optional)'),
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
        onPressed: _saving ? null : _post,
        child: Text(_saving ? 'Posting...' : 'Post'),
      ),
    ],
  );
}
