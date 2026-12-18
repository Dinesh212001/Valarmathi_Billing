-- 012: Purchases + Products + Inventory + Raw materials + Returns modules
-- (teammate modules integrated). ACCOUNT-SCOPED only (business_account_id) – no branches.
-- Safe to run again.

-- ---------------------------------------------------------------- numbering
ALTER TABLE document_sequences DROP CONSTRAINT IF EXISTS document_sequences_doc_type_check;
ALTER TABLE document_sequences ADD CONSTRAINT document_sequences_doc_type_check
  CHECK (doc_type IN ('invoice','quotation','sales_order','receipt','purchase',
                      'sales_return','purchase_return','purchase_payment'));

CREATE OR REPLACE FUNCTION next_document_number(
  p_account BIGINT, p_type TEXT, p_fy TEXT)
RETURNS TABLE (out_sequence_id BIGINT, out_seq_no INT, out_doc_no TEXT) AS $$
DECLARE
  v_seq document_sequences%ROWTYPE;
BEGIN
  INSERT INTO document_sequences
         (business_account_id, doc_type, fiscal_year, prefix, pad_length)
  VALUES (p_account, p_type, p_fy,
          CASE p_type WHEN 'invoice'          THEN 'F/'
                      WHEN 'quotation'        THEN left(p_fy,4) || '/'
                      WHEN 'sales_order'      THEN 'SO-'
                      WHEN 'receipt'          THEN 'RC-'
                      WHEN 'purchase'         THEN 'PUR-' || left(p_fy,4) || '-'
                      WHEN 'sales_return'     THEN 'SR-'
                      WHEN 'purchase_return'  THEN 'PR-'  || left(p_fy,4) || '-'
                      WHEN 'purchase_payment' THEN 'PP-' END,
          CASE p_type WHEN 'invoice' THEN 0 WHEN 'quotation' THEN 4 ELSE 3 END)
  ON CONFLICT (account_key, doc_type, fiscal_year) DO NOTHING;

  UPDATE document_sequences
     SET last_number = last_number + 1, updated_at = now()
   WHERE account_key = COALESCE(p_account,0)
     AND doc_type = p_type AND fiscal_year = p_fy
  RETURNING * INTO v_seq;

  RETURN QUERY SELECT v_seq.id, v_seq.last_number,
         v_seq.prefix || CASE WHEN v_seq.pad_length > 0
                              THEN lpad(v_seq.last_number::text, v_seq.pad_length, '0')
                              ELSE v_seq.last_number::text END;
END;
$$ LANGUAGE plpgsql;

-- ---------------------------------------------------------------- products
ALTER TABLE products
  ADD COLUMN IF NOT EXISTS total_stock     NUMERIC(12,3) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS length          NUMERIC(12,3),
  ADD COLUMN IF NOT EXISTS width           NUMERIC(12,3),
  ADD COLUMN IF NOT EXISTS height          NUMERIC(12,3),
  ADD COLUMN IF NOT EXISTS dimension_unit  TEXT NOT NULL DEFAULT 'cm',
  ADD COLUMN IF NOT EXISTS inventory_type  TEXT NOT NULL DEFAULT 'finished_furniture';

DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname='products_total_stock_check') THEN
    ALTER TABLE products ADD CONSTRAINT products_total_stock_check CHECK (total_stock >= 0); END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname='products_dimension_unit_check') THEN
    ALTER TABLE products ADD CONSTRAINT products_dimension_unit_check CHECK (dimension_unit IN ('cm','inches')); END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname='products_inventory_type_check') THEN
    ALTER TABLE products ADD CONSTRAINT products_inventory_type_check
      CHECK (inventory_type IN ('finished_furniture','hardware','accessories')); END IF;
END $$;
CREATE INDEX IF NOT EXISTS ix_products_inventory_type ON products (inventory_type);
CREATE INDEX IF NOT EXISTS ix_products_name ON products (lower(name));

-- which accounts can sell/see a product
CREATE TABLE IF NOT EXISTS product_business_accounts (
  product_id          BIGINT NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  business_account_id BIGINT NOT NULL REFERENCES business_accounts(id) ON DELETE CASCADE,
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (product_id, business_account_id)
);
CREATE INDEX IF NOT EXISTS ix_product_business_accounts_account ON product_business_accounts (business_account_id);
-- existing products stay visible in every account
INSERT INTO product_business_accounts (product_id, business_account_id)
SELECT p.id, a.id FROM products p CROSS JOIN business_accounts a
ON CONFLICT DO NOTHING;

-- ---------------------------------------------------------------- inventory (stock per account)
ALTER TABLE account_stock
  ADD COLUMN IF NOT EXISTS damaged_quantity NUMERIC(12,3) NOT NULL DEFAULT 0;
DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname='account_stock_damaged_quantity_check') THEN
    ALTER TABLE account_stock ADD CONSTRAINT account_stock_damaged_quantity_check CHECK (damaged_quantity >= 0); END IF;
END $$;

ALTER TABLE stock_movements
  ADD COLUMN IF NOT EXISTS sales_return_item_id    BIGINT,
  ADD COLUMN IF NOT EXISTS purchase_return_item_id BIGINT;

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

-- ---------------------------------------------------------------- raw materials
CREATE TABLE IF NOT EXISTS raw_materials (
  id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  code        TEXT NOT NULL UNIQUE,
  name        TEXT NOT NULL,
  category    TEXT,
  dimensions  TEXT,
  unit        TEXT NOT NULL,
  is_active   BOOLEAN NOT NULL DEFAULT TRUE,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS raw_material_purchases (
  id            BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  material_id   BIGINT NOT NULL REFERENCES raw_materials(id),
  supplier_name TEXT,
  invoice_number TEXT,
  purchase_date DATE NOT NULL DEFAULT CURRENT_DATE,
  quantity      NUMERIC(14,3) NOT NULL CHECK (quantity > 0),
  rate          NUMERIC(14,2) NOT NULL DEFAULT 0 CHECK (rate >= 0),
  total_amount  NUMERIC(14,2) GENERATED ALWAYS AS (round(quantity * rate, 2)) STORED,
  notes         TEXT,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_raw_material_purchases_material ON raw_material_purchases (material_id);
CREATE TABLE IF NOT EXISTS raw_material_usages (
  id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  material_id BIGINT NOT NULL REFERENCES raw_materials(id),
  usage_date  DATE NOT NULL DEFAULT CURRENT_DATE,
  quantity    NUMERIC(14,3) NOT NULL CHECK (quantity > 0),
  purpose     TEXT,
  notes       TEXT,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_raw_material_usages_material ON raw_material_usages (material_id);

-- ---------------------------------------------------------------- damage / repair
-- (sales_return_items must exist first – it does in schema.sql)
ALTER TABLE sales_return_items
  ADD COLUMN IF NOT EXISTS resalable_quantity NUMERIC(12,3) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS damaged_quantity   NUMERIC(12,3) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS condition          TEXT NOT NULL DEFAULT 'resalable',
  ADD COLUMN IF NOT EXISTS discount_pct       NUMERIC(5,2)  NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS taxable_value      NUMERIC(14,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS cgst_amount        NUMERIC(14,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS sgst_amount        NUMERIC(14,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS igst_amount        NUMERIC(14,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS inspection_notes   TEXT;
-- existing rows: everything came back resalable
UPDATE sales_return_items SET resalable_quantity = quantity
 WHERE resalable_quantity = 0 AND damaged_quantity = 0;

CREATE TABLE IF NOT EXISTS damage_stock_records (
  id                   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  product_id           BIGINT NOT NULL REFERENCES products(id),
  source_type          TEXT NOT NULL CHECK (source_type IN ('warehouse','sales_return')),
  sales_return_item_id BIGINT REFERENCES sales_return_items(id),
  quantity             NUMERIC(14,3) NOT NULL CHECK (quantity > 0),
  damage_type          TEXT,
  reason               TEXT,
  damage_date          DATE NOT NULL DEFAULT CURRENT_DATE,
  notes                TEXT,
  created_by           BIGINT REFERENCES users(id),
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK ((source_type='warehouse' AND sales_return_item_id IS NULL)
      OR (source_type='sales_return' AND sales_return_item_id IS NOT NULL))
);
CREATE INDEX IF NOT EXISTS idx_damage_stock_date ON damage_stock_records (damage_date);
CREATE INDEX IF NOT EXISTS idx_damage_stock_product ON damage_stock_records (product_id);
CREATE TABLE IF NOT EXISTS repair_records (
  id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  damage_stock_id BIGINT NOT NULL REFERENCES damage_stock_records(id),
  quantity        NUMERIC(14,3) NOT NULL CHECK (quantity > 0),
  status          TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','in_repair','repaired')),
  repair_notes    TEXT,
  started_at      TIMESTAMPTZ,
  repaired_at     TIMESTAMPTZ,
  created_by      BIGINT REFERENCES users(id),
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_repair_records_damage ON repair_records (damage_stock_id);
CREATE INDEX IF NOT EXISTS idx_repair_records_status ON repair_records (status);

-- ---------------------------------------------------------------- sales returns
ALTER TABLE sales_orders ADD COLUMN IF NOT EXISTS delivery_date DATE;
ALTER TABLE sales_returns
  ADD COLUMN IF NOT EXISTS cgst_amount          NUMERIC(14,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS sgst_amount          NUMERIC(14,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS igst_amount          NUMERIC(14,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS settlement_method    TEXT,
  ADD COLUMN IF NOT EXISTS settlement_status    TEXT NOT NULL DEFAULT 'pending',
  ADD COLUMN IF NOT EXISTS settled_amount       NUMERIC(14,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS settlement_reference TEXT,
  ADD COLUMN IF NOT EXISTS settled_at           TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS notes                TEXT,
  ADD COLUMN IF NOT EXISTS client_request_id    TEXT,
  ADD COLUMN IF NOT EXISTS request_hash         TEXT,
  ADD COLUMN IF NOT EXISTS updated_at           TIMESTAMPTZ NOT NULL DEFAULT now();
CREATE UNIQUE INDEX IF NOT EXISTS ux_sales_returns_client_req
  ON sales_returns (business_account_id, client_request_id) WHERE client_request_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS ix_sales_returns_invoice ON sales_returns (invoice_id);

-- ---------------------------------------------------------------- suppliers / purchases
ALTER TABLE suppliers
  ADD COLUMN IF NOT EXISTS supplier_code TEXT GENERATED ALWAYS AS ('SUP-' || lpad(id::text, 3, '0')) STORED;
CREATE UNIQUE INDEX IF NOT EXISTS ux_suppliers_code ON suppliers (supplier_code);
CREATE UNIQUE INDEX IF NOT EXISTS ux_suppliers_name ON suppliers (lower(btrim(name)));

ALTER TABLE purchases
  ADD COLUMN IF NOT EXISTS subtotal       NUMERIC(14,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS discount_total NUMERIC(14,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS received_at    TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS received_by    BIGINT REFERENCES users(id),
  ADD COLUMN IF NOT EXISTS cancelled_at   TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS cancelled_by   BIGINT REFERENCES users(id),
  ADD COLUMN IF NOT EXISTS cancel_reason  TEXT,
  ADD COLUMN IF NOT EXISTS deleted_at     TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS deleted_by     BIGINT REFERENCES users(id);
CREATE INDEX IF NOT EXISTS ix_purchases_account  ON purchases (business_account_id, purchase_date);
CREATE INDEX IF NOT EXISTS ix_purchases_supplier ON purchases (supplier_id);

ALTER TABLE purchase_items
  ADD COLUMN IF NOT EXISTS item_code         TEXT,
  ADD COLUMN IF NOT EXISTS product_name      TEXT,
  ADD COLUMN IF NOT EXISTS discount_amount   NUMERIC(14,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS returned_quantity NUMERIC(12,3) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS width_ft          NUMERIC(8,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS height_ft         NUMERIC(8,2) NOT NULL DEFAULT 0;
DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname='chk_pi_dimension') THEN
    ALTER TABLE purchase_items ADD CONSTRAINT chk_pi_dimension
      CHECK (width_ft >= 0 AND width_ft <= 100 AND height_ft >= 0 AND height_ft <= 100); END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname='chk_pi_discount') THEN
    ALTER TABLE purchase_items ADD CONSTRAINT chk_pi_discount CHECK (discount_amount >= 0); END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname='chk_pi_returned') THEN
    ALTER TABLE purchase_items ADD CONSTRAINT chk_pi_returned
      CHECK (returned_quantity >= 0 AND returned_quantity <= quantity); END IF;
END $$;

CREATE TABLE IF NOT EXISTS purchase_payments (
  id                  BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  business_account_id BIGINT NOT NULL REFERENCES business_accounts(id),
  sequence_id         BIGINT REFERENCES document_sequences(id),
  seq_no              INT,
  payment_no          TEXT NOT NULL,
  fiscal_year         TEXT NOT NULL,
  purchase_id         BIGINT NOT NULL REFERENCES purchases(id),
  purchase_item_id    BIGINT NOT NULL REFERENCES purchase_items(id),
  supplier_id         BIGINT NOT NULL REFERENCES suppliers(id),
  payment_date        DATE NOT NULL DEFAULT CURRENT_DATE,
  amount              NUMERIC(14,2) NOT NULL CHECK (amount > 0),
  method              TEXT NOT NULL CHECK (method IN ('cash','upi','bank_transfer','cheque','card')),
  reference_no        TEXT,
  notes               TEXT,
  status              TEXT NOT NULL DEFAULT 'success' CHECK (status IN ('success','cancelled')),
  cancelled_at        TIMESTAMPTZ,
  cancelled_by        BIGINT REFERENCES users(id),
  cancel_reason       TEXT,
  created_by          BIGINT REFERENCES users(id),
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (business_account_id, fiscal_year, payment_no),
  UNIQUE (sequence_id, seq_no)
);
CREATE INDEX IF NOT EXISTS ix_pp_purchase ON purchase_payments (purchase_id);
CREATE INDEX IF NOT EXISTS ix_pp_item     ON purchase_payments (purchase_item_id);
CREATE INDEX IF NOT EXISTS ix_pp_supplier ON purchase_payments (supplier_id);

CREATE OR REPLACE VIEW v_purchase_balance AS
SELECT p.id AS purchase_id, p.business_account_id, p.supplier_id, p.purchase_no, p.purchase_date,
       p.status AS purchase_status, p.grand_total, p.amount_paid AS old_paid,
       COALESCE(x.paid, 0) AS item_paid,
       (p.amount_paid + COALESCE(x.paid, 0)) AS total_paid,
       GREATEST(p.grand_total - p.amount_paid - COALESCE(x.paid, 0), 0) AS balance_due,
       CASE WHEN p.amount_paid + COALESCE(x.paid,0) <= 0 THEN 'Pending'
            WHEN p.amount_paid + COALESCE(x.paid,0) >= p.grand_total THEN 'Paid'
            ELSE 'Partially Paid' END AS payment_status
  FROM purchases p
  LEFT JOIN (SELECT purchase_id, sum(amount) AS paid FROM purchase_payments
              WHERE status = 'success' GROUP BY purchase_id) x ON x.purchase_id = p.id;

CREATE OR REPLACE VIEW v_purchase_item_balance AS
SELECT pi.id AS purchase_item_id, pi.purchase_id, pi.item_code, pi.line_total,
       COALESCE(sum(pp.amount) FILTER (WHERE pp.status='success'), 0) AS paid_amount,
       GREATEST(pi.line_total - COALESCE(sum(pp.amount) FILTER (WHERE pp.status='success'), 0), 0) AS pending_amount
  FROM purchase_items pi
  LEFT JOIN purchase_payments pp ON pp.purchase_item_id = pi.id
 GROUP BY pi.id;

-- ---------------------------------------------------------------- purchase returns
ALTER TABLE purchase_returns
  ADD COLUMN IF NOT EXISTS cgst_amount           NUMERIC(14,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS sgst_amount           NUMERIC(14,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS igst_amount           NUMERIC(14,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS settlement_method     TEXT,
  ADD COLUMN IF NOT EXISTS settlement_status     TEXT NOT NULL DEFAULT 'pending',
  ADD COLUMN IF NOT EXISTS settled_amount        NUMERIC(14,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS settlement_reference  TEXT,
  ADD COLUMN IF NOT EXISTS settled_at            TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS notes                 TEXT,
  ADD COLUMN IF NOT EXISTS client_request_id     TEXT,
  ADD COLUMN IF NOT EXISTS request_hash          TEXT,
  ADD COLUMN IF NOT EXISTS updated_at            TIMESTAMPTZ NOT NULL DEFAULT now(),
  ADD COLUMN IF NOT EXISTS stock_movement_status TEXT NOT NULL DEFAULT 'pending',
  ADD COLUMN IF NOT EXISTS approved_by BIGINT REFERENCES users(id),
  ADD COLUMN IF NOT EXISTS approved_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS rejected_by BIGINT REFERENCES users(id),
  ADD COLUMN IF NOT EXISTS rejected_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS rejection_reason TEXT,
  ADD COLUMN IF NOT EXISTS cancelled_by BIGINT REFERENCES users(id),
  ADD COLUMN IF NOT EXISTS cancelled_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS cancellation_reason TEXT,
  ADD COLUMN IF NOT EXISTS dispatched_by BIGINT REFERENCES users(id),
  ADD COLUMN IF NOT EXISTS dispatched_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS completed_by BIGINT REFERENCES users(id),
  ADD COLUMN IF NOT EXISTS completed_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS returned_by BIGINT REFERENCES users(id),
  ADD COLUMN IF NOT EXISTS returned_at TIMESTAMPTZ;
ALTER TABLE purchase_returns ALTER COLUMN status SET DEFAULT 'pending';
ALTER TABLE purchase_returns DROP CONSTRAINT IF EXISTS purchase_returns_status_check;
ALTER TABLE purchase_returns ADD CONSTRAINT purchase_returns_status_check
  CHECK (status IN ('draft','pending','approved','rejected','cancelled','completed'));
CREATE UNIQUE INDEX IF NOT EXISTS ux_purchase_returns_client_req
  ON purchase_returns (business_account_id, client_request_id) WHERE client_request_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS ix_purchase_returns_purchase ON purchase_returns (purchase_id);
CREATE INDEX IF NOT EXISTS ix_purchase_returns_status   ON purchase_returns (business_account_id, status);

ALTER TABLE purchase_return_items
  ADD COLUMN IF NOT EXISTS purchase_item_id    BIGINT REFERENCES purchase_items(id),
  ADD COLUMN IF NOT EXISTS resalable_quantity  NUMERIC(12,3) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS damaged_quantity    NUMERIC(12,3) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS condition           TEXT NOT NULL DEFAULT 'resalable',
  ADD COLUMN IF NOT EXISTS taxable_value       NUMERIC(14,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS gst_amount          NUMERIC(14,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS inspection_notes    TEXT,
  ADD COLUMN IF NOT EXISTS requested_quantity  NUMERIC(12,3) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS approved_quantity   NUMERIC(12,3) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS discount_amount     NUMERIC(14,2) NOT NULL DEFAULT 0;
UPDATE purchase_return_items SET resalable_quantity = quantity, requested_quantity = quantity,
       approved_quantity = quantity
 WHERE resalable_quantity = 0 AND damaged_quantity = 0 AND requested_quantity = 0;

DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname='fk_stock_movements_sales_return_item') THEN
    ALTER TABLE stock_movements ADD CONSTRAINT fk_stock_movements_sales_return_item
      FOREIGN KEY (sales_return_item_id) REFERENCES sales_return_items(id) ON DELETE RESTRICT; END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname='fk_stock_movements_purchase_return_item') THEN
    ALTER TABLE stock_movements ADD CONSTRAINT fk_stock_movements_purchase_return_item
      FOREIGN KEY (purchase_return_item_id) REFERENCES purchase_return_items(id) ON DELETE RESTRICT; END IF;
END $$;
CREATE INDEX IF NOT EXISTS ix_stock_mov_sales_return_item ON stock_movements (sales_return_item_id) WHERE sales_return_item_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS ix_stock_mov_purchase_return_item ON stock_movements (purchase_return_item_id) WHERE purchase_return_item_id IS NOT NULL;

-- stock_movements.movement_type already covers purchase_in/sale_out/return types in this DB

-- ---------------------------------------------------------------- return settlements
CREATE TABLE IF NOT EXISTS return_settlements (
  id                 BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  return_type        TEXT NOT NULL CHECK (return_type IN ('sales','purchase')),
  sales_return_id    BIGINT REFERENCES sales_returns(id) ON DELETE RESTRICT,
  purchase_return_id BIGINT REFERENCES purchase_returns(id) ON DELETE RESTRICT,
  method             TEXT NOT NULL,
  amount             NUMERIC(14,2) NOT NULL CHECK (amount > 0),
  reference_no       TEXT,
  settled_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
  notes              TEXT,
  client_request_id  TEXT,
  request_hash       TEXT,
  created_by         BIGINT REFERENCES users(id),
  created_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK ((return_type='sales' AND sales_return_id IS NOT NULL AND purchase_return_id IS NULL
          AND method IN ('cash','bank_transfer','credit_note','product_replacement'))
      OR (return_type='purchase' AND purchase_return_id IS NOT NULL AND sales_return_id IS NULL
          AND method IN ('refund_received','supplier_credit_note','debit_note','debit_adjustment',
                         'adjust_next_purchase','product_replacement')))
);
CREATE UNIQUE INDEX IF NOT EXISTS ux_return_settlements_client_req
  ON return_settlements (return_type, COALESCE(sales_return_id, purchase_return_id), client_request_id)
  WHERE client_request_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS ix_return_settlements_sr ON return_settlements (sales_return_id) WHERE sales_return_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS ix_return_settlements_pr ON return_settlements (purchase_return_id) WHERE purchase_return_id IS NOT NULL;

-- ---------------------------------------------------------------- purchase extras
-- short prefix used in purchase item codes (VI / SVI / SVFA)
ALTER TABLE business_accounts ADD COLUMN IF NOT EXISTS short_prefix TEXT;
UPDATE business_accounts SET short_prefix = CASE code
    WHEN 'VAL' THEN 'VI' WHEN 'SRI' THEN 'SVI' WHEN 'SFA' THEN 'SVFA' END
 WHERE short_prefix IS NULL;
CREATE UNIQUE INDEX IF NOT EXISTS ux_ba_short_prefix ON business_accounts (short_prefix);

UPDATE purchase_items pi SET product_name = pr.name
  FROM products pr WHERE pi.product_id = pr.id AND pi.product_name IS NULL;
UPDATE purchase_items pi
   SET item_code = COALESCE(ba.short_prefix, 'VI') || '-' || p.purchase_no
                   || '-ITEM-' || lpad(pi.line_no::text, 3, '0')
  FROM purchases p JOIN business_accounts ba ON ba.id = p.business_account_id
 WHERE pi.purchase_id = p.id AND pi.item_code IS NULL;
CREATE UNIQUE INDEX IF NOT EXISTS ux_purchase_items_code ON purchase_items (item_code);
CREATE UNIQUE INDEX IF NOT EXISTS ux_purchase_items_line ON purchase_items (purchase_id, line_no);

CREATE OR REPLACE FUNCTION set_updated_at() RETURNS trigger AS $$
BEGIN NEW.updated_at = now(); RETURN NEW; END;
$$ LANGUAGE plpgsql;
DROP TRIGGER IF EXISTS trg_purchase_payments_updated ON purchase_payments;
CREATE TRIGGER trg_purchase_payments_updated BEFORE UPDATE ON purchase_payments
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();
DROP TRIGGER IF EXISTS trg_purchase_returns_updated ON purchase_returns;
CREATE TRIGGER trg_purchase_returns_updated BEFORE UPDATE ON purchase_returns
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();
