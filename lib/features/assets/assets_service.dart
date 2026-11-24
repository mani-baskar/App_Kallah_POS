import '../../core/common/controlling/controlling_engine.dart';
import '../../core/common/module_foundation/module_foundation.dart';
import '../../core/database/app_database.dart';

/// All 40 canonical `assets.*` function keys.
abstract final class AssetsFunctionKeys {
  static const overviewOpen = 'assets.overview.open';
  static const registerList = 'assets.asset_register.list_assets';
  static const registerCreate = 'assets.asset_register.register_asset';
  static const maintenanceList = 'assets.maintenance.open';
  static const maintenanceCreate = 'assets.maintenance.create_work_order';
  static const assignmentList = 'assets.asset_assignment.open';
  static const warrantyList = 'assets.warranty_amc.open';
  static const warrantyCreate = 'assets.warranty_amc.amc_contract';
  static const lifecycleList = 'assets.asset_lifecycle.open';
  static const reportsAlerts = 'assets.reports_alerts.open';
}

class AssetsSnapshot {
  const AssetsSnapshot({
    required this.policy,
    required this.assets,
    required this.jobs,
    required this.agreements,
  });

  final ModulePolicySnapshot policy;
  final List<Map<String, Object?>> assets;
  final List<Map<String, Object?>> jobs;
  final List<Map<String, Object?>> agreements;
}

class AssetsService {
  AssetsService(this.database, {this.controller})
    : foundation = ModuleFoundation(
        database,
        moduleCode: 'assets',
        controller: controller,
      );

  final AppDatabase database;
  final ControllingEngine? controller;
  final ModuleFoundation foundation;

  Future<AssetsSnapshot> load() async {
    final policy = await foundation.loadPolicy();
    final db = await database.open();
    final assets = await db.query(
      'biz_resources',
      where: "branch_id=? AND resource_type IN ('ASSET','EQUIPMENT') AND deleted_at_ms IS NULL",
      whereArgs: [policy.branchId],
      orderBy: 'resource_name ASC',
    );
    final jobs = await db.query(
      'ops_asset_jobs',
      where: 'branch_id=? AND deleted_at_ms IS NULL',
      whereArgs: [policy.branchId],
      orderBy: 'planned_ms ASC',
      limit: 100,
    );
    final agreements = await db.query(
      'ops_asset_agreements',
      where: 'branch_id=? AND deleted_at_ms IS NULL',
      whereArgs: [policy.branchId],
      orderBy: 'end_ms ASC',
      limit: 100,
    );
    return AssetsSnapshot(
      policy: policy,
      assets: assets,
      jobs: jobs,
      agreements: agreements,
    );
  }

  Future<void> saveAsset({
    required String name,
    String resourceType = 'ASSET',
    String? details,
  }) async {
    final clean = name.trim();
    if (clean.isEmpty) throw const FormatException('Asset name is required.');
    final db = await database.open();
    final policy = await foundation.loadPolicy();
    final uid = await foundation.newUid(db, 'ast');
    final code = await foundation.nextCode(
      db,
      table: 'biz_resources',
      column: 'resource_code',
      prefix: 'AST',
      branchId: policy.branchId,
    );
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: AssetsFunctionKeys.registerCreate,
      domain: 'asset_ops',
      aggregateUid: uid,
      auditAction: 'CREATE_ASSET',
      commandBody: {
        'action': 'upsert',
        'fields': {
          'table': 'biz_resources',
          'uid_col': 'resource_uid',
          'uid_val': uid,
          'row': {
            'resource_uid': uid,
            'resource_type': resourceType.toUpperCase(),
            'resource_code': code,
            'resource_name': clean,
            'status': 'ACTIVE',
            'details_json': (details ?? '').trim(),
            'modified_at_ms': nowMs,
          },
        },
      },
      writeLocal: (txn, p) async {
        await txn.insert('biz_resources', {
          'resource_uid': uid,
          'branch_id': p.branchId,
          'resource_type': resourceType.toUpperCase(),
          'resource_code': code,
          'resource_name': clean,
          'status': 'ACTIVE',
          'details_json': (details ?? '').trim(),
          'modified_at_ms': nowMs,
        });
      },
    );
  }

  Future<void> scheduleMaintenance({
    required String assetUid,
    required String title,
    int costPaise = 0,
  }) async {
    if (title.trim().isEmpty) {
      throw const FormatException('Maintenance description required.');
    }
    final db = await database.open();
    final uid = await foundation.newUid(db, 'ajob');
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    await foundation.commitEnvelope<void>(
      canonicalKey: AssetsFunctionKeys.maintenanceCreate,
      domain: 'asset_ops',
      aggregateUid: uid,
      auditAction: 'SCHEDULE_ASSET_MAINTENANCE',
      commandBody: {
        'action': 'upsert',
        'fields': {
          'table': 'ops_asset_jobs',
          'uid_col': 'record_uid',
          'uid_val': uid,
          'row': {
            'record_uid': uid,
            'resource_uid': assetUid,
            'job_kind': 'MAINTENANCE',
            'note': title.trim(),
            'planned_ms': nowMs + 7 * 86400000,
            'state': 'OPEN',
            'modified_at_ms': nowMs,
          },
        },
      },
      writeLocal: (txn, p) async {
        await txn.insert('ops_asset_jobs', {
          'branch_id': p.branchId,
          'record_uid': uid,
          'resource_uid': assetUid,
          'job_kind': 'MAINTENANCE',
          'note': title.trim(),
          'planned_ms': nowMs + 7 * 86400000,
          'state': 'OPEN',
          'record_version': 1,
          'modified_at_ms': nowMs,
        });
      },
    );
  }
}
