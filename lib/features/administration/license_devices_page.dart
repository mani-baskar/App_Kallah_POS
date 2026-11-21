import 'package:flutter/material.dart';

/// License and device management will reuse local system-sync snapshots.
class LicenseDevicesPage extends StatelessWidget {
  const LicenseDevicesPage({super.key});

  @override
  Widget build(BuildContext context) => ListView(
    key: const ValueKey('admin-license-devices-page'),
    padding: const EdgeInsets.all(18),
    children: [
      Text('License & Devices', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      const Text('Device and plan controls will use verified local data. '
          'No license or server-managed device changes are available yet.'),
      const SizedBox(height: 14),
      const Card(child: ListTile(
        leading: Icon(Icons.workspace_premium_outlined),
        title: Text('Subscription & plan'),
        subtitle: Text('Plan limits and expiry — planned'),
      )),
      const Card(child: ListTile(
        leading: Icon(Icons.devices_outlined),
        title: Text('Assigned devices'),
        subtitle: Text('Branch device and user assignments — planned'),
      )),
      const Card(child: ListTile(
        leading: Icon(Icons.verified_user_outlined),
        title: Text('Activation status'),
        subtitle: Text('Local license and device health — planned'),
      )),
    ],
  );
}
