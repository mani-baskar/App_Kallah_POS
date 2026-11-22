import 'package:flutter/material.dart';

import '../../core/database/app_database.dart';
import 'data_import_service.dart';

/// Administration Access & Security submodule:
/// - Role & Function Permission Matrix (read + Owner-governed change requests)
/// - Session Timeout & Step-Up Authentication Policy
/// - Pending Critical Change Approvals & Recovery handoff
/// - Redacted Audit & Activity Log Viewer
class AccessSecurityPage extends StatefulWidget {
  const AccessSecurityPage({super.key, this.database, this.onRequestRecovery});

  final AppDatabase? database;
  final VoidCallback? onRequestRecovery;

  @override
  State<AccessSecurityPage> createState() => _AccessSecurityPageState();
}

class _AccessSecurityPageState extends State<AccessSecurityPage> {
  Map<String, Object?>? _snapshot;
  List<Map<String, Object?>> _auditLogs = const [];
  bool _loading = false;
  bool _saving = false;
  String? _error;
  String? _message;

  AdminSessionSecurityPolicy _sessionPolicy =
      const AdminSessionSecurityPolicy();
  String _auditEntityFilter = 'ALL';
  String _auditSearch = '';
  String _featureSearch = '';

  AdministrationService? get _service =>
      widget.database == null ? null : AdministrationService(widget.database!);

  @override
  void initState() {
    super.initState();
    if (_service?.isActivated == true) _load();
  }

  Future<void> _load() async {
    final service = _service;
    if (service == null || !service.isActivated) {
      if (mounted) setState(() => _snapshot = null);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final snap = await service.loadAccessSecuritySnapshot();
      if (!mounted) return;
      setState(() {
        _snapshot = snap;
        _sessionPolicy =
            (snap['session_policy'] as AdminSessionSecurityPolicy?) ??
            const AdminSessionSecurityPolicy();
        _auditLogs =
            (snap['audit_logs'] as List<Map<String, Object?>>?) ?? const [];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _refreshAudits() async {
    final service = _service;
    if (service == null || !service.isActivated) return;
    try {
      final logs = await service.loadAuditLogs(
        entityType: _auditEntityFilter,
        search: _auditSearch,
      );
      if (mounted) setState(() => _auditLogs = logs);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _saveSessionPolicy() async {
    final service = _service;
    if (service == null) return;
    setState(() {
      _saving = true;
      _error = null;
      _message = null;
    });
    try {
      await service.saveSessionSecurityPolicy(_sessionPolicy);
      await _load();
      if (mounted) {
        setState(() => _message = 'Session security policy saved and audited.');
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openPolicyRequestDialog(
    AdminPolicySnapshot policy,
    List<Map<String, Object?>> users,
  ) async {
    String targetRole = 'EMPLOYEE';
    int? targetUserId;
    final reasonCtrl = TextEditingController();
    final grants = <String, bool>{};
    final candidateFeatures =
        policy.features.values
            .where((f) => f.featureKey.startsWith('admin.'))
            .toList()
          ..sort((a, b) => a.featureKey.compareTo(b.featureKey));

    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Request Role / Function Permission Policy'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Designated Owner Device can stage staff role/function grants '
                    'within the active branch plan ceiling. Changes sync to '
                    'staff devices after Hosting Owner API approval.',
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: targetRole,
                    decoration: const InputDecoration(
                      labelText: 'Target Role',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'EMPLOYEE',
                        child: Text('Employee'),
                      ),
                      DropdownMenuItem(
                        value: 'SENIOR_EMPLOYEE',
                        child: Text('Senior Employee'),
                      ),
                      DropdownMenuItem(
                        value: 'MANAGER',
                        child: Text('Manager'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => targetRole = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int?>(
                    initialValue: targetUserId,
                    decoration: const InputDecoration(
                      labelText: 'Specific Staff Member (optional)',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('All users with selected role'),
                      ),
                      for (final u in users)
                        if (u['user_id'] is int)
                          DropdownMenuItem<int?>(
                            value: u['user_id'] as int,
                            child: Text(
                              '${u['display_name'] ?? 'User'} (${u['role_code'] ?? ''})',
                            ),
                          ),
                    ],
                    onChanged: (v) => setDialogState(() => targetUserId = v),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: reasonCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Reason (required)',
                      hintText:
                          'e.g. Grant stock import & backup access to manager',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Select Functions to Grant / Revoke (plan-blocked items locked):',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 210,
                    child: ListView.builder(
                      itemCount: candidateFeatures.length,
                      itemBuilder: (_, idx) {
                        final f = candidateFeatures[idx];
                        final planBlocked =
                            !f.enabled &&
                            AdminPolicySnapshot.isPlanReason(f.reasonCode);
                        final checked = grants[f.featureKey] ?? false;
                        return CheckboxListTile(
                          dense: true,
                          value: checked,
                          onChanged: planBlocked
                              ? null
                              : (v) => setDialogState(() {
                                  if (v == true) {
                                    grants[f.featureKey] = true;
                                  } else {
                                    grants.remove(f.featureKey);
                                  }
                                }),
                          title: Text(
                            f.featureKey,
                            style: const TextStyle(fontSize: 12),
                          ),
                          subtitle: Text(
                            planBlocked
                                ? 'Blocked by plan (${f.reasonCode})'
                                : f.featureName,
                            style: const TextStyle(fontSize: 11),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Stage Policy Request'),
            ),
          ],
        ),
      ),
    );

    if (submitted != true || !mounted) return;
    try {
      final uid = await _service!.submitRolePermissionPolicyRequest(
        targetRole: targetRole,
        targetUserId: targetUserId,
        requestedGrants: grants,
        reason: reasonCtrl.text,
      );
      await _load();
      if (mounted) {
        setState(
          () => _message =
              'Permission policy request $uid staged (PENDING_HOSTING_SYNC).',
        );
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _cancelWorkItem(String recordUid) async {
    try {
      await _service!.cancelPendingWorkItem(recordUid, 'Cancelled by Owner');
      await _load();
      if (mounted) {
        setState(() => _message = 'Cancelled pending request $recordUid.');
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final snap = _snapshot;
    final activated = snap?['activated'] == true;
    final policy = snap?['policy'] as AdminPolicySnapshot?;

    if (!activated || snap == null || policy == null) {
      return ListView(
        key: const ValueKey('admin-access-security-page'),
        padding: const EdgeInsets.all(18),
        children: [
          Text('Access & Security', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          const Text(
            'Activate this POS device to inspect verified roles, function '
            'permissions, session policies, and redacted audit logs.',
          ),
          const SizedBox(height: 14),
          const Card(
            child: ListTile(
              leading: Icon(Icons.manage_accounts_outlined),
              title: Text('User roles & permissions'),
              subtitle: Text('Synced branch roster and function policy matrix'),
            ),
          ),
          const Card(
            child: ListTile(
              leading: Icon(Icons.lock_outline),
              title: Text('Login & session security'),
              subtitle: Text(
                'Inactivity timeout and OS step-up authentication',
              ),
            ),
          ),
          const Card(
            child: ListTile(
              leading: Icon(Icons.history_outlined),
              title: Text('Audit & activity logs'),
              subtitle: Text('Secret-redacted administrative event trail'),
            ),
          ),
        ],
      );
    }

    final roster = (snap['roster'] as Map<String, Object?>?) ?? const {};
    final users = ((roster['users'] as List?) ?? const [])
        .whereType<Map>()
        .map((m) => Map<String, Object?>.from(m))
        .toList();
    final workItems =
        (snap['work_items'] as List<Map<String, Object?>>?) ?? const [];
    final actor = policy.actor;
    final filteredFeatures =
        policy.features.values
            .where(
              (f) =>
                  _featureSearch.isEmpty ||
                  f.featureKey.toLowerCase().contains(
                    _featureSearch.toLowerCase(),
                  ) ||
                  f.featureName.toLowerCase().contains(
                    _featureSearch.toLowerCase(),
                  ),
            )
            .toList()
          ..sort((a, b) => a.featureKey.compareTo(b.featureKey));

    return ListView(
      key: const ValueKey('admin-access-security-page'),
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Access & Security',
                style: theme.textTheme.titleLarge,
              ),
            ),
            IconButton(
              tooltip: 'Refresh',
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        if (_loading) const LinearProgressIndicator(),
        if (_message != null) ...[
          const SizedBox(height: 8),
          Card(
            color: theme.colorScheme.primaryContainer,
            child: ListTile(
              leading: const Icon(Icons.check_circle_outline),
              title: Text(_message!),
            ),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 8),
          Card(
            color: theme.colorScheme.errorContainer,
            child: ListTile(
              leading: Icon(
                Icons.error_outline,
                color: theme.colorScheme.onErrorContainer,
              ),
              title: Text(
                _error!,
                style: TextStyle(color: theme.colorScheme.onErrorContainer),
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        // Verified actor + lease posture
        Card(
          child: ListTile(
            leading: Icon(
              actor.isOwnerDevice
                  ? Icons.verified_user_outlined
                  : Icons.shield_outlined,
              color: theme.colorScheme.primary,
            ),
            title: Text(
              actor.verified
                  ? '${actor.displayName} · ${actor.roleCode}'
                  : 'Unverified Actor',
            ),
            subtitle: Text(
              '${actor.ownerDeviceReason}\n'
              'Write Lease: ${actor.leaseValid ? 'Verified (${actor.leaseKeyId ?? 'active'})' : 'Not active / read-safe'}',
            ),
            isThreeLine: true,
          ),
        ),
        const SizedBox(height: 16),

        // 1. Role & Function Permission Matrix
        Row(
          children: [
            Expanded(
              child: Text(
                'Branch Users & Role Matrix',
                style: theme.textTheme.titleMedium,
              ),
            ),
            FilledButton.icon(
              onPressed: actor.isOwnerDevice
                  ? () => _openPolicyRequestDialog(policy, users)
                  : null,
              icon: const Icon(Icons.tune_outlined),
              label: const Text('Request Policy Change'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (users.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.people_outline),
              title: Text('No synced branch users found'),
              subtitle: Text('Run System Sync to refresh the branch roster.'),
            ),
          )
        else
          Card(
            child: Column(
              children: [
                for (final u in users)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.person_outline),
                    title: Text('${u['display_name'] ?? 'User'}'),
                    subtitle: Text('Status: ${u['status'] ?? 'ACTIVE'}'),
                    trailing: Chip(
                      label: Text(
                        '${u['role_code'] ?? 'EMPLOYEE'}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        TextField(
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            labelText: 'Filter effective function permissions',
            border: OutlineInputBorder(),
            isDense: true,
          ),
          onChanged: (v) => setState(() => _featureSearch = v),
        ),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              for (final f in filteredFeatures.take(25))
                ListTile(
                  dense: true,
                  leading: Icon(
                    f.enabled
                        ? Icons.check_circle_outline
                        : Icons.block_outlined,
                    size: 18,
                    color: f.enabled
                        ? Colors.green[700]
                        : theme.colorScheme.error,
                  ),
                  title: Text(
                    f.featureKey,
                    style: const TextStyle(fontSize: 12),
                  ),
                  subtitle: Text(
                    '${f.moduleKey} · ${AdminPolicySnapshot.explainReasonCode(f.reasonCode)}',
                    style: const TextStyle(fontSize: 11),
                  ),
                  trailing: Text(
                    f.reasonCode,
                    style: theme.textTheme.labelSmall,
                  ),
                ),
              if (filteredFeatures.length > 25)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    'Showing 25 of ${filteredFeatures.length} features. Use filter above to narrow.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
            ],
          ),
        ),

        const SizedBox(height: 18),
        // 2. Session Timeout & Step-Up Auth
        Text(
          'Session & Step-Up Authentication Policy',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<int>(
                  initialValue: _sessionPolicy.inactivityMinutes,
                  decoration: const InputDecoration(
                    labelText: 'Inactivity Lock Timeout',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 0, child: Text('Disabled')),
                    DropdownMenuItem(value: 5, child: Text('5 minutes')),
                    DropdownMenuItem(value: 15, child: Text('15 minutes')),
                    DropdownMenuItem(value: 30, child: Text('30 minutes')),
                    DropdownMenuItem(value: 60, child: Text('60 minutes')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      setState(
                        () => _sessionPolicy = _sessionPolicy.copyWith(
                          inactivityMinutes: v,
                        ),
                      );
                    }
                  },
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _sessionPolicy.requireStepUpAuth,
                  onChanged: (v) => setState(
                    () => _sessionPolicy = _sessionPolicy.copyWith(
                      requireStepUpAuth: v,
                    ),
                  ),
                  title: const Text('Require OS biometric / PIN step-up'),
                  subtitle: const Text(
                    'Prompt OS authentication before device revocation, backup restore, or critical security actions.',
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: (_saving || !actor.isManagerOrOwner)
                      ? null
                      : _saveSessionPolicy,
                  icon: const Icon(Icons.save_outlined),
                  label: Text(_saving ? 'Saving...' : 'Save Session Policy'),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 18),
        // 3. Pending Critical Change Approvals & Recovery
        Row(
          children: [
            Expanded(
              child: Text(
                'Critical Change Approvals & Recovery',
                style: theme.textTheme.titleMedium,
              ),
            ),
            if (widget.onRequestRecovery != null)
              OutlinedButton.icon(
                onPressed: widget.onRequestRecovery,
                icon: const Icon(Icons.key_outlined),
                label: const Text('Admin OTP Recovery'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (workItems.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.verified_outlined),
              title: Text('No pending critical change requests'),
              subtitle: Text(
                'Owner device enrollment, permission policy, and catalog requests appear here.',
              ),
            ),
          )
        else
          for (final item in workItems)
            Card(
              child: ListTile(
                leading: const Icon(Icons.pending_actions_outlined),
                title: Text('${item['action_code']} · ${item['source_kind']}'),
                subtitle: Text(
                  'State: ${item['state']} · Requested by: ${item['requested_by']}\n'
                  'Target: ${item['source_uid']}',
                ),
                isThreeLine: true,
                trailing:
                    item['state'] == 'PENDING_HOSTING_SYNC' &&
                        actor.isOwnerDevice
                    ? TextButton(
                        onPressed: () =>
                            _cancelWorkItem(item['record_uid'].toString()),
                        child: const Text('Cancel'),
                      )
                    : Chip(
                        label: Text(
                          '${item['state']}',
                          style: const TextStyle(fontSize: 10),
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
              ),
            ),

        const SizedBox(height: 18),
        // 4. Audit & Activity Logs
        Text(
          'Audit & Activity Logs (Secret-Redacted)',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            SizedBox(
              width: 220,
              child: DropdownButtonFormField<String>(
                initialValue: _auditEntityFilter,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: const [
                  DropdownMenuItem(value: 'ALL', child: Text('All Events')),
                  DropdownMenuItem(
                    value: 'data_import',
                    child: Text('Data Import'),
                  ),
                  DropdownMenuItem(
                    value: 'data_export',
                    child: Text('Data Export'),
                  ),
                  DropdownMenuItem(
                    value: 'business_settings',
                    child: Text('Business Settings'),
                  ),
                  DropdownMenuItem(
                    value: 'security_policy',
                    child: Text('Security Policy'),
                  ),
                  DropdownMenuItem(
                    value: 'role_permission_policy',
                    child: Text('Role Permissions'),
                  ),
                  DropdownMenuItem(
                    value: 'device_enrollment',
                    child: Text('Device Enrollment'),
                  ),
                  DropdownMenuItem(
                    value: 'device_reassignment',
                    child: Text('Device Reassignment'),
                  ),
                  DropdownMenuItem(
                    value: 'device_revocation',
                    child: Text('Device Revocation'),
                  ),
                  DropdownMenuItem(value: 'backup', child: Text('Backups')),
                  DropdownMenuItem(
                    value: 'system_maintenance',
                    child: Text('System Maintenance'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) {
                    setState(() => _auditEntityFilter = v);
                    _refreshAudits();
                  }
                },
              ),
            ),
            SizedBox(
              width: 260,
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  labelText: 'Search action or entity',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (v) {
                  _auditSearch = v;
                  _refreshAudits();
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_auditLogs.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.history_outlined),
              title: Text('No matching audit logs'),
            ),
          )
        else
          for (final log in _auditLogs.take(40))
            Card(
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.receipt_long_outlined, size: 18),
                title: Text('${log['action']} · ${log['entity_type']}'),
                subtitle: Text(
                  'Actor: ${log['actor_name'] ?? 'System'} · '
                  '${DateTime.fromMillisecondsSinceEpoch((log['event_at_ms'] as int?) ?? 0).toLocal()}',
                ),
                trailing: const Icon(Icons.visibility_outlined, size: 18),
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: Text('${log['action']} (${log['entity_type']})'),
                    content: SingleChildScrollView(
                      child: SelectableText(
                        'Audit UID: ${log['audit_uid']}\n'
                        'Entity UID: ${log['entity_uid']}\n'
                        'Device ID: ${log['device_id']}\n\n'
                        '${log['details_redacted']}',
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                        ),
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
      ],
    );
  }
}
