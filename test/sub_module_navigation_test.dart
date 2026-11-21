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
  String? selectedId,
}) => MaterialApp(
  home: Scaffold(
    body: SingleChildScrollView(
      child: UiSubModuleNavigation<int>(
        items: items,
        style: style,
        selectedId: selectedId,
        onChanged: onChanged,
        contentHeight: 260,
        pageBuilder: (_, item) => Center(child: Text('PAGE ' + item.id)),
      ),
    ),
  ),
);

void main() {
  test('sub-module styles have 14 stable unique IDs and preserve old styles', () {
    expect(UiSubModuleStyle.values, hasLength(14));
    expect(
      UiSubModuleStyle.values.map((style) => style.id).toSet(),
      hasLength(14),
    );
    expect(UiSubModuleStyle.values.where((style) => style.isVertical),
        hasLength(7));
    expect(UiHorizontalStyle.values, hasLength(14));
    expect(UiVerticalStyle.values, hasLength(14));
  });

  for (final style in UiSubModuleStyle.values) {
    testWidgets('renders module navigator ' + style.id, (tester) async {
      await tester.pumpWidget(_host(style));
      expect(find.byType(UiSubModuleNavigation<int>), findsOneWidget);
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
