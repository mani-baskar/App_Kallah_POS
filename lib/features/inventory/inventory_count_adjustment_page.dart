import 'dart:convert';

import 'package:flutter/material.dart';

import 'inventory_service.dart';

/// Physical Count & Adjustment covering both canonical `inventory.count_adjust.*`
/// functions (`post_adjustment` and `concurrency_and_permission_review`),
/// including stale-balance concurrency protection, supervisor approval queue
/// (`ops_work_items`), and branch `inventory.stock_policy` settings.
class InventoryCountAdjustmentPage extends StatefulWidget {
  const InventoryCountAdjustmentPage({
    super.key,
    required this.snapshot,
    required this.service,
    required this.onSaved,
    this.initialItemId,
  });

  final InventorySnapshot snapshot;
  final InventoryService service;
  final VoidCallback onSaved;
  final int? initialItemId;

  @override
  State<InventoryCountAdjustmentPage> createState() =>
      _InventoryCountAdjustmentPageState();
}

class _InventoryCountAdjustmentPageState
    extends State<InventoryCountAdjustmentPage> {
  final _count = TextEditingController();
  final _reason = TextEditingController();
  int? _selectedId;
  bool _stageForReview = false;
  bool _saving = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _selectedId = widget.initialItemId;
  }

  @override
  void didUpdateWidget(covariant InventoryCountAdjustmentPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialItemId != null &&
        widget.initialItemId != oldWidget.initialItemId) {
      _selectedId = widget.initialItemId;
    }
  }

  @override
  void dispose() {
    _count.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit(Map<String, Object?> selected) async {
    final id = _selectedId;
    if (id == null || _saving) return;
    setState(() {
      _saving = true;
      _message = null;
    });
    try {
      final counted = InventoryService.parseMilli(_count.text);
      final expectedBalance = InventoryService.number(selected['qty_milli']);
      final difference = await widget.service.countAndAdjust(
        itemId: id,
        countedMilli: counted,
        reason: _reason.text,
        expectedBalanceMilli: expectedBalance,
        stageForApproval: _stageForReview,
      );
      if (!mounted) return;
      final staged = _stageForReview ||
          (widget.snapshot.policy.stockPolicy.requireAdjustmentApproval &&
              !widget.snapshot.policy.isSupervisor);
      setState(() {
        _message = staged
            ? 'Staged adjustment for supervisor review in ops_work_items.'
            : difference == 0
            ? 'Count matches the ledger; nothing changed.'
            : 'Posted adjustment: ${difference > 0 ? '+' : ''}'
                  '${InventoryService.quantity(difference)}';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_message!)),
      );
      _count.clear();
      _reason.clear();
      widget.onSaved();
    } catch (e) {
      if (mounted) setState(() => _message = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _decideWorkItem(String uid, bool approve) async {
    setState(() {
      _saving = true;
      _message = null;
    });
    try {
      final delta = await widget.service.decideAdjustmentWorkItem(
        workItemUid: uid,
        approve: approve,
        decisionReason: approve
            ? 'Approved by supervisor'
            : 'Rejected by supervisor',
      );
      if (!mounted) return;
      final msg = approve
          ? 'Approved and posted delta ${delta > 0 ? '+' : ''}${InventoryService.quantity(delta)}.'
          : 'Adjustment request rejected.';
      setState(() => _message = msg);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      widget.onSaved();
    } catch (e) {
      if (mounted) setState(() => _message = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editStockPolicy() async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _StockPolicyDialog(
        current: widget.snapshot.policy.stockPolicy,
        service: widget.service,
      ),
    );
    if (saved == true && mounted) {
      widget.onSaved();
    }
  }

  @override
  Widget build(BuildContext context) {
    final policy = widget.snapshot.policy;
    final canPost = policy.can(InventoryFunctionKeys.countPostAdjustment);
    final canReview = policy.can(InventoryFunctionKeys.countConcurrencyReview);
    final products = widget.snapshot.stocked;
    final validSelection = products.any(
      (item) => InventoryService.number(item['item_id']) == _selectedId,
    );
    final selectedId = validSelection ? _selectedId : null;
    final selected = selectedId == null
        ? null
        : products
              .where((item) => InventoryService.number(item['item_id']) == selectedId)
              .firstOrNull;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final pendingReviews = widget.snapshot.workItems
        .where(
          (w) => (w['state']?.toString().toUpperCase() ?? '') == 'PENDING_REVIEW',
        )
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 30),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Physical Stock Count & Adjust',
                 style: theme.textTheme.headlineSmall?.copyWith(
                   fontWeight: FontWeight.w800,
                 ),
              ),
            ),
            if (canReview && policy.isSupervisor)
              OutlinedButton.icon(
                onPressed: _editStockPolicy,
                icon: const Icon(Icons.tune, size: 18),
                label: const Text('Stock Policy'),
                 style: OutlinedButton.styleFrom(
                   minimumSize: const Size(0, 46),
                   shape: const StadiumBorder(),
                 ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        const Text(
          'Enter the physically counted total. Stale-count concurrency protection '
          'checks expected balance before posting only the difference.',
        ),
        const SizedBox(height: 14),
        if (!canPost)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Permission denied for posting stock adjustments.'),
            ),
          )
        else if (products.isEmpty)
          Container(
            constraints: const BoxConstraints(minHeight: 252),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  colors.surfaceContainerLow,
                  colors.primaryContainer.withValues(alpha: 0.45),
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
                  'No branch products are priced yet.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'First open Products → Price / reorder level.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          )
        else ...[
          DropdownButtonFormField<int>(
            key: const ValueKey('inventory-count-product'),
            initialValue: selectedId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Select product *',
              border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(17))),
            ),
            items: [
              for (final item in products)
                DropdownMenuItem(
                  value: InventoryService.number(item['item_id']),
                  child: Text('${item['item_name']} · ${item['item_code']}'),
                ),
            ],
            onChanged: _saving
                ? null
                : (id) => setState(() => _selectedId = id),
          ),
          const SizedBox(height: 12),
          if (selected != null)
            Card(
               elevation: 0,
               color: colors.primaryContainer.withValues(alpha: 0.32),
               shape: RoundedRectangleBorder(
                 borderRadius: BorderRadius.circular(20),
                 side: BorderSide(color: colors.outlineVariant),
               ),
               child: Padding(
                 padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Current ledger balance: '
                      '${InventoryService.quantity(InventoryService.number(selected['qty_milli']))} '
                      '${selected['unit_code']}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      'Unit precision: up to ${selected['decimal_precision']} decimals · '
                      'Expected balance lock active',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          TextField(
            controller: _count,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Physically counted quantity *',
              helperText: 'Example: 12 or 12.500',
              border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(17))),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reason,
            minLines: 2,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Reason / notes *',
              hintText: 'Physical count, damaged stock, wastage...',
              border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(17))),
            ),
          ),
          if (canReview)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Stage for supervisor review (ops_work_items)'),
              value: _stageForReview,
              onChanged: _saving
                  ? null
                  : (v) => setState(() => _stageForReview = v ?? false),
            ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _saving || selected == null
                ? null
                : () => _submit(selected),
            style: FilledButton.styleFrom(
               minimumSize: const Size.fromHeight(50),
               shape: const StadiumBorder(),
             ),
             icon: const Icon(Icons.check_circle_outline),
            label: Text(
              _saving
                  ? 'Posting...'
                  : _stageForReview
                  ? 'Stage count for approval'
                  : 'Confirm count & adjust',
            ),
          ),
        ],
        if (_message != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(_message!, style: TextStyle(color: colors.primary)),
          ),
        if (canReview && pendingReviews.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            'Pending Adjustment Reviews (${pendingReviews.length})',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          for (final wi in pendingReviews)
            () {
              Map<String, dynamic> details = const {};
              try {
                final decoded = jsonDecode(wi['reason']?.toString() ?? '{}');
                if (decoded is Map) {
                  details = Map<String, dynamic>.from(decoded);
                }
              } catch (_) {}
              final delta = InventoryService.number(details['delta_milli']);
              return Card(
                 margin: const EdgeInsets.symmetric(vertical: 6),
                 elevation: 0,
                 color: colors.surfaceContainerLow,
                 shape: RoundedRectangleBorder(
                   borderRadius: BorderRadius.circular(20),
                   side: BorderSide(color: colors.outlineVariant),
                 ),
                 child: ListTile(
                   contentPadding: const EdgeInsets.symmetric(
                     horizontal: 15, vertical: 9,
                   ),
                   leading: Icon(Icons.pending_actions_outlined,
                       color: colors.primary),
                  title: Text(
                    '${details['item_name'] ?? wi['source_uid']} · '
                    'Delta ${delta > 0 ? '+' : ''}${InventoryService.quantity(delta)}',
                  ),
                  subtitle: Text(
                    'Expected ${InventoryService.quantity(InventoryService.number(details['expected_balance_milli']))}'
                    ' → Counted ${InventoryService.quantity(InventoryService.number(details['counted_milli']))}'
                    '\nNote: ${details['note'] ?? wi['reason'] ?? ''}',
                  ),
                  isThreeLine: true,
                  trailing: policy.isSupervisor
                      ? Wrap(
                          spacing: 4,
                          children: [
                            TextButton(
                              onPressed: _saving
                                  ? null
                                  : () => _decideWorkItem(
                                        '${wi['record_uid']}',
                                        false,
                                      ),
                              child: const Text('Reject'),
                            ),
                            FilledButton(
                              onPressed: _saving
                                  ? null
                                  : () => _decideWorkItem(
                                        '${wi['record_uid']}',
                                        true,
                                      ),
                              child: const Text('Approve'),
                            ),
                          ],
                        )
                      : const Text('Pending'),
                ),
              );
            }(),
        ],
      ],
    );
  }
}

class _StockPolicyDialog extends StatefulWidget {
  const _StockPolicyDialog({required this.current, required this.service});

  final InventoryStockPolicy current;
  final InventoryService service;

  @override
  State<_StockPolicyDialog> createState() => _StockPolicyDialogState();
}

class _StockPolicyDialogState extends State<_StockPolicyDialog> {
  late bool _allowNeg = widget.current.allowNegativeStock;
  late bool _reqApproval = widget.current.requireAdjustmentApproval;
  late final TextEditingController _thresholdCtrl = TextEditingController(
    text: InventoryService.quantity(widget.current.approvalThresholdMilli),
  );
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _thresholdCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.saveStockPolicy(
        InventoryStockPolicy(
          allowNegativeStock: _allowNeg,
          requireAdjustmentApproval: _reqApproval,
          approvalThresholdMilli: InventoryService.parseMilli(
            _thresholdCtrl.text.trim().isEmpty ? '0' : _thresholdCtrl.text,
          ),
          barcodeLabelProfile: widget.current.barcodeLabelProfile,
        ),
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
    title: const Text('Branch Stock Policy'),
    content: SingleChildScrollView(
      child: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Allow negative stock sales'),
              value: _allowNeg,
              onChanged: (v) => setState(() => _allowNeg = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Require supervisor approval for staff counts'),
              value: _reqApproval,
              onChanged: (v) => setState(() => _reqApproval = v),
            ),
            TextField(
              controller: _thresholdCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Approval variance threshold (0 = all)',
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
        child: Text(_saving ? 'Saving...' : 'Save policy'),
      ),
    ],
  );
}
