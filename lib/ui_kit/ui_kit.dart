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

/// A cloud action confirms only the record that the user selected.
class RecordSyncButton extends StatefulWidget {
  const RecordSyncButton({
    super.key,
    required this.sync,
    this.onSendError,
    this.compact = false,
  });

  final Future<String> Function() sync;
  final Future<String> Function(String message)? onSendError;
  final bool compact;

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
  });

  final String message;
  final Future<String> Function()? onSendError;

  @override
  State<_RecordSyncResultDialog> createState() =>
      _RecordSyncResultDialogState();
}

class _RecordSyncResultDialogState extends State<_RecordSyncResultDialog> {
  bool _sending = false;
  bool _sent = false;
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

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Record sync'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.message),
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
      actions: [
        if (widget.onSendError != null && !_sent)
          TextButton.icon(
            onPressed: _sending ? null : _send,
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
