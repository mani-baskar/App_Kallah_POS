-- ============================================================================
-- Kallah POS — Reusable Database Cleanup Stored Procedures (DEV / TST / PRD)
-- Install this file in any of the 3 databases:
--   dnatechy_kallah | dnatechy_kallah_tst | dnatechy_kallah_prd
--
-- Procedures installed:
--   1. CALL sp_kallah_clean_branch('K49002', 'B49');   -- Delete ONE branch
--      CALL sp_kallah_clean_branch(NULL, 'B49');       -- Delete ONE branch (if unique)
--   2. CALL sp_kallah_clean_tenant('K49002');          -- Delete ONE full tenant
--   3. CALL sp_kallah_clean_all();                     -- Wipe ENTIRE DB to 0 rows
--
-- ALWAYS PROTECTED (NEVER DELETED by any procedure):
--   - org_platform_admins   (Root Admin account)
--   - org_admin_devices     (Your enrolled Admin phone config)
--   - org_modules           (16-module catalog)
--   - org_features          (Feature catalog)
--   - org_plans             (Mini / Silver / Gold / Diamond plans)
--   - org_plan_entitlements (Plan entitlements)
--
-- WIPED TO 0 ROWS by sp_kallah_clean_all():
--   - All 77 business, master, tenant, branch, user, license, device, sync,
--     approval, signing challenge, browser challenge, session, rate limit,
--     record version, POS secret request & audit log tables!
-- ============================================================================

SET NAMES utf8mb4;

DELIMITER $$

-- ----------------------------------------------------------------------------
-- 1. CLEAN SINGLE BRANCH BY branch_code (optional tenant_code for safety)
-- ----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS `sp_kallah_clean_branch`$$
CREATE PROCEDURE `sp_kallah_clean_branch`(
  IN p_tenant_code VARCHAR(40),
  IN p_branch_code VARCHAR(40)
)
BEGIN
  DECLARE v_match_count INT DEFAULT 0;
  DECLARE v_branch_id BIGINT UNSIGNED DEFAULT NULL;
  DECLARE v_tenant_id BIGINT UNSIGNED DEFAULT NULL;
  DECLARE v_tenant_code VARCHAR(40) DEFAULT NULL;
  DECLARE v_remaining_branches INT DEFAULT 0;

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    SET FOREIGN_KEY_CHECKS = 1;
    ROLLBACK;
    RESIGNAL;
  END;

  IF p_branch_code IS NULL OR TRIM(p_branch_code) = '' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'branch_code is required';
  END IF;

  IF p_tenant_code IS NOT NULL AND TRIM(p_tenant_code) <> '' THEN
    SELECT COUNT(*), MAX(`branch_id`), MAX(`tenant_id`), MAX(`tenant_code`)
      INTO v_match_count, v_branch_id, v_tenant_id, v_tenant_code
    FROM `org_tenants`
    WHERE UPPER(`tenant_code`) = UPPER(TRIM(p_tenant_code))
      AND UPPER(`branch_code`) = UPPER(TRIM(p_branch_code));
  ELSE
    SELECT COUNT(*), MAX(`branch_id`), MAX(`tenant_id`), MAX(`tenant_code`)
      INTO v_match_count, v_branch_id, v_tenant_id, v_tenant_code
    FROM `org_tenants`
    WHERE UPPER(`branch_code`) = UPPER(TRIM(p_branch_code));
  END IF;

  IF v_match_count = 0 OR v_branch_id IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Branch not found for given tenant_code / branch_code';
  END IF;
  IF v_match_count > 1 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Multiple branches match this branch_code; pass tenant_code too';
  END IF;

  START TRANSACTION;
  SET FOREIGN_KEY_CHECKS = 0;

  DELETE FROM `ana_branch_daily_summary` WHERE `branch_id` = v_branch_id;
  DELETE FROM `crd_allocations` WHERE `branch_id` = v_branch_id;
  DELETE FROM `crd_obligations` WHERE `branch_id` = v_branch_id;
  DELETE FROM `crm_group_members` WHERE `branch_id` = v_branch_id;
  DELETE FROM `crm_groups` WHERE `branch_id` = v_branch_id;
  DELETE FROM `crm_interactions` WHERE `branch_id` = v_branch_id;
  DELETE FROM `crm_reward_entries` WHERE `branch_id` = v_branch_id;
  DELETE FROM `fin_budgets` WHERE `branch_id` = v_branch_id;
  DELETE FROM `fin_cash_entries` WHERE `branch_id` = v_branch_id;
  DELETE FROM `fin_cash_sessions` WHERE `branch_id` = v_branch_id;
  DELETE FROM `fin_document_allocations` WHERE `branch_id` = v_branch_id;
  DELETE FROM `fin_expenses` WHERE `branch_id` = v_branch_id;
  DELETE FROM `fin_payments` WHERE `branch_id` = v_branch_id;
  DELETE FROM `fin_standalone_settlements` WHERE `branch_id` = v_branch_id;
  DELETE FROM `hrm_staff_leave_entries` WHERE `branch_id` = v_branch_id;
  DELETE FROM `hrm_staff_pay_lines` WHERE `branch_id` = v_branch_id;
  DELETE FROM `hrm_staff_shifts` WHERE `branch_id` = v_branch_id;
  DELETE FROM `inv_stock_balances` WHERE `branch_id` = v_branch_id;
  DELETE FROM `inv_stock_cost_entries` WHERE `branch_id` = v_branch_id;
  DELETE FROM `inv_stock_movements` WHERE `branch_id` = v_branch_id;
  DELETE FROM `inv_stock_reservations` WHERE `branch_id` = v_branch_id;
  DELETE FROM `mst_branch_products` WHERE `branch_id` = v_branch_id;
  DELETE FROM `mst_customers` WHERE `branch_id` = v_branch_id;
  DELETE FROM `mst_party_contacts` WHERE `branch_id` = v_branch_id;
  DELETE FROM `mst_party_terms` WHERE `branch_id` = v_branch_id;
  DELETE FROM `mst_unit_conversions` WHERE `branch_id` = v_branch_id;
  DELETE FROM `ops_asset_agreements` WHERE `branch_id` = v_branch_id;
  DELETE FROM `ops_asset_events` WHERE `branch_id` = v_branch_id;
  DELETE FROM `ops_asset_maintenance` WHERE `branch_id` = v_branch_id;
  DELETE FROM `ops_assets` WHERE `branch_id` = v_branch_id;
  DELETE FROM `ops_bookings` WHERE `branch_id` = v_branch_id;
  DELETE FROM `ops_branch_resources` WHERE `branch_id` = v_branch_id;
  DELETE FROM `ops_branch_settings` WHERE `branch_id` = v_branch_id;
  DELETE FROM `ops_device_commands` WHERE `branch_id` = v_branch_id;
  DELETE FROM `ops_discounts` WHERE `branch_id` = v_branch_id;
  DELETE FROM `ops_document_items` WHERE `branch_id` = v_branch_id;
  DELETE FROM `ops_document_steps` WHERE `branch_id` = v_branch_id;
  DELETE FROM `ops_documents` WHERE `branch_id` = v_branch_id;
  DELETE FROM `ops_evidence_links` WHERE `branch_id` = v_branch_id;
  DELETE FROM `ops_replica_log` WHERE `branch_id` = v_branch_id;
  DELETE FROM `ops_revision_audit` WHERE `branch_id` = v_branch_id;
  DELETE FROM `ops_schedules` WHERE `branch_id` = v_branch_id;
  DELETE FROM `ops_step_lines` WHERE `branch_id` = v_branch_id;
  DELETE FROM `ops_sync_changes` WHERE `branch_id` = v_branch_id;
  DELETE FROM `ops_sync_operations` WHERE `branch_id` = v_branch_id;
  DELETE FROM `ops_work_items` WHERE `branch_id` = v_branch_id;
  DELETE FROM `org_admin_pos_secret_requests` WHERE `branch_id` = v_branch_id;
  DELETE FROM `org_audit_logs` WHERE `branch_id` = v_branch_id;
  DELETE FROM `org_auth_sessions` WHERE `branch_id` = v_branch_id;
  DELETE FROM `org_branch_feature_overrides` WHERE `branch_id` = v_branch_id;
  DELETE FROM `org_branch_module_overrides` WHERE `branch_id` = v_branch_id;
  DELETE FROM `org_branch_usage` WHERE `branch_id` = v_branch_id;
  DELETE FROM `org_device_sqlite_keys` WHERE `branch_id` = v_branch_id;
  DELETE FROM `org_devices` WHERE `branch_id` = v_branch_id;
  DELETE FROM `org_licenses` WHERE `branch_id` = v_branch_id;
  DELETE FROM `org_staff_attendance` WHERE `branch_id` = v_branch_id;
  DELETE FROM `org_tenant_role_permissions` WHERE `branch_id` = v_branch_id;
  DELETE FROM `org_tenants` WHERE `branch_id` = v_branch_id;
  DELETE FROM `org_user_branches` WHERE `branch_id` = v_branch_id;
  DELETE FROM `rpt_definitions` WHERE `branch_id` = v_branch_id;
  DELETE FROM `sup_catalog_lines` WHERE `branch_id` = v_branch_id;
  DELETE FROM `syn_replica_checkpoints` WHERE `branch_id` = v_branch_id;
  DELETE FROM `syn_replica_identity` WHERE `branch_id` = v_branch_id;

  DELETE FROM `org_admin_record_versions`
  WHERE `resource_key` = CONCAT('branches:', v_branch_id);

  -- If this was the last branch of the tenant, also clean tenant-only rows
  SELECT COUNT(*) INTO v_remaining_branches
  FROM `org_tenants`
  WHERE `tenant_id` = v_tenant_id;

  IF v_remaining_branches = 0 THEN
    DELETE FROM `mst_suppliers` WHERE `tenant_id` = v_tenant_id;
    DELETE FROM `org_staff_profiles` WHERE `tenant_id` = v_tenant_id;
    DELETE FROM `org_users` WHERE `tenant_id` = v_tenant_id;
    DELETE FROM `org_admin_record_versions`
    WHERE `resource_key` = CONCAT('tenants:', v_tenant_id);
  END IF;

  SET FOREIGN_KEY_CHECKS = 1;
  COMMIT;

  SELECT 'BRANCH_CLEANED' AS status,
         v_tenant_code AS tenant_code,
         UPPER(TRIM(p_branch_code)) AS branch_code,
         v_branch_id AS deleted_branch_id,
         v_remaining_branches AS remaining_tenant_branches;
END$$


-- ----------------------------------------------------------------------------
-- 2. CLEAN ENTIRE TENANT BY tenant_code (all branches + users + data)
-- ----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS `sp_kallah_clean_tenant`$$
CREATE PROCEDURE `sp_kallah_clean_tenant`(
  IN p_tenant_code VARCHAR(40)
)
BEGIN
  DECLARE v_tenant_id BIGINT UNSIGNED DEFAULT NULL;
  DECLARE v_branch_count INT DEFAULT 0;

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    SET FOREIGN_KEY_CHECKS = 1;
    ROLLBACK;
    RESIGNAL;
  END;

  IF p_tenant_code IS NULL OR TRIM(p_tenant_code) = '' THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'tenant_code is required';
  END IF;

  SELECT MAX(`tenant_id`), COUNT(*)
    INTO v_tenant_id, v_branch_count
  FROM `org_tenants`
  WHERE UPPER(`tenant_code`) = UPPER(TRIM(p_tenant_code));

  IF v_tenant_id IS NULL OR v_branch_count = 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Tenant not found for given tenant_code';
  END IF;

  START TRANSACTION;
  SET FOREIGN_KEY_CHECKS = 0;

  DELETE FROM `org_admin_record_versions`
  WHERE `resource_key` = CONCAT('tenants:', v_tenant_id)
     OR `resource_key` IN (
       SELECT CONCAT('branches:', `branch_id`) FROM `org_tenants` WHERE `tenant_id` = v_tenant_id
     );

  DELETE FROM `ana_branch_daily_summary` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `crd_allocations` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `crd_obligations` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `crm_group_members` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `crm_groups` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `crm_interactions` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `crm_reward_entries` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `fin_budgets` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `fin_cash_entries` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `fin_cash_sessions` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `fin_document_allocations` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `fin_expenses` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `fin_payments` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `fin_standalone_settlements` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `hrm_staff_leave_entries` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `hrm_staff_pay_lines` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `hrm_staff_shifts` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `inv_stock_balances` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `inv_stock_cost_entries` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `inv_stock_movements` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `inv_stock_reservations` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `mst_branch_products` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `mst_customers` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `mst_party_contacts` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `mst_party_terms` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `mst_suppliers` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `mst_unit_conversions` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `ops_asset_agreements` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `ops_asset_events` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `ops_asset_maintenance` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `ops_assets` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `ops_bookings` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `ops_branch_resources` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `ops_branch_settings` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `ops_device_commands` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `ops_discounts` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `ops_document_items` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `ops_document_steps` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `ops_documents` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `ops_evidence_links` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `ops_replica_log` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `ops_revision_audit` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `ops_schedules` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `ops_step_lines` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `ops_sync_changes` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `ops_sync_operations` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `ops_work_items` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `org_admin_pos_secret_requests` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `org_audit_logs` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `org_auth_sessions` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `org_branch_feature_overrides` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `org_branch_module_overrides` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `org_branch_usage` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `org_device_sqlite_keys` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `org_devices` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `org_licenses` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `org_staff_attendance` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `org_staff_profiles` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `org_tenant_role_permissions` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `org_tenants` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `org_user_branches` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `org_users` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `rpt_definitions` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `sup_catalog_lines` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `syn_replica_checkpoints` WHERE `tenant_id` = v_tenant_id;
  DELETE FROM `syn_replica_identity` WHERE `tenant_id` = v_tenant_id;

  SET FOREIGN_KEY_CHECKS = 1;
  COMMIT;

  SELECT 'TENANT_CLEANED' AS status,
         UPPER(TRIM(p_tenant_code)) AS tenant_code,
         v_tenant_id AS deleted_tenant_id,
         v_branch_count AS deleted_branches;
END$$


-- ----------------------------------------------------------------------------
-- 3. CLEAN ENTIRE DATABASE TO 0 ROWS (PRESERVING ONLY ENROLLED ADMIN PHONE + CATALOGS)
-- ----------------------------------------------------------------------------
DROP PROCEDURE IF EXISTS `sp_kallah_clean_all`$$
CREATE PROCEDURE `sp_kallah_clean_all`()
BEGIN
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    SET FOREIGN_KEY_CHECKS = 1;
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
  SET FOREIGN_KEY_CHECKS = 0;

  DELETE FROM `ana_branch_daily_summary`;
  DELETE FROM `crd_allocations`;
  DELETE FROM `crd_obligations`;
  DELETE FROM `crm_group_members`;
  DELETE FROM `crm_groups`;
  DELETE FROM `crm_interactions`;
  DELETE FROM `crm_reward_entries`;
  DELETE FROM `fin_budgets`;
  DELETE FROM `fin_cash_entries`;
  DELETE FROM `fin_cash_sessions`;
  DELETE FROM `fin_document_allocations`;
  DELETE FROM `fin_expenses`;
  DELETE FROM `fin_payments`;
  DELETE FROM `fin_standalone_settlements`;
  DELETE FROM `hrm_staff_leave_entries`;
  DELETE FROM `hrm_staff_pay_lines`;
  DELETE FROM `hrm_staff_shifts`;
  DELETE FROM `inv_stock_balances`;
  DELETE FROM `inv_stock_cost_entries`;
  DELETE FROM `inv_stock_movements`;
  DELETE FROM `inv_stock_reservations`;
  DELETE FROM `mst_branch_products`;
  DELETE FROM `mst_categories`;
  DELETE FROM `mst_customers`;
  DELETE FROM `mst_images`;
  DELETE FROM `mst_party_contacts`;
  DELETE FROM `mst_party_terms`;
  DELETE FROM `mst_products`;
  DELETE FROM `mst_suppliers`;
  DELETE FROM `mst_unit_conversions`;
  DELETE FROM `mst_units`;
  DELETE FROM `ops_asset_agreements`;
  DELETE FROM `ops_asset_events`;
  DELETE FROM `ops_asset_maintenance`;
  DELETE FROM `ops_assets`;
  DELETE FROM `ops_bookings`;
  DELETE FROM `ops_branch_resources`;
  DELETE FROM `ops_branch_settings`;
  DELETE FROM `ops_device_commands`;
  DELETE FROM `ops_discounts`;
  DELETE FROM `ops_document_items`;
  DELETE FROM `ops_document_steps`;
  DELETE FROM `ops_documents`;
  DELETE FROM `ops_evidence_links`;
  DELETE FROM `ops_replica_log`;
  DELETE FROM `ops_revision_audit`;
  DELETE FROM `ops_schedules`;
  DELETE FROM `ops_step_lines`;
  DELETE FROM `ops_sync_changes`;
  DELETE FROM `ops_sync_operations`;
  DELETE FROM `ops_work_items`;
  DELETE FROM `org_admin_approvals`;
  DELETE FROM `org_admin_audit_logs`;
  DELETE FROM `org_admin_browser_challenges`;
  DELETE FROM `org_admin_pos_secret_requests`;
  DELETE FROM `org_admin_rate_limits`;
  DELETE FROM `org_admin_record_versions`;
  DELETE FROM `org_admin_sessions`;
  DELETE FROM `org_admin_signing_challenges`;
  DELETE FROM `org_audit_logs`;
  DELETE FROM `org_auth_sessions`;
  DELETE FROM `org_branch_feature_overrides`;
  DELETE FROM `org_branch_module_overrides`;
  DELETE FROM `org_branch_usage`;
  DELETE FROM `org_device_sqlite_keys`;
  DELETE FROM `org_devices`;
  DELETE FROM `org_licenses`;
  DELETE FROM `org_staff_attendance`;
  DELETE FROM `org_staff_profiles`;
  DELETE FROM `org_tenant_role_permissions`;
  DELETE FROM `org_tenants`;
  DELETE FROM `org_user_branches`;
  DELETE FROM `org_users`;
  DELETE FROM `rpt_definitions`;
  DELETE FROM `sup_catalog_lines`;
  DELETE FROM `syn_replica_checkpoints`;
  DELETE FROM `syn_replica_identity`;

  COMMIT;

  -- Reset AUTO_INCREMENT counters cleanly (DDL runs outside transaction)
  ALTER TABLE `fin_cash_entries` AUTO_INCREMENT = 1;
  ALTER TABLE `fin_cash_sessions` AUTO_INCREMENT = 1;
  ALTER TABLE `fin_document_allocations` AUTO_INCREMENT = 1;
  ALTER TABLE `fin_expenses` AUTO_INCREMENT = 1;
  ALTER TABLE `fin_payments` AUTO_INCREMENT = 1;
  ALTER TABLE `inv_stock_movements` AUTO_INCREMENT = 1;
  ALTER TABLE `mst_categories` AUTO_INCREMENT = 1;
  ALTER TABLE `mst_customers` AUTO_INCREMENT = 1;
  ALTER TABLE `mst_images` AUTO_INCREMENT = 1;
  ALTER TABLE `mst_products` AUTO_INCREMENT = 1;
  ALTER TABLE `mst_suppliers` AUTO_INCREMENT = 1;
  ALTER TABLE `mst_units` AUTO_INCREMENT = 1;
  ALTER TABLE `ops_asset_maintenance` AUTO_INCREMENT = 1;
  ALTER TABLE `ops_assets` AUTO_INCREMENT = 1;
  ALTER TABLE `ops_discounts` AUTO_INCREMENT = 1;
  ALTER TABLE `ops_document_items` AUTO_INCREMENT = 1;
  ALTER TABLE `ops_documents` AUTO_INCREMENT = 1;
  ALTER TABLE `ops_sync_operations` AUTO_INCREMENT = 1;
  ALTER TABLE `org_audit_logs` AUTO_INCREMENT = 1;
  ALTER TABLE `org_devices` AUTO_INCREMENT = 1;
  ALTER TABLE `org_licenses` AUTO_INCREMENT = 1;
  ALTER TABLE `org_staff_attendance` AUTO_INCREMENT = 1;
  ALTER TABLE `org_tenants` AUTO_INCREMENT = 1;
  ALTER TABLE `org_user_branches` AUTO_INCREMENT = 1;
  ALTER TABLE `org_users` AUTO_INCREMENT = 1;

  SET FOREIGN_KEY_CHECKS = 1;

  SELECT 'DATABASE_CLEANED' AS status,
         DATABASE() AS db_name,
         (SELECT COUNT(*) FROM `org_platform_admins`) AS preserved_admins,
         (SELECT COUNT(*) FROM `org_admin_devices`) AS preserved_admin_devices,
         (SELECT COUNT(*) FROM `org_modules`) AS preserved_modules,
         (SELECT COUNT(*) FROM `org_features`) AS preserved_features,
         (SELECT COUNT(*) FROM `org_plans`) AS preserved_plans,
         (SELECT COUNT(*) FROM `org_tenants`) AS remaining_tenants,
         (SELECT COUNT(*) FROM `org_admin_approvals`) AS remaining_approvals,
         (SELECT COUNT(*) FROM `org_admin_audit_logs`) AS remaining_admin_logs;
END$$

DELIMITER ;

-- ============================================================================
-- QUICK USAGE EXAMPLES (run manually whenever needed):
--   CALL sp_kallah_clean_branch('K49002', 'B49');  -- Clean 1 branch
--   CALL sp_kallah_clean_tenant('K49002');         -- Clean 1 tenant
--   CALL sp_kallah_clean_all();                    -- Full reset (keeps Admin phone + catalogs)
-- ============================================================================
