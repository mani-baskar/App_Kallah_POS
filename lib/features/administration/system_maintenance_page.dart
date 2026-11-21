import 'package:flutter/material.dart';

/// Reserved for application-level maintenance, not business records.
class SystemMaintenancePage extends StatelessWidget {
  const SystemMaintenancePage({super.key});

  @override
  Widget build(BuildContext context) => ListView(
    key: const ValueKey('admin-system-maintenance-page'),
    padding: const EdgeInsets.all(18),
    children: [
      Text('System & Maintenance',
          style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      const Text('System checks and maintenance tools are planned. '
          'No modules are toggled and no updates are installed here yet.'),
      const SizedBox(height: 14),
      const Card(child: ListTile(
        leading: Icon(Icons.view_module_outlined),
        title: Text('Modules & features'),
        subtitle: Text('Authorized availability controls — planned'),
      )),
      const Card(child: ListTile(
        leading: Icon(Icons.system_update_outlined),
        title: Text('App updates'),
        subtitle: Text('Version and update availability — planned'),
      )),
      const Card(child: ListTile(
        leading: Icon(Icons.bug_report_outlined),
        title: Text('Diagnostics'),
        subtitle: Text('Error logs and app health — planned'),
      )),
    ],
  );
}
