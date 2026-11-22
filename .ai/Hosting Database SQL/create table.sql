-- KALLAH POS | Manual staging draft | MariaDB 10.11 / InnoDB
-- Run on an authorized disposable copy first. Existing base schema is required.
-- Physical table naming: exactly three lowercase letters + underscore + descriptive name.
-- Compare SHOW CREATE TABLE on retry: IF NOT EXISTS cannot reconcile drift.
-- The companion architecture describes backup, ordering, verification and rollout.

-- Workflow owner. Approvals, disputes, handovers and branch-addressed requests. One step per transition with maker/checker and traceable predecessor.
CREATE TABLE IF NOT EXISTS ops_work_items (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  source_kind VARCHAR(64) NOT NULL,
  source_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  action_code VARCHAR(64) NOT NULL,
  state VARCHAR(64) NOT NULL,
  requested_by VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  assignee_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  peer_branch_ref VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  previous_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  reason VARCHAR(255),
  due_at_ms BIGINT,
  decided_by VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  decided_at_ms BIGINT,
  amount_paise BIGINT CHECK (amount_paise >= 0),
  request_key VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  UNIQUE (branch_id, request_key),
  FOREIGN KEY (branch_id, previous_uid) REFERENCES ops_work_items(branch_id, record_uid),
  CHECK (decided_by IS NULL OR decided_by <> requested_by),
  KEY ix_ops_work_items_1 (branch_id, source_kind, source_uid),
  KEY ix_ops_work_items_2 (branch_id, state, due_at_ms)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Originating module. Recurring bill, expense, service, reminder or report; one next occurrence per template. The occurrence key protects generation after reconnect.
CREATE TABLE IF NOT EXISTS ops_schedules (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  source_kind VARCHAR(64) NOT NULL,
  source_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  cadence VARCHAR(64) NOT NULL,
  timezone_name VARCHAR(64) NOT NULL,
  start_ms BIGINT NOT NULL,
  next_due_ms BIGINT NOT NULL,
  end_ms BIGINT,
  last_cycle_key VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  state VARCHAR(64) NOT NULL,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  CHECK (end_ms IS NULL OR end_ms >= start_ms),
  KEY ix_ops_schedules_1 (branch_id, state, next_due_ms),
  KEY ix_ops_schedules_2 (branch_id, source_kind, source_uid)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Purchase / Orders / Branches. RFQ, request, quote, PO, receipt, kitchen ticket, stock transfer, quotation and fulfillment stages. The stage can precede a posted document; class-specific transitions validate the state.
CREATE TABLE IF NOT EXISTS ops_document_steps (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  step_kind VARCHAR(64) NOT NULL,
  source_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  previous_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  party_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  resource_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  staff_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  counterparty_ref VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  state VARCHAR(64) NOT NULL,
  document_no VARCHAR(255),
  request_key VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  occurred_at_ms BIGINT NOT NULL,
  due_at_ms BIGINT,
  completed_at_ms BIGINT,
  charge_paise BIGINT CHECK (charge_paise >= 0),
  note LONGTEXT,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  UNIQUE (branch_id, request_key),
  FOREIGN KEY (branch_id, previous_uid) REFERENCES ops_document_steps(branch_id, record_uid),
  KEY ix_ops_document_steps_1 (branch_id, step_kind, state, occurred_at_ms),
  KEY ix_ops_document_steps_2 (branch_id, source_uid)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Parent document owner. Ordered, accepted, rejected, quoted, transferred or prepared quantities; stable source line for partial receipts, instructions and charge apportionment.
CREATE TABLE IF NOT EXISTS ops_step_lines (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  step_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  line_no BIGINT NOT NULL CHECK (line_no > 0),
  item_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  source_line_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  qty_milli BIGINT NOT NULL CHECK (qty_milli > 0),
  accepted_milli BIGINT CHECK (accepted_milli >= 0),
  rejected_milli BIGINT CHECK (rejected_milli >= 0),
  unit_price_paise BIGINT CHECK (unit_price_paise >= 0),
  charge_paise BIGINT CHECK (charge_paise >= 0),
  tax_paise BIGINT CHECK (tax_paise >= 0),
  line_state VARCHAR(64),
  instruction VARCHAR(255),
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  UNIQUE (branch_id, step_uid, line_no),
  FOREIGN KEY (branch_id, step_uid) REFERENCES ops_document_steps(branch_id, record_uid),
  CHECK (COALESCE(accepted_milli,0) + COALESCE(rejected_milli,0) <= qty_milli),
  KEY ix_ops_step_lines_1 (branch_id, item_uid),
  KEY ix_ops_step_lines_2 (branch_id, source_line_uid)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Orders. Table reservation, floor/table allocation and fulfillment contact/time window.
CREATE TABLE IF NOT EXISTS ops_bookings (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  resource_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  party_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  order_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  start_ms BIGINT NOT NULL,
  end_ms BIGINT NOT NULL,
  covers BIGINT NOT NULL CHECK (covers > 0),
  state VARCHAR(64) NOT NULL,
  contact_ref VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  CHECK (end_ms > start_ms),
  KEY ix_ops_bookings_1 (branch_id, resource_uid, start_ms),
  KEY ix_ops_bookings_2 (branch_id, state, start_ms)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Suppliers. Branch-approved supplier offer, MOQ, purchase pack, price, lead time and validity. Approved revisions are inputs to Purchase.
CREATE TABLE IF NOT EXISTS sup_catalog_lines (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  party_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  item_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  offer_ref VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  pack_milli BIGINT NOT NULL CHECK (pack_milli > 0),
  min_milli BIGINT NOT NULL CHECK (min_milli > 0),
  unit_price_paise BIGINT NOT NULL CHECK (unit_price_paise >= 0),
  freight_paise BIGINT CHECK (freight_paise >= 0),
  tax_paise BIGINT CHECK (tax_paise >= 0),
  lead_days BIGINT CHECK (lead_days >= 0),
  valid_from_ms BIGINT NOT NULL,
  valid_to_ms BIGINT,
  state VARCHAR(64) NOT NULL,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  UNIQUE (branch_id, party_uid, item_uid, offer_ref),
  CHECK (valid_to_ms IS NULL OR valid_to_ms >= valid_from_ms),
  KEY ix_supplier_catalog_lines_1 (branch_id, item_uid, state),
  KEY ix_supplier_catalog_lines_2 (branch_id, party_uid, valid_from_ms)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Customers / Suppliers. Effective branch relationship, eligibility, credit policy, credit hold, terms and tier. Retain revisions used by posted documents.
CREATE TABLE IF NOT EXISTS mst_party_terms (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  party_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  side VARCHAR(64) NOT NULL,
  valid_from_ms BIGINT NOT NULL,
  terms_days BIGINT CHECK (terms_days >= 0),
  limit_paise BIGINT CHECK (limit_paise >= 0),
  state VARCHAR(64) NOT NULL,
  tier VARCHAR(64),
  preferred_contact_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  approval_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  UNIQUE (branch_id, party_uid, side, valid_from_ms),
  FOREIGN KEY (branch_id, approval_uid) REFERENCES ops_work_items(branch_id, record_uid),
  CHECK (side IN ('CUSTOMER','SUPPLIER')),
  KEY ix_party_terms_1 (branch_id, side, state)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Customers / Suppliers. Multiple contacts and addresses, including billing, delivery and authorized supplier collector.
CREATE TABLE IF NOT EXISTS mst_party_contacts (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  party_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  contact_kind VARCHAR(64) NOT NULL,
  label VARCHAR(255),
  phone VARCHAR(255),
  email VARCHAR(255),
  address_text LONGTEXT,
  tax_ref VARCHAR(255),
  valid_from_ms BIGINT NOT NULL,
  valid_to_ms BIGINT,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  CHECK (valid_to_ms IS NULL OR valid_to_ms >= valid_from_ms),
  KEY ix_party_contacts_1 (branch_id, party_uid, contact_kind)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Customers. Branch customer groups and eligibility rules for price, loyalty and communication.
CREATE TABLE IF NOT EXISTS crm_groups (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  group_code VARCHAR(64) NOT NULL,
  name VARCHAR(255) NOT NULL,
  group_kind VARCHAR(64) NOT NULL,
  state VARCHAR(64) NOT NULL,
  rule_ref VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  UNIQUE (branch_id, group_code),
  KEY ix_crm_groups_1 (branch_id, group_kind, state)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Customers. Effective customer group assignment.
CREATE TABLE IF NOT EXISTS crm_group_members (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  group_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  party_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  start_ms BIGINT NOT NULL,
  end_ms BIGINT,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  UNIQUE (branch_id, group_uid, party_uid, start_ms),
  FOREIGN KEY (branch_id, group_uid) REFERENCES crm_groups(branch_id, record_uid),
  CHECK (end_ms IS NULL OR end_ms >= start_ms),
  KEY ix_crm_group_members_1 (branch_id, party_uid, end_ms)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Customers / Credit / Suppliers. Consent, opt-out, promise, complaint, reminder, quality feedback and follow-up evidence. Store only necessary message and contact evidence.
CREATE TABLE IF NOT EXISTS crm_interactions (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  party_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  interaction_kind VARCHAR(64) NOT NULL,
  source_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  channel VARCHAR(64),
  state VARCHAR(64) NOT NULL,
  actor_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  event_ms BIGINT NOT NULL,
  due_ms BIGINT,
  score BIGINT CHECK (score >= 0),
  amount_paise BIGINT CHECK (amount_paise >= 0),
  evidence_ref VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  note LONGTEXT,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  KEY ix_crm_interactions_1 (branch_id, party_uid, event_ms),
  KEY ix_crm_interactions_2 (branch_id, interaction_kind, state, due_ms)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Customers. Signed reward movements, reversals, redemption and expiry by program; unique source leg per award.
CREATE TABLE IF NOT EXISTS crm_reward_entries (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  party_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  program_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  source_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  entry_kind VARCHAR(64) NOT NULL,
  points_delta BIGINT NOT NULL,
  event_ms BIGINT NOT NULL,
  expires_ms BIGINT,
  reversal_of VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  UNIQUE (branch_id, program_uid, party_uid, source_uid, entry_kind),
  FOREIGN KEY (branch_id, reversal_of) REFERENCES crm_reward_entries(branch_id, record_uid),
  CHECK (points_delta <> 0),
  KEY ix_crm_reward_entries_1 (branch_id, party_uid, program_uid, event_ms)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Credit & Dues. Open item for a posted invoice, advance or credit note. Balance derives from immutable allocations; pending claims never reduce principal.
CREATE TABLE IF NOT EXISTS crd_obligations (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  party_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  side VARCHAR(64) NOT NULL,
  source_kind VARCHAR(64) NOT NULL,
  source_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  principal_paise BIGINT NOT NULL CHECK (principal_paise > 0),
  issue_ms BIGINT NOT NULL,
  due_ms BIGINT,
  original_due_ms BIGINT,
  currency VARCHAR(64) NOT NULL,
  state VARCHAR(64) NOT NULL,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  UNIQUE (branch_id, side, source_kind, source_uid),
  CHECK (side IN ('RECEIVABLE','PAYABLE')),
  KEY ix_credit_obligations_1 (branch_id, party_uid, due_ms),
  KEY ix_credit_obligations_2 (branch_id, state, due_ms)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Credit & Dues. Evidence-backed allocation or reversal against one obligation. Amount and source leg deduplicate multi-invoice split payments.
CREATE TABLE IF NOT EXISTS crd_allocations (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  obligation_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  evidence_kind VARCHAR(64) NOT NULL,
  evidence_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  leg_no BIGINT NOT NULL CHECK (leg_no > 0),
  amount_paise BIGINT NOT NULL CHECK (amount_paise > 0),
  direction VARCHAR(64) NOT NULL,
  effective_ms BIGINT NOT NULL,
  reversal_of VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  approval_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  UNIQUE (branch_id, evidence_kind, evidence_uid, leg_no),
  FOREIGN KEY (branch_id, obligation_uid) REFERENCES crd_obligations(branch_id, record_uid),
  FOREIGN KEY (branch_id, reversal_of) REFERENCES crd_allocations(branch_id, record_uid),
  FOREIGN KEY (branch_id, approval_uid) REFERENCES ops_work_items(branch_id, record_uid),
  CHECK (direction IN ('APPLY','REVERSE')),
  KEY ix_credit_allocations_1 (branch_id, obligation_uid, effective_ms)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Employees. Scheduled duty, approved swap, break or absence plan. Parent shift ties a break to its duty day.
CREATE TABLE IF NOT EXISTS hrm_staff_shifts (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  user_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  shift_kind VARCHAR(64) NOT NULL,
  start_ms BIGINT NOT NULL,
  end_ms BIGINT NOT NULL,
  state VARCHAR(64) NOT NULL,
  parent_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  request_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  paid TINYINT CHECK (paid IN (0,1)),
  timezone_name VARCHAR(64) NOT NULL,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  FOREIGN KEY (branch_id, parent_uid) REFERENCES hrm_staff_shifts(branch_id, record_uid),
  FOREIGN KEY (branch_id, request_uid) REFERENCES ops_work_items(branch_id, record_uid),
  CHECK (end_ms > start_ms),
  KEY ix_staff_shifts_1 (branch_id, user_uid, start_ms),
  KEY ix_staff_shifts_2 (branch_id, state, start_ms)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Employees. Accrual, requests, approvals and reversals in minutes; approved leave balances use only posted movements.
CREATE TABLE IF NOT EXISTS hrm_staff_leave_entries (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  user_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  leave_kind VARCHAR(64) NOT NULL,
  source_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  entry_kind VARCHAR(64) NOT NULL,
  minutes_delta BIGINT NOT NULL,
  start_ms BIGINT NOT NULL,
  end_ms BIGINT,
  state VARCHAR(64) NOT NULL,
  approval_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  UNIQUE (branch_id, user_uid, leave_kind, source_uid, entry_kind),
  FOREIGN KEY (branch_id, approval_uid) REFERENCES ops_work_items(branch_id, record_uid),
  KEY ix_staff_leave_entries_1 (branch_id, user_uid, start_ms)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Employees. Effective pay component, target, commission, bonus, advance, deduction or final settlement. Persist input measure and rate for deterministic payroll.
CREATE TABLE IF NOT EXISTS hrm_staff_pay_lines (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  user_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  period_key VARCHAR(64) NOT NULL,
  component VARCHAR(64) NOT NULL,
  source_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  effective_ms BIGINT NOT NULL,
  quantity_milli BIGINT,
  rate_paise BIGINT,
  amount_paise BIGINT NOT NULL,
  state VARCHAR(64) NOT NULL,
  paid_ref VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  approval_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  UNIQUE (branch_id, user_uid, period_key, component, source_uid),
  FOREIGN KEY (branch_id, approval_uid) REFERENCES ops_work_items(branch_id, record_uid),
  KEY ix_staff_pay_lines_1 (branch_id, period_key, state),
  KEY ix_staff_pay_lines_2 (branch_id, user_uid, effective_ms)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Assets. Warranty, AMC, coverage terms, renewal and cost/depreciation parameters.
CREATE TABLE IF NOT EXISTS ops_asset_agreements (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  resource_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  agreement_kind VARCHAR(64) NOT NULL,
  party_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  start_ms BIGINT NOT NULL,
  end_ms BIGINT NOT NULL,
  cost_paise BIGINT CHECK (cost_paise >= 0),
  residual_paise BIGINT CHECK (residual_paise >= 0),
  useful_months BIGINT CHECK (useful_months > 0),
  contract_ref VARCHAR(255),
  state VARCHAR(64) NOT NULL,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  CHECK (end_ms >= start_ms),
  KEY ix_asset_agreements_1 (branch_id, resource_uid, end_ms),
  KEY ix_asset_agreements_2 (branch_id, state, end_ms)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Assets. Custody, offboarding, lifecycle, valuation, sale or disposal evidence with accountable actor and approval.
CREATE TABLE IF NOT EXISTS ops_asset_events (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  resource_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  event_kind VARCHAR(64) NOT NULL,
  actor_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  custodian_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  source_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  event_ms BIGINT NOT NULL,
  amount_paise BIGINT CHECK (amount_paise >= 0),
  approval_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  note LONGTEXT,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  UNIQUE (branch_id, resource_uid, event_kind, source_uid),
  FOREIGN KEY (branch_id, approval_uid) REFERENCES ops_work_items(branch_id, record_uid),
  KEY ix_asset_events_1 (branch_id, custodian_uid, event_ms),
  KEY ix_asset_events_2 (branch_id, resource_uid, event_ms)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Expenses. One approved budget per category, period and revision in local currency.
CREATE TABLE IF NOT EXISTS fin_budgets (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  category_code VARCHAR(64) NOT NULL,
  start_ms BIGINT NOT NULL,
  end_ms BIGINT NOT NULL,
  amount_paise BIGINT NOT NULL CHECK (amount_paise >= 0),
  state VARCHAR(64) NOT NULL,
  approval_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  UNIQUE (branch_id, category_code, start_ms, end_ms),
  FOREIGN KEY (branch_id, approval_uid) REFERENCES ops_work_items(branch_id, record_uid),
  CHECK (end_ms > start_ms),
  KEY ix_fin_budgets_1 (branch_id, start_ms, end_ms)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Inventory. Non-posting reservations and quarantine for unfulfilled quantities. Release/consume once when movement posts.
CREATE TABLE IF NOT EXISTS inv_stock_reservations (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  item_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  source_line_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  bucket VARCHAR(64) NOT NULL,
  qty_milli BIGINT NOT NULL CHECK (qty_milli > 0),
  state VARCHAR(64) NOT NULL,
  expires_ms BIGINT,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  UNIQUE (branch_id, source_line_uid, bucket),
  KEY ix_stock_reservations_1 (branch_id, item_uid, state)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Inventory. Item or branch conversion using an exact rational factor. Round only at the destination precision.
CREATE TABLE IF NOT EXISTS mst_unit_conversions (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  item_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  from_unit_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  to_unit_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  numerator BIGINT NOT NULL CHECK (numerator > 0),
  denominator BIGINT NOT NULL CHECK (denominator > 0),
  effective_ms BIGINT NOT NULL,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  UNIQUE (branch_id, item_uid, from_unit_uid, to_unit_uid, effective_ms),
  CHECK (from_unit_uid <> to_unit_uid),
  KEY ix_unit_conversions_1 (branch_id, from_unit_uid, to_unit_uid)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Inventory. Cost layer receipt or consumption tied to movement and original layer. Multiple layers may satisfy one sale. Freeze historical cost.
CREATE TABLE IF NOT EXISTS inv_stock_cost_entries (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  movement_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  layer_ref VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  item_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  qty_delta_milli BIGINT NOT NULL,
  value_delta_paise BIGINT NOT NULL,
  event_ms BIGINT NOT NULL,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  UNIQUE (branch_id, movement_uid, layer_ref),
  CHECK (qty_delta_milli <> 0),
  KEY ix_stock_cost_entries_1 (branch_id, item_uid, event_ms),
  KEY ix_stock_cost_entries_2 (branch_id, layer_ref, event_ms)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Reports. Saved branch report measures, allowlisted dimensions, filters, output and schedule owner; specification is versioned, structured configuration.
CREATE TABLE IF NOT EXISTS rpt_definitions (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  owner_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  name VARCHAR(255) NOT NULL,
  spec_version BIGINT NOT NULL CHECK (spec_version > 0),
  definition_json LONGTEXT NOT NULL,
  state VARCHAR(64) NOT NULL,
  output_format VARCHAR(64) NOT NULL,
  schedule_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  UNIQUE (branch_id, owner_uid, name),
  FOREIGN KEY (branch_id, schedule_uid) REFERENCES ops_schedules(branch_id, record_uid),
  KEY ix_report_definitions_1 (branch_id, owner_uid, state)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Sync adapters. Branch-scoped stable keys for established tables with differing local and hosted PKs; server revision is distinct from SQLite dirty counter.
CREATE TABLE IF NOT EXISTS syn_replica_identity (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  entity_kind VARCHAR(64) NOT NULL,
  entity_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  host_key VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  server_revision BIGINT NOT NULL CHECK (server_revision >= 0),
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  UNIQUE (branch_id, entity_kind, entity_uid),
  UNIQUE (branch_id, entity_kind, host_key),
  KEY ix_replica_identity_1 (branch_id, entity_kind, server_revision)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Replication. Last durably applied sequence for one installation, stream and filter version; only general-stream ACK participates in compaction.
CREATE TABLE IF NOT EXISTS syn_replica_checkpoints (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  installation_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  stream_key VARCHAR(64) NOT NULL,
  filter_version BIGINT NOT NULL CHECK (filter_version > 0),
  epoch VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  applied_seq BIGINT NOT NULL CHECK (applied_seq >= 0),
  snapshot_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  confirmed_ms BIGINT,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  UNIQUE (branch_id, installation_uid, stream_key, filter_version),
  KEY ix_replica_checkpoints_1 (branch_id, stream_key, applied_seq)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Administration. Replicable branch settings approved for counterpart device recovery. Exclude printer hardware bindings, private device preferences and backup/export paths.
CREATE TABLE IF NOT EXISTS ops_branch_settings (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  setting_code VARCHAR(255) NOT NULL,
  owner_scope VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  config_version BIGINT NOT NULL CHECK (config_version > 0),
  value_json LONGTEXT NOT NULL,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  UNIQUE (branch_id, owner_scope, setting_code),
  KEY ix_ops_branch_settings_1 (branch_id, setting_code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Orders. Tables and equipment without an asset record. Fixed assets use ops_assets instead.
CREATE TABLE IF NOT EXISTS ops_branch_resources (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  resource_code VARCHAR(64) NOT NULL,
  resource_kind VARCHAR(64) NOT NULL,
  display_name VARCHAR(255) NOT NULL,
  state VARCHAR(64) NOT NULL,
  details_json LONGTEXT,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  UNIQUE (branch_id, resource_kind, resource_code),
  KEY ix_ops_branch_resources_1 (branch_id, resource_kind, state)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Media. A scoped link from an authorized owner to a verified object checksum; shared object bytes use content-addressed storage.
CREATE TABLE IF NOT EXISTS ops_evidence_links (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  entity_kind VARCHAR(64) NOT NULL,
  entity_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  media_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  purpose VARCHAR(64) NOT NULL,
  object_key VARCHAR(255) NOT NULL,
  sha256 VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  byte_count BIGINT NOT NULL CHECK (byte_count >= 0),
  mime_type VARCHAR(64) NOT NULL,
  display_order BIGINT CHECK (display_order >= 0),
  is_primary TINYINT CHECK (is_primary IN (0,1)),
  width_px BIGINT CHECK (width_px >= 0),
  height_px BIGINT CHECK (height_px >= 0),
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  UNIQUE (branch_id, entity_kind, entity_uid, media_uid, purpose),
  KEY ix_ops_evidence_links_1 (branch_id, media_uid)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Business audit. Immutable financial/business history independent of bounded replication retention. Store canonical changed fields and reconstructible base images.
CREATE TABLE IF NOT EXISTS ops_revision_audit (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  aggregate_kind VARCHAR(64) NOT NULL,
  aggregate_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  rev_no BIGINT NOT NULL CHECK (rev_no > 0),
  actor_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  device_ref VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  operation_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  event_ms BIGINT NOT NULL,
  before_patch LONGTEXT,
  after_patch LONGTEXT NOT NULL,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  UNIQUE (branch_id, aggregate_kind, aggregate_uid, rev_no),
  KEY ix_ops_revision_audit_1 (branch_id, operation_uid),
  KEY ix_ops_revision_audit_2 (branch_id, event_ms)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Payment evidence for standalone advances, payroll, expense disbursements and other non-document settlements when the legacy payment parent is unavailable. Exactly one posting owner per evidence UID.
CREATE TABLE IF NOT EXISTS fin_standalone_settlements (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  source_kind VARCHAR(64) NOT NULL,
  source_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  leg_no BIGINT NOT NULL CHECK (leg_no > 0),
  party_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  user_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin,
  method VARCHAR(64) NOT NULL,
  direction VARCHAR(64) NOT NULL,
  amount_paise BIGINT NOT NULL CHECK (amount_paise > 0),
  state VARCHAR(64) NOT NULL,
  reference_code VARCHAR(255),
  confirmed_ms BIGINT,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  UNIQUE (branch_id, source_kind, source_uid, leg_no),
  CHECK (direction IN ('IN','OUT')),
  CHECK (state IN ('PENDING','CONFIRMED','FAILED','VOID')),
  KEY ix_fin_standalone_settlements_1 (branch_id, state, confirmed_ms),
  KEY ix_fin_standalone_settlements_2 (branch_id, party_uid, confirmed_ms)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- V2 operation receipt plus bounded immutable aggregate delta. Preserve the receipt/hash after safe payload compaction. Dedicated sequence space keeps v1 readers compatible.
CREATE TABLE IF NOT EXISTS ops_replica_log (
  tenant_id BIGINT UNSIGNED NOT NULL,
  branch_id BIGINT UNSIGNED NOT NULL,
  record_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL CHECK (length(record_uid) BETWEEN 1 AND 128),
  installation_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  local_seq BIGINT NOT NULL CHECK (local_seq > 0),
  aggregate_kind VARCHAR(64) NOT NULL,
  aggregate_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  actor_uid VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  policy_revision VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  base_revision BIGINT NOT NULL CHECK (base_revision >= 0),
  result_revision BIGINT CHECK (result_revision >= 0),
  result_code VARCHAR(64) NOT NULL,
  request_hash VARCHAR(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  change_seq BIGINT CHECK (change_seq > 0),
  event_body LONGTEXT,
  processed_ms BIGINT NOT NULL,
  record_version BIGINT NOT NULL DEFAULT 1 CHECK (record_version > 0),
  modified_at_ms BIGINT NOT NULL,
  deleted_at_ms BIGINT,
  PRIMARY KEY (branch_id, record_uid),
  FOREIGN KEY (branch_id, tenant_id) REFERENCES org_tenants(branch_id, tenant_id),
  UNIQUE (branch_id, installation_uid, local_seq),
  UNIQUE (branch_id, change_seq),
  CHECK (result_code IN ('APPLIED','CONFLICT','REJECTED')),
  CHECK ((result_code = 'APPLIED' AND change_seq IS NOT NULL AND result_revision IS NOT NULL) OR (result_code <> 'APPLIED' AND change_seq IS NULL)),
  CHECK (event_body IS NULL OR JSON_VALID(event_body)),
  KEY ix_ops_replica_log_1 (branch_id, aggregate_kind, aggregate_uid),
  KEY ix_ops_replica_log_2 (branch_id, processed_ms)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
