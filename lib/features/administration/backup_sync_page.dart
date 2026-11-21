import 'package:flutter/material.dart';

/// Backup and sync UI only; existing synchronization engine is untouched.
class BackupSyncPage extends StatelessWidget {
  const BackupSyncPage({super.key});

  @override
  Widget build(BuildContext context) => ListView(
    key: const ValueKey('admin-backup-sync-page'),
    padding: const EdgeInsets.all(18),
    children: [
      Text('Backup & Sync', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      const Text('Backup, restore and sync monitoring controls are planned. '
          'No database backups or sync retries are executed here yet.'),
      const SizedBox(height: 14),
      const Card(child: ListTile(
        leading: Icon(Icons.backup_outlined),
        title: Text('Encrypted backup'),
        subtitle: Text('Create and verify backup files — planned'),
      )),
      const Card(child: ListTile(
        leading: Icon(Icons.restore_outlined),
        title: Text('Safe restore'),
        subtitle: Text('Restore and integrity verification — planned'),
      )),
      const Card(child: ListTile(
        leading: Icon(Icons.sync_outlined),
        title: Text('Sync status & retry'),
        subtitle: Text('Pending/failed records and retries — planned'),
      )),
    ],
  );
}
