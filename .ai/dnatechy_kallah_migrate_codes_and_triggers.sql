-- ============================================================================
-- Kallah POS — Existing Database Migration: Short Random Codes + Auto Triggers
-- Target DB  : dnatechy_kallah (existing database with live/dev records)
-- Safe       : Collision-checked, idempotent (skips rows already in new format)
--              Zero FK impact (all FKs use numeric IDs / record_uid, not *_code)
--
-- What this script does:
--   SECTION 1 : Adds DEFAULT '' to the 11 code columns so INSERTs can omit them
--   SECTION 2 : Updates existing records to the new short random code format:
--                 org_tenants.tenant_code       -> K   + 5 chars (shared per tenant_id)
--                 org_tenants.branch_code       -> B   + 2 chars (unique per tenant)
--                 mst_categories.category_code  -> CAT + 4 chars (global unique)
--                 mst_units.unit_code           -> U   + 2 chars (global unique)
--                 mst_products.product_code     -> PRD + 6 chars (global unique)
--                 mst_customers.customer_code   -> CUS + 5 chars (unique per branch)
--                 mst_suppliers.supplier_code   -> SUP + 4 chars (unique per tenant)
--                 fin_expenses.expense_code     -> EXP + 5 chars (unique per branch)
--                 fin_cash_sessions.drawer_code -> DRW + 3 chars (per branch)
--                 ops_assets.asset_code         -> AST + 4 chars (unique per branch)
--                 ops_branch_resources.resource_code -> RES + 3 chars (unique per branch)
--                 crm_groups.group_code         -> GRP + 3 chars (unique per branch)
--   SECTION 3 : Installs all 11 BEFORE INSERT auto-code triggers
-- ============================================================================

SET NAMES utf8mb4;
SET SQL_MODE = 'NO_AUTO_VALUE_ON_ZERO';

-- ============================================================================
-- SECTION 1: ALLOW OMITTING CODE COLUMNS ON INSERT (DEFAULT '')
-- ============================================================================

ALTER TABLE `org_tenants`
  MODIFY COLUMN `tenant_code` varchar(40) NOT NULL DEFAULT '',
  MODIFY COLUMN `branch_code` varchar(40) NOT NULL DEFAULT '';

ALTER TABLE `mst_categories`
  MODIFY COLUMN `category_code` varchar(40) NOT NULL DEFAULT '';

ALTER TABLE `mst_units`
  MODIFY COLUMN `unit_code` varchar(20) NOT NULL DEFAULT '';

ALTER TABLE `mst_products`
  MODIFY COLUMN `product_code` varchar(50) NOT NULL DEFAULT '';

ALTER TABLE `mst_customers`
  MODIFY COLUMN `customer_code` varchar(50) NOT NULL DEFAULT '';

ALTER TABLE `mst_suppliers`
  MODIFY COLUMN `supplier_code` varchar(50) NOT NULL DEFAULT '';

ALTER TABLE `fin_expenses`
  MODIFY COLUMN `expense_code` varchar(50) NOT NULL DEFAULT '';

ALTER TABLE `ops_assets`
  MODIFY COLUMN `asset_code` varchar(50) NOT NULL DEFAULT '';

ALTER TABLE `ops_branch_resources`
  MODIFY COLUMN `resource_code` varchar(64) NOT NULL DEFAULT '';

ALTER TABLE `crm_groups`
  MODIFY COLUMN `group_code` varchar(64) NOT NULL DEFAULT '';


-- ============================================================================
-- SECTION 2: UPDATE EXISTING RECORDS TO NEW SHORT RANDOM CODES (COLLISION-SAFE)
-- ============================================================================

DELIMITER $$

DROP PROCEDURE IF EXISTS `sp_kallah_migrate_short_codes`$$
CREATE PROCEDURE `sp_kallah_migrate_short_codes`()
BEGIN
  DECLARE v_done INT DEFAULT 0;
  DECLARE v_id BIGINT;
  DECLARE v_scope BIGINT;
  DECLARE v_uid VARCHAR(128);
  DECLARE v_code VARCHAR(64);

  -- 1a. org_tenants.tenant_code (K + 5 chars, same tenant_code for all branches of a tenant_id)
  BEGIN
    DECLARE cur_tenants CURSOR FOR
      SELECT DISTINCT `tenant_id` FROM `org_tenants`
      WHERE `tenant_code` IS NULL OR `tenant_code` NOT REGEXP '^K[0-9A-F]{5}$';
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    SET v_done = 0;
    OPEN cur_tenants;
    loop_tenants: LOOP
      FETCH cur_tenants INTO v_scope;
      IF v_done = 1 THEN LEAVE loop_tenants; END IF;

      -- Reuse if another branch of this tenant already has a K+5 code
      -- (MAX() always returns 1 row so it never triggers the NOT FOUND handler)
      SELECT MAX(`tenant_code`) INTO v_code
      FROM `org_tenants`
      WHERE `tenant_id` = v_scope AND `tenant_code` REGEXP '^K[0-9A-F]{5}$';

      IF v_code IS NULL THEN
        REPEAT
          SET v_code = CONCAT('K', UPPER(SUBSTRING(REPLACE(UUID(), '-', ''), 1, 5)));
        UNTIL NOT EXISTS (SELECT 1 FROM `org_tenants` WHERE `tenant_code` = v_code) END REPEAT;
      END IF;

      UPDATE `org_tenants` SET `tenant_code` = v_code WHERE `tenant_id` = v_scope;
    END LOOP;
    CLOSE cur_tenants;
  END;

  -- 1b. org_tenants.branch_code (B + 2 chars, unique per tenant_id)
  BEGIN
    DECLARE cur_branches CURSOR FOR
      SELECT `branch_id`, `tenant_id` FROM `org_tenants`
      WHERE `branch_code` IS NULL OR `branch_code` NOT REGEXP '^B[0-9A-F]{2}$';
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    SET v_done = 0;
    OPEN cur_branches;
    loop_branches: LOOP
      FETCH cur_branches INTO v_id, v_scope;
      IF v_done = 1 THEN LEAVE loop_branches; END IF;

      REPEAT
        SET v_code = CONCAT('B', UPPER(SUBSTRING(REPLACE(UUID(), '-', ''), 1, 2)));
      UNTIL NOT EXISTS (
        SELECT 1 FROM `org_tenants` WHERE `tenant_id` = v_scope AND `branch_code` = v_code
      ) END REPEAT;

      UPDATE `org_tenants` SET `branch_code` = v_code WHERE `branch_id` = v_id;
    END LOOP;
    CLOSE cur_branches;
  END;

  -- 2. mst_categories.category_code (CAT + 4 chars, global unique)
  BEGIN
    DECLARE cur_cats CURSOR FOR
      SELECT `category_id` FROM `mst_categories`
      WHERE `category_code` IS NULL OR `category_code` NOT REGEXP '^CAT[0-9A-F]{4}$';
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    SET v_done = 0;
    OPEN cur_cats;
    loop_cats: LOOP
      FETCH cur_cats INTO v_id;
      IF v_done = 1 THEN LEAVE loop_cats; END IF;

      REPEAT
        SET v_code = CONCAT('CAT', UPPER(SUBSTRING(REPLACE(UUID(), '-', ''), 1, 4)));
      UNTIL NOT EXISTS (SELECT 1 FROM `mst_categories` WHERE `category_code` = v_code) END REPEAT;

      UPDATE `mst_categories` SET `category_code` = v_code WHERE `category_id` = v_id;
    END LOOP;
    CLOSE cur_cats;
  END;

  -- 3. mst_units.unit_code (U + 2 chars, global unique)
  BEGIN
    DECLARE cur_units CURSOR FOR
      SELECT `unit_id` FROM `mst_units`
      WHERE `unit_code` IS NULL OR `unit_code` NOT REGEXP '^U[0-9A-F]{2}$';
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    SET v_done = 0;
    OPEN cur_units;
    loop_units: LOOP
      FETCH cur_units INTO v_id;
      IF v_done = 1 THEN LEAVE loop_units; END IF;

      REPEAT
        SET v_code = CONCAT('U', UPPER(SUBSTRING(REPLACE(UUID(), '-', ''), 1, 2)));
      UNTIL NOT EXISTS (SELECT 1 FROM `mst_units` WHERE `unit_code` = v_code) END REPEAT;

      UPDATE `mst_units` SET `unit_code` = v_code WHERE `unit_id` = v_id;
    END LOOP;
    CLOSE cur_units;
  END;

  -- 4. mst_products.product_code (PRD + 6 chars, global unique)
  BEGIN
    DECLARE cur_products CURSOR FOR
      SELECT `product_id` FROM `mst_products`
      WHERE `product_code` IS NULL OR `product_code` NOT REGEXP '^PRD[0-9A-F]{6}$';
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    SET v_done = 0;
    OPEN cur_products;
    loop_products: LOOP
      FETCH cur_products INTO v_id;
      IF v_done = 1 THEN LEAVE loop_products; END IF;

      REPEAT
        SET v_code = CONCAT('PRD', UPPER(SUBSTRING(REPLACE(UUID(), '-', ''), 1, 6)));
      UNTIL NOT EXISTS (SELECT 1 FROM `mst_products` WHERE `product_code` = v_code) END REPEAT;

      UPDATE `mst_products` SET `product_code` = v_code WHERE `product_id` = v_id;
    END LOOP;
    CLOSE cur_products;
  END;

  -- 5. mst_customers.customer_code (CUS + 5 chars, unique per branch)
  BEGIN
    DECLARE cur_customers CURSOR FOR
      SELECT `customer_id`, `branch_id` FROM `mst_customers`
      WHERE `customer_code` IS NULL OR `customer_code` NOT REGEXP '^CUS[0-9A-F]{5}$';
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    SET v_done = 0;
    OPEN cur_customers;
    loop_customers: LOOP
      FETCH cur_customers INTO v_id, v_scope;
      IF v_done = 1 THEN LEAVE loop_customers; END IF;

      REPEAT
        SET v_code = CONCAT('CUS', UPPER(SUBSTRING(REPLACE(UUID(), '-', ''), 1, 5)));
      UNTIL NOT EXISTS (
        SELECT 1 FROM `mst_customers` WHERE `branch_id` = v_scope AND `customer_code` = v_code
      ) END REPEAT;

      UPDATE `mst_customers` SET `customer_code` = v_code WHERE `customer_id` = v_id;
    END LOOP;
    CLOSE cur_customers;
  END;

  -- 6. mst_suppliers.supplier_code (SUP + 4 chars, unique per tenant)
  BEGIN
    DECLARE cur_suppliers CURSOR FOR
      SELECT `supplier_id`, `tenant_id` FROM `mst_suppliers`
      WHERE `supplier_code` IS NULL OR `supplier_code` NOT REGEXP '^SUP[0-9A-F]{4}$';
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    SET v_done = 0;
    OPEN cur_suppliers;
    loop_suppliers: LOOP
      FETCH cur_suppliers INTO v_id, v_scope;
      IF v_done = 1 THEN LEAVE loop_suppliers; END IF;

      REPEAT
        SET v_code = CONCAT('SUP', UPPER(SUBSTRING(REPLACE(UUID(), '-', ''), 1, 4)));
      UNTIL NOT EXISTS (
        SELECT 1 FROM `mst_suppliers` WHERE `tenant_id` = v_scope AND `supplier_code` = v_code
      ) END REPEAT;

      UPDATE `mst_suppliers` SET `supplier_code` = v_code WHERE `supplier_id` = v_id;
    END LOOP;
    CLOSE cur_suppliers;
  END;

  -- 7. fin_expenses.expense_code (EXP + 5 chars, unique per branch)
  BEGIN
    DECLARE cur_expenses CURSOR FOR
      SELECT `expense_id`, `branch_id` FROM `fin_expenses`
      WHERE `expense_code` IS NULL OR `expense_code` NOT REGEXP '^EXP[0-9A-F]{5}$';
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    SET v_done = 0;
    OPEN cur_expenses;
    loop_expenses: LOOP
      FETCH cur_expenses INTO v_id, v_scope;
      IF v_done = 1 THEN LEAVE loop_expenses; END IF;

      REPEAT
        SET v_code = CONCAT('EXP', UPPER(SUBSTRING(REPLACE(UUID(), '-', ''), 1, 5)));
      UNTIL NOT EXISTS (
        SELECT 1 FROM `fin_expenses` WHERE `branch_id` = v_scope AND `expense_code` = v_code
      ) END REPEAT;

      UPDATE `fin_expenses` SET `expense_code` = v_code WHERE `expense_id` = v_id;
    END LOOP;
    CLOSE cur_expenses;
  END;

  -- 8. fin_cash_sessions.drawer_code (DRW + 3 chars)
  BEGIN
    DECLARE cur_cash CURSOR FOR
      SELECT `session_id` FROM `fin_cash_sessions`
      WHERE `drawer_code` IS NULL OR `drawer_code` NOT REGEXP '^DRW[0-9A-F]{3}$';
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    SET v_done = 0;
    OPEN cur_cash;
    loop_cash: LOOP
      FETCH cur_cash INTO v_id;
      IF v_done = 1 THEN LEAVE loop_cash; END IF;

      SET v_code = CONCAT('DRW', UPPER(SUBSTRING(REPLACE(UUID(), '-', ''), 1, 3)));
      UPDATE `fin_cash_sessions` SET `drawer_code` = v_code WHERE `session_id` = v_id;
    END LOOP;
    CLOSE cur_cash;
  END;

  -- 9. ops_assets.asset_code (AST + 4 chars, unique per branch)
  BEGIN
    DECLARE cur_assets CURSOR FOR
      SELECT `asset_id`, `branch_id` FROM `ops_assets`
      WHERE `asset_code` IS NULL OR `asset_code` NOT REGEXP '^AST[0-9A-F]{4}$';
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    SET v_done = 0;
    OPEN cur_assets;
    loop_assets: LOOP
      FETCH cur_assets INTO v_id, v_scope;
      IF v_done = 1 THEN LEAVE loop_assets; END IF;

      REPEAT
        SET v_code = CONCAT('AST', UPPER(SUBSTRING(REPLACE(UUID(), '-', ''), 1, 4)));
      UNTIL NOT EXISTS (
        SELECT 1 FROM `ops_assets` WHERE `branch_id` = v_scope AND `asset_code` = v_code
      ) END REPEAT;

      UPDATE `ops_assets` SET `asset_code` = v_code WHERE `asset_id` = v_id;
    END LOOP;
    CLOSE cur_assets;
  END;

  -- 10. ops_branch_resources.resource_code (RES + 3 chars, unique per branch)
  BEGIN
    DECLARE cur_res CURSOR FOR
      SELECT `branch_id`, `record_uid` FROM `ops_branch_resources`
      WHERE `resource_code` IS NULL OR `resource_code` NOT REGEXP '^RES[0-9A-F]{3}$';
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    SET v_done = 0;
    OPEN cur_res;
    loop_res: LOOP
      FETCH cur_res INTO v_scope, v_uid;
      IF v_done = 1 THEN LEAVE loop_res; END IF;

      REPEAT
        SET v_code = CONCAT('RES', UPPER(SUBSTRING(REPLACE(UUID(), '-', ''), 1, 3)));
      UNTIL NOT EXISTS (
        SELECT 1 FROM `ops_branch_resources` WHERE `branch_id` = v_scope AND `resource_code` = v_code
      ) END REPEAT;

      UPDATE `ops_branch_resources`
      SET `resource_code` = v_code
      WHERE `branch_id` = v_scope AND `record_uid` = v_uid;
    END LOOP;
    CLOSE cur_res;
  END;

  -- 11. crm_groups.group_code (GRP + 3 chars, unique per branch)
  BEGIN
    DECLARE cur_groups CURSOR FOR
      SELECT `branch_id`, `record_uid` FROM `crm_groups`
      WHERE `group_code` IS NULL OR `group_code` NOT REGEXP '^GRP[0-9A-F]{3}$';
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    SET v_done = 0;
    OPEN cur_groups;
    loop_groups: LOOP
      FETCH cur_groups INTO v_scope, v_uid;
      IF v_done = 1 THEN LEAVE loop_groups; END IF;

      REPEAT
        SET v_code = CONCAT('GRP', UPPER(SUBSTRING(REPLACE(UUID(), '-', ''), 1, 3)));
      UNTIL NOT EXISTS (
        SELECT 1 FROM `crm_groups` WHERE `branch_id` = v_scope AND `group_code` = v_code
      ) END REPEAT;

      UPDATE `crm_groups`
      SET `group_code` = v_code
      WHERE `branch_id` = v_scope AND `record_uid` = v_uid;
    END LOOP;
    CLOSE cur_groups;
  END;
END$$

DELIMITER ;

-- Run migration once and clean up helper procedure
CALL `sp_kallah_migrate_short_codes`();
DROP PROCEDURE IF EXISTS `sp_kallah_migrate_short_codes`;


-- ============================================================================
-- SECTION 3: INSTALL ALL 11 BEFORE INSERT AUTO-CODE TRIGGERS
-- ============================================================================

DELIMITER $$

DROP TRIGGER IF EXISTS `trg_org_tenants_bi`$$
CREATE TRIGGER `trg_org_tenants_bi`
BEFORE INSERT ON `org_tenants`
FOR EACH ROW
BEGIN
  DECLARE v_code VARCHAR(40);
  IF NEW.tenant_code IS NULL OR TRIM(NEW.tenant_code) = '' THEN
    SELECT MAX(`tenant_code`) INTO v_code
    FROM `org_tenants`
    WHERE `tenant_id` = NEW.tenant_id AND `tenant_code` IS NOT NULL AND TRIM(`tenant_code`) <> '';
    IF v_code IS NULL OR TRIM(v_code) = '' THEN
      REPEAT
        SET v_code = CONCAT('K', UPPER(SUBSTRING(REPLACE(UUID(), '-', ''), 1, 5)));
      UNTIL NOT EXISTS (SELECT 1 FROM `org_tenants` WHERE `tenant_code` = v_code) END REPEAT;
    END IF;
    SET NEW.tenant_code = v_code;
  END IF;
  IF NEW.branch_code IS NULL OR TRIM(NEW.branch_code) = '' THEN
    REPEAT
      SET v_code = CONCAT('B', UPPER(SUBSTRING(REPLACE(UUID(), '-', ''), 1, 2)));
    UNTIL NOT EXISTS (SELECT 1 FROM `org_tenants` WHERE `tenant_id` = NEW.tenant_id AND `branch_code` = v_code) END REPEAT;
    SET NEW.branch_code = v_code;
  END IF;
END$$

DROP TRIGGER IF EXISTS `trg_mst_categories_bi`$$
CREATE TRIGGER `trg_mst_categories_bi`
BEFORE INSERT ON `mst_categories`
FOR EACH ROW
BEGIN
  DECLARE v_code VARCHAR(40);
  IF NEW.category_code IS NULL OR TRIM(NEW.category_code) = '' THEN
    REPEAT
      SET v_code = CONCAT('CAT', UPPER(SUBSTRING(REPLACE(UUID(), '-', ''), 1, 4)));
    UNTIL NOT EXISTS (SELECT 1 FROM `mst_categories` WHERE `category_code` = v_code) END REPEAT;
    SET NEW.category_code = v_code;
  END IF;
END$$

DROP TRIGGER IF EXISTS `trg_mst_units_bi`$$
CREATE TRIGGER `trg_mst_units_bi`
BEFORE INSERT ON `mst_units`
FOR EACH ROW
BEGIN
  DECLARE v_code VARCHAR(20);
  IF NEW.unit_code IS NULL OR TRIM(NEW.unit_code) = '' THEN
    REPEAT
      SET v_code = CONCAT('U', UPPER(SUBSTRING(REPLACE(UUID(), '-', ''), 1, 2)));
    UNTIL NOT EXISTS (SELECT 1 FROM `mst_units` WHERE `unit_code` = v_code) END REPEAT;
    SET NEW.unit_code = v_code;
  END IF;
END$$

DROP TRIGGER IF EXISTS `trg_mst_products_bi`$$
CREATE TRIGGER `trg_mst_products_bi`
BEFORE INSERT ON `mst_products`
FOR EACH ROW
BEGIN
  DECLARE v_code VARCHAR(50);
  IF NEW.product_code IS NULL OR TRIM(NEW.product_code) = '' THEN
    REPEAT
      SET v_code = CONCAT('PRD', UPPER(SUBSTRING(REPLACE(UUID(), '-', ''), 1, 6)));
    UNTIL NOT EXISTS (SELECT 1 FROM `mst_products` WHERE `product_code` = v_code) END REPEAT;
    SET NEW.product_code = v_code;
  END IF;
END$$

DROP TRIGGER IF EXISTS `trg_mst_customers_bi`$$
CREATE TRIGGER `trg_mst_customers_bi`
BEFORE INSERT ON `mst_customers`
FOR EACH ROW
BEGIN
  DECLARE v_code VARCHAR(50);
  IF NEW.customer_code IS NULL OR TRIM(NEW.customer_code) = '' THEN
    REPEAT
      SET v_code = CONCAT('CUS', UPPER(SUBSTRING(REPLACE(UUID(), '-', ''), 1, 5)));
    UNTIL NOT EXISTS (SELECT 1 FROM `mst_customers` WHERE `branch_id` = NEW.branch_id AND `customer_code` = v_code) END REPEAT;
    SET NEW.customer_code = v_code;
  END IF;
END$$

DROP TRIGGER IF EXISTS `trg_mst_suppliers_bi`$$
CREATE TRIGGER `trg_mst_suppliers_bi`
BEFORE INSERT ON `mst_suppliers`
FOR EACH ROW
BEGIN
  DECLARE v_code VARCHAR(50);
  IF NEW.supplier_code IS NULL OR TRIM(NEW.supplier_code) = '' THEN
    REPEAT
      SET v_code = CONCAT('SUP', UPPER(SUBSTRING(REPLACE(UUID(), '-', ''), 1, 4)));
    UNTIL NOT EXISTS (SELECT 1 FROM `mst_suppliers` WHERE `tenant_id` = NEW.tenant_id AND `supplier_code` = v_code) END REPEAT;
    SET NEW.supplier_code = v_code;
  END IF;
END$$

DROP TRIGGER IF EXISTS `trg_fin_expenses_bi`$$
CREATE TRIGGER `trg_fin_expenses_bi`
BEFORE INSERT ON `fin_expenses`
FOR EACH ROW
BEGIN
  DECLARE v_code VARCHAR(50);
  IF NEW.expense_code IS NULL OR TRIM(NEW.expense_code) = '' THEN
    REPEAT
      SET v_code = CONCAT('EXP', UPPER(SUBSTRING(REPLACE(UUID(), '-', ''), 1, 5)));
    UNTIL NOT EXISTS (SELECT 1 FROM `fin_expenses` WHERE `branch_id` = NEW.branch_id AND `expense_code` = v_code) END REPEAT;
    SET NEW.expense_code = v_code;
  END IF;
END$$

DROP TRIGGER IF EXISTS `trg_fin_cash_sessions_bi`$$
CREATE TRIGGER `trg_fin_cash_sessions_bi`
BEFORE INSERT ON `fin_cash_sessions`
FOR EACH ROW
BEGIN
  IF NEW.drawer_code IS NULL OR TRIM(NEW.drawer_code) = '' THEN
    SET NEW.drawer_code = CONCAT('DRW', UPPER(SUBSTRING(REPLACE(UUID(), '-', ''), 1, 3)));
  END IF;
END$$

DROP TRIGGER IF EXISTS `trg_ops_assets_bi`$$
CREATE TRIGGER `trg_ops_assets_bi`
BEFORE INSERT ON `ops_assets`
FOR EACH ROW
BEGIN
  DECLARE v_code VARCHAR(50);
  IF NEW.asset_code IS NULL OR TRIM(NEW.asset_code) = '' THEN
    REPEAT
      SET v_code = CONCAT('AST', UPPER(SUBSTRING(REPLACE(UUID(), '-', ''), 1, 4)));
    UNTIL NOT EXISTS (SELECT 1 FROM `ops_assets` WHERE `branch_id` = NEW.branch_id AND `asset_code` = v_code) END REPEAT;
    SET NEW.asset_code = v_code;
  END IF;
END$$

DROP TRIGGER IF EXISTS `trg_ops_branch_resources_bi`$$
CREATE TRIGGER `trg_ops_branch_resources_bi`
BEFORE INSERT ON `ops_branch_resources`
FOR EACH ROW
BEGIN
  DECLARE v_code VARCHAR(64);
  IF NEW.record_uid IS NULL OR TRIM(NEW.record_uid) = '' THEN
    SET NEW.record_uid = CONCAT('res_', LOWER(SUBSTRING(REPLACE(UUID(), '-', ''), 1, 12)));
  END IF;
  IF NEW.resource_code IS NULL OR TRIM(NEW.resource_code) = '' THEN
    REPEAT
      SET v_code = CONCAT('RES', UPPER(SUBSTRING(REPLACE(UUID(), '-', ''), 1, 3)));
    UNTIL NOT EXISTS (SELECT 1 FROM `ops_branch_resources` WHERE `branch_id` = NEW.branch_id AND `resource_code` = v_code) END REPEAT;
    SET NEW.resource_code = v_code;
  END IF;
END$$

DROP TRIGGER IF EXISTS `trg_crm_groups_bi`$$
CREATE TRIGGER `trg_crm_groups_bi`
BEFORE INSERT ON `crm_groups`
FOR EACH ROW
BEGIN
  DECLARE v_code VARCHAR(64);
  IF NEW.record_uid IS NULL OR TRIM(NEW.record_uid) = '' THEN
    SET NEW.record_uid = CONCAT('grp_', LOWER(SUBSTRING(REPLACE(UUID(), '-', ''), 1, 12)));
  END IF;
  IF NEW.group_code IS NULL OR TRIM(NEW.group_code) = '' THEN
    REPEAT
      SET v_code = CONCAT('GRP', UPPER(SUBSTRING(REPLACE(UUID(), '-', ''), 1, 3)));
    UNTIL NOT EXISTS (SELECT 1 FROM `crm_groups` WHERE `branch_id` = NEW.branch_id AND `group_code` = v_code) END REPEAT;
    SET NEW.group_code = v_code;
  END IF;
END$$

DELIMITER ;
