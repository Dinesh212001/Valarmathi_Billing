-- 013: Returns lifecycle (approval -> stock -> settlement -> complete) for
-- Sales Returns and Purchase Returns. Account-scoped (business_account_id) - no branches.
-- Safe to run again. Needs 012.

-- ---------------------------------------------------------------- sales_returns
ALTER TABLE sales_returns
  ADD COLUMN IF NOT EXISTS approval_status TEXT NOT NULL DEFAULT 'pending',
  ADD COLUMN IF NOT EXISTS stock_status    TEXT NOT NULL DEFAULT 'pending',
  ADD COLUMN IF NOT EXISTS preferred_settlement_method TEXT,
  ADD COLUMN IF NOT EXISTS approved_by     BIGINT REFERENCES users(id),
  ADD COLUMN IF NOT EXISTS approved_at     TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS rejected_by     BIGINT REFERENCES users(id),
  ADD COLUMN IF NOT EXISTS rejected_at     TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS rejection_reason TEXT,
  ADD COLUMN IF NOT EXISTS cancelled_by    BIGINT REFERENCES users(id),
  ADD COLUMN IF NOT EXISTS cancelled_at    TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS cancel_reason   TEXT,
  ADD COLUMN IF NOT EXISTS completed_at    TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS received_by     BIGINT REFERENCES users(id),
  ADD COLUMN IF NOT EXISTS received_at     TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS receipt_reference TEXT;

ALTER TABLE sales_returns DROP CONSTRAINT IF EXISTS sales_returns_status_check;
ALTER TABLE sales_returns ADD CONSTRAINT sales_returns_status_check
  CHECK (status IN ('draft','pending','approved','rejected','cancelled','completed'));

-- rows that existed before this lifecycle (old model: draft/completed/cancelled)
UPDATE sales_returns SET approval_status='approved', stock_status='completed', completed_at = COALESCE(completed_at, created_at)
 WHERE status='completed' AND approval_status='pending' AND stock_status='pending';
UPDATE sales_returns SET approval_status='cancelled', stock_status='cancelled', settlement_status='cancelled'
 WHERE status='cancelled' AND approval_status='pending';

-- ---------------------------------------------------------------- purchase_returns
ALTER TABLE purchase_returns
  ADD COLUMN IF NOT EXISTS approval_status TEXT NOT NULL DEFAULT 'pending',
  ADD COLUMN IF NOT EXISTS stock_status    TEXT NOT NULL DEFAULT 'pending',
  ADD COLUMN IF NOT EXISTS preferred_settlement_method TEXT,
  ADD COLUMN IF NOT EXISTS cancel_reason   TEXT,
  ADD COLUMN IF NOT EXISTS prepared_by     BIGINT REFERENCES users(id),
  ADD COLUMN IF NOT EXISTS prepared_at     TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS dispatch_carrier   TEXT,
  ADD COLUMN IF NOT EXISTS dispatch_notes     TEXT,
  ADD COLUMN IF NOT EXISTS dispatch_reference TEXT;

UPDATE purchase_returns SET approval_status='approved', stock_status='completed'
 WHERE status='completed' AND approval_status='pending' AND stock_status='pending';
UPDATE purchase_returns SET approval_status='cancelled', stock_status='cancelled', settlement_status='cancelled'
 WHERE status='cancelled' AND approval_status='pending';

-- ---------------------------------------------------------------- items
ALTER TABLE sales_return_items
  ADD COLUMN IF NOT EXISTS requested_quantity NUMERIC(12,3) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS approved_quantity  NUMERIC(12,3) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS is_condition_inspected BOOLEAN NOT NULL DEFAULT FALSE;
UPDATE sales_return_items sri SET requested_quantity = sri.quantity, approved_quantity = sri.quantity,
       is_condition_inspected = TRUE
  FROM sales_returns sr
 WHERE sr.id = sri.sales_return_id AND sri.requested_quantity = 0 AND sr.status = 'completed';
UPDATE sales_return_items SET requested_quantity = quantity WHERE requested_quantity = 0;

ALTER TABLE purchase_return_items
  ADD COLUMN IF NOT EXISTS is_condition_inspected BOOLEAN NOT NULL DEFAULT FALSE;
UPDATE purchase_return_items SET is_condition_inspected = TRUE WHERE approved_quantity > 0 AND NOT is_condition_inspected;
UPDATE purchase_return_items SET requested_quantity = quantity WHERE requested_quantity = 0;

-- ---------------------------------------------------------------- settlements + history
ALTER TABLE return_settlements
  ADD COLUMN IF NOT EXISTS reference_number TEXT,
  ADD COLUMN IF NOT EXISTS recorded_by BIGINT REFERENCES users(id);

CREATE TABLE IF NOT EXISTS return_history (
  id                 BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  return_type        TEXT NOT NULL CHECK (return_type IN ('sales','purchase')),
  sales_return_id    BIGINT REFERENCES sales_returns(id) ON DELETE CASCADE,
  purchase_return_id BIGINT REFERENCES purchase_returns(id) ON DELETE CASCADE,
  event_type         TEXT NOT NULL,
  actor_id           BIGINT REFERENCES users(id),
  actor_name         TEXT,
  note               TEXT,
  occurred_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK ((return_type='sales' AND sales_return_id IS NOT NULL AND purchase_return_id IS NULL)
      OR (return_type='purchase' AND purchase_return_id IS NOT NULL AND sales_return_id IS NULL))
);
CREATE INDEX IF NOT EXISTS ix_return_history_sr ON return_history (sales_return_id) WHERE sales_return_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS ix_return_history_pr ON return_history (purchase_return_id) WHERE purchase_return_id IS NOT NULL;

-- payments soft-delete flag (used by the Payments module of the teammate project)
ALTER TABLE payments ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;
