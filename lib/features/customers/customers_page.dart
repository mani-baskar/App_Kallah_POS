import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/common/app_data_provider.dart';
import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/dropdown_suggestion/dropdown_suggestion_engine.dart';
import '../../core/common/image_process/image_process_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';
import '../../ui_kit/ui_kit.dart';
import 'customers_service.dart';

class CustomersPage extends StatefulWidget {
  const CustomersPage({super.key, required this.database, this.controller});

  final AppDatabase database;
  final ControllingEngine? controller;

  @override
  State<CustomersPage> createState() => _CustomersPageState();
}

class _CustomersPageState extends State<CustomersPage> {
  late final CustomersService _service = CustomersService(
    widget.database,
    controller: widget.controller,
  );
  late Future<CustomersSnapshot> _snapshot = _service.load();
  String _selectedId = 'overview';
  String _search = '';
  StreamSubscription<void>? _sub;

  static const _tabs = <UiItem<void>>[
    UiItem(id: 'overview', title: 'Overview', icon: Icons.dashboard_outlined),
    UiItem(id: 'directory', title: 'Directory', icon: Icons.people_outline),
    UiItem(id: 'groups', title: 'Groups', icon: Icons.workspaces_outline),
    UiItem(id: 'loyalty', title: 'Loyalty', icon: Icons.card_giftcard_outlined),
    UiItem(
      id: 'credit',
      title: 'Credit & Dues',
      icon: Icons.account_balance_wallet_outlined,
    ),
    UiItem(id: 'engagement', title: 'Engagement', icon: Icons.forum_outlined),
    UiItem(id: 'feedback', title: 'Feedback', icon: Icons.star_outline),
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

  List<UiItem<void>> _visibleTabs(CustomersSnapshot data) => [
    if (data.policy.can(CustomersFunctionKeys.overviewLanding)) _tabs[0],
    if (data.policy.canAny([
      CustomersFunctionKeys.customerProfileView,
      CustomersFunctionKeys.nameAndPhoneSearch,
      CustomersFunctionKeys.addCustomer,
    ]))
      _tabs[1],
    if (data.policy.can(CustomersFunctionKeys.createGroup)) _tabs[2],
    if (data.policy.can(CustomersFunctionKeys.loyaltyProgramRules) ||
        (data.policy.isSupervisor &&
            data.policy.can(CustomersFunctionKeys.redeemPoints)))
      _tabs[3],
    if (data.creditAvailable) _tabs[4],
    if (data.policy.can(CustomersFunctionKeys.manualWhatsappSharing)) _tabs[5],
    if (data.policy.can(CustomersFunctionKeys.recordCustomerFeedback)) _tabs[6],
  ];

  Future<void> _openCustomerDialog([Map<String, Object?>? existing]) async {
    try {
      await _service.foundation.authorize(CustomersFunctionKeys.addCustomer);
      final policy = await _service.foundation.loadPolicy();
      final uid =
          existing?['party_uid'] as String? ??
          await _service.foundation.newUid(
            await widget.database.open(),
            'cust',
          );
      if (!mounted) return;
      final saved = await showDialog<bool>(
        context: context,
        builder: (_) => _CustomerDialog(
          existing: existing,
          service: _service,
          partyUid: uid,
          policy: policy,
        ),
      );
      if (saved == true && mounted) _refresh();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _openGroupDialog() async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _GroupDialog(service: _service),
    );
    if (saved == true && mounted) _refresh();
  }

  Future<void> _openRewardDialog(List<Map<String, Object?>> customers) async {
    if (customers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Customer search/profile access and an active branch customer are required.',
          ),
        ),
      );
      return;
    }
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _RewardDialog(customers: customers, service: _service),
    );
    if (saved == true && mounted) _refresh();
  }

  Future<void> _openInteractionDialog(
    List<Map<String, Object?>> customers, {
    required bool feedback,
  }) async {
    if (customers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Customer search/profile access and an active branch customer are required.',
          ),
        ),
      );
      return;
    }
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _InteractionDialog(
        customers: customers,
        service: _service,
        feedback: feedback,
      ),
    );
    if (saved == true && mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<CustomersSnapshot>(
    future: _snapshot,
    builder: (context, result) {
      if (result.hasError) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Unable to load Customers: ${result.error}'),
              TextButton(onPressed: _refresh, child: const Text('Retry')),
            ],
          ),
        );
      }
      if (result.connectionState != ConnectionState.done || !result.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final data = result.requireData;
      final p = data.policy;
      if (p.deviceLocked || !p.moduleEnabled || p.accessError != null) {
        return ModuleBlockedView(policy: p, onRetry: _refresh);
      }
      final visible = _visibleTabs(data);
      if (visible.isEmpty) {
        return const Center(child: Text('No Customers submodules enabled.'));
      }
      final activeId = visible.any((t) => t.id == _selectedId)
          ? _selectedId
          : visible.first.id;
      return LayoutBuilder(
        builder: (context, c) => UiSubModuleNavigation<void>(
          key: const ValueKey('customers-submodules'),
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

  Widget _buildTab(CustomersSnapshot data, String id) {
    final p = data.policy;
    switch (id) {
      case 'overview':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Text(
              'Customers Overview',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                if (p.can(CustomersFunctionKeys.customerCount))
                  ModuleKpiCard(
                    title: 'Customers',
                    value: '${data.customerCount}',
                    subtitle: '${p.branchName} · ${p.planName}',
                    icon: Icons.people_outline,
                    onTap: () => setState(() => _selectedId = 'directory'),
                  ),
                if (p.can(CustomersFunctionKeys.createGroup))
                  ModuleKpiCard(
                    title: 'Groups',
                    value: '${data.groups.length}',
                    subtitle: 'Segments & VIP tiers',
                    icon: Icons.workspaces_outline,
                    onTap: () => setState(() => _selectedId = 'groups'),
                  ),
                if (p.can(CustomersFunctionKeys.loyaltyProgramRules))
                  ModuleKpiCard(
                    title: 'Loyalty Points',
                    value: '${data.totalLoyaltyPoints}',
                    subtitle: '${data.rewards.length} entries',
                    icon: Icons.card_giftcard_outlined,
                    onTap: () => setState(() => _selectedId = 'loyalty'),
                  ),
                if (data.creditAvailable)
                  ModuleKpiCard(
                    title: 'Receivables',
                    value: ModuleFoundation.rupees(data.totalReceivablePaise),
                    subtitle: '${data.obligations.length} open dues',
                    icon: Icons.account_balance_wallet_outlined,
                    onTap: () => setState(() => _selectedId = 'credit'),
                  ),
              ],
            ),
          ],
        );
      case 'directory':
        final filtered = data.customers.where((c) {
          final q = p.can(CustomersFunctionKeys.nameAndPhoneSearch)
              ? _search.trim().toLowerCase()
              : '';
          return q.isEmpty ||
              '${c['party_name']} ${c['phone'] ?? ''} ${c['tax_number'] ?? ''}'
                  .toLowerCase()
                  .contains(q);
        }).toList();
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      enabled: p.can(CustomersFunctionKeys.nameAndPhoneSearch),
                      onChanged: (v) => setState(() => _search = v),
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Search customers by name / phone / GST',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (p.can(CustomersFunctionKeys.addCustomer))
                    FilledButton.icon(
                      onPressed: () => _openCustomerDialog(),
                      icon: const Icon(Icons.add),
                      label: const Text('Customer'),
                    ),
                ],
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? const Center(child: Text('No customers yet.'))
                  : ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (_, i) {
                        final c = filtered[i];
                        return Card(
                          margin: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          child: ListTile(
                            leading: EntityImageAvatar(
                              entityKind: 'customer',
                              entityUid: '${c['party_uid'] ?? ''}',
                              label: '${c['party_name'] ?? ''}',
                            ),
                            title: Text('${c['party_name']}'),
                            subtitle: Text(
                              '${c['phone'] ?? 'No phone'}'
                              '${c['tax_number'] != null ? ' · GST ${c['tax_number']}' : ''}',
                            ),
                            trailing:
                                p.can(CustomersFunctionKeys.addCustomer) &&
                                    c['branch_id'] == p.branchId
                                ? IconButton(
                                    icon: const Icon(Icons.edit_outlined),
                                    onPressed: () => _openCustomerDialog(c),
                                  )
                                : null,
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      case 'groups':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Customer Groups (${data.groups.length})',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (p.can(CustomersFunctionKeys.createGroup))
                  FilledButton.tonalIcon(
                    onPressed: _openGroupDialog,
                    icon: const Icon(Icons.add),
                    label: const Text('Group'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (data.groups.isEmpty)
              const ListTile(title: Text('No customer groups yet.'))
            else
              for (final g in data.groups)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.workspaces_outline),
                    title: Text('${g['name']}'),
                    subtitle: Text('${g['group_kind']} · ${g['state']}'),
                  ),
                ),
          ],
        );
      case 'loyalty':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Loyalty Points (${data.totalLoyaltyPoints} pts)',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (p.isSupervisor && p.can(CustomersFunctionKeys.redeemPoints))
                  FilledButton.tonalIcon(
                    onPressed: () => _openRewardDialog(data.customers),
                    icon: const Icon(Icons.add),
                    label: const Text('Manager correction'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (data.rewards.isEmpty)
              const ListTile(title: Text('No loyalty transactions yet.'))
            else
              for (final r in data.rewards)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.card_giftcard_outlined),
                    title: Text(
                      '${r['entry_kind']} · ${r['points_delta']} pts',
                    ),
                    subtitle: Text(
                      '${r['source_uid'] ?? ''} · ${ModuleFoundation.formatDate(ModuleFoundation.number(r['event_ms']))}',
                    ),
                  ),
                ),
          ],
        );
      case 'credit':
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Text(
              'Customer Receivables (${ModuleFoundation.rupees(data.totalReceivablePaise)})',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            if (data.obligations.isEmpty)
              const ListTile(title: Text('No open customer credit dues.'))
            else
              for (final o in data.obligations)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.account_balance_wallet_outlined),
                    title: Text('${o['source_uid'] ?? o['record_uid']}'),
                    subtitle: Text('State: ${o['state']}'),
                    trailing: Text(
                      ModuleFoundation.rupees(
                        ModuleFoundation.number(o['outstanding_paise']),
                      ),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
          ],
        );
      case 'engagement':
      case 'feedback':
        final isFeedback = id == 'feedback';
        final list = data.interactions.where((i) {
          final ch = '${i['channel'] ?? ''}'.toUpperCase();
          return isFeedback ? ch == 'FEEDBACK' : ch != 'FEEDBACK';
        }).toList();
        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    isFeedback
                        ? 'Customer Feedback (${list.length})'
                        : 'Engagement Logs (${list.length})',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (p.can(
                  isFeedback
                      ? CustomersFunctionKeys.recordCustomerFeedback
                      : CustomersFunctionKeys.manualWhatsappSharing,
                ))
                  FilledButton.tonalIcon(
                    onPressed: () => _openInteractionDialog(
                      data.customers,
                      feedback: isFeedback,
                    ),
                    icon: const Icon(Icons.add),
                    label: Text(isFeedback ? 'Feedback' : 'Log'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (list.isEmpty)
              ListTile(
                title: Text(
                  isFeedback
                      ? 'No feedback recorded.'
                      : 'No engagement logs yet.',
                ),
              )
            else
              for (final item in list)
                Card(
                  child: ListTile(
                    leading: Icon(
                      isFeedback ? Icons.star_outline : Icons.forum_outlined,
                    ),
                    title: Text('${item['note'] ?? ''}'),
                    subtitle: Text(
                      '${item['channel']}'
                      '${item['score'] != null ? ' · Rating ${item['score']}/5' : ''}'
                      ' · ${ModuleFoundation.formatDate(ModuleFoundation.number(item['event_ms']))}',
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

class _CustomerDialog extends StatefulWidget {
  const _CustomerDialog({
    required this.existing,
    required this.service,
    required this.partyUid,
    required this.policy,
  });
  final Map<String, Object?>? existing;
  final CustomersService service;
  final String partyUid;
  final ModulePolicySnapshot policy;

  @override
  State<_CustomerDialog> createState() => _CustomerDialogState();
}

class _CustomerDialogState extends State<_CustomerDialog> {
  late final _name = TextEditingController(
    text: '${widget.existing?['party_name'] ?? ''}',
  );
  late final _phone = TextEditingController(
    text: '${widget.existing?['phone'] ?? ''}',
  );
  late final _gst = TextEditingController(
    text: '${widget.existing?['tax_number'] ?? ''}',
  );
  late final _addr = TextEditingController(
    text: '${widget.existing?['address_json'] ?? ''}',
  );
  late bool _active =
      ModuleFoundation.number(widget.existing?['is_active'] ?? 1) == 1;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _gst.dispose();
    _addr.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.saveCustomer(
        partyId: widget.existing?['party_id'] as int?,
        newPartyUid: widget.partyUid,
        expectedRowVersion: widget.existing?['row_version'] as int?,
        name: _name.text,
        phone: _phone.text,
        taxNumber: _gst.text,
        address: _addr.text,
        isActive: _active,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.existing == null ? 'Add Customer' : 'Edit Customer'),
    content: SingleChildScrollView(
      child: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SmartSuggestionField(
              controller: _name,
              kind: 'customer',
              labelText: 'Customer name *',
              autofocus: true,
            ),
            const SizedBox(height: 10),
            EntityImagePickerField(
              entityKind: 'customer',
              entityUid: widget.partyUid,
              authorize: () => widget.service.foundation.authorize(
                CustomersFunctionKeys.addCustomer,
              ),
              label: _name.text,
              labelController: _name,
              onChanged: (_) {},
            ),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone number'),
            ),
            TextField(
              controller: _gst,
              enabled: widget.policy.can(CustomersFunctionKeys.taxIdentity),
              decoration: const InputDecoration(
                labelText: 'GSTIN / Tax ID (optional)',
              ),
            ),
            TextField(
              controller: _addr,
              enabled: widget.policy.can(
                CustomersFunctionKeys.addressesAndPreferredAddress,
              ),
              decoration: const InputDecoration(
                labelText: 'Address (optional)',
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Active'),
              value: _active,
              onChanged: (v) => setState(() => _active = v),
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
        onPressed: _saving ? null : _save,
        child: Text(_saving ? 'Saving...' : 'Save'),
      ),
    ],
  );
}

class _GroupDialog extends StatefulWidget {
  const _GroupDialog({required this.service});
  final CustomersService service;
  @override
  State<_GroupDialog> createState() => _GroupDialogState();
}

class _GroupDialogState extends State<_GroupDialog> {
  final _name = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Add Customer Group'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _name,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Group name * (e.g. VIP, Wholesale)',
          ),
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
                  await widget.service.saveGroup(groupName: _name.text);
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

class _RewardDialog extends StatefulWidget {
  const _RewardDialog({required this.customers, required this.service});
  final List<Map<String, Object?>> customers;
  final CustomersService service;
  @override
  State<_RewardDialog> createState() => _RewardDialogState();
}

class _RewardDialogState extends State<_RewardDialog> {
  late String _partyUid = '${widget.customers.first['party_uid']}';
  final _pts = TextEditingController(text: '10');
  final _reason = TextEditingController();
  final _requestUid = 'adjust-${DateTime.now().microsecondsSinceEpoch}';
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _pts.dispose();
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Manager Loyalty Correction'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DropdownButtonFormField<String>(
          initialValue: _partyUid,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Customer *'),
          items: [
            for (final c in widget.customers)
              DropdownMenuItem(
                value: '${c['party_uid']}',
                child: Text('${c['party_name']}'),
              ),
          ],
          onChanged: (v) {
            if (v != null) setState(() => _partyUid = v);
          },
        ),
        TextField(
          controller: _pts,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Points (+/-) *'),
        ),
        TextField(
          controller: _reason,
          decoration: const InputDecoration(labelText: 'Reason'),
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
                  await widget.service.postRewardPoints(
                    partyUid: _partyUid,
                    pointsDelta: int.parse(_pts.text.trim()),
                    reason: _reason.text,
                    requestUid: _requestUid,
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
        child: const Text('Post'),
      ),
    ],
  );
}

class _InteractionDialog extends StatefulWidget {
  const _InteractionDialog({
    required this.customers,
    required this.service,
    required this.feedback,
  });
  final List<Map<String, Object?>> customers;
  final CustomersService service;
  final bool feedback;
  @override
  State<_InteractionDialog> createState() => _InteractionDialogState();
}

class _InteractionDialogState extends State<_InteractionDialog> {
  late String _partyUid = '${widget.customers.first['party_uid']}';
  final _summary = TextEditingController();
  int _rating = 5;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _summary.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.feedback ? 'Record Feedback' : 'Record Engagement Note'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DropdownButtonFormField<String>(
          initialValue: _partyUid,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Customer *'),
          items: [
            for (final c in widget.customers)
              DropdownMenuItem(
                value: '${c['party_uid']}',
                child: Text('${c['party_name']}'),
              ),
          ],
          onChanged: (v) {
            if (v != null) setState(() => _partyUid = v);
          },
        ),
        TextField(
          controller: _summary,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Notes / summary *'),
        ),
        if (widget.feedback)
          DropdownButtonFormField<int>(
            initialValue: _rating,
            decoration: const InputDecoration(labelText: 'Rating (1–5)'),
            items: [
              for (var i = 1; i <= 5; i++)
                DropdownMenuItem(value: i, child: Text('$i / 5')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _rating = v);
            },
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
                  await widget.service.logInteraction(
                    partyUid: _partyUid,
                    kind: widget.feedback ? 'FEEDBACK' : 'NOTE',
                    summary: _summary.text,
                    rating: widget.feedback ? _rating : null,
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
