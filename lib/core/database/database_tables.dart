import 'package:sqflite_common/sqlite_api.dart';

// TEST மாதிரியான 3 tables மட்டும். இங்கே DATA insert செய்யக் கூடாது.
// App முதல் முறை database உருவாக்கும்போது இந்த SQL இயங்கும்.
Future<void> createKallahTestTables(DatabaseExecutor db) async {
  await db.execute('''
    CREATE TABLE IF NOT EXISTS modules (
      module_id TEXT PRIMARY KEY NOT NULL,
      module_name TEXT NOT NULL,
      enabled INTEGER NOT NULL DEFAULT 1 CHECK (enabled IN (0, 1))
    )
  ''');

  await db.execute('''
    CREATE TABLE IF NOT EXISTS categories (
      category_id INTEGER PRIMARY KEY NOT NULL,
      category_name TEXT NOT NULL UNIQUE
    )
  ''');

  await db.execute('''
    CREATE TABLE IF NOT EXISTS products (
      product_id INTEGER PRIMARY KEY NOT NULL,
      product_name TEXT NOT NULL,
      category_id INTEGER NOT NULL,
      price REAL NOT NULL CHECK (price >= 0),
      FOREIGN KEY (category_id) REFERENCES categories(category_id)
    )
  ''');
}
