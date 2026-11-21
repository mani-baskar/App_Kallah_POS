import 'package:flutter/material.dart';

import '../../core/database/app_database.dart';
import '../../ui_kit/ui_kit.dart';
import 'access_security_page.dart';
import 'backup_sync_page.dart';
import 'business_settings_page.dart';
import 'data_management_page.dart';
import 'license_devices_page.dart';
import 'overview_page.dart';
import 'system_maintenance_page.dart';

/// Administration's seven fixed sub-modules use UI Kit Template 04 only.
/// The global app menu, other modules and their layout preferences are unchanged.
class AdministrationPage extends StatefulWidget {
  const AdministrationPage({super.key, required this.database});

  final AppDatabase database;

  @override
  State<AdministrationPage> createState() => _AdministrationPageState();
}

class _AdministrationPageState extends State<AdministrationPage> {
  static const _sections = <UiItem<void>>[
    UiItem(
      id: 'overview',
      title: 'Overview',
      subtitle: 'Administration home and quick access',
      icon: Icons.dashboard_outlined,
    ),
    UiItem(
      id: 'data_management',
      title: 'Data Management',
      subtitle: 'Excel/CSV import, export and validation',
      icon: Icons.table_chart_outlined,
    ),
    UiItem(
      id: 'access_security',
      title: 'Access & Security',
      subtitle: 'Permissions, security and audit logs',
      icon: Icons.admin_panel_settings_outlined,
    ),
    UiItem(
      id: 'license_devices',
      title: 'License & Devices',
      subtitle: 'Subscription, activation and devices',
      icon: Icons.devices_outlined,
    ),
    UiItem(
      id: 'business_settings',
      title: 'Business Settings',
      subtitle: 'Tax, invoices and printing',
      icon: Icons.tune_outlined,
    ),
    UiItem(
      id: 'backup_sync',
      title: 'Backup & Sync',
      subtitle: 'Encrypted backups and sync monitoring',
      icon: Icons.backup_outlined,
    ),
    UiItem(
      id: 'system_maintenance',
      title: 'System & Maintenance',
      subtitle: 'Modules, updates and diagnostics',
      icon: Icons.build_outlined,
    ),
  ];

  String _selectedId = 'overview';

  void _selectSection(String id) {
    if (_sections.any((section) => section.id == id) && id != _selectedId) {
      setState(() => _selectedId = id);
    }
  }

  Widget _sectionPage(BuildContext context, UiItem<void> section) =>
      switch (section.id) {
        'overview' => OverviewPage(
            sections: _sections.skip(1).toList(growable: false),
            onOpenSection: _selectSection,
          ),
        'data_management' => DataManagementPage(database: widget.database),
        'access_security' => const AccessSecurityPage(),
        'license_devices' => const LicenseDevicesPage(),
        'business_settings' => const BusinessSettingsPage(),
        'backup_sync' => const BackupSyncPage(),
        'system_maintenance' => const SystemMaintenancePage(),
        _ => const SizedBox.shrink(),
      };

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Template 04 uses a 56px tab strip. Give the rest to the real pages,
        // rather than using the UI Kit's fixed-height gallery preview.
        final available = constraints.maxHeight.isFinite
            ? constraints.maxHeight - 56.0
            : 500.0;
        return UiSubModuleNavigation<void>(
          key: const ValueKey('admin-submodule-navigation'),
          items: _sections,
          style: UiSubModuleStyle.underlinedTabs, // Template 04
          reorderable: false, // Overview must always be first.
          selectedId: _selectedId,
          contentHeight: available > 0 ? available : 1.0,
          onChanged: (section) => _selectSection(section.id),
          pageBuilder: _sectionPage,
        );
      },
    );
  }
}
