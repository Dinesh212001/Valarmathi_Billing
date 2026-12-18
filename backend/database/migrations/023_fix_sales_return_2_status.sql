
-- 023: Repair sales return 2 completion status.
-- The return has completed stock receipt but no settlement.
-- Safe to execute repeatedly.

BEGIN;

UPDATE sales_returns sr
SET
    status = 'approved',
    completed_at = NULL,
    updated_at = NOW()
WHERE sr.id = 2
  AND sr.status = 'completed'
  AND sr.approval_status = 'approved'
  AND sr.stock_status = 'completed'
  AND sr.settlement_status = 'pending'
  AND NOT EXISTS (
      SELECT 1
      FROM return_settlements rs
      WHERE rs.sales_return_id = sr.id
        AND rs.return_type = 'sales'
  );

COMMIT;
