-- Add missing damaged-stock tracking and purchase_returns.stock_movement_status
-- from 012 without altering next_document_number or unrelated tables.

ALTER TABLE account_stock
  ADD COLUMN IF NOT EXISTS damaged_quantity NUMERIC(12,3) NOT NULL DEFAULT 0;

DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'account_stock_damaged_quantity_check') THEN
    ALTER TABLE account_stock
      ADD CONSTRAINT account_stock_damaged_quantity_check CHECK (damaged_quantity >= 0);
  END IF;
END $$;

CREATE TABLE IF NOT EXISTS damaged_stock_movements (
  id                  BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  business_account_id BIGINT NOT NULL REFERENCES business_accounts(id),
  product_id          BIGINT NOT NULL REFERENCES products(id),
  movement_type       TEXT NOT NULL CHECK (movement_type IN
    ('sales_return_damaged_in','purchase_return_damaged_out',
     'inspection_reclassify_to_resalable','repair_to_resalable','write_off')),
  quantity            NUMERIC(12,3) NOT NULL,
  ref_type            TEXT,
  ref_id              BIGINT,
  notes               TEXT,
  created_by          BIGINT REFERENCES users(id),
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK ((movement_type = 'sales_return_damaged_in' AND quantity > 0)
      OR (movement_type IN ('purchase_return_damaged_out','inspection_reclassify_to_resalable',
                            'repair_to_resalable','write_off') AND quantity < 0))
);

CREATE INDEX IF NOT EXISTS ix_damaged_mov_ref ON damaged_stock_movements (ref_type, ref_id);
CREATE INDEX IF NOT EXISTS ix_damaged_mov_account ON damaged_stock_movements (business_account_id, product_id);

CREATE OR REPLACE FUNCTION apply_damaged_stock_movement() RETURNS trigger AS $$
BEGIN
  UPDATE account_stock
     SET damaged_quantity = damaged_quantity + NEW.quantity, updated_at = now()
   WHERE business_account_id = NEW.business_account_id AND product_id = NEW.product_id;
  IF NOT FOUND THEN
    IF NEW.quantity < 0 THEN
      RAISE EXCEPTION 'Insufficient damaged stock: product % has no damaged stock in account %',
        NEW.product_id, NEW.business_account_id;
    END IF;
    INSERT INTO account_stock (business_account_id, product_id, quantity, damaged_quantity)
    VALUES (NEW.business_account_id, NEW.product_id, 0, NEW.quantity)
    ON CONFLICT (business_account_id, product_id)
    DO UPDATE SET damaged_quantity = account_stock.damaged_quantity + EXCLUDED.damaged_quantity,
                  updated_at = now();
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_apply_damaged_stock_movement ON damaged_stock_movements;
CREATE TRIGGER trg_apply_damaged_stock_movement
  AFTER INSERT ON damaged_stock_movements
  FOR EACH ROW EXECUTE FUNCTION apply_damaged_stock_movement();

ALTER TABLE purchase_returns
  ADD COLUMN IF NOT EXISTS stock_movement_status TEXT NOT NULL DEFAULT 'pending';
