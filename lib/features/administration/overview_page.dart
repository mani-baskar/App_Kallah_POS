import 'package:flutter/material.dart';

import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/sync/infrastructure/infrastructure_engine.dart';
import '../../core/common/sync/system_sync/system_sync_engine.dart';
import '../../core/database/app_database.dart';
import '../../ui_kit/ui_kit.dart';
import 'data_import_service.dart';

/// Administration overview: real local status summary, attention cards, and
/// permission-filtered shortcuts. Never displays fabricated metrics.
class OverviewPage extends StatefulWidget {
  const OverviewPage({
    super.key,
    required this.sections,
    required this.onOpenSection,
    this.database,
    this.controller,
    this.notices = const <SystemNotice>[],
    this.appVersion,
  });

  final List<UiItem<void>> sections;
  final ValueChanged<String> onOpenSection;
  final AppDatabase? database;
  final ControllingEngine? controller;
  final List<SystemNotice> notices;
  final String? appVersion;

  @override
  State<OverviewPage> createState() => _OverviewPageState();
}

class _OverviewPageState extends State<OverviewPage> {
  Map<String, Object?>? _snapshot;
  bool _loading = false;
  String? _error;

  AdministrationService? get _service =>
      widget.database == null ? null : AdministrationService(widget.database!);

  @override
  void initState() {
    super.initState();
    if (_service?.isActivated == true) _load();
  }

  @override
  void didUpdateWidget(covariant OverviewPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.database != widget.database ||
        oldWidget.notices != widget.notices ||
        oldWidget.appVersion != widget.appVersion) {
      _load();
    }
  }

  Future<void> _load() async {
    final service = _service;
    if (service == null || !service.isActivated) {
      if (mounted) {
        setState(() {
          _snapshot = null;
          _loading = false;
          _error = null;
        });
      }
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await service.loadOverviewSnapshot(
        controller: widget.controller,
        notices: widget.notices,
        appVersion: widget.appVersion,
      );
      if (!mounted) return;
      setState(() {
        _snapshot = data;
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

  bool _hasSection(String id) => widget.sections.any((s) => s.id == id);

  String _formatTime(DateTime? dt) {
    if (dt == null) return 'Not yet synced';
    final l = dt.toLocal();
    final hh = l.hour.toString().padLeft(2, '0');
    final mm = l.minute.toString().padLeft(2, '0');
    return '${l.year}-${l.month.toString().padLeft(2, '0')}-${l.day.toString().padLeft(2, '0')} $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final snap = _snapshot;
    final activated = snap?['activated'] == true;
    final policy = snap?['policy'] as AdminPolicySnapshot?;

    return ListView(
      key: const ValueKey('admin-overview-page'),
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Administration Overview',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    activated
                        ? 'Live branch posture, sync alerts, license status, and quick access.'
                        : 'Open an administration area below. Live local metrics appear after device activation.',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (activated)
              IconButton(
                tooltip: 'Refresh overview',
                onPressed: _loading ? null : _load,
                icon: const Icon(Icons.refresh),
              ),
          ],
        ),
        if (_loading) ...[
          const SizedBox(height: 12),
          const LinearProgressIndicator(),
        ],
        if (_error != null) ...[
          const SizedBox(height: 12),
          Card(
            color: theme.colorScheme.errorContainer,
            child: ListTile(
              leading: Icon(
                Icons.error_outline,
                color: theme.colorScheme.onErrorContainer,
              ),
              title: Text(
                'Unable to load overview summary',
                style: TextStyle(color: theme.colorScheme.onErrorContainer),
              ),
              subtitle: Text(
                _error!,
                style: TextStyle(color: theme.colorScheme.onErrorContainer),
              ),
            ),
          ),
        ],
        if (activated && snap != null && policy != null) ...[
          const SizedBox(height: 14),
          if (policy.canUse(AdminFunctionKeys.overviewSystemStatusSummary))
            _buildSystemStatusCard(theme, snap, policy),
          const SizedBox(height: 10),
          _buildAttentionCards(theme, snap, policy),
        ],
        const SizedBox(height: 18),
        Text('Administration Areas', style: theme.textTheme.titleMedium),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 800
                ? 3
                : constraints.maxWidth >= 520
                ? 2
                : 1;
            final cardWidth =
                (constraints.maxWidth - (columns - 1) * 10) / columns;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final section in widget.sections)
                  SizedBox(
                    width: cardWidth,
                    child: Card(
                      margin: EdgeInsets.zero,
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: ValueKey('admin-overview-open-${section.id}'),
                        onTap: () => widget.onOpenSection(section.id),
                        child: Padding(
                          padding: const EdgeInsets.all(13),
                          child: Row(
                            children: [
                              Icon(
                                section.icon,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      section.title,
                                      style: theme.textTheme.titleSmall,
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      section.subtitle ?? '',
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(Icons.chevron_right, size: 18),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildSystemStatusCard(
    ThemeData theme,
    Map<String, Object?> snap,
    AdminPolicySnapshot policy,
  ) {
    final readiness =
        snap['readiness'] as ApiReadiness? ?? ApiReadiness.unknown;
    final actor = policy.actor;
    final roleLabel = (actor.verified ? actor.roleCode : null) ?? 'Unverified';
    final syncTime = _formatTime(snap['last_system_sync'] as DateTime?);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.storefront_outlined,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${snap['tenant_name'] ?? 'Business'} — ${snap['branch_name'] ?? 'Branch'} (${snap['branch_code'] ?? '-'})',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                Chip(
                  label: Text(
                    actor.isOwnerDevice ? 'OWNER DEVICE' : roleLabel,
                    style: const TextStyle(fontSize: 11),
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                _metric(
                  theme,
                  'Device',
                  '${snap['device_label']} (${snap['device_platform']})',
                ),
                _metric(
                  theme,
                  'Signed-in Actor',
                  actor.verified
                      ? '${actor.displayName} ($roleLabel)'
                      : 'Pending sync',
                ),
                _metric(
                  theme,
                  'Hosting Readiness',
                  readiness.name.toUpperCase(),
                ),
                _metric(theme, 'Last System Sync', syncTime),
                _metric(
                  theme,
                  'App / Schema',
                  'v${snap['app_version']} · DB v${snap['schema_version']}',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttentionCards(
    ThemeData theme,
    Map<String, Object?> snap,
    AdminPolicySnapshot policy,
  ) {
    final pendingQueue = (snap['pending_queue'] as int?) ?? 0;
    final failedQueue = (snap['failed_queue'] as int?) ?? 0;
    final pendingCommands = (snap['pending_commands'] as int?) ?? 0;
    final conflicts = (snap['conflict_commands'] as int?) ?? 0;
    final pendingApprovals = (snap['pending_approvals'] as int?) ?? 0;
    final syncNeedsAttention =
        failedQueue > 0 ||
        conflicts > 0 ||
        pendingQueue > 0 ||
        pendingCommands > 0;

    final plan = snap['plan'] as Map<String, Object?>?;
    final planName =
        (plan?['name'] ?? plan?['plan_name'] ?? plan?['code'] ?? 'Synced Plan')
            .toString();
    final activeDevices = (snap['active_device_count'] as int?) ?? 0;
    final deviceLimit = snap['device_limit'] as int?;
    final notices = (snap['notices'] as List<SystemNotice>?) ?? const [];
    final licenseNotices = notices
        .where(
          (n) => n.kind == 'license_renewal' || n.kind == 'license_extended',
        )
        .toList();
    final deviceQuotaFull = deviceLimit != null && activeDevices >= deviceLimit;

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 680;
        final cards = <Widget>[
          if (policy.canUse(AdminFunctionKeys.overviewSyncAttention))
            Card(
              margin: EdgeInsets.zero,
              child: InkWell(
                onTap: _hasSection('backup_sync')
                    ? () => widget.onOpenSection('backup_sync')
                    : null,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            syncNeedsAttention
                                ? Icons.sync_problem_outlined
                                : Icons.cloud_done_outlined,
                            color: (failedQueue > 0 || conflicts > 0)
                                ? theme.colorScheme.error
                                : theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Sync Attention',
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                          if (_hasSection('backup_sync'))
                            const Icon(Icons.chevron_right, size: 18),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Queue pending: $pendingQueue · Failed: $failedQueue\n'
                        'Replica commands pending: $pendingCommands · Conflicts: $conflicts\n'
                        'Pending Hosting work requests: $pendingApprovals',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (policy.canUse(AdminFunctionKeys.overviewLicenseAttention))
            Card(
              margin: EdgeInsets.zero,
              child: InkWell(
                onTap: _hasSection('license_devices')
                    ? () => widget.onOpenSection('license_devices')
                    : null,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            deviceQuotaFull || licenseNotices.isNotEmpty
                                ? Icons.warning_amber_rounded
                                : Icons.workspace_premium_outlined,
                            color: deviceQuotaFull || licenseNotices.isNotEmpty
                                ? theme.colorScheme.error
                                : theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'License & Device Quota',
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                          if (_hasSection('license_devices'))
                            const Icon(Icons.chevron_right, size: 18),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Plan: $planName\n'
                        'Devices: $activeDevices / ${deviceLimit ?? 'Not synced'}\n'
                        '${licenseNotices.isNotEmpty ? licenseNotices.first.title : 'No urgent license alerts.'}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ];
        if (cards.isEmpty) return const SizedBox.shrink();
        if (!wide) {
          return Column(
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                cards[i],
              ],
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(child: cards[i]),
            ],
          ],
        );
      },
    );
  }

  Widget _metric(ThemeData theme, String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.outline,
        ),
      ),
      const SizedBox(height: 2),
      Text(value, style: theme.textTheme.bodyMedium),
    ],
  );
}
