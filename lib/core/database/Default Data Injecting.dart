// ignore_for_file: file_names

import 'package:sqflite_common/sqlite_api.dart';

// இது TEST default data மட்டும்; production modules அல்ல.
// புதிய SQLite database முதல் முறை உருவாகும்போது மட்டுமே அழைக்கப்படும்.
// ஏற்கெனவே உள்ள module_id இருந்தால் மீண்டும் insert செய்யாது.
Future<void> insertDefaultTestModules(DatabaseExecutor db) async {
  const modules = <Map<String, Object?>>[
    {'module_id': 'home', 'module_name': 'Home', 'enabled': 1},
    {'module_id': 'sales', 'module_name': 'Sales', 'enabled': 1},
    {'module_id': 'inventory', 'module_name': 'Inventory', 'enabled': 1},
  ];

  for (final module in modules) {
    await db.insert(
      'modules',
      module,
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }
}
