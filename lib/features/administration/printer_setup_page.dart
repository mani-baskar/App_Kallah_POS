import 'package:flutter/material.dart';

import '../../activation/activation_service.dart';
import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/print/bill_printer_config.dart';
import '../../core/common/print/print_test_view.dart';
import '../../core/database/app_database.dart';
import 'data_import_service.dart';

/// Layout routing is local to the active device, authorized by existing policy.
class PrinterSetupPage extends StatelessWidget {
  const PrinterSetupPage({
    super.key,
    required this.database,
    this.api,
    this.controller,
  });

  final AppDatabase database;
  final ActivationService? api;
  final ControllingEngine? controller;

  @override
  Widget build(BuildContext context) {
    final service = AdministrationService(database, api: api, controller: controller);
    return FutureBuilder<BillBusinessHeader>(
      future: BillPrinterConfig.resolveBusinessHeader(database),
      builder: (context, snapshot) => PrintTestView(
        loadProfiles: service.loadPrinterProfiles,
        saveProfile: (layout, profile) async {
          await service.savePrinterProfile(layout, profile);
          await BillPrinterConfig.saveProfile(layout, profile, database: database);
        },
        authorize: service.authorizePrinterSetup,
        businessName: snapshot.data?.businessName,
      ),
    );
  }
}
