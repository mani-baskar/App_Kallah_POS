import 'package:app_kallah_pos/core/common/test_page.dart';
import 'package:app_kallah_pos/ui_kit/ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _tabs = <UiItem<int>>[
  UiItem(id: 'overview', title: 'Overview',
      icon: Icons.dashboard_outlined, value: 1),
  UiItem(id: 'sales', title: 'Sales',
      icon: Icons.point_of_sale_outlined, value: 2),
  UiItem(id: 'orders', title: 'Orders',
      icon: Icons.receipt_long_outlined, value: 3),
];

Widget _host(
  UiSubModuleStyle style, {
  List<UiItem<int>> items = _tabs,
  ValueChanged<UiItem<int>>? onChanged,
  ValueChanged<List<UiItem<int>>>? onReorder,
  bool reorderable = true,
  String? selectedId,
}) => MaterialApp(
  home: Scaffold(
    body: SingleChildScrollView(
      child: UiSubModuleNavigation<int>(
        items: items,
        style: style,
        selectedId: selectedId,
        onChanged: onChanged,
        onReorder: onReorder,
        reorderable: reorderable,
        contentHeight: 260,
        pageBuilder: (_, item) => Center(child: Text('PAGE ' + item.id)),
      ),
    ),
  ),
);

Future<void> _longPressAndMove(
  WidgetTester tester,
  Finder target,
  Offset movement,
) async {
  final gesture = await tester.startGesture(tester.getCenter(target));
  await tester.pump(const Duration(milliseconds: 750));
  await gesture.moveBy(movement);
  await tester.pump(const Duration(milliseconds: 350));
  await gesture.up();
  await tester.pumpAndSettle();
}

void main() {
  test('sub-module styles have 17 stable unique IDs and preserve old styles', () {
    expect(UiSubModuleStyle.values, hasLength(17));
    expect(
      UiSubModuleStyle.values.map((style) => style.id).toSet(),
      hasLength(14),
    );
    expect(UiSubModuleStyle.values.where((style) => style.isVertical),
        hasLength(7));
    expect(UiSubModuleStyle.values.where((style) => style.isPoster),
        hasLength(3));
    expect(UiHorizontalStyle.values, hasLength(14));
    expect(UiVerticalStyle.values, hasLength(14));
  });

  // Only Templates 02 and 05 receive portrait artwork tiles.
  for (final style in [
    UiSubModuleStyle.segmentedCards,
    UiSubModuleStyle.glassCards,
  ]) {
    testWidgets('portrait card has a large top icon: ' + style.id,
        (tester) async {
      await tester.pumpWidget(_host(style));
      final tab = find.byKey(
        ValueKey('sub-module-tab-' + style.id + '-overview'),
      );
      final bounds = tester.getSize(tab);
      expect(bounds.height, greaterThan(bounds.width));
      expect(bounds.width, 128);
      final icon = find.descendant(
        of: tab,
        matching: find.byIcon(Icons.dashboard_outlined),
      );
      expect(icon, findsOneWidget);
      expect(tester.widget<Icon>(icon).size, 54);
      expect(find.text('Overview'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  // New poster templates show full-bleed artwork behind the title and never
  // introduce an icon on the tab itself.
  for (final config in [
    (UiSubModuleStyle.cinematicPoster, 150.0),
    (UiSubModuleStyle.centerHeadlinePoster, 168.0),
    (UiSubModuleStyle.editorialStripPoster, 160.0),
  ]) {
    final style = config.$1;
    testWidgets('full poster with overlaid text: ' + style.id,
        (tester) async {
      await tester.pumpWidget(_host(style));
      final tab = find.byKey(
        ValueKey('sub-module-tab-' + style.id + '-overview'),
      );
      final bounds = tester.getSize(tab);
      expect(bounds.height, greaterThan(bounds.width));
      expect(bounds.width, config.$2);
      expect(find.descendant(of: tab, matching: find.text('Overview')),
          findsOneWidget);
      expect(find.descendant(of: tab, matching: find.byType(Icon)),
          findsNothing);
      expect(find.text('PAGE overview'), findsOneWidget);
      expect(find.byType(ReorderableListView), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final style in UiSubModuleStyle.values) {
    testWidgets('renders module navigator ' + style.id, (tester) async {
      await tester.pumpWidget(_host(style));
      expect(find.byType(UiSubModuleNavigation<int>), findsOneWidget);
      expect(find.byType(ReorderableListView), findsOneWidget);
      expect(
        find.byKey(ValueKey('sub-module-tab-' + style.id + '-overview')),
        findsOneWidget,
      );
      expect(find.text('PAGE overview'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('tab selection changes the matching existing content page',
      (tester) async {
    UiItem<int>? selection;
    await tester.pumpWidget(
      _host(
        UiSubModuleStyle.pillTabs,
        onChanged: (item) => selection = item,
      ),
    );
    await tester.tap(
      find.byKey(const ValueKey('sub-module-tab-sub_pill_tabs-sales')),
    );
    await tester.pumpAndSettle();
    expect(selection?.id, 'sales');
    expect(selection?.value, 2);
    expect(find.text('PAGE sales'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('swiping a content page updates the selected sub-module',
      (tester) async {
    UiItem<int>? selection;
    await tester.pumpWidget(
      _host(
        UiSubModuleStyle.verticalPillMenu,
        onChanged: (item) => selection = item,
      ),
    );
    await tester.drag(find.byType(PageView), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(selection?.id, 'sales');
    expect(find.text('PAGE sales'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('disabled sub-module is absent from navigation',
      (tester) async {
    await tester.pumpWidget(
      _host(
        UiSubModuleStyle.iconLabelTabs,
        items: [
          _tabs[0],
          const UiItem<int>(
            id: 'disabled', title: 'Disabled', enabled: false,
          ),
          _tabs[2],
        ],
      ),
    );
    expect(find.text('Disabled'), findsNothing);
    expect(find.text('PAGE overview'), findsOneWidget);
  });

  testWidgets('long-press horizontal reorder keeps selected page by ID',
      (tester) async {
    List<UiItem<int>>? reordered;
    final changed = <String>[];
    await tester.pumpWidget(
      _host(
        UiSubModuleStyle.pillTabs,
        selectedId: 'sales',
        onReorder: (items) => reordered = items,
        onChanged: (item) => changed.add(item.id),
      ),
    );
    await _longPressAndMove(
      tester,
      find.byKey(const ValueKey('sub-module-tab-sub_pill_tabs-sales')),
      const Offset(-155, 0),
    );
    expect(reordered, isNotNull);
    expect(reordered!.map((item) => item.id).toList(), [
      'sales', 'overview', 'orders',
    ]);
    expect(find.text('PAGE sales'), findsOneWidget);
    expect(changed, isEmpty, reason: 'Reorder must not navigate to a new page.');

    await tester.drag(find.byType(PageView), const Offset(-650, 0));
    await tester.pumpAndSettle();
    expect(changed.last, 'overview');
    expect(find.text('PAGE overview'), findsOneWidget);
  });

  testWidgets('long-press vertical reorder emits original stable IDs',
      (tester) async {
    List<UiItem<int>>? reordered;
    await tester.pumpWidget(
      _host(
        UiSubModuleStyle.verticalPillMenu,
        onReorder: (items) => reordered = items,
      ),
    );
    await _longPressAndMove(
      tester,
      find.byKey(const ValueKey('sub-module-tab-sub_vertical_pills-sales')),
      const Offset(0, -90),
    );
    expect(reordered, isNotNull);
    expect(reordered!.first.id, 'sales');
    expect(reordered!.first.value, 2);
    expect(find.text('PAGE overview'), findsOneWidget);
  });

  testWidgets('accordion navigation remains reorderable',
      (tester) async {
    List<UiItem<int>>? reordered;
    await tester.pumpWidget(
      _host(
        UiSubModuleStyle.accordionSections,
        onReorder: (items) => reordered = items,
      ),
    );
    await _longPressAndMove(
      tester,
      find.byKey(const ValueKey('sub-module-tab-sub_accordion-sales')),
      const Offset(0, -115),
    );
    expect(reordered, isNotNull);
    expect(reordered!.first.id, 'sales');
  });

  testWidgets('reorder can be disabled without losing normal navigation',
      (tester) async {
    await tester.pumpWidget(
      _host(UiSubModuleStyle.pillTabs, reorderable: false),
    );
    expect(find.byType(ReorderableListView), findsNothing);
    await tester.tap(
      find.byKey(const ValueKey('sub-module-tab-sub_pill_tabs-sales')),
    );
    await tester.pumpAndSettle();
    expect(find.text('PAGE sales'), findsOneWidget);
  });

  testWidgets('common Test page swaps its three previews in place',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: TestPage()));
    expect(
      find.byKey(const ValueKey('horizontal-template-gallery')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('test-template-button-1')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('vertical-template-gallery')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('test-template-button-2')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('sub-module-template-gallery')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
