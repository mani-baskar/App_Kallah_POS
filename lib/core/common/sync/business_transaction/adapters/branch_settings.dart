part of '../business_transaction_engine.dart';

/// Validated `branch_settings` domain adapter (`app_settings` `BRANCH` scope).
abstract final class BranchSettingsDomainAdapter {
  static const allowedKeys = <String>{
    'admin.business.tax_defaults',
    'admin.business.financial_period',
    'admin.business.invoice_numbering',
    'admin.business.receipt_template',
    'admin.business.locale_defaults',
    'admin.security.session_policy',
    'inventory.stock_policy',
    'inventory.print_categories',
    'inventory.product_print_rules',
    'ext.feature_config',
  };

  static Future<void> applyChange(
    Transaction txn,
    int branch,
    ReplicaChange change,
  ) async {
    await applyAggregate(
      txn,
      branchUid: change.branchUid,
      deviceUid: '0',
      aggregate: change.aggregate,
    );
    final code = change.aggregate['setting_code']?.toString().trim() ?? '';
    if (code.isNotEmpty) {
      final canonicalUid = 'bset:${change.branchUid}:$code';
      if (canonicalUid != change.aggregateUid) {
        final now = DateTime.now().toUtc().millisecondsSinceEpoch;
        await txn.rawInsert(
          'INSERT INTO syn_replica_identity '
          '(branch_id,record_uid,entity_kind,entity_uid,server_revision,modified_at_ms) '
          "VALUES (?,lower(hex(randomblob(16))),'branch_settings',?,?,?) "
          'ON CONFLICT(branch_id,entity_kind,entity_uid) '
          'DO UPDATE SET server_revision=max(server_revision,excluded.server_revision), '
          'modified_at_ms=excluded.modified_at_ms',
          [branch, canonicalUid, change.revision, now],
        );
      }
    }
  }

  static Future<void> applyAggregate(
    Transaction txn, {
    required String branchUid,
    required String deviceUid,
    required Map<String, Object?> aggregate,
  }) async {
    final code = aggregate['setting_code']?.toString().trim() ?? '';
    final value = aggregate['value'];
    if (!allowedKeys.contains(code) || value is! Map) {
      throw const FormatException('Invalid branch_settings aggregate');
    }
    final markerUid =
        (await txn.rawQuery('SELECT lower(hex(randomblob(16))) AS uid'))
                .single['uid']
            as String;
    await txn.insert('syn_queue', {
      'event_uid': markerUid,
      'direction': 'PULL',
      'table_name': 'app_settings',
      'record_uid': branchUid,
      'changes_json': '{}',
      'device_uid': deviceUid,
      'branch_uid': branchUid,
      'created_at': DateTime.now().toUtc().millisecondsSinceEpoch,
      'status': 'APPLYING',
    });
    final existing = await txn.query(
      'app_settings',
      columns: ['setting_id'],
      where: 'scope_type=? AND scope_uid=? AND setting_key=?',
      whereArgs: ['BRANCH', branchUid, code],
      limit: 1,
    );
    final payload = <String, Object?>{
      'value_json': jsonEncode(value),
      'sync_status': 'SYNCED',
      'deleted_at_ms': aggregate['deleted'] == true
          ? DateTime.now().toUtc().millisecondsSinceEpoch
          : null,
    };
    if (existing.isEmpty) {
      await txn.insert('app_settings', {
        ...payload,
        'setting_uid': 'system:branch:$branchUid:$code',
        'scope_type': 'BRANCH',
        'scope_uid': branchUid,
        'setting_key': code,
      });
    } else {
      await txn.update(
        'app_settings',
        payload,
        where: 'setting_id=?',
        whereArgs: [existing.single['setting_id']],
      );
    }
    await txn.delete('syn_queue', where: 'event_uid=?', whereArgs: [markerUid]);
  }
}
