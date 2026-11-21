-- Manual step 2, after create table.sql. MariaDB 10.11.19 supports ADD COLUMN IF NOT EXISTS.
-- Keep existing rows, defaults, enum values, request shapes and primary keys intact.
-- Check information_schema for incompatible pre-existing columns before running.
-- DDL implicitly commits. Schedule the change, monitor metadata locks and verify each table.

ALTER TABLE org_tenants
  ADD COLUMN IF NOT EXISTS replica_epoch CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NULL,
  ADD COLUMN IF NOT EXISTS replica_floor_seq BIGINT UNSIGNED NULL,
  ADD COLUMN IF NOT EXISTS replica_head_seq BIGINT UNSIGNED NULL;

ALTER TABLE org_staff_attendance
  ADD COLUMN IF NOT EXISTS replica_shift_uid VARCHAR(128) NULL,
  ADD COLUMN IF NOT EXISTS punch_method VARCHAR(64) NULL,
  ADD COLUMN IF NOT EXISTS proof_ref VARCHAR(128) NULL;

ALTER TABLE fin_cash_entries
  ADD COLUMN IF NOT EXISTS replica_source_kind VARCHAR(64) NULL,
  ADD COLUMN IF NOT EXISTS replica_source_uid VARCHAR(128) NULL,
  ADD COLUMN IF NOT EXISTS replica_leg_no BIGINT UNSIGNED NULL;

ALTER TABLE ops_asset_maintenance
  ADD COLUMN IF NOT EXISTS technician_ref VARCHAR(128) NULL,
  ADD COLUMN IF NOT EXISTS work_ref VARCHAR(128) NULL,
  ADD COLUMN IF NOT EXISTS opened_at_ms BIGINT NULL,
  ADD COLUMN IF NOT EXISTS downtime_ms BIGINT UNSIGNED NULL;

ALTER TABLE mst_branch_products
  ADD COLUMN IF NOT EXISTS cost_price_paise BIGINT UNSIGNED NULL,
  ADD COLUMN IF NOT EXISTS reorder_level_milli BIGINT UNSIGNED NULL;

ALTER TABLE ops_documents
  ADD COLUMN IF NOT EXISTS resource_ref VARCHAR(128) NULL,
  ADD COLUMN IF NOT EXISTS client_created_ms BIGINT NULL;

ALTER TABLE fin_expenses
  ADD COLUMN IF NOT EXISTS party_ref VARCHAR(128) NULL;

ALTER TABLE inv_stock_movements
  ADD COLUMN IF NOT EXISTS client_note TEXT NULL;

ALTER TABLE fin_payments
  ADD COLUMN IF NOT EXISTS drawer_session_ref VARCHAR(128) NULL;
