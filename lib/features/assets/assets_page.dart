import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/common/app_data_provider.dart';
import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/dropdown_suggestion/dropdown_suggestion_engine.dart';
import '../../core/common/image_process/image_process_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';
import '../../ui_kit/ui_kit.dart';
import 'assets_service.dart';
import '../../core/common/barcode/barcode_engine.dart';

class AssetsPage extends StatefulWidget {
  const AssetsPage({super.key, required this.database, this.controller});
  final AppDatabase database;
  final ControllingEngine? controller;

  @override
  State<AssetsPage> createState() => _AssetsPageState();
}

class _AssetsPageState extends State<AssetsPage> {
  late final AssetsService _service = AssetsService(
    widget.database,
    controller: widget.controller,
  );
  late Future<AssetsSnapshot> _snapshot = _service.load();
  AssetsSnapshot? _lastData;
  String _selectedId = 'overview';
  StreamSubscription<void>? _sub;

  static const _tabs = <UiItem<void>>[
    UiItem(id: 'overview', title: 'Overview', icon: Icons.dashboard_outlined),
    UiItem(
      id: 'register',
      title: 'Asset Register',
      icon: Icons.precision_manufacturing_outlined,
    ),
    UiItem(id: 'maintenance', title: 'Maintenance', icon: Icons.build_outlined),
    UiItem(
      id: 'warranty',
      title: 'Warranty & AMC',
      icon: Icons.verified_user_outlined,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _sub = AppDataProvider.shared.catalogChanges.listen((_) => _refresh());
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _refresh() {
    if (!mounted) return;
    setState(() {
      _snapshot = _service.load();
    });
  }

  List<UiItem<void>> _visibleTabs(ModulePolicySnapshot p) => [
    if (p.can(AssetsFunctionKeys.overviewOpen)) _tabs[0],
    if (p.can(AssetsFunctionKeys.registerList)) _tabs[1],
    if (p.can(AssetsFunctionKeys.maintenanceList)) _tabs[2],
    if (p.can(AssetsFunctionKeys.warrantyList)) _tabs[3],
  ];

  Future<void> _openAssetDialog() async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _AssetDialog(service: _service),
    );
    if (saved == true && mounted) _refresh();
  }

  Future<void> _openMaintDialog(List<Map<String, Object?>> assets) async {
    if (assets.isEmpty) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _MaintenanceDialog(assets: assets, service: _service),
    );
    if (saved == true && mounted) _refresh();
  }

  Future<void> _assetLabel(Map<String, Object?> asset) async {
    Future<void> authorize() async {
      final policy = await _service.foundation.loadPolicy();
      if (!policy.can('assets.asset_register.qr_label')) {
        throw StateError('Asset label access denied');
      }
    }

    try {
      await authorize();
      if (!mounted) return;
      await BarcodeEngine.previewLabel(
        context: context,
        value: asset['resource_uid'].toString(),
        title: asset['resource_code'].toString(),
        initialFormat: CodeFormat.qr,
        authorize: authorize,
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<AssetsSnapshot>(
    future: _snapshot,
    builder: (context, result) {
      if (result.hasData) _lastData = result.requireData;
      final data = result.data ?? _lastData;
      if (data == null) return const Center(child: CircularProgressIndicator());
      final p = data.policy;
      if (p.deviceLocked || !p.moduleEnabled || p.accessError != null) {
        return ModuleBlockedView(policy: p, onRetry: _refresh);
      }
      final visible = _visibleTabs(p);
      if (visible.isEmpty) {
        return const Center(child: Text('No Assets submodules enabled.'));
      }
      final activeId = visible.any((t) => t.id == _selectedId)
          ? _selectedId
          : visible.first.id;
      return LayoutBuilder(
        builder: (context, c) => UiSubModuleNavigation<void>(
          key: const ValueKey('assets-submodules'),
          items: visible,
          style: UiSubModuleStyle.iconLabelTabs,
          selectedId: activeId,
          contentHeight: c.maxHeight.isFinite
              ? (c.maxHeight - 56).clamp(1.0, 3000.0).toDouble()
              : 480.0,
          onChanged: (tab) => setState(() => _selectedId = tab.id),
          pageBuilder: (_, tab) => _buildTab(data, tab.id),
        ),
      );
    },
  );

  Widget _buildTab(AssetsSnapshot data, String id) {
    final p = data.policy;
    switch (id) {
      case 'overview':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Text(
              'Assets & Equipment Overview',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                ModuleKpiCard(
                  title: 'Total Assets',
                  value: '${data.assets.length}',
                  subtitle: p.branchName,
                  icon: Icons.precision_manufacturing_outlined,
                  onTap: () => setState(() => _selectedId = 'register'),
                ),
                ModuleKpiCard(
                  title: 'Maintenance Jobs',
                  value: '${data.jobs.length}',
                  subtitle: 'Scheduled / Open',
                  icon: Icons.build_outlined,
                  onTap: () => setState(() => _selectedId = 'maintenance'),
                ),
                ModuleKpiCard(
                  title: 'Warranty / AMC',
                  value: '${data.agreements.length}',
                  subtitle: 'Contracts',
                  icon: Icons.verified_user_outlined,
                  onTap: () => setState(() => _selectedId = 'warranty'),
                ),
              ],
            ),
          ],
        );
      case 'register':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Asset Register (${data.assets.length})',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (p.can(AssetsFunctionKeys.registerCreate))
                  FilledButton.icon(
                    onPressed: _openAssetDialog,
                    icon: const Icon(Icons.add),
                    label: const Text('Add Asset'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (data.assets.isEmpty)
              const ListTile(title: Text('No assets registered yet.'))
            else
              for (final a in data.assets)
                Card(
                  child: ListTile(
                    leading: EntityImageAvatar(
                      entityKind: 'asset',
                      entityUid: '${a['resource_uid'] ?? ''}',
                      label: '${a['resource_name'] ?? ''}',
                    ),
                    title: Text(
                      '${a['resource_name']} (${a['resource_code']})',
                    ),
                    trailing: p.can('assets.asset_register.qr_label')
                        ? IconButton(
                            tooltip: 'Asset barcode / QR label',
                            icon: const Icon(Icons.qr_code_2),
                            onPressed: () => _assetLabel(a),
                          )
                        : null,
                    subtitle: Text('${a['resource_type']} · ${a['status']}'),
                  ),
                ),
          ],
        );
      case 'maintenance':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Maintenance Jobs (${data.jobs.length})',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (p.can(AssetsFunctionKeys.maintenanceCreate))
                  FilledButton.tonalIcon(
                    onPressed: () => _openMaintDialog(data.assets),
                    icon: const Icon(Icons.add),
                    label: const Text('Schedule'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (data.jobs.isEmpty)
              const ListTile(title: Text('No maintenance jobs scheduled.'))
            else
              for (final j in data.jobs)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.build_outlined),
                    title: Text(
                      '${j['note'] ?? j['job_kind']} (${j['state']})',
                    ),
                    subtitle: Text(
                      'Due ${ModuleFoundation.formatDate(ModuleFoundation.number(j['due_ms']))}',
                    ),
                    trailing: Text(
                      ModuleFoundation.rupees(
                        ModuleFoundation.number(j['cost_paise']),
                      ),
                    ),
                  ),
                ),
          ],
        );
      case 'warranty':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Text(
              'Warranty & AMC Contracts (${data.agreements.length})',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            if (data.agreements.isEmpty)
              const ListTile(
                title: Text('No warranty/AMC contracts recorded yet.'),
              )
            else
              for (final ag in data.agreements)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.verified_user_outlined),
                    title: Text(
                      '${ag['agreement_kind']} · ${ag['vendor_name'] ?? ''}',
                    ),
                    subtitle: Text(
                      'Ends ${ModuleFoundation.formatDate(ModuleFoundation.number(ag['end_ms']))}',
                    ),
                  ),
                ),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

class _AssetDialog extends StatefulWidget {
  const _AssetDialog({required this.service});
  final AssetsService service;
  @override
  State<_AssetDialog> createState() => _AssetDialogState();
}

class _AssetDialogState extends State<_AssetDialog> {
  final _name = TextEditingController();
  final _details = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _details.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Register Asset / Equipment'),
    content: SingleChildScrollView(
      child: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SmartSuggestionField(
              controller: _name,
              kind: 'asset',
              labelText: 'Asset name *',
              autofocus: true,
            ),
            const SizedBox(height: 10),
            EntityImagePickerField(
              entityKind: 'asset',
              entityUid: 'draft_ast_${DateTime.now().millisecondsSinceEpoch}',
              label: _name.text,
              labelController: _name,
              onChanged: (_) {},
            ),
            TextField(
              controller: _details,
              decoration: const InputDecoration(
                labelText: 'Serial / Model / Location',
              ),
            ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _saving
            ? null
            : () async {
                setState(() {
                  _saving = true;
                  _error = null;
                });
                try {
                  await widget.service.saveAsset(
                    name: _name.text,
                    details: _details.text,
                  );
                  if (context.mounted) Navigator.pop(context, true);
                } catch (e) {
                  if (mounted) {
                    setState(() {
                      _error = '$e';
                      _saving = false;
                    });
                  }
                }
              },
        child: const Text('Save'),
      ),
    ],
  );
}

class _MaintenanceDialog extends StatefulWidget {
  const _MaintenanceDialog({required this.assets, required this.service});
  final List<Map<String, Object?>> assets;
  final AssetsService service;
  @override
  State<_MaintenanceDialog> createState() => _MaintenanceDialogState();
}

class _MaintenanceDialogState extends State<_MaintenanceDialog> {
  late String _assetUid = '${widget.assets.first['resource_uid']}';
  final _summary = TextEditingController();
  final _cost = TextEditingController(text: '0');
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _summary.dispose();
    _cost.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Schedule Maintenance'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DropdownButtonFormField<String>(
          initialValue: _assetUid,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Asset *'),
          items: [
            for (final a in widget.assets)
              DropdownMenuItem(
                value: '${a['resource_uid']}',
                child: Text('${a['resource_name']}'),
              ),
          ],
          onChanged: (v) {
            if (v != null) setState(() => _assetUid = v);
          },
        ),
        TextField(
          controller: _summary,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Service / Repair Task *',
          ),
        ),
        TextField(
          controller: _cost,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Estimated Cost ₹'),
        ),
        if (_error != null)
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _saving
            ? null
            : () async {
                setState(() {
                  _saving = true;
                  _error = null;
                });
                try {
                  await widget.service.scheduleMaintenance(
                    assetUid: _assetUid,
                    title: _summary.text,
                    costPaise: ModuleFoundation.parsePaise(_cost.text),
                  );
                  if (context.mounted) Navigator.pop(context, true);
                } catch (e) {
                  if (mounted) {
                    setState(() {
                      _error = '$e';
                      _saving = false;
                    });
                  }
                }
              },
        child: const Text('Schedule'),
      ),
    ],
  );
}
