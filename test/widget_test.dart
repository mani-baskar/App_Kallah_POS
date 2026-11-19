import 'package:app_kallah_pos/app.dart';
import 'package:app_kallah_pos/features/home/dashboard_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('15-module UI loads with bottom navigation and layout',
      (WidgetTester tester) async {
    // மொபைல் screen-க்கு ஏற்ற அளவு.
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const KallahApp());
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('hub-dashboard')), findsOneWidget);
    expect(find.byKey(const ValueKey('hub-more')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('hub-more')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('menu-layout')), findsOneWidget);
    expect(find.byKey(const ValueKey('menu-exit')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('menu-layout')));
    await tester.pumpAndSettle();

    // Layout screen-ல் நான்கு themes-உம் icon arrange option-உம் இருக்க வேண்டும்.
    for (final name in ['coral', 'sunrise', 'ocean', 'orchid']) {
      expect(find.byKey(ValueKey('theme-$name')), findsOneWidget);
    }
    await tester.tap(find.byKey(const ValueKey('layout-icon-rearrange')));
    await tester.pumpAndSettle();

    // More fixed; மற்ற icons-ஐ மாற்றிக் கொள்ளலாம்.
    expect(find.text('More'), findsWidgets);
    expect(find.byKey(const ValueKey('save-layout')), findsOneWidget);
  });

  testWidgets('Dashboard reads three periods and KPI values from JSON',
      (WidgetTester tester) async {
    // Dashboard data: JSON assets மட்டும்; SQLite/API mock தேவையில்லை.
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: DashboardPage())),
    );
    await tester.pumpAndSettle();

    expect(find.text('Overall Sales'), findsOneWidget);
    expect(find.text('₹6,353.00'), findsOneWidget);
    expect(find.byKey(const ValueKey('dashboard-kpi-Collections')), findsOneWidget);

    final selector = find.byType(DropdownButtonFormField<String>);
    await tester.tap(selector);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Today').last);
    await tester.pumpAndSettle();
    expect(find.text('₹1,142.00'), findsWidgets);

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Last 30 Days').last);
    await tester.pumpAndSettle();
    expect(find.text('₹28,540.00'), findsOneWidget);

    await tester.drag(
      find.byKey(const ValueKey('dashboard-list')),
      const Offset(0, -500),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('dashboard-trend-plot')), findsOneWidget);
  });

}
