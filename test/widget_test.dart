import 'dart:async';

import 'package:app_kallah_pos/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common/sqlite_api.dart';

void main() {
  testWidgets('SQLite test page shows the opening state', (tester) async {
    // சோதனையில் real device database உருவாக்க வேண்டாம்.
    final pendingDatabase = Completer<Database>();
    await tester.pumpWidget(MyApp(databaseFuture: pendingDatabase.future));

    expect(find.text('KALLAH SQLite Test'), findsOneWidget);
    expect(find.text('Opening local SQLite database...'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
