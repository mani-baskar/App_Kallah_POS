-- ============================================================================
-- KALLAH POS — Production Hosting Database Schema (dnatechy_kallah_prd)
-- Generated directly from live schema export: dnatechy_kallah_hosting_database.sql
-- Tables: 84 | Views: 1 | Engine: InnoDB | Charset: utf8mb4_unicode_ci
--
-- APPROVED 3-TIER ID & RANDOM SHORT CODE STANDARD:
--   1. Internal Join PKs : BIGINT AUTO_INCREMENT (tenant_id, branch_id, etc.)
--   2. Human Short Codes :
--        - Tenant (Business) : K + 6-char Crockford Base32 (e.g. K2M9PX) [100Cr+ capacity]
--        - Branch            : BR01, BR02 (per tenant -> K2M9PX-BR01)
--        - Device / Counter  : DV01, DV02 (per branch)
--        - License Key       : KL-XXXX-XXXX (Base32)
--        - Masters           : CAT001, PRD0001, CUS0001, SUP0001, EMP001, AST001, TBL01
--        - Transactions (FY) : INV26-0001, ORD26-0001, PUR26-0001, PO26-0001,
--                              GRN26-0001, RET26-0001, EXP26-0001, QUO26-0001
--   3. Offline Sync UIDs : 16-char prefixed time-sortable Base32/ULID
--        (e.g. sal_01J9X4K2M8P1, prd_01J9X4K2M9A2, cus_01J9X4K300B7)
--
-- SAFE TO RUN ON EMPTY `dnatechy_kallah_prd` (zero dev/dummy data included).
-- ============================================================================

SET SQL_MODE = "NO_AUTO_VALUE_ON_ZERO";
SET time_zone = "+00:00";
SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- --------------------------------------------------------
-- Table: `ana_branch_daily_summary`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `ana_branch_daily_summary` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `summary_date` date NOT NULL,
  `sales_count` bigint(20) UNSIGNED NOT NULL DEFAULT 0,
  `sales_gross_amount` decimal(18,2) NOT NULL DEFAULT 0.00,
  `sales_discount_amount` decimal(18,2) NOT NULL DEFAULT 0.00,
  `sales_tax_amount` decimal(18,2) NOT NULL DEFAULT 0.00,
  `sales_total_amount` decimal(18,2) NOT NULL DEFAULT 0.00,
  `sale_return_count` bigint(20) UNSIGNED NOT NULL DEFAULT 0,
  `sale_returns_total_amount` decimal(18,2) NOT NULL DEFAULT 0.00,
  `purchase_total_amount` decimal(18,2) NOT NULL DEFAULT 0.00,
  `purchase_returns_total_amount` decimal(18,2) NOT NULL DEFAULT 0.00,
  `expense_paid_amount` decimal(18,2) NOT NULL DEFAULT 0.00,
  `confirmed_payments_in_amount` decimal(18,2) NOT NULL DEFAULT 0.00,
  `confirmed_payments_out_amount` decimal(18,2) NOT NULL DEFAULT 0.00,
  `refreshed_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`branch_id`,`summary_date`),
  KEY `ix_ana_daily_tenant_date` (`tenant_id`,`summary_date`),
  KEY `fk_ana_daily_branch_scope` (`branch_id`,`tenant_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `crd_allocations`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `crd_allocations` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `obligation_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `evidence_kind` varchar(64) NOT NULL,
  `evidence_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `leg_no` bigint(20) NOT NULL CHECK (`leg_no` > 0),
  `amount_paise` bigint(20) NOT NULL CHECK (`amount_paise` > 0),
  `direction` varchar(64) NOT NULL,
  `effective_ms` bigint(20) NOT NULL,
  `reversal_of` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `approval_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  UNIQUE KEY `branch_id_2` (`branch_id`,`evidence_kind`,`evidence_uid`,`leg_no`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `branch_id_3` (`branch_id`,`reversal_of`),
  KEY `branch_id_4` (`branch_id`,`approval_uid`),
  KEY `ix_credit_allocations_1` (`branch_id`,`obligation_uid`,`effective_ms`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `crd_obligations`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `crd_obligations` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `party_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `side` varchar(64) NOT NULL,
  `source_kind` varchar(64) NOT NULL,
  `source_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `principal_paise` bigint(20) NOT NULL CHECK (`principal_paise` > 0),
  `issue_ms` bigint(20) NOT NULL,
  `due_ms` bigint(20) DEFAULT NULL,
  `original_due_ms` bigint(20) DEFAULT NULL,
  `currency` varchar(64) NOT NULL,
  `state` varchar(64) NOT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  UNIQUE KEY `branch_id_2` (`branch_id`,`side`,`source_kind`,`source_uid`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `ix_credit_obligations_1` (`branch_id`,`party_uid`,`due_ms`),
  KEY `ix_credit_obligations_2` (`branch_id`,`state`,`due_ms`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `crm_groups`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `crm_groups` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `group_code` varchar(64) NOT NULL DEFAULT '',
  `name` varchar(255) NOT NULL,
  `group_kind` varchar(64) NOT NULL,
  `state` varchar(64) NOT NULL,
  `rule_ref` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  UNIQUE KEY `branch_id_2` (`branch_id`,`group_code`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `ix_crm_groups_1` (`branch_id`,`group_kind`,`state`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `crm_group_members`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `crm_group_members` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `group_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `party_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `start_ms` bigint(20) NOT NULL,
  `end_ms` bigint(20) DEFAULT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  UNIQUE KEY `branch_id_2` (`branch_id`,`group_uid`,`party_uid`,`start_ms`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `ix_crm_group_members_1` (`branch_id`,`party_uid`,`end_ms`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `crm_interactions`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `crm_interactions` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `party_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `interaction_kind` varchar(64) NOT NULL,
  `source_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `channel` varchar(64) DEFAULT NULL,
  `state` varchar(64) NOT NULL,
  `actor_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `event_ms` bigint(20) NOT NULL,
  `due_ms` bigint(20) DEFAULT NULL,
  `score` bigint(20) DEFAULT NULL CHECK (`score` >= 0),
  `amount_paise` bigint(20) DEFAULT NULL CHECK (`amount_paise` >= 0),
  `evidence_ref` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `note` longtext DEFAULT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `ix_crm_interactions_1` (`branch_id`,`party_uid`,`event_ms`),
  KEY `ix_crm_interactions_2` (`branch_id`,`interaction_kind`,`state`,`due_ms`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `crm_reward_entries`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `crm_reward_entries` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `party_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `program_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `source_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `entry_kind` varchar(64) NOT NULL,
  `points_delta` bigint(20) NOT NULL,
  `event_ms` bigint(20) NOT NULL,
  `expires_ms` bigint(20) DEFAULT NULL,
  `reversal_of` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  UNIQUE KEY `branch_id_2` (`branch_id`,`program_uid`,`party_uid`,`source_uid`,`entry_kind`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `branch_id_3` (`branch_id`,`reversal_of`),
  KEY `ix_crm_reward_entries_1` (`branch_id`,`party_uid`,`program_uid`,`event_ms`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `fin_budgets`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `fin_budgets` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `category_code` varchar(64) NOT NULL,
  `start_ms` bigint(20) NOT NULL,
  `end_ms` bigint(20) NOT NULL,
  `amount_paise` bigint(20) NOT NULL CHECK (`amount_paise` >= 0),
  `state` varchar(64) NOT NULL,
  `approval_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  UNIQUE KEY `branch_id_2` (`branch_id`,`category_code`,`start_ms`,`end_ms`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `branch_id_3` (`branch_id`,`approval_uid`),
  KEY `ix_fin_budgets_1` (`branch_id`,`start_ms`,`end_ms`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `fin_cash_entries`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `fin_cash_entries` (
  `cash_entry_id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT,
  `session_id` bigint(20) UNSIGNED NOT NULL,
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `entry_key` varchar(80) NOT NULL,
  `entry_kind` enum('payment','expense','manual_in','manual_out') NOT NULL,
  `direction` enum('in','out') NOT NULL,
  `amount` decimal(14,2) NOT NULL,
  `source_payment_id` bigint(20) UNSIGNED DEFAULT NULL,
  `source_expense_id` bigint(20) UNSIGNED DEFAULT NULL,
  `entered_by_user_id` bigint(20) UNSIGNED NOT NULL,
  `note` varchar(255) DEFAULT NULL,
  `entry_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  `replica_source_kind` varchar(64) DEFAULT NULL,
  `replica_source_uid` varchar(128) DEFAULT NULL,
  `replica_leg_no` bigint(20) UNSIGNED DEFAULT NULL,
  PRIMARY KEY (`cash_entry_id`),
  UNIQUE KEY `uq_fin_ce_branch_key` (`branch_id`,`entry_key`),
  UNIQUE KEY `uq_fin_ce_source_payment` (`source_payment_id`),
  UNIQUE KEY `uq_fin_ce_source_expense` (`source_expense_id`),
  KEY `ix_fin_ce_session_time` (`session_id`,`entry_at`),
  KEY `ix_fin_ce_scope` (`tenant_id`,`branch_id`,`entry_at`),
  KEY `fk_fin_ce_session` (`session_id`,`branch_id`,`tenant_id`),
  KEY `fk_fin_ce_payment` (`source_payment_id`,`branch_id`,`tenant_id`),
  KEY `fk_fin_ce_expense` (`source_expense_id`,`branch_id`,`tenant_id`),
  KEY `fk_fin_ce_user` (`entered_by_user_id`,`tenant_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `fin_cash_sessions`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `fin_cash_sessions` (
  `session_id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT,
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `drawer_code` varchar(40) NOT NULL DEFAULT 'MAIN',
  `opened_by_user_id` bigint(20) UNSIGNED NOT NULL,
  `closed_by_user_id` bigint(20) UNSIGNED DEFAULT NULL,
  `opening_amount` decimal(14,2) NOT NULL DEFAULT 0.00,
  `counted_close_amount` decimal(14,2) DEFAULT NULL,
  `session_status` enum('open','closed','void') NOT NULL DEFAULT 'open',
  `opened_at` datetime NOT NULL DEFAULT current_timestamp(),
  `closed_at` datetime DEFAULT NULL,
  `note` varchar(255) DEFAULT NULL,
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`session_id`),
  UNIQUE KEY `uq_fin_cs_session_scope` (`session_id`,`branch_id`,`tenant_id`),
  KEY `ix_fin_cs_branch_status` (`tenant_id`,`branch_id`,`drawer_code`,`session_status`,`opened_at`),
  KEY `ix_fin_cs_open_user` (`opened_by_user_id`,`tenant_id`),
  KEY `ix_fin_cs_close_user` (`closed_by_user_id`,`tenant_id`),
  KEY `fk_fin_cs_branch` (`branch_id`,`tenant_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `fin_document_allocations`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `fin_document_allocations` (
  `allocation_id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT,
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `source_document_id` bigint(20) UNSIGNED NOT NULL,
  `target_document_id` bigint(20) UNSIGNED NOT NULL,
  `allocation_type` enum('customer_return_credit','supplier_return_credit') NOT NULL,
  `allocated_amount` decimal(14,2) NOT NULL,
  `allocation_key` varchar(80) NOT NULL,
  `allocation_status` enum('active','reversed') NOT NULL DEFAULT 'active',
  `allocated_by_user_id` bigint(20) UNSIGNED NOT NULL,
  `allocated_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`allocation_id`),
  UNIQUE KEY `uq_fin_alloc_key` (`branch_id`,`allocation_key`),
  KEY `ix_fin_alloc_source` (`source_document_id`,`branch_id`,`tenant_id`),
  KEY `ix_fin_alloc_target` (`target_document_id`,`branch_id`,`tenant_id`),
  KEY `fk_fin_alloc_user` (`allocated_by_user_id`,`tenant_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `fin_expenses`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `fin_expenses` (
  `expense_id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT,
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `expense_code` varchar(50) NOT NULL DEFAULT '',
  `category_code` varchar(40) NOT NULL,
  `expense_name` varchar(120) NOT NULL,
  `expense_note` varchar(255) DEFAULT NULL,
  `payee_name` varchar(140) DEFAULT NULL,
  `amount` decimal(14,2) NOT NULL,
  `tax_amount` decimal(14,2) NOT NULL DEFAULT 0.00,
  `expense_status` enum('draft','approved','paid','void') NOT NULL DEFAULT 'draft',
  `paid_method` enum('cash','upi','card','bank','other') DEFAULT NULL,
  `payment_reference` varchar(100) DEFAULT NULL,
  `paid_at` datetime DEFAULT NULL,
  `expense_at` datetime NOT NULL DEFAULT current_timestamp(),
  `created_by_user_id` bigint(20) UNSIGNED NOT NULL,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  `client_record_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `record_version` bigint(20) UNSIGNED NOT NULL DEFAULT 1,
  `party_ref` varchar(128) DEFAULT NULL,
  PRIMARY KEY (`expense_id`),
  UNIQUE KEY `uq_fin_exp_branch_code` (`branch_id`,`expense_code`),
  UNIQUE KEY `uq_fin_exp_scope` (`expense_id`,`branch_id`,`tenant_id`),
  UNIQUE KEY `uq_fin_exp_branch_client` (`branch_id`,`client_record_id`),
  KEY `ix_fin_exp_branch_time` (`tenant_id`,`branch_id`,`expense_at`),
  KEY `ix_fin_exp_category` (`tenant_id`,`branch_id`,`category_code`,`expense_at`),
  KEY `fk_fin_exp_branch` (`branch_id`,`tenant_id`),
  KEY `fk_fin_exp_created_by` (`created_by_user_id`,`tenant_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `fin_payments`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `fin_payments` (
  `payment_id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT,
  `document_id` bigint(20) UNSIGNED NOT NULL,
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `payment_request_key` varchar(80) NOT NULL,
  `direction` enum('in','out') NOT NULL,
  `payment_method` enum('cash','upi','card','bank','other') NOT NULL,
  `payment_status` enum('pending','confirmed','failed','void') NOT NULL DEFAULT 'pending',
  `amount` decimal(14,2) NOT NULL,
  `provider_name` varchar(40) DEFAULT NULL,
  `payment_reference` varchar(100) DEFAULT NULL,
  `payment_at` datetime NOT NULL DEFAULT current_timestamp(),
  `confirmed_at` datetime DEFAULT NULL,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  `drawer_session_ref` varchar(128) DEFAULT NULL,
  PRIMARY KEY (`payment_id`),
  UNIQUE KEY `uq_fin_pay_branch_request` (`branch_id`,`payment_request_key`),
  UNIQUE KEY `uq_fin_pay_scoped_id` (`payment_id`,`branch_id`,`tenant_id`),
  UNIQUE KEY `uq_fin_pay_provider_ref` (`tenant_id`,`provider_name`,`payment_reference`),
  KEY `ix_fin_pay_doc_scope` (`document_id`,`branch_id`,`tenant_id`),
  KEY `ix_fin_pay_branch_date` (`tenant_id`,`branch_id`,`payment_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `fin_standalone_settlements`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `fin_standalone_settlements` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `source_kind` varchar(64) NOT NULL,
  `source_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `leg_no` bigint(20) NOT NULL CHECK (`leg_no` > 0),
  `party_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `user_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `method` varchar(64) NOT NULL,
  `direction` varchar(64) NOT NULL,
  `amount_paise` bigint(20) NOT NULL CHECK (`amount_paise` > 0),
  `state` varchar(64) NOT NULL,
  `reference_code` varchar(255) DEFAULT NULL,
  `confirmed_ms` bigint(20) DEFAULT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  UNIQUE KEY `branch_id_2` (`branch_id`,`source_kind`,`source_uid`,`leg_no`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `ix_fin_standalone_settlements_1` (`branch_id`,`state`,`confirmed_ms`),
  KEY `ix_fin_standalone_settlements_2` (`branch_id`,`party_uid`,`confirmed_ms`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `hrm_staff_leave_entries`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `hrm_staff_leave_entries` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `user_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `leave_kind` varchar(64) NOT NULL,
  `source_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `entry_kind` varchar(64) NOT NULL,
  `minutes_delta` bigint(20) NOT NULL,
  `start_ms` bigint(20) NOT NULL,
  `end_ms` bigint(20) DEFAULT NULL,
  `state` varchar(64) NOT NULL,
  `approval_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  UNIQUE KEY `branch_id_2` (`branch_id`,`user_uid`,`leave_kind`,`source_uid`,`entry_kind`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `branch_id_3` (`branch_id`,`approval_uid`),
  KEY `ix_staff_leave_entries_1` (`branch_id`,`user_uid`,`start_ms`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `hrm_staff_pay_lines`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `hrm_staff_pay_lines` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `user_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `period_key` varchar(64) NOT NULL,
  `component` varchar(64) NOT NULL,
  `source_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `effective_ms` bigint(20) NOT NULL,
  `quantity_milli` bigint(20) DEFAULT NULL,
  `rate_paise` bigint(20) DEFAULT NULL,
  `amount_paise` bigint(20) NOT NULL,
  `state` varchar(64) NOT NULL,
  `paid_ref` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `approval_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  UNIQUE KEY `branch_id_2` (`branch_id`,`user_uid`,`period_key`,`component`,`source_uid`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `branch_id_3` (`branch_id`,`approval_uid`),
  KEY `ix_staff_pay_lines_1` (`branch_id`,`period_key`,`state`),
  KEY `ix_staff_pay_lines_2` (`branch_id`,`user_uid`,`effective_ms`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `hrm_staff_shifts`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `hrm_staff_shifts` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `user_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `shift_kind` varchar(64) NOT NULL,
  `start_ms` bigint(20) NOT NULL,
  `end_ms` bigint(20) NOT NULL,
  `state` varchar(64) NOT NULL,
  `parent_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `request_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `paid` tinyint(4) DEFAULT NULL CHECK (`paid` in (0,1)),
  `timezone_name` varchar(64) NOT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `branch_id_2` (`branch_id`,`parent_uid`),
  KEY `branch_id_3` (`branch_id`,`request_uid`),
  KEY `ix_staff_shifts_1` (`branch_id`,`user_uid`,`start_ms`),
  KEY `ix_staff_shifts_2` (`branch_id`,`state`,`start_ms`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `inv_stock_balances`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `inv_stock_balances` (
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `product_id` bigint(20) UNSIGNED NOT NULL,
  `on_hand_qty` decimal(14,3) NOT NULL DEFAULT 0.000,
  `balance_version` int(10) UNSIGNED NOT NULL DEFAULT 0,
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`branch_id`,`product_id`),
  KEY `ix_inv_balance_branch_tenant` (`branch_id`,`tenant_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `inv_stock_cost_entries`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `inv_stock_cost_entries` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `movement_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `layer_ref` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `item_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `qty_delta_milli` bigint(20) NOT NULL,
  `value_delta_paise` bigint(20) NOT NULL,
  `event_ms` bigint(20) NOT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  UNIQUE KEY `branch_id_2` (`branch_id`,`movement_uid`,`layer_ref`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `ix_stock_cost_entries_1` (`branch_id`,`item_uid`,`event_ms`),
  KEY `ix_stock_cost_entries_2` (`branch_id`,`layer_ref`,`event_ms`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `inv_stock_movements`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `inv_stock_movements` (
  `movement_id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT,
  `document_id` bigint(20) UNSIGNED NOT NULL,
  `document_line_id` bigint(20) UNSIGNED NOT NULL,
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `product_id` bigint(20) UNSIGNED NOT NULL,
  `movement_type` enum('purchase_in','sale_out','sale_return_in','purchase_return_out','transfer_out','transfer_in','adjust_in','adjust_out') NOT NULL,
  `quantity_change` decimal(14,3) NOT NULL,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  `client_note` text DEFAULT NULL,
  PRIMARY KEY (`movement_id`),
  UNIQUE KEY `uq_inv_move_once` (`document_line_id`,`branch_id`,`movement_type`),
  KEY `ix_inv_move_branch_product_time` (`branch_id`,`product_id`,`created_at`),
  KEY `ix_inv_move_document` (`document_id`,`tenant_id`),
  KEY `ix_inv_move_line_scope` (`document_line_id`,`document_id`,`tenant_id`),
  KEY `fk_inv_move_branch` (`branch_id`,`tenant_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `inv_stock_reservations`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `inv_stock_reservations` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `item_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `source_line_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `bucket` varchar(64) NOT NULL,
  `qty_milli` bigint(20) NOT NULL CHECK (`qty_milli` > 0),
  `state` varchar(64) NOT NULL,
  `expires_ms` bigint(20) DEFAULT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  UNIQUE KEY `branch_id_2` (`branch_id`,`source_line_uid`,`bucket`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `ix_stock_reservations_1` (`branch_id`,`item_uid`,`state`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `mst_branch_products`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `mst_branch_products` (
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `product_id` bigint(20) UNSIGNED NOT NULL,
  `selling_price` decimal(14,2) DEFAULT NULL,
  `is_available` tinyint(1) NOT NULL DEFAULT 0,
  `is_visible_online` tinyint(1) NOT NULL DEFAULT 0,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  `record_version` bigint(20) UNSIGNED NOT NULL DEFAULT 1,
  `cost_price_paise` bigint(20) UNSIGNED DEFAULT NULL,
  `reorder_level_milli` bigint(20) UNSIGNED DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`product_id`),
  KEY `ix_mst_bp_product_scope` (`product_id`,`tenant_id`),
  KEY `ix_mst_bp_branch_tenant` (`branch_id`,`tenant_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `mst_categories`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `mst_categories` (
  `category_id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT,
  `category_code` varchar(40) NOT NULL DEFAULT '',
  `category_name` varchar(120) NOT NULL,
  `parent_category_id` bigint(20) UNSIGNED DEFAULT NULL,
  `sort_order` int(10) UNSIGNED NOT NULL DEFAULT 0,
  `status` varchar(16) NOT NULL DEFAULT 'active',
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`category_id`),
  UNIQUE KEY `uq_mst_category_code` (`category_code`),
  KEY `ix_mst_category_parent` (`parent_category_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `mst_customers`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `mst_customers` (
  `customer_id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT,
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `customer_code` varchar(50) NOT NULL DEFAULT '',
  `customer_name` varchar(140) NOT NULL,
  `contact_name` varchar(120) DEFAULT NULL,
  `phone_e164` varchar(20) DEFAULT NULL,
  `email` varchar(191) DEFAULT NULL,
  `address_line` varchar(255) DEFAULT NULL,
  `gstin` varchar(15) DEFAULT NULL,
  `marketing_opt_in` tinyint(1) NOT NULL DEFAULT 0,
  `marketing_opt_in_at` datetime DEFAULT NULL,
  `status` varchar(16) NOT NULL DEFAULT 'active',
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  `client_record_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `record_version` bigint(20) UNSIGNED NOT NULL DEFAULT 1,
  PRIMARY KEY (`customer_id`),
  UNIQUE KEY `uq_mst_customer_branch_id` (`branch_id`,`customer_id`),
  UNIQUE KEY `uq_mst_customer_branch_code` (`branch_id`,`customer_code`),
  UNIQUE KEY `uq_mst_customer_branch_client` (`branch_id`,`client_record_id`),
  KEY `ix_mst_customer_branch_phone` (`tenant_id`,`branch_id`,`phone_e164`),
  KEY `fk_mst_customer_branch_scope` (`branch_id`,`tenant_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `mst_images`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `mst_images` (
  `image_id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT,
  `category_id` bigint(20) UNSIGNED DEFAULT NULL,
  `product_id` bigint(20) UNSIGNED DEFAULT NULL,
  `image_url` varchar(1200) NOT NULL,
  `r2_object_key` varchar(512) DEFAULT NULL,
  `alt_text` varchar(180) DEFAULT NULL,
  `sort_order` int(10) UNSIGNED NOT NULL DEFAULT 0,
  `is_primary` tinyint(1) NOT NULL DEFAULT 0,
  `status` varchar(16) NOT NULL DEFAULT 'active',
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`image_id`),
  KEY `ix_mst_image_category` (`category_id`,`status`,`sort_order`),
  KEY `ix_mst_image_product` (`product_id`,`status`,`sort_order`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `mst_party_contacts`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `mst_party_contacts` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `party_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `contact_kind` varchar(64) NOT NULL,
  `label` varchar(255) DEFAULT NULL,
  `phone` varchar(255) DEFAULT NULL,
  `email` varchar(255) DEFAULT NULL,
  `address_text` longtext DEFAULT NULL,
  `tax_ref` varchar(255) DEFAULT NULL,
  `valid_from_ms` bigint(20) NOT NULL,
  `valid_to_ms` bigint(20) DEFAULT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `ix_party_contacts_1` (`branch_id`,`party_uid`,`contact_kind`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `mst_party_terms`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `mst_party_terms` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `party_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `side` varchar(64) NOT NULL,
  `valid_from_ms` bigint(20) NOT NULL,
  `terms_days` bigint(20) DEFAULT NULL CHECK (`terms_days` >= 0),
  `limit_paise` bigint(20) DEFAULT NULL CHECK (`limit_paise` >= 0),
  `state` varchar(64) NOT NULL,
  `tier` varchar(64) DEFAULT NULL,
  `preferred_contact_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `approval_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  UNIQUE KEY `branch_id_2` (`branch_id`,`party_uid`,`side`,`valid_from_ms`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `branch_id_3` (`branch_id`,`approval_uid`),
  KEY `ix_party_terms_1` (`branch_id`,`side`,`state`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `mst_products`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `mst_products` (
  `product_id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT,
  `product_code` varchar(50) NOT NULL DEFAULT '',
  `sku` varchar(64) DEFAULT NULL,
  `barcode` varchar(64) DEFAULT NULL,
  `product_name` varchar(180) NOT NULL,
  `description` varchar(500) DEFAULT NULL,
  `category_id` bigint(20) UNSIGNED NOT NULL,
  `unit_id` bigint(20) UNSIGNED NOT NULL,
  `product_type` varchar(16) NOT NULL DEFAULT 'goods',
  `track_stock` tinyint(1) NOT NULL DEFAULT 1,
  `hsn_code` varchar(16) DEFAULT NULL,
  `status` varchar(16) NOT NULL DEFAULT 'active',
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`product_id`),
  UNIQUE KEY `uq_mst_product_code` (`product_code`),
  UNIQUE KEY `uq_mst_product_sku` (`sku`),
  UNIQUE KEY `uq_mst_product_barcode` (`barcode`),
  KEY `ix_mst_product_category` (`category_id`),
  KEY `ix_mst_product_unit` (`unit_id`),
  KEY `ix_mst_product_status` (`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `mst_suppliers`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `mst_suppliers` (
  `supplier_id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT,
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `supplier_code` varchar(50) NOT NULL DEFAULT '',
  `supplier_name` varchar(140) NOT NULL,
  `contact_name` varchar(120) DEFAULT NULL,
  `phone_e164` varchar(20) DEFAULT NULL,
  `email` varchar(191) DEFAULT NULL,
  `address_line` varchar(255) DEFAULT NULL,
  `gstin` varchar(15) DEFAULT NULL,
  `status` varchar(16) NOT NULL DEFAULT 'active',
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  `client_record_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `record_version` bigint(20) UNSIGNED NOT NULL DEFAULT 1,
  PRIMARY KEY (`supplier_id`),
  UNIQUE KEY `uq_mst_supplier_tenant_code` (`tenant_id`,`supplier_code`),
  UNIQUE KEY `uq_mst_supplier_scope` (`supplier_id`,`tenant_id`),
  UNIQUE KEY `uq_mst_supplier_tenant_client` (`tenant_id`,`client_record_id`),
  KEY `ix_mst_supplier_name` (`tenant_id`,`supplier_name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `mst_units`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `mst_units` (
  `unit_id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT,
  `unit_code` varchar(20) NOT NULL DEFAULT '',
  `unit_name` varchar(60) NOT NULL,
  `unit_symbol` varchar(16) NOT NULL,
  `quantity_decimals` tinyint(3) UNSIGNED NOT NULL DEFAULT 0,
  `status` varchar(16) NOT NULL DEFAULT 'active',
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`unit_id`),
  UNIQUE KEY `uq_mst_unit_code` (`unit_code`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `mst_unit_conversions`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `mst_unit_conversions` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `item_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `from_unit_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `to_unit_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `numerator` bigint(20) NOT NULL CHECK (`numerator` > 0),
  `denominator` bigint(20) NOT NULL CHECK (`denominator` > 0),
  `effective_ms` bigint(20) NOT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  UNIQUE KEY `branch_id_2` (`branch_id`,`item_uid`,`from_unit_uid`,`to_unit_uid`,`effective_ms`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `ix_unit_conversions_1` (`branch_id`,`from_unit_uid`,`to_unit_uid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `ops_assets`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `ops_assets` (
  `asset_id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT,
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `asset_code` varchar(50) NOT NULL DEFAULT '',
  `asset_name` varchar(140) NOT NULL,
  `category_code` varchar(40) NOT NULL,
  `serial_number` varchar(100) DEFAULT NULL,
  `supplier_id` bigint(20) UNSIGNED DEFAULT NULL,
  `purchased_on` date DEFAULT NULL,
  `purchase_cost` decimal(14,2) DEFAULT NULL,
  `warranty_until` date DEFAULT NULL,
  `asset_status` enum('active','under_maintenance','retired','disposed') NOT NULL DEFAULT 'active',
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  `client_record_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `record_version` bigint(20) UNSIGNED NOT NULL DEFAULT 1,
  PRIMARY KEY (`asset_id`),
  UNIQUE KEY `uq_ops_asset_branch_code` (`branch_id`,`asset_code`),
  UNIQUE KEY `uq_ops_asset_scope` (`asset_id`,`branch_id`,`tenant_id`),
  UNIQUE KEY `uq_ops_asset_branch_client` (`branch_id`,`client_record_id`),
  KEY `ix_ops_asset_branch_status` (`tenant_id`,`branch_id`,`asset_status`),
  KEY `fk_ops_asset_branch` (`branch_id`,`tenant_id`),
  KEY `fk_ops_asset_supplier` (`supplier_id`,`tenant_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `ops_asset_agreements`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `ops_asset_agreements` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `resource_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `agreement_kind` varchar(64) NOT NULL,
  `party_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `start_ms` bigint(20) NOT NULL,
  `end_ms` bigint(20) NOT NULL,
  `cost_paise` bigint(20) DEFAULT NULL CHECK (`cost_paise` >= 0),
  `residual_paise` bigint(20) DEFAULT NULL CHECK (`residual_paise` >= 0),
  `useful_months` bigint(20) DEFAULT NULL CHECK (`useful_months` > 0),
  `contract_ref` varchar(255) DEFAULT NULL,
  `state` varchar(64) NOT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `ix_asset_agreements_1` (`branch_id`,`resource_uid`,`end_ms`),
  KEY `ix_asset_agreements_2` (`branch_id`,`state`,`end_ms`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `ops_asset_events`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `ops_asset_events` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `resource_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `event_kind` varchar(64) NOT NULL,
  `actor_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `custodian_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `source_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `event_ms` bigint(20) NOT NULL,
  `amount_paise` bigint(20) DEFAULT NULL CHECK (`amount_paise` >= 0),
  `approval_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `note` longtext DEFAULT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  UNIQUE KEY `branch_id_2` (`branch_id`,`resource_uid`,`event_kind`,`source_uid`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `branch_id_3` (`branch_id`,`approval_uid`),
  KEY `ix_asset_events_1` (`branch_id`,`custodian_uid`,`event_ms`),
  KEY `ix_asset_events_2` (`branch_id`,`resource_uid`,`event_ms`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `ops_asset_maintenance`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `ops_asset_maintenance` (
  `maintenance_id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT,
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `asset_id` bigint(20) UNSIGNED NOT NULL,
  `maintenance_type` enum('service','repair','inspection') NOT NULL,
  `maintenance_status` enum('scheduled','in_progress','completed','cancelled') NOT NULL DEFAULT 'scheduled',
  `scheduled_at` datetime DEFAULT NULL,
  `completed_at` datetime DEFAULT NULL,
  `expense_id` bigint(20) UNSIGNED DEFAULT NULL,
  `maintenance_note` varchar(255) DEFAULT NULL,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  `technician_ref` varchar(128) DEFAULT NULL,
  `work_ref` varchar(128) DEFAULT NULL,
  `opened_at_ms` bigint(20) DEFAULT NULL,
  `downtime_ms` bigint(20) UNSIGNED DEFAULT NULL,
  PRIMARY KEY (`maintenance_id`),
  KEY `ix_ops_maint_asset` (`asset_id`,`branch_id`,`tenant_id`),
  KEY `ix_ops_maint_schedule` (`tenant_id`,`branch_id`,`scheduled_at`),
  KEY `fk_ops_maint_expense` (`expense_id`,`branch_id`,`tenant_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `ops_bookings`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `ops_bookings` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `resource_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `party_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `order_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `start_ms` bigint(20) NOT NULL,
  `end_ms` bigint(20) NOT NULL,
  `covers` bigint(20) NOT NULL CHECK (`covers` > 0),
  `state` varchar(64) NOT NULL,
  `contact_ref` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `ix_ops_bookings_1` (`branch_id`,`resource_uid`,`start_ms`),
  KEY `ix_ops_bookings_2` (`branch_id`,`state`,`start_ms`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `ops_branch_resources`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `ops_branch_resources` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `resource_code` varchar(64) NOT NULL DEFAULT '',
  `resource_kind` varchar(64) NOT NULL,
  `display_name` varchar(255) NOT NULL,
  `state` varchar(64) NOT NULL,
  `details_json` longtext DEFAULT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  UNIQUE KEY `branch_id_2` (`branch_id`,`resource_kind`,`resource_code`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `ix_ops_branch_resources_1` (`branch_id`,`resource_kind`,`state`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `ops_branch_settings`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `ops_branch_settings` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `setting_code` varchar(255) NOT NULL,
  `owner_scope` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `config_version` bigint(20) NOT NULL CHECK (`config_version` > 0),
  `value_json` longtext NOT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  UNIQUE KEY `branch_id_2` (`branch_id`,`owner_scope`,`setting_code`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `ix_ops_branch_settings_1` (`branch_id`,`setting_code`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `ops_device_commands`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `ops_device_commands` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `device_id` bigint(20) UNSIGNED NOT NULL,
  `installation_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `request_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `command_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `requester_user_id` bigint(20) UNSIGNED NOT NULL,
  `query_id` varchar(100) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `query_version` bigint(20) UNSIGNED NOT NULL,
  `purpose` varchar(64) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `permission` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `policy_revision` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `parameters_json` longtext NOT NULL,
  `signed_envelope` longtext NOT NULL,
  `status` varchar(16) CHARACTER SET ascii COLLATE ascii_bin NOT NULL DEFAULT 'PENDING',
  `reason` varchar(64) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `result_json` longtext DEFAULT NULL,
  `created_ms` bigint(20) UNSIGNED NOT NULL,
  `expires_ms` bigint(20) UNSIGNED NOT NULL,
  `claimed_ms` bigint(20) UNSIGNED DEFAULT NULL,
  `completed_ms` bigint(20) UNSIGNED DEFAULT NULL,
  `modified_at_ms` bigint(20) UNSIGNED NOT NULL,
  PRIMARY KEY (`branch_id`,`command_uid`),
  UNIQUE KEY `uq_ops_device_commands_request` (`branch_id`,`request_uid`),
  KEY `ix_ops_device_commands_claim` (`tenant_id`,`branch_id`,`device_id`,`installation_uid`,`status`,`created_ms`,`expires_ms`),
  KEY `ix_ops_device_commands_expiry` (`status`,`expires_ms`),
  KEY `fk_ops_device_commands_tenant_branch` (`branch_id`,`tenant_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `ops_discounts`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `ops_discounts` (
  `discount_id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT,
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED DEFAULT NULL,
  `discount_code` varchar(50) NOT NULL,
  `discount_name` varchar(120) NOT NULL,
  `discount_type` enum('bill_total','product_flat','product_qty') NOT NULL,
  `product_id` bigint(20) UNSIGNED DEFAULT NULL,
  `min_bill_amount` decimal(14,2) DEFAULT NULL,
  `min_quantity` decimal(14,3) DEFAULT NULL,
  `discount_amount` decimal(14,2) NOT NULL,
  `priority` smallint(5) UNSIGNED NOT NULL DEFAULT 100,
  `is_stackable` tinyint(1) NOT NULL DEFAULT 0,
  `status` varchar(16) NOT NULL DEFAULT 'draft',
  `valid_from` datetime DEFAULT NULL,
  `valid_until` datetime DEFAULT NULL,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`discount_id`),
  UNIQUE KEY `uq_ops_discount_tenant_code` (`tenant_id`,`discount_code`),
  KEY `ix_ops_discount_lookup` (`tenant_id`,`status`,`branch_id`,`discount_type`,`product_id`),
  KEY `fk_ops_discount_branch_scope` (`branch_id`,`tenant_id`),
  KEY `fk_ops_discount_product` (`product_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `ops_documents`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `ops_documents` (
  `document_id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT,
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `destination_branch_id` bigint(20) UNSIGNED DEFAULT NULL,
  `doc_type` enum('order','sale','purchase','sale_return','purchase_return','stock_transfer','stock_adjustment') NOT NULL,
  `doc_number` varchar(50) NOT NULL,
  `request_key` varchar(80) NOT NULL,
  `doc_status` enum('draft','confirmed','posted','cancelled') NOT NULL DEFAULT 'draft',
  `order_stage` enum('new','accepted','preparing','ready','fulfilled') DEFAULT NULL,
  `source_document_id` bigint(20) UNSIGNED DEFAULT NULL,
  `customer_id` bigint(20) UNSIGNED DEFAULT NULL,
  `supplier_id` bigint(20) UNSIGNED DEFAULT NULL,
  `created_by_user_id` bigint(20) UNSIGNED DEFAULT NULL,
  `document_note` varchar(255) DEFAULT NULL,
  `subtotal_amount` decimal(14,2) NOT NULL DEFAULT 0.00,
  `item_discount_amount` decimal(14,2) NOT NULL DEFAULT 0.00,
  `bill_discount_id` bigint(20) UNSIGNED DEFAULT NULL,
  `bill_discount_amount` decimal(14,2) NOT NULL DEFAULT 0.00,
  `tax_amount` decimal(14,2) NOT NULL DEFAULT 0.00,
  `grand_total_amount` decimal(14,2) NOT NULL DEFAULT 0.00,
  `document_at` datetime NOT NULL DEFAULT current_timestamp(),
  `posted_at` datetime DEFAULT NULL,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  `record_version` bigint(20) UNSIGNED NOT NULL DEFAULT 1,
  `resource_ref` varchar(128) DEFAULT NULL,
  `client_created_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`document_id`),
  UNIQUE KEY `uq_ops_doc_branch_no` (`branch_id`,`doc_number`),
  UNIQUE KEY `uq_ops_doc_branch_request` (`branch_id`,`request_key`),
  UNIQUE KEY `uq_ops_doc_id_scope` (`document_id`,`branch_id`,`tenant_id`),
  UNIQUE KEY `uq_ops_doc_id_tenant` (`document_id`,`tenant_id`),
  KEY `ix_ops_doc_branch_time` (`tenant_id`,`branch_id`,`document_at`),
  KEY `ix_ops_doc_type_status` (`tenant_id`,`doc_type`,`doc_status`,`document_at`),
  KEY `ix_ops_doc_source` (`source_document_id`,`tenant_id`),
  KEY `ix_ops_doc_customer_scope` (`branch_id`,`customer_id`),
  KEY `ix_ops_doc_supplier_scope` (`supplier_id`,`tenant_id`),
  KEY `ix_ops_doc_creator_scope` (`created_by_user_id`,`tenant_id`),
  KEY `fk_ops_doc_branch` (`branch_id`,`tenant_id`),
  KEY `fk_ops_doc_destination` (`destination_branch_id`,`tenant_id`),
  KEY `fk_ops_doc_bill_discount` (`bill_discount_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `ops_document_items`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `ops_document_items` (
  `line_id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT,
  `document_id` bigint(20) UNSIGNED NOT NULL,
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `line_number` smallint(5) UNSIGNED NOT NULL,
  `product_id` bigint(20) UNSIGNED NOT NULL,
  `source_line_id` bigint(20) UNSIGNED DEFAULT NULL,
  `return_condition` enum('not_applicable','resellable','damaged','discard') NOT NULL DEFAULT 'not_applicable',
  `product_name_snapshot` varchar(180) NOT NULL,
  `unit_symbol_snapshot` varchar(16) NOT NULL,
  `quantity` decimal(14,3) NOT NULL,
  `unit_price` decimal(14,2) NOT NULL DEFAULT 0.00,
  `line_subtotal` decimal(14,2) NOT NULL DEFAULT 0.00,
  `discount_id` bigint(20) UNSIGNED DEFAULT NULL,
  `line_discount_amount` decimal(14,2) NOT NULL DEFAULT 0.00,
  `tax_rate_pct` decimal(7,3) NOT NULL DEFAULT 0.000,
  `line_tax_amount` decimal(14,2) NOT NULL DEFAULT 0.00,
  `line_total` decimal(14,2) NOT NULL DEFAULT 0.00,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`line_id`),
  UNIQUE KEY `uq_ops_item_doc_line` (`document_id`,`line_number`),
  UNIQUE KEY `uq_ops_item_id_tenant` (`line_id`,`tenant_id`),
  UNIQUE KEY `uq_ops_item_id_doc_tenant` (`line_id`,`document_id`,`tenant_id`),
  KEY `ix_ops_item_doc_scope` (`document_id`,`branch_id`,`tenant_id`),
  KEY `ix_ops_item_branch_product` (`branch_id`,`product_id`),
  KEY `ix_ops_item_source` (`source_line_id`,`tenant_id`),
  KEY `ix_ops_item_discount` (`discount_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `ops_document_steps`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `ops_document_steps` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `step_kind` varchar(64) NOT NULL,
  `source_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `previous_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `party_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `resource_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `staff_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `counterparty_ref` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `state` varchar(64) NOT NULL,
  `document_no` varchar(255) DEFAULT NULL,
  `request_key` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `occurred_at_ms` bigint(20) NOT NULL,
  `due_at_ms` bigint(20) DEFAULT NULL,
  `completed_at_ms` bigint(20) DEFAULT NULL,
  `charge_paise` bigint(20) DEFAULT NULL CHECK (`charge_paise` >= 0),
  `note` longtext DEFAULT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  UNIQUE KEY `branch_id_2` (`branch_id`,`request_key`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `branch_id_3` (`branch_id`,`previous_uid`),
  KEY `ix_ops_document_steps_1` (`branch_id`,`step_kind`,`state`,`occurred_at_ms`),
  KEY `ix_ops_document_steps_2` (`branch_id`,`source_uid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `ops_evidence_links`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `ops_evidence_links` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `entity_kind` varchar(64) NOT NULL,
  `entity_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `media_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `purpose` varchar(64) NOT NULL,
  `object_key` varchar(255) NOT NULL,
  `sha256` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `byte_count` bigint(20) NOT NULL CHECK (`byte_count` >= 0),
  `mime_type` varchar(64) NOT NULL,
  `display_order` bigint(20) DEFAULT NULL CHECK (`display_order` >= 0),
  `is_primary` tinyint(4) DEFAULT NULL CHECK (`is_primary` in (0,1)),
  `width_px` bigint(20) DEFAULT NULL CHECK (`width_px` >= 0),
  `height_px` bigint(20) DEFAULT NULL CHECK (`height_px` >= 0),
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  UNIQUE KEY `branch_id_2` (`branch_id`,`entity_kind`,`entity_uid`,`media_uid`,`purpose`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `ix_ops_evidence_links_1` (`branch_id`,`media_uid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `ops_replica_log`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `ops_replica_log` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `installation_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `local_seq` bigint(20) NOT NULL CHECK (`local_seq` > 0),
  `aggregate_kind` varchar(64) NOT NULL,
  `aggregate_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `actor_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `policy_revision` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `base_revision` bigint(20) NOT NULL CHECK (`base_revision` >= 0),
  `result_revision` bigint(20) DEFAULT NULL CHECK (`result_revision` >= 0),
  `result_code` varchar(64) NOT NULL,
  `request_hash` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `change_seq` bigint(20) DEFAULT NULL CHECK (`change_seq` > 0),
  `event_body` longtext DEFAULT NULL,
  `processed_ms` bigint(20) NOT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  UNIQUE KEY `branch_id_2` (`branch_id`,`installation_uid`,`local_seq`),
  UNIQUE KEY `branch_id_3` (`branch_id`,`change_seq`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `ix_ops_replica_log_1` (`branch_id`,`aggregate_kind`,`aggregate_uid`),
  KEY `ix_ops_replica_log_2` (`branch_id`,`processed_ms`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `ops_revision_audit`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `ops_revision_audit` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `aggregate_kind` varchar(64) NOT NULL,
  `aggregate_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `rev_no` bigint(20) NOT NULL CHECK (`rev_no` > 0),
  `actor_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `device_ref` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `operation_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `event_ms` bigint(20) NOT NULL,
  `before_patch` longtext DEFAULT NULL,
  `after_patch` longtext NOT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  UNIQUE KEY `branch_id_2` (`branch_id`,`aggregate_kind`,`aggregate_uid`,`rev_no`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `ix_ops_revision_audit_1` (`branch_id`,`operation_uid`),
  KEY `ix_ops_revision_audit_2` (`branch_id`,`event_ms`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `ops_schedules`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `ops_schedules` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `source_kind` varchar(64) NOT NULL,
  `source_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `cadence` varchar(64) NOT NULL,
  `timezone_name` varchar(64) NOT NULL,
  `start_ms` bigint(20) NOT NULL,
  `next_due_ms` bigint(20) NOT NULL,
  `end_ms` bigint(20) DEFAULT NULL,
  `last_cycle_key` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `state` varchar(64) NOT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `ix_ops_schedules_1` (`branch_id`,`state`,`next_due_ms`),
  KEY `ix_ops_schedules_2` (`branch_id`,`source_kind`,`source_uid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `ops_step_lines`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `ops_step_lines` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `step_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `line_no` bigint(20) NOT NULL CHECK (`line_no` > 0),
  `item_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `source_line_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `qty_milli` bigint(20) NOT NULL CHECK (`qty_milli` > 0),
  `accepted_milli` bigint(20) DEFAULT NULL CHECK (`accepted_milli` >= 0),
  `rejected_milli` bigint(20) DEFAULT NULL CHECK (`rejected_milli` >= 0),
  `unit_price_paise` bigint(20) DEFAULT NULL CHECK (`unit_price_paise` >= 0),
  `charge_paise` bigint(20) DEFAULT NULL CHECK (`charge_paise` >= 0),
  `tax_paise` bigint(20) DEFAULT NULL CHECK (`tax_paise` >= 0),
  `line_state` varchar(64) DEFAULT NULL,
  `instruction` varchar(255) DEFAULT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  UNIQUE KEY `branch_id_2` (`branch_id`,`step_uid`,`line_no`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `ix_ops_step_lines_1` (`branch_id`,`item_uid`),
  KEY `ix_ops_step_lines_2` (`branch_id`,`source_line_uid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `ops_sync_changes`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `ops_sync_changes` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `change_seq` bigint(20) UNSIGNED NOT NULL,
  `entity_type` varchar(40) NOT NULL,
  `entity_key` varchar(128) NOT NULL,
  `record_version` bigint(20) UNSIGNED DEFAULT NULL,
  `change_kind` enum('upsert','tombstone') NOT NULL,
  `origin_operation_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `changed_at` datetime NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`branch_id`,`change_seq`),
  KEY `ix_ops_sync_change_scope` (`tenant_id`,`branch_id`,`change_seq`),
  KEY `ix_ops_sync_change_origin` (`branch_id`,`origin_operation_id`),
  KEY `fk_ops_sync_change_branch` (`branch_id`,`tenant_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `ops_sync_operations`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `ops_sync_operations` (
  `operation_row_id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT,
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `device_id` bigint(20) UNSIGNED NOT NULL,
  `user_id` bigint(20) UNSIGNED NOT NULL,
  `operation_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `local_sequence` bigint(20) UNSIGNED NOT NULL,
  `request_sha256` binary(32) NOT NULL,
  `entity_type` varchar(40) NOT NULL,
  `entity_key` varchar(128) DEFAULT NULL,
  `operation_kind` enum('create','update','delete','post','reverse') NOT NULL,
  `process_status` enum('applied','conflict','rejected') NOT NULL,
  `result_code` varchar(40) NOT NULL,
  `result_entity_key` varchar(128) DEFAULT NULL,
  `last_change_seq` bigint(20) UNSIGNED DEFAULT NULL,
  `processed_at` datetime NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`operation_row_id`),
  UNIQUE KEY `uq_ops_sync_op_branch_id` (`branch_id`,`operation_id`),
  UNIQUE KEY `uq_ops_sync_op_device_seq` (`device_id`,`local_sequence`),
  KEY `ix_ops_sync_op_scope_time` (`tenant_id`,`branch_id`,`processed_at`),
  KEY `ix_ops_sync_op_device` (`device_id`,`branch_id`,`tenant_id`),
  KEY `ix_ops_sync_op_actor` (`user_id`,`tenant_id`),
  KEY `fk_ops_sync_op_branch` (`branch_id`,`tenant_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `ops_work_items`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `ops_work_items` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `source_kind` varchar(64) NOT NULL,
  `source_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `action_code` varchar(64) NOT NULL,
  `state` varchar(64) NOT NULL,
  `requested_by` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `assignee_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `peer_branch_ref` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `previous_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `reason` varchar(255) DEFAULT NULL,
  `due_at_ms` bigint(20) DEFAULT NULL,
  `decided_by` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `decided_at_ms` bigint(20) DEFAULT NULL,
  `amount_paise` bigint(20) DEFAULT NULL CHECK (`amount_paise` >= 0),
  `request_key` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  UNIQUE KEY `branch_id_2` (`branch_id`,`request_key`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `branch_id_3` (`branch_id`,`previous_uid`),
  KEY `ix_ops_work_items_1` (`branch_id`,`source_kind`,`source_uid`),
  KEY `ix_ops_work_items_2` (`branch_id`,`state`,`due_at_ms`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `org_admin_approvals`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `org_admin_approvals` (
  `approval_id` varchar(36) NOT NULL,
  `session_id` varchar(36) NOT NULL,
  `idempotency_key` varchar(36) NOT NULL,
  `request_hash` varchar(64) NOT NULL,
  `payload` text NOT NULL,
  `digest` varchar(64) NOT NULL,
  `status` varchar(16) NOT NULL,
  `code_hash` varchar(64) DEFAULT NULL,
  `phone_id` varchar(36) DEFAULT NULL,
  `attempts` int(11) NOT NULL,
  `next_attempt` bigint(20) NOT NULL,
  `expires_at` bigint(20) NOT NULL,
  `created_at` bigint(20) NOT NULL,
  `result` text DEFAULT NULL,
  PRIMARY KEY (`approval_id`),
  UNIQUE KEY `uq_admin_idempotency` (`session_id`,`idempotency_key`),
  KEY `phone_id` (`phone_id`),
  KEY `ix_admin_approvals_pending` (`status`,`expires_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `org_admin_audit_logs`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `org_admin_audit_logs` (
  `audit_id` varchar(36) NOT NULL,
  `session_id` varchar(36) DEFAULT NULL,
  `installation_id` varchar(36) DEFAULT NULL,
  `event` varchar(60) NOT NULL,
  `target_id` varchar(80) DEFAULT NULL,
  `outcome` varchar(16) NOT NULL,
  `request_id` varchar(24) DEFAULT NULL,
  `created_at` bigint(20) NOT NULL,
  PRIMARY KEY (`audit_id`),
  KEY `ix_admin_audit_time` (`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `org_admin_browser_challenges`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `org_admin_browser_challenges` (
  `login_id` varchar(36) NOT NULL,
  `binding_hash` varchar(64) NOT NULL,
  `csrf_hash` varchar(64) NOT NULL,
  `metadata` varchar(240) NOT NULL,
  `status` varchar(16) NOT NULL,
  `code_hash` varchar(64) DEFAULT NULL,
  `phone_id` varchar(36) DEFAULT NULL,
  `attempts` int(11) NOT NULL,
  `next_attempt` bigint(20) NOT NULL,
  `expires_at` bigint(20) NOT NULL,
  `created_at` bigint(20) NOT NULL,
  PRIMARY KEY (`login_id`),
  KEY `phone_id` (`phone_id`),
  KEY `ix_admin_logins_pending` (`status`,`expires_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `org_admin_devices`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `org_admin_devices` (
  `installation_id` varchar(36) NOT NULL,
  `admin_id` int(11) NOT NULL,
  `public_key` blob NOT NULL,
  `fingerprint` varchar(64) NOT NULL,
  `label` varchar(80) NOT NULL,
  `status` varchar(16) NOT NULL,
  `created_at` bigint(20) NOT NULL,
  `revoked_at` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`installation_id`),
  UNIQUE KEY `fingerprint` (`fingerprint`),
  KEY `admin_id` (`admin_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `org_admin_pos_secret_requests`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `org_admin_pos_secret_requests` (
  `request_id` varchar(36) NOT NULL,
  `session_id` varchar(36) NOT NULL,
  `device_id` bigint(20) NOT NULL,
  `tenant_id` bigint(20) NOT NULL,
  `branch_id` bigint(20) NOT NULL,
  `user_id` bigint(20) NOT NULL,
  `role_code` varchar(32) NOT NULL,
  `status` varchar(16) NOT NULL,
  `code_hash` varchar(64) DEFAULT NULL,
  `phone_id` varchar(36) DEFAULT NULL,
  `attempts` int(11) NOT NULL DEFAULT 0,
  `next_attempt` bigint(20) NOT NULL DEFAULT 0,
  `expires_at` bigint(20) NOT NULL,
  `created_at` bigint(20) NOT NULL,
  `confirmed_at` bigint(20) DEFAULT NULL,
  `consumed_at` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`request_id`),
  KEY `ix_admin_pos_secret_pending` (`status`,`expires_at`),
  KEY `ix_admin_pos_secret_session` (`session_id`,`status`),
  KEY `fk_admin_pos_secret_phone` (`phone_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `org_admin_rate_limits`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `org_admin_rate_limits` (
  `bucket` varchar(64) NOT NULL,
  `window_start` bigint(20) NOT NULL,
  `count` int(11) NOT NULL,
  PRIMARY KEY (`bucket`),
  KEY `ix_admin_rates_window` (`window_start`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `org_admin_record_versions`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `org_admin_record_versions` (
  `resource_key` varchar(160) NOT NULL,
  `revision` bigint(20) NOT NULL,
  PRIMARY KEY (`resource_key`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `org_admin_sessions`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `org_admin_sessions` (
  `session_id` varchar(36) NOT NULL,
  `admin_id` int(11) NOT NULL,
  `installation_id` varchar(36) NOT NULL,
  `kind` varchar(10) NOT NULL,
  `token_hash` varchar(64) NOT NULL,
  `csrf_hash` varchar(64) NOT NULL,
  `metadata` varchar(240) NOT NULL,
  `created_at` bigint(20) NOT NULL,
  `last_seen` bigint(20) NOT NULL,
  `expires_at` bigint(20) NOT NULL,
  `revoked_at` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`session_id`),
  UNIQUE KEY `token_hash` (`token_hash`),
  KEY `admin_id` (`admin_id`),
  KEY `ix_admin_sessions_expiry` (`expires_at`),
  KEY `ix_admin_sessions_phone` (`installation_id`,`revoked_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `org_admin_signing_challenges`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `org_admin_signing_challenges` (
  `challenge_id` varchar(36) NOT NULL,
  `installation_id` varchar(36) NOT NULL,
  `session_id` varchar(36) DEFAULT NULL,
  `action` varchar(40) NOT NULL,
  `target_id` varchar(36) NOT NULL,
  `payload` text NOT NULL,
  `expires_at` bigint(20) NOT NULL,
  `consumed_at` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`challenge_id`),
  KEY `installation_id` (`installation_id`),
  KEY `ix_admin_challenges_expiry` (`expires_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `org_audit_logs`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `org_audit_logs` (
  `audit_id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT,
  `tenant_id` bigint(20) UNSIGNED DEFAULT NULL,
  `branch_id` bigint(20) UNSIGNED DEFAULT NULL,
  `actor_user_id` bigint(20) UNSIGNED DEFAULT NULL,
  `device_id` bigint(20) UNSIGNED DEFAULT NULL,
  `event_code` varchar(40) NOT NULL,
  `outcome` varchar(12) NOT NULL,
  `reason_code` varchar(32) DEFAULT NULL,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`audit_id`),
  KEY `ix_org_audit_created` (`created_at`),
  KEY `ix_org_audit_branch_time` (`branch_id`,`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `org_auth_sessions`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `org_auth_sessions` (
  `session_id` char(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `user_id` bigint(20) UNSIGNED NOT NULL,
  `device_id` bigint(20) UNSIGNED NOT NULL,
  `current_refresh_hash` binary(32) NOT NULL,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `refresh_expires_at` datetime NOT NULL,
  `session_expires_at` datetime NOT NULL,
  `last_rotated_at` datetime DEFAULT NULL,
  `revoked_at` datetime DEFAULT NULL,
  PRIMARY KEY (`session_id`),
  UNIQUE KEY `uq_org_auth_refresh_hash` (`current_refresh_hash`),
  KEY `ix_org_auth_device_scope` (`device_id`,`branch_id`,`tenant_id`),
  KEY `ix_org_auth_user_scope` (`user_id`,`tenant_id`),
  KEY `ix_org_auth_expiry` (`session_expires_at`),
  KEY `ix_org_auth_refresh_expiry` (`refresh_expires_at`),
  KEY `ix_org_auth_created` (`created_at`),
  KEY `fk_org_auth_branch` (`branch_id`,`tenant_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `org_branch_feature_overrides`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `org_branch_feature_overrides` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `feature_id` smallint(5) UNSIGNED NOT NULL,
  `is_enabled` tinyint(1) NOT NULL DEFAULT 0,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`branch_id`,`feature_id`),
  KEY `fk_bfo_branch` (`branch_id`,`tenant_id`),
  KEY `fk_bfo_feature` (`feature_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `org_branch_module_overrides`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `org_branch_module_overrides` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `module_code` varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `is_enabled` tinyint(1) NOT NULL DEFAULT 0,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`branch_id`,`module_code`),
  KEY `idx_bmo_tenant_branch` (`tenant_id`,`branch_id`),
  KEY `fk_bmo_branch` (`branch_id`,`tenant_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `org_branch_usage`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `org_branch_usage` (
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `db_used_bytes` bigint(20) UNSIGNED NOT NULL DEFAULT 0,
  `media_used_bytes` bigint(20) UNSIGNED NOT NULL DEFAULT 0,
  `media_file_count` bigint(20) UNSIGNED NOT NULL DEFAULT 0,
  `measured_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`branch_id`),
  KEY `fk_org_usage_branch_scope` (`branch_id`,`tenant_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `org_devices`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `org_devices` (
  `device_id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT,
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `license_id` bigint(20) UNSIGNED NOT NULL,
  `install_key_digest` binary(32) NOT NULL,
  `platform` varchar(24) NOT NULL,
  `device_label` varchar(80) DEFAULT NULL,
  `status` varchar(16) NOT NULL DEFAULT 'active',
  `activated_at` datetime NOT NULL DEFAULT current_timestamp(),
  `last_verified_at` datetime DEFAULT NULL,
  `revoked_at` datetime DEFAULT NULL,
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  `device_public_key_spki` varbinary(512) DEFAULT NULL,
  `device_key_algorithm` varchar(24) DEFAULT NULL,
  `device_key_registered_at` datetime DEFAULT NULL,
  `activation_claimed_at` datetime DEFAULT NULL,
  `installation_instance_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `activation_request_id` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `replaces_device_id` bigint(20) UNSIGNED DEFAULT NULL,
  PRIMARY KEY (`device_id`),
  UNIQUE KEY `uq_org_dev_branch_install` (`branch_id`,`install_key_digest`),
  UNIQUE KEY `uq_org_dev_scope` (`device_id`,`branch_id`,`tenant_id`),
  KEY `ix_org_dev_license_status` (`license_id`,`status`),
  KEY `fk_org_dev_license_scope` (`license_id`,`branch_id`,`tenant_id`),
  KEY `ix_org_devices_replacement` (`replaces_device_id`,`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `org_device_sqlite_keys`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `org_device_sqlite_keys` (
  `device_id` bigint(20) UNSIGNED NOT NULL,
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `wrapped_key` varbinary(128) NOT NULL,
  `key_fingerprint` binary(32) NOT NULL,
  `wrap_version` smallint(5) UNSIGNED NOT NULL DEFAULT 1,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  PRIMARY KEY (`device_id`),
  KEY `ix_org_dsk_scope` (`tenant_id`,`branch_id`),
  KEY `fk_org_dsk_device_scope` (`device_id`,`branch_id`,`tenant_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `org_features`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `org_features` (
  `feature_id` smallint(5) UNSIGNED NOT NULL AUTO_INCREMENT,
  `feature_code` varchar(64) NOT NULL,
  `feature_name` varchar(100) NOT NULL,
  `feature_group` varchar(32) NOT NULL,
  `module_id` int(10) UNSIGNED DEFAULT NULL,
  `is_system_owner_only` tinyint(1) NOT NULL DEFAULT 0,
  `status` varchar(16) NOT NULL DEFAULT 'active',
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  `min_plan_level` tinyint(3) UNSIGNED NOT NULL DEFAULT 1 COMMENT 'Minimum plan tier: 1 Mini, 2 Silver, 3 Gold, 4 Diamond',
  PRIMARY KEY (`feature_id`),
  UNIQUE KEY `uq_org_feature_code` (`feature_code`),
  KEY `idx_org_features_module` (`module_id`,`feature_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `org_licenses`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `org_licenses` (
  `license_id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT,
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `plan_id` smallint(5) UNSIGNED NOT NULL,
  `activation_key_digest` binary(32) NOT NULL,
  `activation_key_wrapped` varbinary(128) DEFAULT NULL,
  `status` varchar(16) NOT NULL DEFAULT 'draft',
  `valid_from` datetime DEFAULT NULL,
  `valid_until` datetime DEFAULT NULL,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`license_id`),
  UNIQUE KEY `uq_org_license_branch` (`branch_id`),
  UNIQUE KEY `uq_org_license_key` (`activation_key_digest`),
  UNIQUE KEY `uq_org_license_scope` (`license_id`,`branch_id`,`tenant_id`),
  KEY `ix_org_license_plan` (`plan_id`),
  KEY `fk_org_license_branch_scope` (`branch_id`,`tenant_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `org_modules`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `org_modules` (
  `module_id` int(10) UNSIGNED NOT NULL AUTO_INCREMENT,
  `module_code` varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `module_key` varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `module_title` varchar(120) NOT NULL,
  `feature_group` varchar(120) NOT NULL,
  `group_key` varchar(48) NOT NULL,
  `icon_key` varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
  `display_order` smallint(5) UNSIGNED NOT NULL DEFAULT 999,
  `status` varchar(16) NOT NULL DEFAULT 'active',
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`module_id`),
  UNIQUE KEY `uq_org_modules_code` (`module_code`),
  UNIQUE KEY `uq_org_modules_key` (`module_key`),
  UNIQUE KEY `uq_org_modules_group` (`feature_group`),
  KEY `idx_org_modules_menu` (`status`,`display_order`,`module_key`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `org_plans`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `org_plans` (
  `plan_id` smallint(5) UNSIGNED NOT NULL AUTO_INCREMENT,
  `plan_code` varchar(20) NOT NULL,
  `plan_name` varchar(40) NOT NULL,
  `device_limit` smallint(5) UNSIGNED NOT NULL,
  `db_storage_limit_bytes` bigint(20) UNSIGNED DEFAULT NULL,
  `media_storage_limit_bytes` bigint(20) UNSIGNED DEFAULT NULL,
  `media_file_limit` int(10) UNSIGNED DEFAULT NULL,
  `status` varchar(16) NOT NULL DEFAULT 'active',
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`plan_id`),
  UNIQUE KEY `uq_org_plan_code` (`plan_code`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `org_plan_entitlements`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `org_plan_entitlements` (
  `plan_id` smallint(5) UNSIGNED NOT NULL,
  `feature_id` smallint(5) UNSIGNED NOT NULL,
  `is_enabled` tinyint(1) NOT NULL DEFAULT 0,
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`plan_id`,`feature_id`),
  KEY `fk_org_pe_feature` (`feature_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `org_platform_admins`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `org_platform_admins` (
  `admin_id` int(11) NOT NULL,
  `status` varchar(16) NOT NULL,
  `schema_version` int(11) NOT NULL,
  `created_at` bigint(20) NOT NULL,
  PRIMARY KEY (`admin_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `org_staff_attendance`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `org_staff_attendance` (
  `attendance_id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT,
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `user_id` bigint(20) UNSIGNED NOT NULL,
  `shift_date` date NOT NULL,
  `clock_in_at` datetime NOT NULL,
  `clock_out_at` datetime DEFAULT NULL,
  `attendance_status` enum('open','closed','void') NOT NULL DEFAULT 'open',
  `attendance_note` varchar(255) DEFAULT NULL,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  `replica_shift_uid` varchar(128) DEFAULT NULL,
  `punch_method` varchar(64) DEFAULT NULL,
  `proof_ref` varchar(128) DEFAULT NULL,
  PRIMARY KEY (`attendance_id`),
  KEY `ix_org_att_staff_date` (`tenant_id`,`user_id`,`shift_date`),
  KEY `ix_org_att_branch_date` (`tenant_id`,`branch_id`,`shift_date`),
  KEY `fk_org_att_branch` (`branch_id`,`tenant_id`),
  KEY `fk_org_att_staff` (`user_id`,`tenant_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `org_staff_profiles`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `org_staff_profiles` (
  `user_id` bigint(20) UNSIGNED NOT NULL,
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `display_name` varchar(140) NOT NULL,
  `phone_e164` varchar(20) DEFAULT NULL,
  `joined_on` date DEFAULT NULL,
  `employment_type` enum('full_time','part_time','contract','temporary') NOT NULL DEFAULT 'full_time',
  `employment_status` enum('active','on_leave','inactive') NOT NULL DEFAULT 'active',
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`user_id`),
  UNIQUE KEY `uq_org_staff_profile_scope` (`user_id`,`tenant_id`),
  KEY `ix_org_staff_tenant_status` (`tenant_id`,`employment_status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `org_tenants`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `org_tenants` (
  `branch_id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT,
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `tenant_code` varchar(40) NOT NULL DEFAULT '',
  `tenant_name` varchar(120) NOT NULL,
  `business_type` varchar(40) NOT NULL DEFAULT 'other',
  `tenant_status` varchar(16) NOT NULL DEFAULT 'pending',
  `branch_code` varchar(40) NOT NULL DEFAULT '',
  `branch_name` varchar(120) NOT NULL,
  `branch_status` varchar(16) NOT NULL DEFAULT 'active',
  `timezone_name` varchar(64) NOT NULL DEFAULT 'Asia/Kolkata',
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  `sync_revision` bigint(20) UNSIGNED NOT NULL DEFAULT 0,
  `replica_epoch` char(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
  `replica_floor_seq` bigint(20) UNSIGNED DEFAULT NULL,
  `replica_head_seq` bigint(20) UNSIGNED DEFAULT NULL,
  PRIMARY KEY (`branch_id`),
  UNIQUE KEY `uq_org_tenant_branch` (`tenant_id`,`branch_code`),
  UNIQUE KEY `uq_org_branch_tenant` (`branch_id`,`tenant_id`),
  KEY `ix_org_tenant_id` (`tenant_id`),
  KEY `ix_org_tenant_code` (`tenant_code`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `org_tenant_role_permissions`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `org_tenant_role_permissions` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL DEFAULT 0,
  `user_id` bigint(20) UNSIGNED NOT NULL DEFAULT 0,
  `role_code` enum('employee','senior_employee','manager') NOT NULL,
  `feature_id` smallint(5) UNSIGNED NOT NULL,
  `is_allowed` tinyint(1) NOT NULL DEFAULT 0,
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`tenant_id`,`branch_id`,`user_id`,`role_code`,`feature_id`),
  KEY `fk_org_trp_feature` (`feature_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `org_users`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `org_users` (
  `user_id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT,
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `email` varchar(191) NOT NULL,
  `password_hash` varchar(255) NOT NULL,
  `status` varchar(16) NOT NULL DEFAULT 'active',
  `failed_logins` smallint(5) UNSIGNED NOT NULL DEFAULT 0,
  `locked_until` datetime DEFAULT NULL,
  `last_login_at` datetime DEFAULT NULL,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`user_id`),
  UNIQUE KEY `uq_org_user_tenant_email` (`tenant_id`,`email`),
  UNIQUE KEY `uq_org_user_scope` (`user_id`,`tenant_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `org_user_branches`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `org_user_branches` (
  `assignment_id` bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT,
  `user_id` bigint(20) UNSIGNED NOT NULL,
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `role_code` enum('employee','senior_employee','manager','owner') NOT NULL,
  `status` varchar(16) NOT NULL DEFAULT 'active',
  `access_from` datetime NOT NULL,
  `access_until` datetime DEFAULT NULL,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`assignment_id`),
  UNIQUE KEY `uq_org_ub_start` (`user_id`,`branch_id`,`access_from`),
  KEY `ix_org_ub_branch_period` (`branch_id`,`status`,`access_from`,`access_until`),
  KEY `fk_org_ub_user_scope` (`user_id`,`tenant_id`),
  KEY `fk_org_ub_branch_scope` (`branch_id`,`tenant_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `rpt_definitions`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `rpt_definitions` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `owner_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `name` varchar(255) NOT NULL,
  `spec_version` bigint(20) NOT NULL CHECK (`spec_version` > 0),
  `definition_json` longtext NOT NULL,
  `state` varchar(64) NOT NULL,
  `output_format` varchar(64) NOT NULL,
  `schedule_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  UNIQUE KEY `branch_id_2` (`branch_id`,`owner_uid`,`name`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `branch_id_3` (`branch_id`,`schedule_uid`),
  KEY `ix_report_definitions_1` (`branch_id`,`owner_uid`,`state`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `sup_catalog_lines`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `sup_catalog_lines` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `party_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `item_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `offer_ref` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `pack_milli` bigint(20) NOT NULL CHECK (`pack_milli` > 0),
  `min_milli` bigint(20) NOT NULL CHECK (`min_milli` > 0),
  `unit_price_paise` bigint(20) NOT NULL CHECK (`unit_price_paise` >= 0),
  `freight_paise` bigint(20) DEFAULT NULL CHECK (`freight_paise` >= 0),
  `tax_paise` bigint(20) DEFAULT NULL CHECK (`tax_paise` >= 0),
  `lead_days` bigint(20) DEFAULT NULL CHECK (`lead_days` >= 0),
  `valid_from_ms` bigint(20) NOT NULL,
  `valid_to_ms` bigint(20) DEFAULT NULL,
  `state` varchar(64) NOT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  UNIQUE KEY `branch_id_2` (`branch_id`,`party_uid`,`item_uid`,`offer_ref`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `ix_supplier_catalog_lines_1` (`branch_id`,`item_uid`,`state`),
  KEY `ix_supplier_catalog_lines_2` (`branch_id`,`party_uid`,`valid_from_ms`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `syn_replica_checkpoints`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `syn_replica_checkpoints` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `installation_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `stream_key` varchar(64) NOT NULL,
  `filter_version` bigint(20) NOT NULL CHECK (`filter_version` > 0),
  `epoch` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `applied_seq` bigint(20) NOT NULL CHECK (`applied_seq` >= 0),
  `snapshot_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `confirmed_ms` bigint(20) DEFAULT NULL,
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  UNIQUE KEY `branch_id_2` (`branch_id`,`installation_uid`,`stream_key`,`filter_version`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `ix_replica_checkpoints_1` (`branch_id`,`stream_key`,`applied_seq`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: `syn_replica_identity`
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `syn_replica_identity` (
  `tenant_id` bigint(20) UNSIGNED NOT NULL,
  `branch_id` bigint(20) UNSIGNED NOT NULL,
  `record_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (octet_length(`record_uid`) between 1 and 128),
  `entity_kind` varchar(64) NOT NULL,
  `entity_uid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `host_key` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL,
  `server_revision` bigint(20) NOT NULL CHECK (`server_revision` >= 0),
  `record_version` bigint(20) NOT NULL DEFAULT 1 CHECK (`record_version` > 0),
  `modified_at_ms` bigint(20) NOT NULL,
  `deleted_at_ms` bigint(20) DEFAULT NULL,
  PRIMARY KEY (`branch_id`,`record_uid`),
  UNIQUE KEY `branch_id_2` (`branch_id`,`entity_kind`,`entity_uid`),
  UNIQUE KEY `branch_id_3` (`branch_id`,`entity_kind`,`host_key`),
  KEY `branch_id` (`branch_id`,`tenant_id`),
  KEY `ix_replica_identity_1` (`branch_id`,`entity_kind`,`server_revision`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================================
-- FOREIGN KEY CONSTRAINTS
-- ============================================================================

ALTER TABLE `ana_branch_daily_summary`
  ADD CONSTRAINT `fk_ana_daily_branch_scope` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`);

ALTER TABLE `crd_allocations`
  ADD CONSTRAINT `crd_allocations_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`),
  ADD CONSTRAINT `crd_allocations_ibfk_2` FOREIGN KEY (`branch_id`,`obligation_uid`) REFERENCES `crd_obligations` (`branch_id`, `record_uid`),
  ADD CONSTRAINT `crd_allocations_ibfk_3` FOREIGN KEY (`branch_id`,`reversal_of`) REFERENCES `crd_allocations` (`branch_id`, `record_uid`),
  ADD CONSTRAINT `crd_allocations_ibfk_4` FOREIGN KEY (`branch_id`,`approval_uid`) REFERENCES `ops_work_items` (`branch_id`, `record_uid`);

ALTER TABLE `crd_obligations`
  ADD CONSTRAINT `crd_obligations_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`);

ALTER TABLE `crm_groups`
  ADD CONSTRAINT `crm_groups_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`);

ALTER TABLE `crm_group_members`
  ADD CONSTRAINT `crm_group_members_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`),
  ADD CONSTRAINT `crm_group_members_ibfk_2` FOREIGN KEY (`branch_id`,`group_uid`) REFERENCES `crm_groups` (`branch_id`, `record_uid`);

ALTER TABLE `crm_interactions`
  ADD CONSTRAINT `crm_interactions_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`);

ALTER TABLE `crm_reward_entries`
  ADD CONSTRAINT `crm_reward_entries_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`),
  ADD CONSTRAINT `crm_reward_entries_ibfk_2` FOREIGN KEY (`branch_id`,`reversal_of`) REFERENCES `crm_reward_entries` (`branch_id`, `record_uid`);

ALTER TABLE `fin_budgets`
  ADD CONSTRAINT `fin_budgets_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`),
  ADD CONSTRAINT `fin_budgets_ibfk_2` FOREIGN KEY (`branch_id`,`approval_uid`) REFERENCES `ops_work_items` (`branch_id`, `record_uid`);

ALTER TABLE `fin_cash_entries`
  ADD CONSTRAINT `fk_fin_ce_expense` FOREIGN KEY (`source_expense_id`,`branch_id`,`tenant_id`) REFERENCES `fin_expenses` (`expense_id`, `branch_id`, `tenant_id`),
  ADD CONSTRAINT `fk_fin_ce_payment` FOREIGN KEY (`source_payment_id`,`branch_id`,`tenant_id`) REFERENCES `fin_payments` (`payment_id`, `branch_id`, `tenant_id`),
  ADD CONSTRAINT `fk_fin_ce_session` FOREIGN KEY (`session_id`,`branch_id`,`tenant_id`) REFERENCES `fin_cash_sessions` (`session_id`, `branch_id`, `tenant_id`),
  ADD CONSTRAINT `fk_fin_ce_user` FOREIGN KEY (`entered_by_user_id`,`tenant_id`) REFERENCES `org_users` (`user_id`, `tenant_id`);

ALTER TABLE `fin_cash_sessions`
  ADD CONSTRAINT `fk_fin_cs_branch` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`),
  ADD CONSTRAINT `fk_fin_cs_close_user` FOREIGN KEY (`closed_by_user_id`,`tenant_id`) REFERENCES `org_users` (`user_id`, `tenant_id`),
  ADD CONSTRAINT `fk_fin_cs_open_user` FOREIGN KEY (`opened_by_user_id`,`tenant_id`) REFERENCES `org_users` (`user_id`, `tenant_id`);

ALTER TABLE `fin_document_allocations`
  ADD CONSTRAINT `fk_fin_alloc_source` FOREIGN KEY (`source_document_id`,`branch_id`,`tenant_id`) REFERENCES `ops_documents` (`document_id`, `branch_id`, `tenant_id`),
  ADD CONSTRAINT `fk_fin_alloc_target` FOREIGN KEY (`target_document_id`,`branch_id`,`tenant_id`) REFERENCES `ops_documents` (`document_id`, `branch_id`, `tenant_id`),
  ADD CONSTRAINT `fk_fin_alloc_user` FOREIGN KEY (`allocated_by_user_id`,`tenant_id`) REFERENCES `org_users` (`user_id`, `tenant_id`);

ALTER TABLE `fin_expenses`
  ADD CONSTRAINT `fk_fin_exp_branch` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`),
  ADD CONSTRAINT `fk_fin_exp_created_by` FOREIGN KEY (`created_by_user_id`,`tenant_id`) REFERENCES `org_users` (`user_id`, `tenant_id`);

ALTER TABLE `fin_payments`
  ADD CONSTRAINT `fk_fin_pay_document` FOREIGN KEY (`document_id`,`branch_id`,`tenant_id`) REFERENCES `ops_documents` (`document_id`, `branch_id`, `tenant_id`);

ALTER TABLE `fin_standalone_settlements`
  ADD CONSTRAINT `fin_standalone_settlements_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`);

ALTER TABLE `hrm_staff_leave_entries`
  ADD CONSTRAINT `hrm_staff_leave_entries_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`),
  ADD CONSTRAINT `hrm_staff_leave_entries_ibfk_2` FOREIGN KEY (`branch_id`,`approval_uid`) REFERENCES `ops_work_items` (`branch_id`, `record_uid`);

ALTER TABLE `hrm_staff_pay_lines`
  ADD CONSTRAINT `hrm_staff_pay_lines_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`),
  ADD CONSTRAINT `hrm_staff_pay_lines_ibfk_2` FOREIGN KEY (`branch_id`,`approval_uid`) REFERENCES `ops_work_items` (`branch_id`, `record_uid`);

ALTER TABLE `hrm_staff_shifts`
  ADD CONSTRAINT `hrm_staff_shifts_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`),
  ADD CONSTRAINT `hrm_staff_shifts_ibfk_2` FOREIGN KEY (`branch_id`,`parent_uid`) REFERENCES `hrm_staff_shifts` (`branch_id`, `record_uid`),
  ADD CONSTRAINT `hrm_staff_shifts_ibfk_3` FOREIGN KEY (`branch_id`,`request_uid`) REFERENCES `ops_work_items` (`branch_id`, `record_uid`);

ALTER TABLE `inv_stock_balances`
  ADD CONSTRAINT `fk_inv_balance_branch` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`),
  ADD CONSTRAINT `fk_inv_balance_product` FOREIGN KEY (`branch_id`,`product_id`) REFERENCES `mst_branch_products` (`branch_id`, `product_id`);

ALTER TABLE `inv_stock_cost_entries`
  ADD CONSTRAINT `inv_stock_cost_entries_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`);

ALTER TABLE `inv_stock_movements`
  ADD CONSTRAINT `fk_inv_move_branch` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`),
  ADD CONSTRAINT `fk_inv_move_branch_product` FOREIGN KEY (`branch_id`,`product_id`) REFERENCES `mst_branch_products` (`branch_id`, `product_id`),
  ADD CONSTRAINT `fk_inv_move_line` FOREIGN KEY (`document_line_id`,`document_id`,`tenant_id`) REFERENCES `ops_document_items` (`line_id`, `document_id`, `tenant_id`);

ALTER TABLE `inv_stock_reservations`
  ADD CONSTRAINT `inv_stock_reservations_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`);

ALTER TABLE `mst_branch_products`
  ADD CONSTRAINT `fk_mst_bp_branch_scope` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`),
  ADD CONSTRAINT `fk_mst_bp_product_global` FOREIGN KEY (`product_id`) REFERENCES `mst_products` (`product_id`);

ALTER TABLE `mst_categories`
  ADD CONSTRAINT `fk_mst_category_parent` FOREIGN KEY (`parent_category_id`) REFERENCES `mst_categories` (`category_id`);

ALTER TABLE `mst_customers`
  ADD CONSTRAINT `fk_mst_customer_branch_scope` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`);

ALTER TABLE `mst_images`
  ADD CONSTRAINT `fk_mst_image_category` FOREIGN KEY (`category_id`) REFERENCES `mst_categories` (`category_id`),
  ADD CONSTRAINT `fk_mst_image_product` FOREIGN KEY (`product_id`) REFERENCES `mst_products` (`product_id`);

ALTER TABLE `mst_party_contacts`
  ADD CONSTRAINT `mst_party_contacts_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`);

ALTER TABLE `mst_party_terms`
  ADD CONSTRAINT `mst_party_terms_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`),
  ADD CONSTRAINT `mst_party_terms_ibfk_2` FOREIGN KEY (`branch_id`,`approval_uid`) REFERENCES `ops_work_items` (`branch_id`, `record_uid`);

ALTER TABLE `mst_products`
  ADD CONSTRAINT `fk_mst_product_category` FOREIGN KEY (`category_id`) REFERENCES `mst_categories` (`category_id`),
  ADD CONSTRAINT `fk_mst_product_unit` FOREIGN KEY (`unit_id`) REFERENCES `mst_units` (`unit_id`);

ALTER TABLE `mst_unit_conversions`
  ADD CONSTRAINT `mst_unit_conversions_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`);

ALTER TABLE `ops_assets`
  ADD CONSTRAINT `fk_ops_asset_branch` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`),
  ADD CONSTRAINT `fk_ops_asset_supplier` FOREIGN KEY (`supplier_id`,`tenant_id`) REFERENCES `mst_suppliers` (`supplier_id`, `tenant_id`);

ALTER TABLE `ops_asset_agreements`
  ADD CONSTRAINT `ops_asset_agreements_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`);

ALTER TABLE `ops_asset_events`
  ADD CONSTRAINT `ops_asset_events_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`),
  ADD CONSTRAINT `ops_asset_events_ibfk_2` FOREIGN KEY (`branch_id`,`approval_uid`) REFERENCES `ops_work_items` (`branch_id`, `record_uid`);

ALTER TABLE `ops_asset_maintenance`
  ADD CONSTRAINT `fk_ops_maint_asset` FOREIGN KEY (`asset_id`,`branch_id`,`tenant_id`) REFERENCES `ops_assets` (`asset_id`, `branch_id`, `tenant_id`),
  ADD CONSTRAINT `fk_ops_maint_expense` FOREIGN KEY (`expense_id`,`branch_id`,`tenant_id`) REFERENCES `fin_expenses` (`expense_id`, `branch_id`, `tenant_id`);

ALTER TABLE `ops_bookings`
  ADD CONSTRAINT `ops_bookings_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`);

ALTER TABLE `ops_branch_resources`
  ADD CONSTRAINT `ops_branch_resources_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`);

ALTER TABLE `ops_branch_settings`
  ADD CONSTRAINT `ops_branch_settings_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`);

ALTER TABLE `ops_device_commands`
  ADD CONSTRAINT `fk_ops_device_commands_tenant_branch` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`);

ALTER TABLE `ops_discounts`
  ADD CONSTRAINT `fk_ops_discount_branch_scope` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`),
  ADD CONSTRAINT `fk_ops_discount_product` FOREIGN KEY (`product_id`) REFERENCES `mst_products` (`product_id`);

ALTER TABLE `ops_documents`
  ADD CONSTRAINT `fk_ops_doc_bill_discount` FOREIGN KEY (`bill_discount_id`) REFERENCES `ops_discounts` (`discount_id`),
  ADD CONSTRAINT `fk_ops_doc_branch` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`),
  ADD CONSTRAINT `fk_ops_doc_creator` FOREIGN KEY (`created_by_user_id`,`tenant_id`) REFERENCES `org_users` (`user_id`, `tenant_id`),
  ADD CONSTRAINT `fk_ops_doc_customer` FOREIGN KEY (`branch_id`,`customer_id`) REFERENCES `mst_customers` (`branch_id`, `customer_id`),
  ADD CONSTRAINT `fk_ops_doc_destination` FOREIGN KEY (`destination_branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`),
  ADD CONSTRAINT `fk_ops_doc_source` FOREIGN KEY (`source_document_id`,`tenant_id`) REFERENCES `ops_documents` (`document_id`, `tenant_id`),
  ADD CONSTRAINT `fk_ops_doc_supplier` FOREIGN KEY (`supplier_id`,`tenant_id`) REFERENCES `mst_suppliers` (`supplier_id`, `tenant_id`);

ALTER TABLE `ops_document_items`
  ADD CONSTRAINT `fk_ops_item_branch_product` FOREIGN KEY (`branch_id`,`product_id`) REFERENCES `mst_branch_products` (`branch_id`, `product_id`),
  ADD CONSTRAINT `fk_ops_item_discount` FOREIGN KEY (`discount_id`) REFERENCES `ops_discounts` (`discount_id`),
  ADD CONSTRAINT `fk_ops_item_doc` FOREIGN KEY (`document_id`,`branch_id`,`tenant_id`) REFERENCES `ops_documents` (`document_id`, `branch_id`, `tenant_id`),
  ADD CONSTRAINT `fk_ops_item_source` FOREIGN KEY (`source_line_id`,`tenant_id`) REFERENCES `ops_document_items` (`line_id`, `tenant_id`);

ALTER TABLE `ops_document_steps`
  ADD CONSTRAINT `ops_document_steps_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`),
  ADD CONSTRAINT `ops_document_steps_ibfk_2` FOREIGN KEY (`branch_id`,`previous_uid`) REFERENCES `ops_document_steps` (`branch_id`, `record_uid`);

ALTER TABLE `ops_evidence_links`
  ADD CONSTRAINT `ops_evidence_links_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`);

ALTER TABLE `ops_replica_log`
  ADD CONSTRAINT `ops_replica_log_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`);

ALTER TABLE `ops_revision_audit`
  ADD CONSTRAINT `ops_revision_audit_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`);

ALTER TABLE `ops_schedules`
  ADD CONSTRAINT `ops_schedules_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`);

ALTER TABLE `ops_step_lines`
  ADD CONSTRAINT `ops_step_lines_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`),
  ADD CONSTRAINT `ops_step_lines_ibfk_2` FOREIGN KEY (`branch_id`,`step_uid`) REFERENCES `ops_document_steps` (`branch_id`, `record_uid`);

ALTER TABLE `ops_sync_changes`
  ADD CONSTRAINT `fk_ops_sync_change_branch` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`);

ALTER TABLE `ops_sync_operations`
  ADD CONSTRAINT `fk_ops_sync_op_branch` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`),
  ADD CONSTRAINT `fk_ops_sync_op_device` FOREIGN KEY (`device_id`,`branch_id`,`tenant_id`) REFERENCES `org_devices` (`device_id`, `branch_id`, `tenant_id`),
  ADD CONSTRAINT `fk_ops_sync_op_user` FOREIGN KEY (`user_id`,`tenant_id`) REFERENCES `org_users` (`user_id`, `tenant_id`);

ALTER TABLE `ops_work_items`
  ADD CONSTRAINT `ops_work_items_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`),
  ADD CONSTRAINT `ops_work_items_ibfk_2` FOREIGN KEY (`branch_id`,`previous_uid`) REFERENCES `ops_work_items` (`branch_id`, `record_uid`);

ALTER TABLE `org_admin_approvals`
  ADD CONSTRAINT `org_admin_approvals_ibfk_1` FOREIGN KEY (`session_id`) REFERENCES `org_admin_sessions` (`session_id`),
  ADD CONSTRAINT `org_admin_approvals_ibfk_2` FOREIGN KEY (`phone_id`) REFERENCES `org_admin_devices` (`installation_id`);

ALTER TABLE `org_admin_browser_challenges`
  ADD CONSTRAINT `org_admin_browser_challenges_ibfk_1` FOREIGN KEY (`phone_id`) REFERENCES `org_admin_devices` (`installation_id`);

ALTER TABLE `org_admin_devices`
  ADD CONSTRAINT `org_admin_devices_ibfk_1` FOREIGN KEY (`admin_id`) REFERENCES `org_platform_admins` (`admin_id`);

ALTER TABLE `org_admin_pos_secret_requests`
  ADD CONSTRAINT `fk_admin_pos_secret_phone` FOREIGN KEY (`phone_id`) REFERENCES `org_admin_devices` (`installation_id`);

ALTER TABLE `org_admin_sessions`
  ADD CONSTRAINT `org_admin_sessions_ibfk_1` FOREIGN KEY (`admin_id`) REFERENCES `org_platform_admins` (`admin_id`),
  ADD CONSTRAINT `org_admin_sessions_ibfk_2` FOREIGN KEY (`installation_id`) REFERENCES `org_admin_devices` (`installation_id`);

ALTER TABLE `org_admin_signing_challenges`
  ADD CONSTRAINT `org_admin_signing_challenges_ibfk_1` FOREIGN KEY (`installation_id`) REFERENCES `org_admin_devices` (`installation_id`);

ALTER TABLE `org_auth_sessions`
  ADD CONSTRAINT `fk_org_auth_branch` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`),
  ADD CONSTRAINT `fk_org_auth_device` FOREIGN KEY (`device_id`,`branch_id`,`tenant_id`) REFERENCES `org_devices` (`device_id`, `branch_id`, `tenant_id`),
  ADD CONSTRAINT `fk_org_auth_user` FOREIGN KEY (`user_id`,`tenant_id`) REFERENCES `org_users` (`user_id`, `tenant_id`);

ALTER TABLE `org_branch_feature_overrides`
  ADD CONSTRAINT `fk_bfo_branch` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`),
  ADD CONSTRAINT `fk_bfo_feature` FOREIGN KEY (`feature_id`) REFERENCES `org_features` (`feature_id`);

ALTER TABLE `org_branch_module_overrides`
  ADD CONSTRAINT `fk_bmo_branch` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`);

ALTER TABLE `org_branch_usage`
  ADD CONSTRAINT `fk_org_usage_branch_scope` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`);

ALTER TABLE `org_devices`
  ADD CONSTRAINT `fk_org_dev_license_scope` FOREIGN KEY (`license_id`,`branch_id`,`tenant_id`) REFERENCES `org_licenses` (`license_id`, `branch_id`, `tenant_id`);

ALTER TABLE `org_device_sqlite_keys`
  ADD CONSTRAINT `fk_org_dsk_device_scope` FOREIGN KEY (`device_id`,`branch_id`,`tenant_id`) REFERENCES `org_devices` (`device_id`, `branch_id`, `tenant_id`);

ALTER TABLE `org_features`
  ADD CONSTRAINT `fk_org_features_module` FOREIGN KEY (`module_id`) REFERENCES `org_modules` (`module_id`);

ALTER TABLE `org_licenses`
  ADD CONSTRAINT `fk_org_license_branch_scope` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`),
  ADD CONSTRAINT `fk_org_license_plan` FOREIGN KEY (`plan_id`) REFERENCES `org_plans` (`plan_id`);

ALTER TABLE `org_plan_entitlements`
  ADD CONSTRAINT `fk_org_pe_feature` FOREIGN KEY (`feature_id`) REFERENCES `org_features` (`feature_id`),
  ADD CONSTRAINT `fk_org_pe_plan` FOREIGN KEY (`plan_id`) REFERENCES `org_plans` (`plan_id`);

ALTER TABLE `org_staff_attendance`
  ADD CONSTRAINT `fk_org_att_branch` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`),
  ADD CONSTRAINT `fk_org_att_staff` FOREIGN KEY (`user_id`,`tenant_id`) REFERENCES `org_staff_profiles` (`user_id`, `tenant_id`);

ALTER TABLE `org_staff_profiles`
  ADD CONSTRAINT `fk_org_staff_user` FOREIGN KEY (`user_id`,`tenant_id`) REFERENCES `org_users` (`user_id`, `tenant_id`);

ALTER TABLE `org_tenant_role_permissions`
  ADD CONSTRAINT `fk_org_trp_feature` FOREIGN KEY (`feature_id`) REFERENCES `org_features` (`feature_id`);

ALTER TABLE `org_user_branches`
  ADD CONSTRAINT `fk_org_ub_branch_scope` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`),
  ADD CONSTRAINT `fk_org_ub_user_scope` FOREIGN KEY (`user_id`,`tenant_id`) REFERENCES `org_users` (`user_id`, `tenant_id`);

ALTER TABLE `rpt_definitions`
  ADD CONSTRAINT `rpt_definitions_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`),
  ADD CONSTRAINT `rpt_definitions_ibfk_2` FOREIGN KEY (`branch_id`,`schedule_uid`) REFERENCES `ops_schedules` (`branch_id`, `record_uid`);

ALTER TABLE `sup_catalog_lines`
  ADD CONSTRAINT `sup_catalog_lines_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`);

ALTER TABLE `syn_replica_checkpoints`
  ADD CONSTRAINT `syn_replica_checkpoints_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`);

ALTER TABLE `syn_replica_identity`
  ADD CONSTRAINT `syn_replica_identity_ibfk_1` FOREIGN KEY (`branch_id`,`tenant_id`) REFERENCES `org_tenants` (`branch_id`, `tenant_id`);

-- ============================================================================
-- VIEWS
-- ============================================================================

CREATE OR REPLACE VIEW `vw_tenant_branch_plans` AS
SELECT `t`.`tenant_id` AS `tenant_id`, `t`.`tenant_code` AS `tenant_code`, `t`.`tenant_name` AS `tenant_name`, `t`.`business_type` AS `business_type`, `t`.`tenant_status` AS `tenant_status`, `t`.`branch_id` AS `branch_id`, `t`.`branch_code` AS `branch_code`, `t`.`branch_name` AS `branch_name`, `t`.`branch_status` AS `branch_status`, `l`.`license_id` AS `license_id`, `p`.`plan_id` AS `plan_id`, `p`.`plan_code` AS `plan_code`, `p`.`plan_name` AS `plan_name`, `p`.`device_limit` AS `device_limit`, `l`.`status` AS `license_status`, `l`.`valid_from` AS `valid_from`, `l`.`valid_until` AS `valid_until` FROM ((`org_tenants` `t` left join `org_licenses` `l` on(`l`.`tenant_id` = `t`.`tenant_id` and `l`.`branch_id` = `t`.`branch_id`)) left join `org_plans` `p` on(`p`.`plan_id` = `l`.`plan_id`));


-- ============================================================================
-- AUTO-CODE BEFORE INSERT TRIGGERS (Right-Sized Random Short Unique Codes)
-- Omit or pass blank '' for any code/UID -> MariaDB auto-generates cleanly.
-- Pass a custom code from Admin/POS -> preserved untouched.
--
-- Length sizing by real business volume:
--   org_tenants.tenant_code     : K + 5 chars (global, lakhs of businesses)
--   org_tenants.branch_code     : B + 2 chars (per tenant)
--   mst_categories.category_code: CAT + 4 chars (master categories)
--   mst_units.unit_code         : U + 2 chars (master units)
--   mst_products.product_code   : PRD + 6 chars (master products, crores scale)
--   mst_customers.customer_code : CUS + 5 chars (per branch)
--   mst_suppliers.supplier_code : SUP + 4 chars (per tenant)
--   fin_expenses.expense_code   : EXP + 5 chars (per branch)
--   fin_cash_sessions.drawer_code: DRW + 3 chars (per branch)
--   ops_assets.asset_code       : AST + 4 chars (per branch)
--   ops_branch_resources.resource_code: RES + 3 chars (per branch)
--   crm_groups.group_code       : GRP + 3 chars (per branch)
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

SET FOREIGN_KEY_CHECKS = 1;
