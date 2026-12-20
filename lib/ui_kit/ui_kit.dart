import 'package:flutter/material.dart';

import 'core/ui_item.dart';
import 'core/ui_styles.dart';
import 'scrolling/horizontal_scroll.dart';

export 'analytics_filter.dart';
export 'core/ui_item.dart';
export 'core/ui_styles.dart';
export 'scrolling/horizontal_scroll.dart';
export 'scrolling/vertical_scroll.dart';
export 'sub_module_navigation.dart';
export 'vertical_gallery.dart';

typedef RecordRepairPreview =
    ({Object? hosting, Object device, Future<String> Function() apply});

/// A cloud action confirms only the record that the user selected.
class RecordSyncButton extends StatefulWidget {
  const RecordSyncButton({
    super.key,
    required this.sync,
    this.onSendError,
    this.previewRepair,
    this.compact = false,
    this.shortLabel = false,
  });

  final Future<String> Function() sync;
  final Future<String> Function(String message)? onSendError;
  final Future<RecordRepairPreview> Function()? previewRepair;
  final bool compact;
  final bool shortLabel;

  @override
  State<RecordSyncButton> createState() => _RecordSyncButtonState();
}

class _RecordSyncButtonState extends State<RecordSyncButton> {
  bool _checking = false;

  Future<void> _check() async {
    setState(() => _checking = true);
    final String message;
    try {
      message = await widget.sync();
    } finally {
      if (mounted) setState(() => _checking = false);
    }
    if (!mounted) return;
    final canReport =
        widget.onSendError != null && message != 'Verified with hosting';
    await showDialog<void>(
      context: context,
      builder: (dialog) => _RecordSyncResultDialog(
        message: message,
        onSendError: canReport ? () => widget.onSendError!(message) : null,
        previewRepair: canReport ? widget.previewRepair : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final icon = _checking
        ? const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.cloud_sync_outlined, size: 20);
    final action = _checking ? null : _check;
    if (widget.shortLabel) {
      return TextButton(
        onPressed: action,
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 2),
        ),
        child: FittedBox(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [icon, const SizedBox(width: 4), const Text('Sync')],
          ),
        ),
      );
    }
    if (widget.compact) {
      return IconButton(
        tooltip: 'Check this record with hosting',
        icon: icon,
        visualDensity: VisualDensity.compact,
        onPressed: action,
      );
    }
    return OutlinedButton.icon(
      onPressed: action,
      icon: icon,
      label: Text(_checking ? 'Checking…' : 'Sync this record'),
    );
  }
}

class _RecordSyncResultDialog extends StatefulWidget {
  const _RecordSyncResultDialog({
    required this.message,
    this.onSendError,
    this.previewRepair,
  });

  final String message;
  final Future<String> Function()? onSendError;
  final Future<RecordRepairPreview> Function()? previewRepair;

  @override
  State<_RecordSyncResultDialog> createState() =>
      _RecordSyncResultDialogState();
}

class _RecordSyncResultDialogState extends State<_RecordSyncResultDialog> {
  bool _sending = false;
  bool _sent = false;
  bool _loadingPreview = false;
  bool _verified = false;
  String? _reportStatus;

  Future<void> _send() async {
    final cb = widget.onSendError;
    if (cb == null || _sending || _sent) return;
    setState(() => _sending = true);
    try {
      final reply = await cb();
      if (!mounted) return;
      setState(() {
        _sending = false;
        _sent = reply.startsWith('Error report');
        _reportStatus = reply;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _reportStatus = 'Could not send error report right now.';
      });
    }
  }

  Future<void> _openPreview() async {
    setState(() => _loadingPreview = true);
    try {
      final preview = await widget.previewRepair!();
      if (!mounted) return;
      final status = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _RecordRepairDialog(preview: preview),
      );
      if (mounted && status != null) {
        setState(() {
          _verified = status == 'Verified with hosting';
          _reportStatus = _verified ? null : status;
          if (_verified) _sent = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _reportStatus = 'Could not load the repair preview. Try again when hosting is available.');
      }
    } finally {
      if (mounted) setState(() => _loadingPreview = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Record sync'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_verified ? 'Verified with hosting' : widget.message),
          if (_reportStatus != null) ...[
            const SizedBox(height: 12),
            Text(
              _reportStatus!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: _sent
                        ? Colors.green.shade800
                        : Theme.of(context).colorScheme.error,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ],
      ),
      actionsAlignment: !_verified && widget.previewRepair != null
          ? MainAxisAlignment.spaceBetween : MainAxisAlignment.end,
      actions: [
        if (!_verified && widget.previewRepair != null)
          TextButton(
            onPressed: _loadingPreview || _sending ? null : _openPreview,
            child: Text(_loadingPreview ? 'Loading…' : 'Insert this row'),
          ),
        if (widget.onSendError != null && !_sent)
          TextButton.icon(
            onPressed: _sending || _loadingPreview ? null : _send,
            icon: _sending
                ? const SizedBox.square(
                    dimension: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.bug_report_outlined, size: 18),
            label: Text(_sending ? 'Sending...' : 'Send Error'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

/// Shows an overall bill discount dialog supporting either direct discount entry
/// or target final amount (e.g., ₹512 -> ₹500 sets ₹12 discount), plus smart
/// round-down suggestion chips. Returns the chosen discount in paise, or null
/// when cancelled.
Future<int?> showOverallBillDiscountDialog(
  BuildContext context, {
  required int subtotalPaise,
  required int currentDiscountPaise,
  int taxPaise = 0,
  String title = 'Overall Bill Discount',
}) => showDialog<int>(
  context: context,
  builder: (_) => _OverallBillDiscountDialog(
    title: title,
    subtotalPaise: subtotalPaise,
    currentDiscountPaise: currentDiscountPaise,
    taxPaise: taxPaise,
  ),
);

class _OverallBillDiscountDialog extends StatefulWidget {
  const _OverallBillDiscountDialog({
    required this.title,
    required this.subtotalPaise,
    required this.currentDiscountPaise,
    required this.taxPaise,
  });

  final String title;
  final int subtotalPaise;
  final int currentDiscountPaise;
  final int taxPaise;

  @override
  State<_OverallBillDiscountDialog> createState() =>
      _OverallBillDiscountDialogState();
}

class _OverallBillDiscountDialogState
    extends State<_OverallBillDiscountDialog> {
  late final TextEditingController _discCtrl;
  late final TextEditingController _finalCtrl;
  bool _syncing = false;
  String? _error;

  int get _grossPaise => widget.subtotalPaise + widget.taxPaise;

  @override
  void initState() {
    super.initState();
    final clamped = widget.currentDiscountPaise.clamp(0, widget.subtotalPaise);
    _discCtrl = TextEditingController(
      text: clamped > 0 ? (clamped / 100).toStringAsFixed(2) : '',
    );
    _finalCtrl = TextEditingController(
      text: ((_grossPaise - clamped) / 100).toStringAsFixed(2),
    );
  }

  @override
  void dispose() {
    _discCtrl.dispose();
    _finalCtrl.dispose();
    super.dispose();
  }

  int? _parsePaise(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) return 0;
    final parsed = double.tryParse(cleaned);
    if (parsed == null || !parsed.isFinite || parsed < 0) return null;
    return (parsed * 100).round();
  }

  void _onDiscountChanged(String value) {
    if (_syncing) return;
    _syncing = true;
    try {
      final paise = _parsePaise(value);
      if (paise == null || paise > widget.subtotalPaise) {
        setState(
          () => _error =
              'Discount must be between ₹0.00 and ₹${(widget.subtotalPaise / 100).toStringAsFixed(2)}.',
        );
      } else {
        _finalCtrl.text = ((_grossPaise - paise) / 100).toStringAsFixed(2);
        setState(() => _error = null);
      }
    } finally {
      _syncing = false;
    }
  }

  void _onFinalChanged(String value) {
    if (_syncing) return;
    _syncing = true;
    try {
      final target = _parsePaise(value);
      if (target == null || target > _grossPaise || target < widget.taxPaise) {
        setState(
          () => _error =
              'Final total must be between ₹${(widget.taxPaise / 100).toStringAsFixed(2)} and ₹${(_grossPaise / 100).toStringAsFixed(2)}.',
        );
      } else {
        final disc = _grossPaise - target;
        _discCtrl.text = disc > 0 ? (disc / 100).toStringAsFixed(2) : '0.00';
        setState(() => _error = null);
      }
    } finally {
      _syncing = false;
    }
  }

  void _applyDiscountPaise(int discPaise) {
    final clamped = discPaise.clamp(0, widget.subtotalPaise);
    _syncing = true;
    _discCtrl.text = clamped > 0 ? (clamped / 100).toStringAsFixed(2) : '';
    _finalCtrl.text = ((_grossPaise - clamped) / 100).toStringAsFixed(2);
    _syncing = false;
    setState(() => _error = null);
  }

  List<({String label, int discountPaise})> _quickSuggestions() {
    final gross = _grossPaise;
    final out = <({String label, int discountPaise})>[];
    final seen = <int>{};
    for (final step in const [500, 1000, 5000, 10000]) {
      final rem = gross % step;
      if (rem > 0 && rem <= widget.subtotalPaise && seen.add(rem)) {
        final target = gross - rem;
        out.add((
          label:
              '₹${(target / 100).toStringAsFixed(0)} (-₹${(rem / 100).toStringAsFixed(rem % 100 == 0 ? 0 : 2)})',
          discountPaise: rem,
        ));
      }
      if (out.length >= 3) break;
    }
    return out;
  }

  void _submit() {
    final paise = _parsePaise(_discCtrl.text);
    if (paise == null || paise < 0 || paise > widget.subtotalPaise) {
      setState(
        () => _error =
            'Enter a valid discount up to ₹${(widget.subtotalPaise / 100).toStringAsFixed(2)}.',
      );
      return;
    }
    Navigator.pop(context, paise);
  }

  @override
  Widget build(BuildContext context) {
    final suggestions = _quickSuggestions();
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Subtotal: ₹${(widget.subtotalPaise / 100).toStringAsFixed(2)}'
              '${widget.taxPaise > 0 ? ' · Tax: ₹${(widget.taxPaise / 100).toStringAsFixed(2)}' : ''}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            if (suggestions.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final s in suggestions)
                    ActionChip(
                      label: Text(s.label, style: const TextStyle(fontSize: 12)),
                      onPressed: () => _applyDiscountPaise(s.discountPaise),
                    ),
                  ActionChip(
                    label: const Text('Clear', style: TextStyle(fontSize: 12)),
                    onPressed: () => _applyDiscountPaise(0),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('overall-discount-input'),
              controller: _discCtrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: _onDiscountChanged,
              onSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                labelText: 'Overall Discount (₹)',
                hintText: 'e.g. 12',
                prefixText: '₹ ',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const ValueKey('overall-final-total-input'),
              controller: _finalCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: _onFinalChanged,
              onSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                labelText: 'Final Bill Total (₹)',
                hintText: 'e.g. 500',
                prefixText: '₹ ',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey('overall-discount-apply-btn'),
          onPressed: _submit,
          child: const Text('Apply'),
        ),
      ],
    );
  }
}

class _RecordRepairDialog extends StatefulWidget {
  const _RecordRepairDialog({required this.preview});
  final RecordRepairPreview preview;

  @override
  State<_RecordRepairDialog> createState() => _RecordRepairDialogState();
}

class _RecordRepairDialogState extends State<_RecordRepairDialog> {
  bool _applying = false;
  String? _error;

  Future<void> _apply() async {
    setState(() {
      _applying = true;
      _error = null;
    });
    try {
      final status = await widget.preview.apply();
      if (mounted) Navigator.pop(context, status);
    } catch (_) {
      if (mounted) {
        setState(() {
          _applying = false;
          _error = 'Could not confirm the repair. Retry or open a fresh preview.';
        });
      }
    }
  }

  Widget _values(Object? value) {
    if (value is List) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final row in value) Padding(
          padding: const EdgeInsets.only(bottom: 8), child: _values(row),
        ),
      ]);
    }
    if (value is Map) {
      if (value['table'] is String && value['row'] is Map) {
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value['table'] as String, style: const TextStyle(fontWeight: FontWeight.bold)),
          _values(value['row']),
        ]);
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final entry in value.entries)
          if (entry.value is Map || entry.value is List) ...[
            Text(entry.key.toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
            _values(entry.value),
          ] else if (!const {'sync_status', 'last_updated', 'modified_at_ms',
              'row_version', 'record_version', 'customer_uid', 'deleted'}.contains(entry.key))
            Text('${entry.key.toString().replaceAll('_', ' ')}  ${entry.value ?? '—'}'),
      ]);
    }
    return Text(value?.toString() ?? 'Missing on hosting');
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_applying,
    child: AlertDialog(
      title: const Text('Insert this row'),
      scrollable: true,
      content: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Hosting', style: Theme.of(context).textTheme.titleMedium),
        _values(widget.preview.hosting),
        const Divider(),
        Text('This device', style: Theme.of(context).textTheme.titleMedium),
        _values(widget.preview.device),
        if (_error != null)
          Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      ]),
      actions: [
        TextButton(onPressed: _applying ? null : () => Navigator.pop(context),
            child: const Text('Cancel')),
        FilledButton(onPressed: _applying ? null : _apply,
            child: Text(_applying ? 'Applying…' : 'Force Insert')),
      ],
    ),
  );
}

/// Compact overview metrics sized from their local viewport, not an aspect ratio.
class UiOverviewGrid extends StatelessWidget {
  const UiOverviewGrid({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = (MediaQuery.textScalerOf(context).scale(14) / 14)
            .clamp(1.0, double.infinity)
            .toDouble();
        final width = constraints.maxWidth / textScale;
        final columns =
            (width >= 1400
                    ? 5
                    : width >= 1100
                    ? 4
                    : width >= 780
                    ? 3
                    : width >= 320
                    ? 2
                    : 1)
                .clamp(1, children.length)
                .toInt();
        return GridView(
          primary: false,
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisExtent: 148 * textScale,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
          ),
          children: children,
        );
      },
    );
  }
}

/// Optional developer preview of all 14 styles.
///
/// This page is NOT linked from KALLAH navigation or customer Layout settings.
/// A developer must deliberately open it from their own debug/test route.
/// The public reusable API remains [UiHorizontalScroll].
class UiKitDeveloperGallery extends StatefulWidget {
  const UiKitDeveloperGallery({super.key});

  @override
  State<UiKitDeveloperGallery> createState() => _UiKitDeveloperGalleryState();
}

class _UiKitDeveloperGalleryState extends State<UiKitDeveloperGallery> {
  static const _sampleItems = <UiItem<void>>[
    UiItem(
      id: 'tea',
      title: 'Tea',
      subtitle: 'Refreshing blends',
      icon: Icons.local_cafe_outlined,
      badge: 'New',
      detail: '20% OFF',
      color: Color(0xFF4E9D3A),
    ),
    UiItem(
      id: 'bakery',
      title: 'Bakery',
      subtitle: 'Freshly baked',
      icon: Icons.bakery_dining_outlined,
      badge: 'Offers',
      detail: 'Buy 1 Get 1',
      color: Color(0xFFE18F21),
    ),
    UiItem(
      id: 'grocery',
      title: 'Grocery',
      subtitle: 'Daily essentials',
      icon: Icons.shopping_basket_outlined,
      badge: 'Deals',
      detail: 'Up to 30%',
      color: Color(0xFF328AD2),
    ),
    UiItem(
      id: 'snacks',
      title: 'Snacks',
      subtitle: 'Quick bites',
      icon: Icons.fastfood_outlined,
      badge: 'Fresh',
      detail: '₹99 Only',
      color: Color(0xFFDD5D73),
    ),
    UiItem(
      id: 'drinks',
      title: 'Drinks',
      subtitle: 'Cool and refreshing',
      icon: Icons.local_drink_outlined,
      badge: '-20%',
      detail: 'Special',
      color: Color(0xFF9762CD),
    ),
    UiItem(
      id: 'fruits',
      title: 'Fruits',
      subtitle: 'Fresh every day',
      icon: Icons.apple_outlined,
      color: Color(0xFFD95870),
    ),
    UiItem(
      id: 'dairy',
      title: 'Dairy',
      subtitle: 'Milk, curd and more',
      icon: Icons.icecream_outlined,
      color: Color(0xFF539CCB),
    ),
  ];

  final Map<UiHorizontalStyle, List<UiItem<void>>> _orders = {};
  final Map<UiHorizontalStyle, String> _selection = {};

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final styles = UiHorizontalStyle.values;
    return Scaffold(
      appBar: AppBar(
        title: const Text('UI Kit · Developer Preview'),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 12),
        itemCount: styles.length,
        itemBuilder: (context, index) {
          final style = styles[index];
          final items = _orders.putIfAbsent(
            style,
            () => List<UiItem<void>>.of(_sampleItems),
          );
          return Padding(
            padding: const EdgeInsets.fromLTRB(12, 3, 12, 13),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.5),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        children: [
                          Text(
                            'Style ' + (index + 1).toString(),
                            style: TextStyle(
                              color: scheme.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              style.title,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const Icon(Icons.swipe, size: 17),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    UiHorizontalScroll<void>(
                      key: ValueKey(style.id),
                      items: items,
                      style: style,
                      selectedId: _selection[style],
                      onTap: (item) {
                        setState(() => _selection[style] = item.id);
                      },
                      onReorder: (newOrder) {
                        setState(() => _orders[style] = newOrder);
                      },
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
