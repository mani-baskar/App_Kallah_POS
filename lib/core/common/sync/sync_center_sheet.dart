import 'dart:async';

import 'package:flutter/material.dart';

import '../controlling/controlling_engine.dart';

/// OneDrive / Google Drive style Sync Activity & Issues sheet.
/// Accessible to all users from the AppBar sync badge or Sync Attention alert.
Future<void> showSyncCenterSheet(
  BuildContext context, {
  required ControllingEngine controller,
  bool triggerSyncOnOpen = true,
}) {
  if (triggerSyncOnOpen) {
    unawaited(controller.retryAllFailedNow());
  } else {
    unawaited(controller.refreshSyncHealth());
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => _SyncCenterSheet(controller: controller),
  );
}

class _SyncCenterSheet extends StatefulWidget {
  const _SyncCenterSheet({required this.controller});
  final ControllingEngine controller;

  @override
  State<_SyncCenterSheet> createState() => _SyncCenterSheetState();
}

class _SyncCenterSheetState extends State<_SyncCenterSheet> {
  bool _busy = false;
  final Set<String> _reporting = <String>{};
  String? _statusBanner;

  String _relativeTime(DateTime? dt) {
    if (dt == null) return 'Not synced yet';
    final diff = DateTime.now().difference(dt.toLocal());
    if (diff.inSeconds < 10) return 'Just now';
    if (diff.inSeconds < 60) return '${diff.inSeconds}s ago';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  String _retryCountdown(int? nextAttemptMs) {
    if (nextAttemptMs == null) return 'Queued';
    final diffSec =
        ((nextAttemptMs - DateTime.now().millisecondsSinceEpoch) / 1000).ceil();
    if (diffSec <= 0) return 'Ready to retry';
    if (diffSec < 60) return 'Auto-retry in ${diffSec}s';
    final mins = (diffSec / 60).ceil();
    return 'Auto-retry in ${mins}m';
  }

  Future<void> _syncNow({String? recordUid}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _statusBanner = null;
    });
    try {
      final ok = await widget.controller.retryAllFailedNow(
        recordUid: recordUid,
      );
      if (mounted) {
        setState(() {
          _statusBanner = ok
              ? 'All changes are synced with hosting.'
              : widget.controller.syncStatusMessage;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _useHosting(SyncQueueItem item) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _statusBanner = null;
    });
    try {
      final msg = await widget.controller.resolveConflictUseHosting(
        item.recordUid,
      );
      if (mounted) setState(() => _statusBanner = msg);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forceSyncMine(SyncQueueItem item) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _statusBanner = null;
    });
    try {
      final msg = await widget.controller.resolveConflictForceSyncMine(
        item.recordUid,
      );
      if (mounted) setState(() => _statusBanner = msg);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reportItem(SyncQueueItem item) async {
    if (_reporting.contains(item.recordUid)) return;
    setState(() => _reporting.add(item.recordUid));
    try {
      final res = await widget.controller.reportRecordSyncIssue(
        domain: item.domain,
        uid: item.aggregateUid,
        label: item.label,
        message:
            item.errorMessage ??
            'Queued item stuck in ${item.state} (seq=${item.localSeq}).',
      );
      if (mounted) {
        setState(() => _statusBanner = res);
      }
    } finally {
      if (mounted) setState(() => _reporting.remove(item.recordUid));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return ValueListenableBuilder<SyncHealthSnapshot>(
      valueListenable: widget.controller.syncHealth,
      builder: (context, snap, _) {
        final (IconData icon, Color tone) = snap.hasAttention
            ? (Icons.sync_problem_rounded, cs.error)
            : snap.isSyncing || _busy
            ? (Icons.sync_rounded, cs.primary)
            : snap.totalUnsynced > 0
            ? (Icons.cloud_upload_outlined, Colors.amber.shade800)
            : snap.isOnline
            ? (Icons.cloud_done_outlined, Colors.green.shade700)
            : (Icons.cloud_off_outlined, cs.outline);

        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.78,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: tone.withValues(alpha: 0.14),
                      child: Icon(icon, color: tone, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            snap.headline,
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Last synced: ${_relativeTime(snap.lastSyncedAt)} · '
                            '${snap.isOnline ? 'Online' : 'Offline'}',
                            style: textTheme.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.icon(
                      key: const ValueKey('sync-center-retry-all'),
                      onPressed: _busy ? null : () => _syncNow(),
                      icon: _busy || snap.isSyncing
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.sync_rounded, size: 18),
                      label: Text(snap.hasAttention ? 'Retry All' : 'Sync Now'),
                    ),
                  ],
                ),
                if (_statusBanner != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(_statusBanner!, style: textTheme.bodySmall),
                  ),
                ],
                if (snap.items.isEmpty &&
                    snap.lastHoldMessage != null &&
                    snap.lastHoldMessage!.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: cs.errorContainer.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      snap.lastHoldMessage!,
                      style: textTheme.bodySmall?.copyWith(
                        color: cs.onErrorContainer,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                const Divider(height: 1),
                const SizedBox(height: 10),
                if (snap.items.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Column(
                      children: [
                        Icon(
                          snap.isAllSynced ? Icons.verified_outlined : Icons.sync_outlined,
                          size: 40,
                          color: snap.isAllSynced ? Colors.green.shade600 : cs.primary,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          snap.isAllSynced
                              ? 'All queued changes have synced.'
                              : snap.headline,
                          textAlign: TextAlign.center,
                          style: textTheme.bodyMedium?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: snap.items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final item = snap.items[index];
                        final held = item.isHeld;
                        final border = held
                            ? cs.error.withValues(alpha: 0.45)
                            : cs.outlineVariant;
                        final reporting = _reporting.contains(item.recordUid);
                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: held
                                ? cs.errorContainer.withValues(alpha: 0.22)
                                : cs.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    held
                                        ? Icons.error_outline_rounded
                                        : Icons.schedule_rounded,
                                    size: 18,
                                    color: held
                                        ? cs.error
                                        : Colors.amber.shade800,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      item.label,
                                      style: textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: (held
                                              ? cs.error
                                              : Colors.amber.shade800)
                                          .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      item.isTerminalIssue
                                          ? item.state
                                          : held
                                          ? _retryCountdown(item.nextAttemptMs)
                                          : 'Pending',
                                      style: textTheme.labelSmall?.copyWith(
                                        color: held
                                            ? cs.error
                                            : Colors.amber.shade900,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${item.friendlyDomain} · Saved safely on device',
                                style: textTheme.bodySmall?.copyWith(
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                              if (item.errorMessage != null &&
                                  item.errorMessage!.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  item.errorMessage!,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: cs.error,
                                  ),
                                ),
                              ],
                              if (held) ...[
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    if (item.canForceSync)
                                      FilledButton.tonalIcon(
                                        key: ValueKey(
                                          'sync-force-${item.recordUid}',
                                        ),
                                        onPressed: _busy
                                            ? null
                                            : () => _forceSyncMine(item),
                                        icon: const Icon(
                                          Icons.cloud_upload_outlined,
                                          size: 16,
                                        ),
                                        label: const Text('Force Sync Mine'),
                                      ),
                                    if (item.canUseHosting)
                                      OutlinedButton.icon(
                                        key: ValueKey(
                                          'sync-hosting-${item.recordUid}',
                                        ),
                                        onPressed: _busy
                                            ? null
                                            : () => _useHosting(item),
                                        icon: const Icon(
                                          Icons.cloud_download_outlined,
                                          size: 16,
                                        ),
                                        label: const Text('Use Hosting'),
                                      ),
                                    if (!item.isTerminalIssue)
                                      OutlinedButton.icon(
                                        onPressed: _busy
                                            ? null
                                            : () => _syncNow(
                                                recordUid: item.recordUid,
                                              ),
                                        icon: const Icon(
                                          Icons.refresh_rounded,
                                          size: 16,
                                        ),
                                        label: const Text('Retry Now'),
                                      ),
                                    TextButton.icon(
                                      onPressed: reporting
                                          ? null
                                          : () => _reportItem(item),
                                      icon: reporting
                                          ? const SizedBox(
                                              width: 14,
                                              height: 14,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : const Icon(
                                              Icons.bug_report_outlined,
                                              size: 16,
                                            ),
                                      label: const Text('Send Error'),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
