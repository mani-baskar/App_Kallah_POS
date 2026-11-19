import 'dart:convert';
import 'dart:io';

import 'package:app_kallah_pos/core/database/app_database.dart';
import 'package:app_kallah_pos/Secret Page/secret_db_dashboard_tab.dart';
import 'package:app_kallah_pos/Secret Page/secret_db_export_service.dart';
import 'package:app_kallah_pos/Secret Page/secret_db_service.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';

void main() {
  test('Secret Console reuses SQLCipher, audits master CRUD, soft-deletes and exports',
      () async {
    sqfliteFfiInit();
    final folder = await Directory.systemTemp.createTemp('kallah_secret_test_');
    final db = AppDatabase(
      databaseFactory: databaseFactoryFfiNoIsolate,
      databasePath: path.join(folder.path, 'kallah.db'),
      databaseKey: base64UrlEncode(List<int>.generate(32, (i) => i + 1)),
      deviceId: 151,
    );
    var active = true;
    final service = SecretDbService(db, isActive: () => active);

    try {
      final tables = await service.tableNames();
      expect(tables.length, greaterThanOrEqualTo(25));
      expect(tables, contains('mst_units'));
      expect(tables, contains('sys_audit_events'));

      final summary = await service.summary();
      expect(summary.length, tables.length);

      expect((await service.table('sys_audit_events')).canEdit, isFalse);
      expect((await service.table('mst_units')).canEdit, isTrue);

      final id = await service.insert('mst_units', {
        'unit_uid': 'test-secret-uid',
        'unit_code': 'BX',
        'unit_name': 'Box',
      });
      expect(id, greaterThan(0));

      var rows = await service.browse('mst_units', search: 'Box');
      expect(rows.rows.length, 1);
      final original = rows.rows.single;
      expect(original['sync_status'], 'NOT_SYNCED');

      expect(await service.update('mst_units', original, {
        'unit_name': 'Carton',
      }), 1);
      rows = await service.browse('mst_units', search: 'Carton');
      expect(rows.rows.length, 1);
      expect(rows.rows.single['row_version'], greaterThan(original['row_version'] as int));

      expectLater(
        service.update('mst_units', original, {'unit_name': 'Stale'}),
        throwsA(isA<StateError>()),
      );
      expect(await service.delete('mst_units', rows.rows.single), 1);
      final allRows = await service.browse('mst_units');
      expect(allRows.rows.single['deleted_at_ms'], isNotNull);
      expect(allRows.rows.single['sync_status'], 'NOT_SYNCED');

      final audit = await service.browse('sys_audit_events');
      expect(audit.rows.length, 3);
      expectLater(
        service.insert('sys_audit_events', {'action': 'BYPASS'}),
        throwsA(isA<StateError>()),
      );

      final exporter = SecretDbExportService(service);
      final csv = await exporter.selectedCsv('mst_units', folder);
      expect(await csv.readAsString(), contains('Carton'));
      final zip = await exporter.allTablesZip(folder);
      final raw = await zip.readAsBytes();
      expect(raw.take(4), [0x50, 0x4B, 0x03, 0x04]);

      active = false;
      await expectLater(service.tableNames(), throwsA(isA<StateError>()));
      await expectLater(
        service.insert('mst_units', {'unit_uid': 'blocked'}),
        throwsA(isA<StateError>()),
      );
    } finally {
      await db.close();
      await folder.delete(recursive: true);
    }
  });

  testWidgets('Secret Console auto-closes at 30 seconds idle and returns Home',
      (tester) async {
    sqfliteFfiInit();
    final folder = await Directory.systemTemp.createTemp('kallah_secret_idle_');
    final db = AppDatabase(
      databaseFactory: databaseFactoryFfiNoIsolate,
      databasePath: path.join(folder.path, 'idle.db'),
      databaseKey: base64UrlEncode(List<int>.generate(32, (i) => i + 1)),
      deviceId: 151,
    );
    var active = true;
    var exits = 0;
    var clock = DateTime(2026, 11, 19);
    final service = SecretDbService(db, isActive: () => active);
    await db.open();
    await tester.pumpWidget(MaterialApp(home: Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () {
            Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => SecretDbConsole(
                service: service,
                now: () => clock,
                onExit: () { active = false; exits++; },
              ),
            ));
          },
          child: const Text('Home'),
        ),
      ),
    )));
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('secret-page')), findsOneWidget);
    clock = clock.add(const Duration(seconds: 31));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(exits, 1);
    expect(find.text('Home'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await db.close();
    await folder.delete(recursive: true);
  });

}
