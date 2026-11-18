import 'package:app_kallah_pos/app.dart';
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
}
