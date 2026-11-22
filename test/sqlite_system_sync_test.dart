import 'dart:convert';
import 'dart:io';

import 'package:app_kallah_pos/activation/secure_device_store.dart';
import 'package:app_kallah_pos/core/common/app_data_provider.dart';
import 'package:app_kallah_pos/core/database/app_database.dart';
import 'package:app_kallah_pos/core/database/database_tables.dart';
import 'package:app_kallah_pos/core/system_sync/system_sync.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as path;
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:sqflite_common/sqlite_api.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _devices = <Map<String, dynamic>>[
  {
    'device_id': 42, 'label': 'Cash Counter Tablet', 'platform': 'android',
    'status': 'active', 'assigned_user_id': 101,
  },
  {
    'device_id': 43, 'label': 'Office Windows PC', 'platform': 'windows',
    'status': 'active', 'assigned_user_id': 102,
  },
];

const _users = <Map<String, dynamic>>[
  {
    'user_id': 101, 'display_name': 'Shop Owner',
    'role_code': 'owner', 'status': 'active',
  },
  {
    'user_id': 102, 'display_name': 'Shop Manager',
    'role_code': 'manager', 'status': 'active',
  },
];

const _modules = <Map<String, dynamic>>[
  {'module_key': 'dashboard', 'enabled': true},
  {'module_key': 'sales', 'enabled': true},
  {'module_key': 'suppliers', 'enabled': false},
];

const _seed = <Map<String, dynamic>>[
  {
    'id': 'dashboard', 'title': 'Dashboard', 'group': 'YOUR SHOP',
    'icon': 'space_dashboard', 'order': 1,
  },
  {
    'id': 'sales', 'title': 'Sales & Billing', 'group': 'YOUR SHOP',
    'icon': 'point_of_sale', 'order': 3,
  },
  {
    'id': 'suppliers', 'title': 'Suppliers', 'group': 'PEOPLE & PARTNERS',
    'icon': 'local_shipping', 'order': 10,
  },
];

Future<AppDatabase> _createDatabase(Directory folder) async {
  final db = AppDatabase(
    databaseFactory: databaseFactoryFfiNoIsolate,
    databasePath: path.join(folder.path, 'kallah.db'),
    databaseKey: base64UrlEncode(List<int>.generate(32, (i) => i + 1)),
    tenantUid: 'test-tenant',
    branchUid: 'test-branch',
    deviceId: 42,
  );
  await db.open();
  await db.upsertHostedBranch(
    hostedTenantUid: 'test-tenant',
    hostedBranchUid: 'test-branch',
    hostedBranchCode: 'BR-1',
    hostedBranchName: 'Demo Shop',
    hostedBusinessType: 'retail',
  );
  return db;
}

void main() {
  setUpAll(sqfliteFfiInit);

  test(
    'SQLite v6 to v7 migration renames tables and preserves queued references',
    () async {
      final folder = await Directory.systemTemp.createTemp('kallah_schema_v7_');
      final databasePath = path.join(folder.path, 'v6.db');
      final databaseKey =
          base64UrlEncode(List<int>.generate(32, (i) => i + 1));
      final keyHex = base64Url
          .decode(base64Url.normalize(databaseKey))
          .map((value) => value.toRadixString(16).padLeft(2, '0'))
          .join();

      final fixture = await databaseFactoryFfiNoIsolate.openDatabase(
        databasePath,
        options: OpenDatabaseOptions(
          version: 6,
          onConfigure: (db) async {
            await db.execute("PRAGMA key = \"x'$keyHex'\"");
            await db.execute('PRAGMA foreign_keys = ON');
          },
          onCreate: (db, version) async {
            for (final entry in DatabaseTables.version7TableRenames.entries) {
              switch (entry.key) {
                case 'sync_queue':
                  await db.execute(
                    'CREATE TABLE sync_queue ('
                    'id INTEGER PRIMARY KEY AUTOINCREMENT, '
                    'table_name TEXT NOT NULL)',
                  );
                  break;
                case 'credit_obligations':
                  await db.execute(
                    'CREATE TABLE credit_obligations ('
                    'record_uid TEXT PRIMARY KEY)',
                  );
                  break;
                case 'credit_allocations':
                  await db.execute(
                    'CREATE TABLE credit_allocations ('
                    'record_uid TEXT PRIMARY KEY, '
                    'obligation_uid TEXT NOT NULL, '
                    'FOREIGN KEY(obligation_uid) '
                    'REFERENCES credit_obligations(record_uid))',
                  );
                  break;
                case 'staff_shifts':
                  await db.execute(
                    'CREATE TABLE staff_shifts (record_uid TEXT PRIMARY KEY)',
                  );
                  break;
                case 'staff_punches':
                  await db.execute(
                    'CREATE TABLE staff_punches ('
                    'record_uid TEXT PRIMARY KEY, '
                    'shift_uid TEXT NOT NULL, '
                    'FOREIGN KEY(shift_uid) REFERENCES staff_shifts(record_uid))',
                  );
                  break;
                case 'media_assets':
                  await db.execute(
                    'CREATE TABLE media_assets (record_uid TEXT PRIMARY KEY)',
                  );
                  break;
                case 'media_links':
                  await db.execute(
                    'CREATE TABLE media_links ('
                    'record_uid TEXT PRIMARY KEY, '
                    'media_uid TEXT NOT NULL, '
                    'FOREIGN KEY(media_uid) REFERENCES media_assets(record_uid))',
                  );
                  break;
                default:
                  await db.execute(
                    'CREATE TABLE "${entry.key}" (record_uid TEXT PRIMARY KEY)',
                  );
                  break;
              }
            }

            await db.insert('credit_obligations', {'record_uid': 'due-1'});
            await db.insert('credit_allocations', {
              'record_uid': 'allocation-1',
              'obligation_uid': 'due-1',
            });
            await db.insert('staff_shifts', {'record_uid': 'shift-1'});
            await db.insert('staff_punches', {
              'record_uid': 'punch-1',
              'shift_uid': 'shift-1',
            });
            await db.insert('media_assets', {'record_uid': 'media-1'});
            await db.insert('media_links', {
              'record_uid': 'media-link-1',
              'media_uid': 'media-1',
            });
            await db.insert('sync_queue', {'table_name': 'credit_obligations'});
            await db.insert('sync_queue', {'table_name': 'media_assets'});
            await db.insert('sync_queue', {'table_name': 'sync_queue'});
          },
        ),
      );
      await fixture.close();

      final database = AppDatabase(
        databaseFactory: databaseFactoryFfiNoIsolate,
        databasePath: databasePath,
        databaseKey: databaseKey,
      );

      try {
        final migrated = await database.open();
        final tableRows = await migrated.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='table'",
        );
        final tableNames = tableRows
            .map((row) => row['name'] as String)
            .toSet();

        expect(DatabaseTables.version, 7);
        expect(DatabaseTables.version7TableRenames.length, 25);
        for (final entry in DatabaseTables.version7TableRenames.entries) {
          expect(tableNames, contains(entry.value), reason: entry.value);
          expect(tableNames, isNot(contains(entry.key)), reason: entry.key);
        }

        final queued = await migrated.query(
          'syn_queue',
          columns: ['table_name'],
          orderBy: 'id ASC',
        );
        expect(
          queued.map((row) => row['table_name']).toList(),
          ['crd_obligations', 'med_assets', 'syn_queue'],
        );

        expect(
          (await migrated.query('crd_obligations')).single['record_uid'],
          'due-1',
        );
        expect(
          (await migrated.query('crd_allocations')).single['obligation_uid'],
          'due-1',
        );
        expect(
          (await migrated.query('hrm_staff_punches')).single['shift_uid'],
          'shift-1',
        );
        expect(
          (await migrated.query('med_links')).single['media_uid'],
          'media-1',
        );

        expect(
          (await migrated.rawQuery(
            'PRAGMA foreign_key_list(crd_allocations)',
          )).single['table'],
          'crd_obligations',
        );
        expect(
          (await migrated.rawQuery(
            'PRAGMA foreign_key_list(hrm_staff_punches)',
          )).single['table'],
          'hrm_staff_shifts',
        );
        expect(
          (await migrated.rawQuery(
            'PRAGMA foreign_key_list(med_links)',
          )).single['table'],
          'med_assets',
        );
        expect(await migrated.rawQuery('PRAGMA foreign_key_check'), isEmpty);
        expect(
          (await migrated.rawQuery('PRAGMA user_version')).single['user_version'],
          7,
        );
      } finally {
        await database.close();
        await folder.delete(recursive: true);
      }
    },
  );

  test('Device-to-user assignment and plan limits stay in scoped local SQLite',
      () async {
    final folder = await Directory.systemTemp.createTemp('kallah_system_local_');
    final db = await _createDatabase(folder);
    try {
      await db.applySystemRoster(devices: _devices, users: _users);
      final roster = await db.readSystemRoster();
      expect(roster, isNotNull);
      final devices = roster!['devices'] as List;
      final users = roster['users'] as List;
      expect(devices[0]['assigned_user_name'], 'Shop Owner');
      expect(devices[0]['assigned_role_code'], 'OWNER');
      expect(devices[1]['assigned_user_name'], 'Shop Manager');
      expect(users[0]['assigned_devices'], contains('Cash Counter Tablet'));

      await db.applySystemPlan(
        plan: {
          'code': 'gold', 'name': 'Gold', 'status': 'ACTIVE',
          'valid_until': '2027-11-20T00:00:00Z',
        },
        limits: {'employees': 12, 'products': 4000},
      );
      final provider = AppDataProvider()..bindDatabase(db);
      expect((await provider.read('plan.current') as Map)['name'], 'Gold');
      expect((await provider.read('plan.import_limits') as Map)['products'], 4000);
      final displayDevices = await provider.read('branch.devices') as List;
      expect(displayDevices.first['assigned_user'], 'Shop Owner');
      expect(displayDevices.first['label'], 'Cash Counter Tablet');
      expect(displayDevices.first.containsKey('device_id'), isFalse);

      final rows = await db.open();
      final settings = await rows.query('app_settings',
        where: "setting_key IN (?, ?) AND scope_type='BRANCH' "
            "AND scope_uid='test-branch'",
        whereArgs: ['plan.current', 'plan.import_limits']);
      expect(settings.length, 2);
      expect(settings.every((row) => row['sync_status'] == 'SYNCED'), isTrue);
      final planPush = await rows.query('syn_queue',
          where: "direction='PUSH' AND table_name='app_settings'");
      expect(planPush, isEmpty);
      await expectLater(db.applySystemPlan(
          limits: {'employees': -1}), throwsFormatException);
      expect((await db.readSystemPlan('plan.import_limits'))!['employees'], 12);

      final badDevices = <Map<String, dynamic>>[
        {..._devices.first, 'assigned_user_id': 999}, _devices.last,
      ];
      await expectLater(db.applySystemRoster(
          devices: badDevices, users: _users), throwsFormatException);
      expect((await db.readSystemRoster())!['devices'][0]['assigned_user_id'], 101);

      // No assignment in a newer hourly roster clears the old one.
      await db.applySystemRoster(
          devices: [
            {..._devices.first}..remove('assigned_user_id'),
            _devices.last,
          ], users: _users);
      expect((await db.readSystemRoster())!['devices'][0]['assigned_user_name'],
          isNull);
    } finally {
      await db.close();
      await folder.delete(recursive: true);
    }
  });

  test('SQLite module title, order and visibility survive catalog refresh',
      () async {
    final folder = await Directory.systemTemp.createTemp('kallah_module_sql_');
    final db = await _createDatabase(folder);
    try {
      await db.applySystemCatalog(
          modules: _modules, features: const [], assetModules: _seed);
      final provider = AppDataProvider()..bindDatabase(db);
      var modules = await provider.read('modules') as List<Map<String, dynamic>>;
      expect(modules.length, 3);
      expect(modules.first['title'], 'Dashboard');
      expect(modules.last['status'], 'disable');

      // This local SQL edit must immediately drive the menu, not JSON.
      await db.transaction((txn) async {
        await txn.update('app_modules', {
          'title': 'Express Billing',
          'display_order': 1,
          'enabled': 0,
        }, where: 'module_key=?', whereArgs: ['sales']);
      });
      modules = await provider.read('modules') as List<Map<String, dynamic>>;
      final sales = modules.singleWhere((m) => m['id'] == 'sales');
      expect(sales['title'], 'Express Billing');
      expect(sales['status'], 'disable');
      expect(modules.first['id'], 'dashboard');

      // Hourly system catalog can refresh availability but cannot overwrite
      // existing SQLite label/icon/order using bundled JSON.
      await db.applySystemCatalog(
        modules: _modules, features: const [],
        assetModules: [
          for (final entry in _seed)
            {...entry, 'title': 'OUTDATED JSON NAME'},
        ],
      );
      modules = await provider.read('modules') as List<Map<String, dynamic>>;
      expect(modules.singleWhere((m) => m['id'] == 'sales')['title'],
          'Express Billing');
      expect(modules.singleWhere((m) => m['id'] == 'sales')['status'], 'enable');
      expect(modules.singleWhere((m) => m['id'] == 'suppliers')['status'],
          'disable');

      final raw = await db.open();
      expect((await raw.rawQuery('PRAGMA user_version')).single['user_version'],
          DatabaseTables.version);
    } finally {
      await db.close();
      await folder.delete(recursive: true);
    }
  });

  test('New Hosting Credit group and denied feature appear in real SQLite',
      () async {
    final folder = await Directory.systemTemp.createTemp(
        'kallah_dynamic_credit_');
    final database = await _createDatabase(folder);
    try {
      final snapshot = <Map<String, dynamic>>[
        ..._modules,
        {'module_key': 'credit', 'title': 'Credit', 'enabled': false},
      ];
      final features = <Map<String, dynamic>>[
        {
          'module_key': 'credit',
          'feature_key': 'credit',
          'feature_name': 'Credit & Dues',
          'feature_group': 'Credit',
          'enabled': false,
          'reason_code': 'PLAN_ENTITLEMENT_REQUIRED',
        },
      ];
      await database.applySystemCatalog(
        modules: snapshot, features: features, assetModules: _seed);
      final sql = await database.open();
      var credits = await sql.query('app_modules',
          where: 'module_key=?', whereArgs: ['credit']);
      expect(credits.length, 1);
      expect(credits.single['title'], 'Credit');
      expect(credits.single['group_key'], 'BUSINESS MANAGEMENT');
      expect(credits.single['enabled'], 0);
      expect(credits.single['icon_key'], 'account_balance_wallet');

      var creditFeatures = await sql.rawQuery(
        'SELECT f.feature_key,f.enabled,f.config_json,m.module_key '
        'FROM app_features f JOIN app_modules m ON m.module_id=f.module_id '
        'WHERE f.feature_key=?',
        ['credit'],
      );
      expect(creditFeatures.length, 1);
      expect(creditFeatures.single['module_key'], 'credit');
      expect(creditFeatures.single['enabled'], 0);
      final config = jsonDecode(
          creditFeatures.single['config_json'] as String) as Map;
      expect(config['feature_name'], 'Credit & Dues');
      expect(config['feature_group'], 'Credit');
      final provider = AppDataProvider()..bindDatabase(database);
      var menu = await provider.read('modules') as List<Map<String, dynamic>>;
      expect(menu.singleWhere((m) => m['id'] == 'credit')['title'], 'Credit');
      expect(menu.singleWhere((m) => m['id'] == 'credit')['status'], 'disable');

      // Access changes update 0/1 only, without duplicating modules/features.
      await database.applySystemCatalog(
        modules: [
          ..._modules,
          {'module_key': 'credit', 'title': 'Credit', 'enabled': true},
        ],
        features: [
          {...features.single, 'enabled': true, 'reason_code': 'ROLE_GRANTED'},
        ],
        assetModules: _seed,
      );
      menu = await provider.read('modules') as List<Map<String, dynamic>>;
      expect(menu.singleWhere((m) => m['id'] == 'credit')['status'], 'enable');
      expect((await sql.query('app_modules',
          where: 'module_key=?', whereArgs: ['credit'])).length, 1);
      expect((await sql.query('app_features',
          where: 'feature_key=?', whereArgs: ['credit'])).length, 1);

      // If Hosting changes feature_group, reparent stable feature_uid.
      await database.applySystemCatalog(
        modules: [
          ..._modules,
          {'module_key': 'loans', 'title': 'Loans', 'enabled': true},
        ],
        features: [
          {
            ...features.single,
            'module_key': 'loans',
            'feature_group': 'Loans',
            'enabled': true,
            'reason_code': 'ROLE_GRANTED',
          },
        ],
        assetModules: _seed,
      );
      creditFeatures = await sql.rawQuery(
        'SELECT f.feature_key,m.module_key '
        'FROM app_features f JOIN app_modules m ON m.module_id=f.module_id '
        'WHERE f.feature_key=?',
        ['credit'],
      );
      expect(creditFeatures.length, 1);
      expect(creditFeatures.single['module_key'], 'loans');
      expect((await sql.query('app_modules',
          where: 'module_key=?', whereArgs: ['credit'])).single['enabled'], 0);
      expect((await sql.query('app_modules',
          where: 'module_key=?', whereArgs: ['loans'])).single['title'], 'Loans');
      expect(await sql.rawQuery('PRAGMA foreign_key_check'), isEmpty);
      expect(await database.pendingPush(), isEmpty);
    } finally {
      await database.close();
      await folder.delete(recursive: true);
    }
  });

  test('Old version 4 device rows upgrade without being deleted', () async {
    final folder = await Directory.systemTemp.createTemp('kallah_v4_migration_');
    var db = await _createDatabase(folder);
    try {
      final opened = await db.open();
      final branch = (await opened.query('org_branches',
          columns: ['branch_id'], limit: 1)).single['branch_id'] as int;
      await opened.execute('DROP TABLE org_devices');
      await opened.execute('CREATE TABLE org_devices ('
          'device_id INTEGER PRIMARY KEY, '
          'branch_id INTEGER NOT NULL REFERENCES org_branches(branch_id), '
          'device_label TEXT NOT NULL, '
          "platform TEXT NOT NULL CHECK(platform IN ('android','windows','web')), "
          "status TEXT NOT NULL CHECK(status IN ('active','disabled'))"
          ')');
      await opened.insert('org_devices', {
        'device_id': 42, 'branch_id': branch, 'device_label': 'Existing Tablet',
        'platform': 'android', 'status': 'active',
      });
      await opened.execute('PRAGMA user_version = 4');
      await db.close();

      db = AppDatabase(
        databaseFactory: databaseFactoryFfiNoIsolate,
        databasePath: path.join(folder.path, 'kallah.db'),
        databaseKey: base64UrlEncode(List<int>.generate(32, (i) => i + 1)),
        tenantUid: 'test-tenant', branchUid: 'test-branch', deviceId: 42);
      final migrated = await db.open();
      final columns = await migrated.rawQuery('PRAGMA table_info(org_devices)');
      expect(columns.any((row) => row['name'] == 'assigned_user_id'), isTrue);
      final rows = await migrated.query('org_devices');
      expect(rows.single['device_label'], 'Existing Tablet');
      expect(rows.single['assigned_user_id'], isNull);
    } finally {
      await db.close();
      await folder.delete(recursive: true);
    }
  });

  test(
      'R2 app update check populates notice, downloads APK and invokes Android installer',
      () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final folder = await Directory.systemTemp.createTemp('kallah_r2_update_');
    final db = await _createDatabase(folder);
    const fakeApkBytes = <int>[0x50, 0x4B, 0x03, 0x04, 0xAA, 0xBB, 0xCC, 0xDD];
    final fakeSha256 = 'a' * 64;
    String? installedApkPath;
    String? installedSha256;

    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/v1/app-updates/latest') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'app': 'kallah-pos',
              'platform': 'android',
              'release_available': true,
              'version': '1.0',
              'version_code': 3,
              'force_update': false,
              'release_notes': 'KALLAH POS 1.0 (build 3) bug fixes',
              'sha256': fakeSha256,
              'file_size_bytes': fakeApkBytes.length,
              'download_url':
                  'https://r2.example.invalid/kallah-pos-v1.0.0-b3.apk',
              'url_expires_in_seconds': 600,
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.host == 'r2.example.invalid') {
        return http.Response.bytes(
          fakeApkBytes,
          200,
          headers: {'content-length': '${fakeApkBytes.length}'},
        );
      }
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'contract': 1,
            'activated': true,
            'tenant_id': 'test-tenant',
            'branch_id': 'test-branch',
            'device_id': '42',
            'license_expires_at': '2027-11-20T00:00:00Z',
            'catalog_revision': 'c' * 64,
            'catalog_changed': false,
            'notices_revision': 'n' * 64,
            'notices_changed': false,
          },
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    final session = ActivationSession(
      username: 'owner',
      licenseKey: 'LIC-TEST',
      deviceKey: 'DEV-TEST',
      databaseKey: base64UrlEncode(List<int>.generate(32, (i) => i + 1)),
      expiresAt: DateTime.utc(2027, 11, 20),
      tenantUid: 'test-tenant',
      branchUid: 'test-branch',
      deviceUid: '42',
      accessToken: 'test-token',
    );
    List<SystemNotice> currentNotices = const [];
    final worker = SystemSync(
      database: db,
      initialSession: session,
      sessionProvider: () async => session,
      provider: AppDataProvider()..bindDatabase(db),
      onState: (_, notices) => currentNotices = notices,
      onCatalogChanged: () async {},
      onSessionRejected: () {},
      client: mockClient,
      tempDirectoryProvider: () async => folder,
      installedVersionOverride: '1.0.0',
      installedBuildNumberOverride: 2,
      platformOverride: TargetPlatform.android,
      apkInstaller: (apkPath, expectedSha256) async {
        installedApkPath = apkPath;
        installedSha256 = expectedSha256;
      },
    );

    try {
      worker.start();
      for (var i = 0; i < 100 && currentNotices.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(currentNotices, hasLength(1));
      final notice = currentNotices.single;
      expect(notice.isR2Update, isTrue);
      expect(notice.title, contains('v1.0'));

      final updateTriggered = await worker.installUpdate(notice);
      expect(updateTriggered, isTrue);
      expect(installedSha256, fakeSha256);
      expect(installedApkPath, isNotNull);
      expect(File(installedApkPath!).readAsBytesSync(), fakeApkBytes);
    } finally {
      worker.dispose();
      await db.close();
      await folder.delete(recursive: true);
    }
  });

  testWidgets('SystemNoticeBar renders Update button for R2 app update notices',
      (WidgetTester tester) async {
    final notice = SystemNotice(
      id: 'r2-app-update:1.0:3',
      kind: 'app_update',
      title: 'App Update Available · v1.0',
      message: 'KALLAH POS 1.0 (build 3) bug fixes',
      dismissPolicy: 'repeat',
      condition: {
        'until_app_version': '1.0',
        'until_version_code': 3,
        'sha256': 'a' * 64,
        'force_update': false,
        'r2_update': true,
      },
    );
    SystemNotice? tappedNotice;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SystemNoticeBar(
            notices: [notice],
            onDismiss: (_) {},
            onUpdate: (target) => tappedNotice = target,
          ),
        ),
      ),
    );
    final updateBtn = find.byKey(
      ValueKey('system-notice-update-${notice.id}'),
    );
    expect(updateBtn, findsOneWidget);
    await tester.tap(updateBtn);
    await tester.pump();
    expect(tappedNotice?.id, notice.id);
  });
}
