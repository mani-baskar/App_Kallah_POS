part of '../business_transaction_engine.dart';

/// Implemented by a negotiated domain adapter. It owns installation proof,
/// canonical hashes, field/parent validation, and domain-specific SQL. No
/// adapter is registered for the published probe-only v1 API.
abstract interface class BusinessReplica {
  String get installation;
  String get epoch;
  int get filterVersion;
  Set<String> get domains;
  Set<String> domainsForPage(String page);
  Future<CommandReceipt> push(
    ActivationSession session,
    Map<String, Object?> command,
  );
  Future<ChangePage> pull(ActivationSession session, String stream, int after);
  Future<void> apply(Transaction txn, int branch, ReplicaChange change);
  Future<void> acknowledge(
    ActivationSession session,
    String stream,
    int sequence,
  );
}

class ReplicaHold implements Exception {
  const ReplicaHold(this.reason);
  final String reason;

  @override
  String toString() => switch (reason) {
    'aggregate_reconciliation_required' => 'This record has unresolved sync changes. Reconcile them before editing again.',
    'aggregate_revision_changed_retry' =>
      'This record changed while saving. Please try again.',
    'canonical_graph_server_upgrade_required' =>
      'Saved on this device. The server needs a compatible sync update.',
    'graph_blocked_by_local_work' =>
      'This record has pending local changes that need to sync first.',
    _ => 'ReplicaHold($reason)',
  };
}

typedef AggregateApplier = Future<void> Function(
  Transaction txn,
  int branch,
  ReplicaChange change,
);

/// The signed snapshot format and trust key are negotiated separately.
abstract interface class SnapshotRecovery {
  Future<VerifiedSnapshot> loadSnapshot(
    ActivationSession session,
    String stream,
  );
}

class VerifiedSnapshot {
  const VerifiedSnapshot({
    required this.uid,
    required this.installation,
    required this.tenant,
    required this.branch,
    required this.epoch,
    required this.stream,
    required this.filterVersion,
    required this.sequence,
    required this.domains,
    required this.apply,
    this.changes,
  });
  final String uid, installation, tenant, branch, epoch, stream;
  final int filterVersion, sequence;
  final Set<String> domains;
  final Future<void> Function(Transaction txn, int branch) apply;
  final List<ReplicaChange>? changes;
}

/// Domain-owned local writer. Its canonical command includes parent UIDs,
/// ordered child edits and tombstones, actor, function, policy, and base
/// revision. The same operation UID and SHA-256 must survive every retry.
abstract interface class LocalBusinessCommand {
  String get operation;
  String get domain;
  String get aggregate;
  String get installation;
  String get actor;
  String get policyRevision;
  String get function;
  String get canonicalBody;
  String get sha256;
  int get baseRevision;
  Future<void> requirePermission(Transaction txn, int branch);
  Future<void> writeAggregateAndAudit(Transaction txn, int branch);
}

typedef CommandReceipt = ({String operation, String hash, String status});
typedef BatchCommandReceipt = ({
  String operation,
  String hash,
  String status,
  String? errorCode,
  String? errorMessage,
  int? httpStatus,
  int? serverRevision,
});
typedef ReplicaChange = ({
  int sequence,
  String domain,
  String branchUid,
  String tenantUid,
  String aggregateUid,
  int baseRevision,
  int revision,
  Map<String, Object?> aggregate,
});
typedef ChangePage = ({
  String epoch,
  String stream,
  int after,
  List<ReplicaChange> changes,
  bool more,
});
