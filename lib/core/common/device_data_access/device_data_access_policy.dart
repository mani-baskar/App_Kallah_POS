/// Diagnostic query or Platform-Admin-signed repair command specification.
class DeviceQuerySpec {
  const DeviceQuerySpec({
    required this.id,
    required this.version,
    required this.permission,
    required this.purpose,
    required this.table,
    required this.fields,
    required this.maxRows,
    required this.maxBytes,
    this.allowedParameters = const {},
    this.maxLifetime = const Duration(minutes: 5),
    this.isMutation = false,
  });

  final String id;
  final int version;
  final String permission;
  final String purpose;
  final String table;
  final List<String> fields;
  final int maxRows;
  final int maxBytes;
  final Set<String> allowedParameters;
  final Duration maxLifetime;
  final bool isMutation;
}

/// Approved remote diagnostic projections and Platform-Admin-signed per-device
/// SQLite repair commands.
abstract final class DeviceDataAccessPolicy {
  static const query = 'device.queue_summary';
  static const replicaStatusQuery = 'device.replica_status';
  static const auditSummaryQuery = 'device.audit_summary';
  static const sqliteRepairQuery = 'device.sqlite_repair';
  static const dbSnapshotQuery = 'device.upload_db_snapshot';

  static const version = 1;
  static const permission = 'device.diagnostics.queue.read';
  static const purpose = 'sync_diagnostics';
  static const table = 'syn_queue';
  static const fields = ['pending_count'];
  static const countLimit = 1000;
  static const maxBytes = 256;
  static const maxLifetime = Duration(minutes: 5);
  static const repairMaxLifetime = Duration(hours: 24);
  static const timeout = Duration(seconds: 3);
  static const repairTimeout = Duration(seconds: 15);
  static const snapshotTimeout = Duration(seconds: 90);
  static const repairMaxStatements = 25;
  static const repairMaxSqlLength = 4000;
  static const repairMaxArgsPerStatement = 100;
  static const repairMaxSelectRows = 50;

  static const specs = <String, DeviceQuerySpec>{
    query: DeviceQuerySpec(
      id: query,
      version: version,
      permission: permission,
      purpose: purpose,
      table: table,
      fields: fields,
      maxRows: 1,
      maxBytes: maxBytes,
    ),
    replicaStatusQuery: DeviceQuerySpec(
      id: replicaStatusQuery,
      version: 1,
      permission: 'device.diagnostics.sync.read',
      purpose: 'sync_diagnostics',
      table: 'syn_replica_checkpoints',
      fields: [
        'stream_key',
        'epoch',
        'applied_seq',
        'confirmed_ms',
        'pending_commands',
      ],
      maxRows: 32,
      maxBytes: 4096,
    ),
    auditSummaryQuery: DeviceQuerySpec(
      id: auditSummaryQuery,
      version: 1,
      permission: 'device.diagnostics.audit.read',
      purpose: 'audit_diagnostics',
      table: 'sys_audit_events',
      fields: ['entity_type', 'action', 'event_count'],
      maxRows: 50,
      maxBytes: 4096,
      allowedParameters: {'since_ms'},
    ),
    sqliteRepairQuery: DeviceQuerySpec(
      id: sqliteRepairQuery,
      version: 1,
      permission: 'platform.device.sqlite.repair',
      purpose: 'platform_sqlite_repair',
      table: 'syn_replica_checkpoints',
      fields: [
        'index',
        'kind',
        'ok',
        'affected_rows',
        'last_insert_id',
        'row_count',
        'rows',
        'rolled_back',
        'error',
      ],
      maxRows: 100,
      maxBytes: 65536,
      allowedParameters: {
        'statements',
        'trigger_sync',
        'reset_checkpoints',
        'reason',
      },
      maxLifetime: repairMaxLifetime,
      isMutation: true,
    ),
    dbSnapshotQuery: DeviceQuerySpec(
      id: dbSnapshotQuery,
      version: 1,
      permission: 'platform.device.db_snapshot.upload',
      purpose: 'platform_db_snapshot',
      table: 'syn_replica_checkpoints',
      fields: [
        'ok',
        'bucket',
        'folder_prefix',
        'db_r2_key',
        'db_size_bytes',
        'db_sha256',
        'backup_r2_key',
        'backup_size_bytes',
        'backup_sha256',
        'uploaded_ms',
        'error',
      ],
      maxRows: 1,
      maxBytes: 8192,
      allowedParameters: {'include_raw_db', 'include_backup', 'reason'},
      maxLifetime: repairMaxLifetime,
    ),
  };

  static final _forbiddenSqlTokens = RegExp(
    r'\b(?:DROP|ALTER|ATTACH|DETACH|PRAGMA|CREATE|VACUUM|REINDEX|TRIGGER|SQLITE_MASTER|SQLITE_TEMP_MASTER)\b',
    caseSensitive: false,
  );
  static const _allowedSqlPrefixes = {'SELECT', 'INSERT', 'UPDATE', 'DELETE'};

  static String? stripSingleQuotedLiterals(String sql) {
    final out = StringBuffer();
    var inQuote = false;
    for (var i = 0; i < sql.length; i++) {
      final ch = sql[i];
      if (inQuote) {
        if (ch == "'") {
          if (i + 1 < sql.length && sql[i + 1] == "'") {
            i++;
            continue;
          }
          inQuote = false;
          out.write("'");
        }
      } else {
        if (ch == "'") {
          inQuote = true;
          out.write("'");
        } else {
          out.write(ch);
        }
      }
    }
    return inQuote ? null : out.toString();
  }

  /// Returns normalized SQL if safe for targeted local data repair, else null.
  static String? validateRepairSql(Object? raw) {
    if (raw is! String) return null;
    var sql = raw.trim();
    if (sql.endsWith(';')) {
      sql = sql.substring(0, sql.length - 1).trim();
    }
    if (sql.isEmpty || sql.length > repairMaxSqlLength) return null;
    final unquoted = stripSingleQuotedLiterals(sql);
    if (unquoted == null) return null;
    if (unquoted.contains(';') ||
        unquoted.contains('--') ||
        unquoted.contains('/*') ||
        unquoted.contains('*/')) {
      return null;
    }
    final first = unquoted.split(RegExp(r'\s+')).first.toUpperCase();
    if (!_allowedSqlPrefixes.contains(first)) return null;
    if (_forbiddenSqlTokens.hasMatch(unquoted)) return null;
    return sql;
  }

  static DeviceQuerySpec? specFor(Object? queryId) =>
      queryId is String ? specs[queryId] : null;

  static Set<String> queriesForTable(String tableName) => {
    for (final spec in specs.values)
      if (spec.table == tableName) spec.id,
  };
}
