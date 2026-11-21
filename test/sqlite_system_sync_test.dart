import 'dart:convert';
import 'dart:io';

import 'package:app_kallah_pos/core/common/app_data_provider.dart';
import 'package:app_kallah_pos/core/database/app_database.dart';
import 'package:app_kallah_pos/core/database/database_tables.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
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
      final planPush = await rows.query('sync_queue',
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
}
