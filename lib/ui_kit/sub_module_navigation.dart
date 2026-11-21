import 'package:flutter/material.dart';

import 'core/ui_item.dart';
import 'core/ui_styles.dart';

/// Module-level navigation, not a replacement for the application's main menu.
///
/// The parent supplies stable sub-module IDs and existing pages. This widget
/// owns only the selected tab and swipe synchronization; it never reads a
/// database, changes module permissions, or creates a second route registry.
class UiSubModuleNavigation<T> extends StatefulWidget {
  const UiSubModuleNavigation({
    super.key,
    required this.items,
    required this.style,
    required this.pageBuilder,
    this.onChanged,
    this.selectedId,
    this.contentHeight = 260,
    this.navigationWidth = 226,
  }) : assert(contentHeight > 0),
       assert(navigationWidth > 0);

  final List<UiItem<T>> items;
  final UiSubModuleStyle style;
  final Widget Function(BuildContext, UiItem<T>) pageBuilder;
  final ValueChanged<UiItem<T>>? onChanged;
  final String? selectedId;
  final double contentHeight;
  final double navigationWidth;

  @override
  State<UiSubModuleNavigation<T>> createState() => _UiSubModuleNavigationState<T>();
}

class _UiSubModuleNavigationState<T> extends State<UiSubModuleNavigation<T>> {
  late final PageController _pageController;
  late int _selectedIndex;

  List<UiItem<T>> get _available =>
      widget.items.where((item) => item.enabled).toList(growable: false);

  int _indexFor(List<UiItem<T>> items, String? id) {
    final found = items.indexWhere((item) => item.id == id);
    return found < 0 ? 0 : found;
  }

  @override
  void initState() {
    super.initState();
    _selectedIndex = _indexFor(_available, widget.selectedId);
    _pageController = PageController(initialPage: _selectedIndex);
  }

  @override
  void didUpdateWidget(covariant UiSubModuleNavigation<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final items = _available;
    final oldItems =
        oldWidget.items.where((item) => item.enabled).toList(growable: false);
    final previousId = oldItems.isEmpty
        ? null
        : oldItems[_selectedIndex < oldItems.length ? _selectedIndex : oldItems.length - 1].id;
    final nextIndex = _indexFor(items, widget.selectedId ?? previousId);
    if (_selectedIndex == nextIndex) return;
    _selectedIndex = nextIndex;
    if (_pageController.hasClients && items.isNotEmpty) {
      _pageController.jumpToPage(nextIndex);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _select(int index, {bool fromSwipe = false}) {
    final items = _available;
    if (index < 0 || index >= items.length) return;
    if (index != _selectedIndex) {
      setState(() => _selectedIndex = index);
      widget.onChanged?.call(items[index]);
    }
    if (!fromSwipe && _pageController.hasClients) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Widget _pages(List<UiItem<T>> items) => SizedBox(
    height: widget.contentHeight,
    child: PageView.builder(
      controller: _pageController,
      itemCount: items.length,
      onPageChanged: (index) => _select(index, fromSwipe: true),
      itemBuilder: (context, index) => KeyedSubtree(
        key: ValueKey('sub-module-page-' + items[index].id),
        child: widget.pageBuilder(context, items[index]),
      ),
    ),
  );

  double get _horizontalHeight => switch (widget.style) {
    UiSubModuleStyle.segmentedCards ||
    UiSubModuleStyle.glassCards => 78,
    UiSubModuleStyle.featureCards => 90,
    _ => 56,
  };

  double _horizontalWidth(UiItem<T> item) => switch (widget.style) {
    UiSubModuleStyle.pillTabs => 110,
    UiSubModuleStyle.segmentedCards => 110,
    UiSubModuleStyle.iconLabelTabs => 136,
    UiSubModuleStyle.underlinedTabs => 104,
    UiSubModuleStyle.glassCards => 108,
    UiSubModuleStyle.compactChips => 118,
    UiSubModuleStyle.featureCards => 178,
    _ => 116,
  };

  Widget _tile(BuildContext context, UiItem<T> item, int index) {
    final colors = Theme.of(context).colorScheme;
    final active = _selectedIndex == index;
    final style = widget.style;
    final labelColor = active ? colors.onPrimary : colors.onSurface;
    final muted = active
        ? colors.onPrimary.withValues(alpha: 0.80)
        : colors.onSurfaceVariant;
    final accent = active ? colors.onPrimary : colors.primary;
    final isUnderline = style == UiSubModuleStyle.underlinedTabs;
    final isIconLabel = style == UiSubModuleStyle.iconLabelTabs;
    final isCompact = style == UiSubModuleStyle.compactChips;
    final isRail = style == UiSubModuleStyle.iconRail;
    final isStepper = style == UiSubModuleStyle.steppedNavigation;
    final isFeature = style == UiSubModuleStyle.featureCards;
    final isCard = style == UiSubModuleStyle.segmentedCards ||
        style == UiSubModuleStyle.glassCards;
    final isStacked = style == UiSubModuleStyle.stackedCards ||
        style == UiSubModuleStyle.categoryTiles;
    final isHybrid = style == UiSubModuleStyle.hybridCardList;
    // Underlined Tabs (Template 04) use a transparent tab surface so the
    // active label and its theme-coloured underline remain visible.
    final background = isUnderline
        ? Colors.transparent
        : (active ? colors.primary : colors.surfaceContainerLow);
    final title = Text(
      item.title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: isUnderline
            ? (active ? colors.primary : colors.onSurface)
            : labelColor,
        fontSize: isCompact ? 11 : 12.5,
        fontWeight: active ? FontWeight.w800 : FontWeight.w600,
      ),
    );
    final icon = Icon(
      item.icon ?? Icons.view_module_outlined,
      color: isUnderline ? colors.primary : accent,
      size: isFeature ? 30 : 19,
    );

    Widget content;
    if (isStepper) {
      content = Row(
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: active ? colors.onPrimary : colors.primaryContainer,
            child: Text(
              (index + 1).toString(),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: active ? colors.primary : colors.onPrimaryContainer,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(child: title),
        ],
      );
    } else if (isFeature) {
      content = Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                title,
                const SizedBox(height: 5),
                Text(
                  item.subtitle ?? 'Open section',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: muted, fontSize: 10),
                ),
              ],
            ),
          ),
          icon,
        ],
      );
    } else if (isCard) {
      content = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [icon, const SizedBox(height: 7), title],
      );
    } else if (isStacked || (isHybrid && active)) {
      content = Row(
        children: [
          icon,
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                title,
                if (item.subtitle != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    item.subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: muted, fontSize: 10),
                  ),
                ],
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: muted, size: 18),
        ],
      );
    } else if (style.isVertical || isIconLabel || isCompact) {
      content = Row(
        children: [
          if (isRail)
            Container(
              width: 35,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active
                    ? colors.onPrimary.withValues(alpha: 0.15)
                    : colors.primaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: icon,
            )
          else icon,
          const SizedBox(width: 8),
          Expanded(child: title),
          if (isHybrid) Icon(Icons.chevron_right, size: 15, color: muted),
        ],
      );
    } else {
      content = Center(child: title);
    }

    return Semantics(
      button: true,
      selected: active,
      label: item.title,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('sub-module-tab-' + style.id + '-' + item.id),
          onTap: () => _select(index),
          borderRadius: BorderRadius.circular(isUnderline ? 3 : 13),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            alignment: Alignment.center,
            padding: EdgeInsets.symmetric(
              horizontal: isCompact ? 9 : 12,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color: background,
              gradient: style == UiSubModuleStyle.glassCards && active
                  ? LinearGradient(
                      colors: [
                        colors.primary,
                        colors.tertiary,
                      ],
                    )
                  : null,
              borderRadius: BorderRadius.circular(
                isUnderline ? 3 : (isFeature ? 18 : 13),
              ),
              border: Border.all(
                color: isUnderline
                    ? Colors.transparent
                    : active
                        ? colors.primary
                        : colors.outlineVariant.withValues(alpha: 0.6),
              ),
              boxShadow: active && (isFeature || isCard || isStacked)
                  ? [
                      BoxShadow(
                        color: colors.primary.withValues(alpha: 0.16),
                        blurRadius: 9,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            foregroundDecoration: isUnderline
                ? BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: active ? colors.primary : Colors.transparent,
                        width: 3,
                      ),
                    ),
                  )
                : null,
            child: content,
          ),
        ),
      ),
    );
  }

  Widget _horizontalNavigation(List<UiItem<T>> items) {
    return SizedBox(
      height: _horizontalHeight,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) => SizedBox(
          width: _horizontalWidth(items[index]),
          child: _tile(context, items[index], index),
        ),
      ),
    );
  }

  Widget _verticalNavigation(List<UiItem<T>> items) {
    final style = widget.style;
    if (style == UiSubModuleStyle.accordionSections) {
      final middle = (items.length / 2).ceil();
      return ListView(
        padding: const EdgeInsets.all(5),
        children: [
          for (var group = 0; group < 2; group++)
            if ((group == 0 ? items.take(middle) : items.skip(middle))
                .isNotEmpty)
              ExpansionTile(
                key: ValueKey('sub-module-group-' + group.toString()),
                initiallyExpanded: true,
                tilePadding: const EdgeInsets.symmetric(horizontal: 10),
                title: Text(group == 0 ? 'Operations' : 'Insights'),
                children: [
                  for (var i = group == 0 ? 0 : middle;
                      i < (group == 0 ? middle : items.length);
                      i++)
                    SizedBox(
                      height: 43,
                      child: _tile(context, items[i], i),
                    ),
                ],
              ),
        ],
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(8),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 6),
      itemBuilder: (context, index) => SizedBox(
        height: switch (style) {
          UiSubModuleStyle.stackedCards ||
          UiSubModuleStyle.categoryTiles => 64,
          UiSubModuleStyle.hybridCardList when _selectedIndex == index => 65,
          _ => 44,
        },
        child: _tile(context, items[index], index),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    assert(
      widget.items.map((item) => item.id).toSet().length == widget.items.length,
      'Sub-module IDs must be unique.',
    );
    final items = _available;
    if (items.isEmpty) return const SizedBox.shrink();

    if (!widget.style.isVertical) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _horizontalNavigation(items),
          _pages(items),
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        // A narrow phone stacks the vertically scrollable selector above
        // content; wider Windows/tablet screens retain the left navigation.
        final wide = constraints.maxWidth >= 620;
        if (!wide) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(height: 160, child: _verticalNavigation(items)),
              _pages(items),
            ],
          );
        }
        return SizedBox(
          height: widget.contentHeight,
          child: Row(
            children: [
              SizedBox(
                width: widget.navigationWidth,
                child: _verticalNavigation(items),
              ),
              const VerticalDivider(width: 1),
              Expanded(child: _pages(items)),
            ],
          ),
        );
      },
    );
  }
}
