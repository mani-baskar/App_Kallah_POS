import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sqflite_common/sqlite_api.dart';

import 'Debug/sqlite_table_viewer.dart';
import 'core/database/Data%20Inject/data_inject.dart';
import 'core/database/app_database.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

// இது தற்காலிக database TEST home page மட்டும்.
// தேவையான ஒரே database-ஐ Debug Table Viewer-க்கும் JSON importer-க்கும் கொடுக்கிறோம்.
class MyApp extends StatefulWidget {
  const MyApp({super.key, this.databaseFuture});

  // Widget test-ல் உண்மையான mobile SQLite plugin தேவையில்லாமல் இருக்கலாம்.
  final Future<Database>? databaseFuture;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late Future<Database> _databaseFuture;
  bool _importing = false;
  String? _importMessage;

  @override
  void initState() {
    super.initState();
    _databaseFuture = widget.databaseFuture ?? AppDatabase.open();
  }

  // JSON button அழுத்திய பிறகுதான் இந்த function இயங்கும்.
  // JSON-ல் உள்ள unique IDs மீண்டும் இருந்தால் existing importer SKIP செய்யும்.
  Future<void> _importJson(Database db) async {
    if (_importing) return;
    setState(() {
      _importing = true;
      _importMessage = null;
    });

    try {
      final report = await injectConfiguredJson(
        database: db,
        readJson: (name) => rootBundle.loadString(
          'lib/core/database/Data Inject/$name',
        ),
      );
      if (!mounted) return;
      setState(() {
        _importMessage =
            'Inserted: ${report.totalInserted}  |  '
            'Duplicate skipped: ${report.totalSkipped}';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _importMessage = 'Import failed: $error';
      });
    } finally {
      if (mounted) {
        setState(() => _importing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KALLAH SQLite Test',
      theme: ThemeData(useMaterial3: true),
      home: Scaffold(
        appBar: AppBar(title: const Text('KALLAH SQLite Test')),
        body: FutureBuilder<Database>(
          future: _databaseFuture,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      SelectableText(
                        'Database open failed: ${snapshot.error}',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () {
                          setState(() {
                            _databaseFuture = AppDatabase.open();
                          });
                        },
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              );
            }

            if (!snapshot.hasData) {
              return const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    CircularProgressIndicator(),
                    SizedBox(height: 12),
                    Text('Opening local SQLite database...'),
                  ],
                ),
              );
            }

            final db = snapshot.data!;
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const Text(
                        'Tables: modules, categories, products',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'modules: first-install default rows\n'
                        'categories / products: JSON import manually',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 22),
                      FilledButton.icon(
                        onPressed: _importing ? null : () => _importJson(db),
                        icon: const Icon(Icons.file_download_outlined),
                        label: Text(
                          _importing
                              ? 'Importing JSON...'
                              : 'Import category.json + Products.json',
                        ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (context) => SQLiteTableViewer(
                                database: db,
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.table_chart_outlined),
                        label: const Text('Open SQLite Table Viewer'),
                      ),
                      if (_importMessage != null) ...<Widget>[
                        const SizedBox(height: 16),
                        SelectableText(
                          _importMessage!,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
