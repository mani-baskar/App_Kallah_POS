import 'package:flutter/material.dart';

/// Reserved for Administration-only access and security controls.
class AccessSecurityPage extends StatelessWidget {
  const AccessSecurityPage({super.key});

  @override
  Widget build(BuildContext context) => ListView(
    key: const ValueKey('admin-access-security-page'),
    padding: const EdgeInsets.all(18),
    children: [
      Text('Access & Security', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      const Text('These controls are planned; no permissions or policies '
          'are modified from this page yet.'),
      const SizedBox(height: 14),
      const Card(child: ListTile(
        leading: Icon(Icons.manage_accounts_outlined),
        title: Text('User roles & permissions'),
        subtitle: Text('Module-level access management — planned'),
      )),
      const Card(child: ListTile(
        leading: Icon(Icons.lock_outline),
        title: Text('Login & session security'),
        subtitle: Text('Authentication policy controls — planned'),
      )),
      const Card(child: ListTile(
        leading: Icon(Icons.history_outlined),
        title: Text('Audit & activity logs'),
        subtitle: Text('Review administrative changes — planned'),
      )),
    ],
  );
}
