import 'package:flutter/material.dart';

/// Business-wide settings only; business transactions stay in their modules.
class BusinessSettingsPage extends StatelessWidget {
  const BusinessSettingsPage({super.key});

  @override
  Widget build(BuildContext context) => ListView(
    key: const ValueKey('admin-business-settings-page'),
    padding: const EdgeInsets.all(18),
    children: [
      Text('Business Settings', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      const Text('Configuration options are planned; no settings are '
          'read, overwritten or saved from this page yet.'),
      const SizedBox(height: 14),
      const Card(child: ListTile(
        leading: Icon(Icons.receipt_long_outlined),
        title: Text('Tax & invoice settings'),
        subtitle: Text('GST defaults and invoice numbering — planned'),
      )),
      const Card(child: ListTile(
        leading: Icon(Icons.print_outlined),
        title: Text('Receipts & printers'),
        subtitle: Text('Templates, bill paper and devices — planned'),
      )),
      const Card(child: ListTile(
        leading: Icon(Icons.calendar_month_outlined),
        title: Text('Business period & defaults'),
        subtitle: Text('Financial year and currency — planned'),
      )),
    ],
  );
}
