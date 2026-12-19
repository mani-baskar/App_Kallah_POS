/// OneDrive / Google Drive style sync health snapshot and per-record queue item
/// models exposed by [ControllingEngine] for live status badges, notifications,
/// and the Sync Center sheet.
library;

class SyncQueueItem {
  const SyncQueueItem({
    required this.recordUid,
    required this.domain,
    required this.aggregateUid,
    required this.label,
    required this.state,
    required this.localSeq,
    required this.modifiedAtMs,
    this.attempts = 0,
    this.errorCode,
    this.errorMessage,
    this.nextAttemptMs,
  });

  final String recordUid;
  final String domain;
  final String aggregateUid;
  final String label;
  final String state; // PENDING, CONFLICT, REJECTED
  final int localSeq;
  final int modifiedAtMs;
  final int attempts;
  final String? errorCode;
  final String? errorMessage;
  final int? nextAttemptMs;

  static const editableConflictDomains = <String>{
    'branch_settings',
    'customer',
    'supplier',
    'inv_unit',
    'inv_category',
    'inv_product',
    'inv_branch_item',
    'regional_name_product',
    'regional_name_category',
    'regional_name_customer',
    'regional_name_supplier',
  };

  /// Domains where a user can safely choose "Use Hosting" to discard a
  /// conflicted local edit and pull Hosting's authoritative record.
  static const Set<String> useHostingConflictDomains = {
    ...editableConflictDomains,
    'sales_document',
  };

  bool get isTerminalIssue => state == 'CONFLICT' || state == 'REJECTED';
  bool get canForceSync =>
      isTerminalIssue && editableConflictDomains.contains(domain);
  bool get canUseHosting =>
      isTerminalIssue && useHostingConflictDomains.contains(domain);
  bool get isHeld =>
      isTerminalIssue ||
      (errorMessage != null && errorMessage!.trim().isNotEmpty);

  bool get isBackedOff =>
      nextAttemptMs != null &&
      nextAttemptMs! > DateTime.now().millisecondsSinceEpoch;

  String get friendlyDomain => switch (domain) {
    'sales_document' => 'Sales Bill',
    'cash_register' => 'Cash Register',
    'credit_obligation' => 'Credit & Due',
    'customer' => 'Customer',
    'supplier' => 'Supplier',
    'inv_product' => 'Product',
    'inv_category' => 'Category',
    'inv_unit' => 'Unit',
    'inv_branch_item' => 'Branch Price',
    'inv_stock_movement' => 'Stock Move',
    'branch_settings' => 'Branch Setting',
    'regional_name_product' => 'Product Regional Name',
    'regional_name_category' => 'Category Regional Name',
    'regional_name_customer' => 'Customer Regional Name',
    'regional_name_supplier' => 'Supplier Regional Name',
    'expense_entry' => 'Expense',
    'purchase_document' => 'Purchase',
    'return_document' => 'Return',
    'order_document' => 'Order',
    'staff_hr' => 'Staff / HR',
    _ => domain.replaceAll('_', ' '),
  };
}

class SyncHealthSnapshot {
  const SyncHealthSnapshot({
    this.isSyncing = false,
    this.isOnline = true,
    this.pendingCount = 0,
    this.heldCount = 0,
    this.legacyPendingCount = 0,
    this.lastSyncedAt,
    this.lastHoldMessage,
    this.items = const [],
  });

  final bool isSyncing;
  final bool isOnline;
  final int pendingCount;
  final int heldCount;
  final int legacyPendingCount;
  final DateTime? lastSyncedAt;
  final String? lastHoldMessage;
  final List<SyncQueueItem> items;

  int get totalUnsynced => pendingCount + legacyPendingCount;
  bool get hasAttention => heldCount > 0;
  bool get isAllSynced =>
      isOnline && !isSyncing && lastSyncedAt != null &&
      totalUnsynced == 0 && heldCount == 0 && items.isEmpty &&
      (lastHoldMessage?.isNotEmpty != true);

  String get headline {
    if (isSyncing && totalUnsynced > 0) {
      return 'Syncing $totalUnsynced item${totalUnsynced == 1 ? '' : 's'}…';
    }
    if (isSyncing) return 'Checking for updates…';
    if (heldCount > 0) {
      return '$heldCount item${heldCount == 1 ? '' : 's'} need attention';
    }
    if (totalUnsynced > 0) {
      return isOnline
          ? '$totalUnsynced item${totalUnsynced == 1 ? '' : 's'} waiting to sync'
          : 'Offline · $totalUnsynced saved locally';
    }
    if (!isOnline) return 'Offline · All changes saved locally';
    if (!isAllSynced) return 'Waiting for sync confirmation';
    return 'All synced';
  }

  SyncHealthSnapshot copyWith({
    bool? isSyncing,
    bool? isOnline,
    int? pendingCount,
    int? heldCount,
    int? legacyPendingCount,
    DateTime? lastSyncedAt,
    String? lastHoldMessage,
    bool clearHoldMessage = false,
    List<SyncQueueItem>? items,
  }) => SyncHealthSnapshot(
    isSyncing: isSyncing ?? this.isSyncing,
    isOnline: isOnline ?? this.isOnline,
    pendingCount: pendingCount ?? this.pendingCount,
    heldCount: heldCount ?? this.heldCount,
    legacyPendingCount: legacyPendingCount ?? this.legacyPendingCount,
    lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    lastHoldMessage: clearHoldMessage
        ? null
        : (lastHoldMessage ?? this.lastHoldMessage),
    items: items ?? this.items,
  );
}
