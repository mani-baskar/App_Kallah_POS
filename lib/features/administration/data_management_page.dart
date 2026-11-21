import 'package:flutter/material.dart';

import '../../core/database/app_database.dart';
import 'data_import_page.dart';

/// Single Administration entry point for existing local Excel/CSV import.
/// Export, history and cleanup require separate functionality approvals.
class DataManagementPage extends StatelessWidget {
  const DataManagementPage({super.key, required this.database});

  final AppDatabase database;

  @override
  Widget build(BuildContext context) {
    return DataImportPage(database: database);
  }
}
