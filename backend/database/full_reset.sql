-- =====================================================================
--  VALARMATHI INDUSTRIES - FULL DATABASE RESET + SETUP  (one file)
--
--  HOW TO RUN (pgAdmin):
--    1. Stop the backend (Ctrl+C in the terminal).
--    2. pgAdmin -> your database (valarmathi) -> Query Tool (Alt+Shift+Q)
--    3. Open this file (folder icon) -> press Execute / F5.
--    Expected: "Query returned successfully". Then run:  npm run dev
--
--  WARNING: it DELETES every table and all data of the database you run it in.
--
--  It makes:  all tables / views / functions (the schema), the 3 business
--  accounts, roles, modules, and 3 DEMO users:
--      owner / owner123      subadmin / sub123      billing / bill123
--  --  Change the Owner email below (line marked EMAIL) if you need another one.
-- =====================================================================

DROP SCHEMA IF EXISTS public CASCADE;
CREATE SCHEMA public;

-- ---------------------------------------------------------------------
--  PART 1 : SCHEMA  (same as schema.sql)
-- ---------------------------------------------------------------------
-- =====================================================================
--  VALARMATHI INDUSTRIES - Billing Software : PostgreSQL schema (v1)
--  Needs PostgreSQL 14 or newer.   Run:  psql -d <db> -f valarmathi_schema.sql
--
--  KEY DESIGN DECISIONS
--  1. business_accounts = the 3 business accounts (Valarmathi Industries,
--     Sri Valarmathi Industries, Sri Valarmathi Furnitures and Appliances).
--     Each has its own GSTIN, bank details and its own invoice / quotation
--     number series.  There are NO branches: every transaction row stores
--     business_account_id, and the backend filters "only this account"
--     (or "Overall" = all accounts the user may use, view only).
--     Customers / dealers / suppliers / products are shared by all accounts;
--     STOCK is kept per account (account_stock).
--  2. Document numbers (invoice / quotation / sales order ...) come ONLY from
--     document_sequences, inside the same transaction that saves the
--     document, using a row lock.  Rolled-back saves never burn a number.
--  3. DELETE rule (client requirement: delete 77 -> next bill is 77 again):
--       * the LATEST number of a series can be deleted with
--         delete_latest_invoice() / delete_latest_quotation(); the counter goes
--         back one step and the next document re-uses that number.
--       * any OLDER document can NOT be deleted (that would leave a gap or
--         break date order). It must be CANCELLED (number stays, status =
--         'cancelled') - GST law requires a continuous, unique invoice series.
--       * an invoice with an e-invoice IRN / e-way bill / payment cannot be
--         deleted, only cancelled.
--       * every delete is copied to deleted_documents (full JSON snapshot) so
--         the auditor can still see it.
--  4. Stock is a ledger (stock_movements). account_stock is kept up to date by a
--     trigger and can never go below zero.
--  5. Money = NUMERIC(14,2), quantity = NUMERIC(12,3), passwords = hash only.
-- =====================================================================

BEGIN;

-- ---------- helper: keep updated_at fresh --------------------------------
CREATE OR REPLACE FUNCTION set_updated_at() RETURNS trigger AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- =====================================================================
--  1. COMPANY SETUP : business accounts
-- =====================================================================
CREATE TABLE business_accounts (
  id                   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  code                 TEXT NOT NULL UNIQUE,          -- e.g. 'VAL', 'SRI'
  display_name         TEXT NOT NULL,                 -- shown on invoice header
  legal_name           TEXT,
  gstin                TEXT UNIQUE,
  pan                  TEXT,
  state_code           CHAR(2) NOT NULL DEFAULT '33', -- 33 = Tamil Nadu
  address_line         TEXT,
  city                 TEXT,
  pincode              TEXT,
  phone                TEXT,
  email                TEXT,
  bank_account_holder  TEXT,
  bank_name            TEXT,
  bank_account_no      TEXT,
  bank_ifsc            TEXT,
  bank_branch          TEXT,
  logo_url             TEXT,
  invoice_terms        TEXT,
  quotation_terms      TEXT,
  is_active            BOOLEAN NOT NULL DEFAULT TRUE,
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- =====================================================================
--  2. USERS, ROLES, PERMISSIONS
-- =====================================================================
CREATE TABLE roles (
  code   TEXT PRIMARY KEY,                            -- owner / sub_admin / ...
  label  TEXT NOT NULL
);

-- module codes = sidebar menu names of the Flutter app
CREATE TABLE modules (
  code        TEXT PRIMARY KEY,                       -- 'Invoices'
  sort_order  INT NOT NULL DEFAULT 0
);

CREATE TABLE users (
  id               BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  full_name        TEXT NOT NULL,
  username         TEXT NOT NULL,
  mobile           CHAR(10) NOT NULL CHECK (mobile ~ '^[6-9][0-9]{9}$'),
  email            TEXT,                              -- info only, NOT used to log in
  password_hash    TEXT NOT NULL,                     -- bcrypt / argon2 hash
  role_code        TEXT NOT NULL REFERENCES roles(code),
  is_active        BOOLEAN NOT NULL DEFAULT TRUE,
  failed_attempts  INT NOT NULL DEFAULT 0,
  locked_until     TIMESTAMPTZ,
  last_login_at    TIMESTAMPTZ,
  token_version    INT NOT NULL DEFAULT 0,             -- +1 = logs the user out everywhere
  created_by       BIGINT REFERENCES users(id),
  created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);
-- login is by username OR mobile -> both must be unique
CREATE UNIQUE INDEX ux_users_username ON users (lower(username));
CREATE UNIQUE INDEX ux_users_mobile   ON users (mobile);

-- which modules a user may open (owner sets this in User Management)
CREATE TABLE user_module_permissions (
  user_id      BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  module_code  TEXT   NOT NULL REFERENCES modules(code),
  can_view     BOOLEAN NOT NULL DEFAULT TRUE,
  can_create   BOOLEAN NOT NULL DEFAULT FALSE,
  can_edit     BOOLEAN NOT NULL DEFAULT FALSE,
  can_delete   BOOLEAN NOT NULL DEFAULT FALSE,
  PRIMARY KEY (user_id, module_code)
);

CREATE TABLE user_business_accounts (
  user_id              BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  business_account_id  BIGINT NOT NULL REFERENCES business_accounts(id),
  PRIMARY KEY (user_id, business_account_id)
);

CREATE TABLE refresh_tokens (
  id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id     BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  token_hash  TEXT NOT NULL UNIQUE,
  user_agent  TEXT,
  ip_address  TEXT,
  replaced_by BIGINT,                                 -- id of the token that replaced this one
  expires_at  TIMESTAMPTZ NOT NULL,
  revoked_at  TIMESTAMPTZ,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX ix_refresh_tokens_user ON refresh_tokens (user_id);

-- =====================================================================
--  3. CUSTOMERS / DEALERS / SUPPLIERS
-- =====================================================================
CREATE TABLE parties (                                -- customers AND dealers
  id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  party_type      TEXT NOT NULL CHECK (party_type IN ('customer','dealer')),
  party_kind      TEXT NOT NULL DEFAULT 'individual'
                  CHECK (party_kind IN ('individual','company')),
  name            TEXT NOT NULL,
  dealer_contact  TEXT,                               -- requirement #3
  phone           TEXT,
  email           TEXT,
  address_line    TEXT,
  city            TEXT,
  state           TEXT,
  state_code      CHAR(2),
  pincode         TEXT,
  gstin           TEXT,
  opening_balance NUMERIC(14,2) NOT NULL DEFAULT 0,   -- + = party owes us
  credit_limit    NUMERIC(14,2),
  notes           TEXT,
  is_active       BOOLEAN NOT NULL DEFAULT TRUE,
  created_by      BIGINT REFERENCES users(id),
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX ix_parties_name  ON parties (lower(name));
CREATE INDEX ix_parties_phone ON parties (phone);
CREATE INDEX ix_parties_type  ON parties (party_type);

CREATE TABLE suppliers (
  id            BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name          TEXT NOT NULL,
  contact_person TEXT,
  phone         TEXT,
  email         TEXT,
  address_line  TEXT,
  city          TEXT,
  state_code    CHAR(2),
  gstin         TEXT,
  is_active     BOOLEAN NOT NULL DEFAULT TRUE,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- =====================================================================
--  4. PRODUCTS & STOCK
-- =====================================================================
CREATE TABLE product_categories (
  id    BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name  TEXT NOT NULL UNIQUE
);

CREATE TABLE products (
  id               BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  code             TEXT NOT NULL UNIQUE,
  name             TEXT NOT NULL,
  category_id      BIGINT REFERENCES product_categories(id),
  material         TEXT,
  dimensions       TEXT,
  hsn_code         TEXT NOT NULL,                      -- requirement #10
  gst_rate         NUMERIC(5,2) NOT NULL CHECK (gst_rate BETWEEN 0 AND 28),
  unit             TEXT NOT NULL DEFAULT 'Pc(s)',
  selling_price    NUMERIC(14,2) NOT NULL DEFAULT 0 CHECK (selling_price >= 0),
  production_cost  NUMERIC(14,2) NOT NULL DEFAULT 0 CHECK (production_cost >= 0),
  min_stock_level  NUMERIC(12,3) NOT NULL DEFAULT 0,   -- default low-stock level
  is_active        BOOLEAN NOT NULL DEFAULT TRUE,
  created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX ix_products_name ON products (lower(name));

CREATE TABLE account_stock (                          -- current stock per business account
  business_account_id BIGINT NOT NULL REFERENCES business_accounts(id),
  product_id      BIGINT NOT NULL REFERENCES products(id),
  quantity        NUMERIC(12,3) NOT NULL DEFAULT 0 CHECK (quantity >= 0),
  min_stock_level NUMERIC(12,3),                       -- overrides products.min_stock_level
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (business_account_id, product_id)
);

CREATE TABLE stock_movements (                        -- the stock ledger
  id             BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  business_account_id BIGINT NOT NULL REFERENCES business_accounts(id),
  product_id     BIGINT NOT NULL REFERENCES products(id),
  movement_type  TEXT NOT NULL CHECK (movement_type IN (
                   'opening','purchase_in','sale_out','sales_return_in',
                   'purchase_return_out','adjustment','reversal')),
  quantity       NUMERIC(12,3) NOT NULL CHECK (quantity <> 0), -- + in, - out
  ref_type       TEXT,                                 -- 'invoice','purchase',...
  ref_id         BIGINT,
  notes          TEXT,
  created_by     BIGINT REFERENCES users(id),
  created_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX ix_stock_mov_ref     ON stock_movements (ref_type, ref_id);
CREATE INDEX ix_stock_mov_product ON stock_movements (business_account_id, product_id, created_at);

-- every movement automatically updates account_stock (fails if it would go < 0)
CREATE OR REPLACE FUNCTION apply_stock_movement() RETURNS trigger AS $$
BEGIN
  UPDATE account_stock
     SET quantity = quantity + NEW.quantity, updated_at = now()
   WHERE business_account_id = NEW.business_account_id AND product_id = NEW.product_id;

  IF NOT FOUND THEN
    IF NEW.quantity < 0 THEN
      RAISE EXCEPTION 'Insufficient stock: product % has no stock in account %',
        NEW.product_id, NEW.business_account_id;
    END IF;
    INSERT INTO account_stock (business_account_id, product_id, quantity)
    VALUES (NEW.business_account_id, NEW.product_id, NEW.quantity)
    ON CONFLICT (business_account_id, product_id)
    DO UPDATE SET quantity = account_stock.quantity + EXCLUDED.quantity,
                  updated_at = now();
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_apply_stock_movement
AFTER INSERT ON stock_movements
FOR EACH ROW EXECUTE FUNCTION apply_stock_movement();

-- =====================================================================
--  5. DOCUMENT NUMBERING  (invoice / quotation / ... series)
-- =====================================================================
CREATE TABLE document_sequences (
  id                   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  business_account_id  BIGINT REFERENCES business_accounts(id),  -- NULL = shared
  doc_type             TEXT NOT NULL CHECK (doc_type IN (
                         'invoice','quotation','sales_order','receipt','purchase',
                         'sales_return','purchase_return')),
  fiscal_year          TEXT NOT NULL,                  -- '2026-27'
  prefix               TEXT NOT NULL DEFAULT '',       -- 'F/'  or  '2026/'
  pad_length           INT  NOT NULL DEFAULT 0 CHECK (pad_length BETWEEN 0 AND 10),
  last_number          INT  NOT NULL DEFAULT 0 CHECK (last_number >= 0),
  account_key          BIGINT GENERATED ALWAYS AS (COALESCE(business_account_id,0)) STORED,
  updated_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (account_key, doc_type, fiscal_year)
);

-- Takes the next number. CALL IT INSIDE THE TRANSACTION THAT SAVES THE DOCUMENT.
-- One series per business account + document type + fiscal year
-- (GST needs a unique, continuous number per GSTIN).
-- The row lock makes two users saving at the same time get different numbers.
CREATE OR REPLACE FUNCTION next_document_number(
  p_account BIGINT, p_type TEXT, p_fy TEXT)
RETURNS TABLE (out_sequence_id BIGINT, out_seq_no INT, out_doc_no TEXT) AS $$
DECLARE
  v_seq document_sequences%ROWTYPE;
BEGIN
  INSERT INTO document_sequences
         (business_account_id, doc_type, fiscal_year, prefix, pad_length)
  VALUES (p_account, p_type, p_fy,
          CASE p_type WHEN 'invoice'         THEN 'F/'
                      WHEN 'quotation'       THEN left(p_fy,4) || '/'
                      WHEN 'sales_order'     THEN 'SO-'
                      WHEN 'receipt'         THEN 'RC-'
                      WHEN 'purchase'        THEN 'PU-'
                      WHEN 'sales_return'    THEN 'SR-'
                      WHEN 'purchase_return' THEN 'PR-' END,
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

-- copy of every deleted document (for the auditor page)
CREATE TABLE deleted_documents (
  id                   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  doc_type             TEXT NOT NULL,
  doc_no               TEXT NOT NULL,
  seq_no               INT,
  business_account_id  BIGINT,
  snapshot             JSONB NOT NULL,                 -- header + items
  reason               TEXT,
  deleted_by           BIGINT REFERENCES users(id),
  deleted_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- =====================================================================
--  6. SALES ORDERS
-- =====================================================================
CREATE TABLE sales_orders (
  id                   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  business_account_id  BIGINT NOT NULL REFERENCES business_accounts(id),
  sequence_id          BIGINT REFERENCES document_sequences(id),
  seq_no               INT,
  order_no             TEXT NOT NULL,                  -- 'SO-001'
  fiscal_year          TEXT NOT NULL,
  party_id             BIGINT NOT NULL REFERENCES parties(id),
  order_date           DATE NOT NULL DEFAULT CURRENT_DATE,
  status               TEXT NOT NULL DEFAULT 'open'
                       CHECK (status IN ('open','quoted','invoiced','cancelled')),
  notes                TEXT,
  created_by           BIGINT REFERENCES users(id),
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (sequence_id, seq_no),
  UNIQUE (business_account_id, fiscal_year, order_no)
);

CREATE TABLE sales_order_items (
  id             BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  sales_order_id BIGINT NOT NULL REFERENCES sales_orders(id) ON DELETE CASCADE,
  line_no        INT NOT NULL,
  product_id     BIGINT REFERENCES products(id),
  description    TEXT NOT NULL,
  hsn_code       TEXT,
  color          TEXT,
  quantity       NUMERIC(12,3) NOT NULL CHECK (quantity > 0),
  unit           TEXT NOT NULL DEFAULT 'Pc(s)',
  rate           NUMERIC(14,2) NOT NULL DEFAULT 0,
  gst_rate       NUMERIC(5,2) NOT NULL DEFAULT 0
);

-- =====================================================================
--  7. QUOTATIONS   (with price / without price, GST optional, rent, advance)
-- =====================================================================
CREATE TABLE quotations (
  id                   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  business_account_id  BIGINT NOT NULL REFERENCES business_accounts(id),
  sequence_id          BIGINT REFERENCES document_sequences(id),
  seq_no               INT,
  quotation_no         TEXT NOT NULL,                  -- '2026/0248'
  fiscal_year          TEXT NOT NULL,
  party_id             BIGINT NOT NULL REFERENCES parties(id),
  sales_order_id       BIGINT REFERENCES sales_orders(id),      -- requirement #24
  quotation_date       DATE NOT NULL DEFAULT CURRENT_DATE,
  valid_until          DATE,
  price_mode           TEXT NOT NULL DEFAULT 'with_price'
                       CHECK (price_mode IN ('with_price','without_price')),  -- #23
  gst_enabled          BOOLEAN NOT NULL DEFAULT FALSE,                        -- #19
  party_display_mode   TEXT NOT NULL DEFAULT 'full'
                       CHECK (party_display_mode IN ('full','name_gst_only')),-- #20
  po_no                TEXT,
  po_date              DATE,
  dispatched_thru      TEXT,
  vehicle_no           TEXT,
  eway_bill_no         TEXT,
  eway_bill_date       DATE,
  subtotal             NUMERIC(14,2) NOT NULL DEFAULT 0,
  discount_total       NUMERIC(14,2) NOT NULL DEFAULT 0,
  taxable_value        NUMERIC(14,2) NOT NULL DEFAULT 0,
  cgst_amount          NUMERIC(14,2) NOT NULL DEFAULT 0,
  sgst_amount          NUMERIC(14,2) NOT NULL DEFAULT 0,
  igst_amount          NUMERIC(14,2) NOT NULL DEFAULT 0,
  additional_rent      NUMERIC(14,2) NOT NULL DEFAULT 0,        -- #18 auto rent
  round_off            NUMERIC(8,2)  NOT NULL DEFAULT 0,
  grand_total          NUMERIC(14,2) NOT NULL DEFAULT 0,
  advance_amount       NUMERIC(14,2) NOT NULL DEFAULT 0,        -- #18 advance
  status               TEXT NOT NULL DEFAULT 'draft'
                       CHECK (status IN ('draft','issued','accepted','converted','cancelled')),
  cancelled_at         TIMESTAMPTZ,
  cancel_reason        TEXT,
  terms                TEXT,
  notes                TEXT,
  created_by           BIGINT REFERENCES users(id),
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (sequence_id, seq_no),
  UNIQUE (business_account_id, fiscal_year, quotation_no)
);
CREATE INDEX ix_quotations_party ON quotations (party_id);

CREATE TABLE quotation_items (
  id            BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  quotation_id  BIGINT NOT NULL REFERENCES quotations(id) ON DELETE CASCADE,
  line_no       INT NOT NULL,
  product_id    BIGINT REFERENCES products(id),
  description   TEXT NOT NULL,
  hsn_code      TEXT,
  color         TEXT,
  quantity      NUMERIC(12,3) NOT NULL CHECK (quantity > 0),
  unit          TEXT NOT NULL DEFAULT 'Pc(s)',
  rate          NUMERIC(14,2) NOT NULL DEFAULT 0,
  discount_pct  NUMERIC(5,2)  NOT NULL DEFAULT 0,
  gst_rate      NUMERIC(5,2)  NOT NULL DEFAULT 0,
  taxable_value NUMERIC(14,2) NOT NULL DEFAULT 0,
  cgst_amount   NUMERIC(14,2) NOT NULL DEFAULT 0,
  sgst_amount   NUMERIC(14,2) NOT NULL DEFAULT 0,
  igst_amount   NUMERIC(14,2) NOT NULL DEFAULT 0,
  line_total    NUMERIC(14,2) NOT NULL DEFAULT 0
);

-- =====================================================================
--  8. TAX INVOICES   (GST, e-invoice / e-way fields, advance deduction)
-- =====================================================================
CREATE TABLE invoices (
  id                   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  business_account_id  BIGINT NOT NULL REFERENCES business_accounts(id),
  sequence_id          BIGINT NOT NULL REFERENCES document_sequences(id),
  seq_no               INT    NOT NULL,
  invoice_no           TEXT   NOT NULL,                -- 'F/130'
  fiscal_year          TEXT   NOT NULL,
  party_id             BIGINT NOT NULL REFERENCES parties(id),
  sales_order_id       BIGINT REFERENCES sales_orders(id),
  quotation_id         BIGINT REFERENCES quotations(id),
  invoice_date         DATE   NOT NULL DEFAULT CURRENT_DATE,
  supply_type          TEXT   NOT NULL DEFAULT 'intra_state'
                       CHECK (supply_type IN ('intra_state','inter_state')),  -- CGST+SGST vs IGST
  place_of_supply      CHAR(2),
  party_display_mode   TEXT NOT NULL DEFAULT 'full'
                       CHECK (party_display_mode IN ('full','name_gst_only')),-- #20
  po_no                TEXT,
  po_date              DATE,
  lr_no                TEXT,
  lr_date              DATE,
  dispatched_thru      TEXT,
  vehicle_no           TEXT,
  eway_bill_no         TEXT,
  eway_bill_date       DATE,
  irn                  TEXT,                           -- e-invoice (optional, #9)
  irn_date             TIMESTAMPTZ,
  ack_no               TEXT,
  qr_code_text         TEXT,
  subtotal             NUMERIC(14,2) NOT NULL DEFAULT 0,
  discount_total       NUMERIC(14,2) NOT NULL DEFAULT 0,
  taxable_value        NUMERIC(14,2) NOT NULL DEFAULT 0,
  cgst_amount          NUMERIC(14,2) NOT NULL DEFAULT 0,
  sgst_amount          NUMERIC(14,2) NOT NULL DEFAULT 0,
  igst_amount          NUMERIC(14,2) NOT NULL DEFAULT 0,
  additional_rent      NUMERIC(14,2) NOT NULL DEFAULT 0,   -- auto rent
  round_off            NUMERIC(8,2)  NOT NULL DEFAULT 0,
  grand_total          NUMERIC(14,2) NOT NULL DEFAULT 0 CHECK (grand_total >= 0),
  advance_adjusted     NUMERIC(14,2) NOT NULL DEFAULT 0,   -- advance deducted before billing
  status               TEXT NOT NULL DEFAULT 'issued'
                       CHECK (status IN ('draft','issued','cancelled')),
  cancelled_at         TIMESTAMPTZ,
  cancelled_by         BIGINT REFERENCES users(id),
  cancel_reason        TEXT,
  terms                TEXT,
  notes                TEXT,
  created_by           BIGINT REFERENCES users(id),
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (sequence_id, seq_no),
  UNIQUE (business_account_id, fiscal_year, invoice_no)
);
CREATE INDEX ix_invoices_party  ON invoices (party_id);
CREATE INDEX ix_invoices_date   ON invoices (invoice_date);
CREATE INDEX ix_invoices_account ON invoices (business_account_id, invoice_date);

CREATE TABLE invoice_items (
  id            BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  invoice_id    BIGINT NOT NULL REFERENCES invoices(id) ON DELETE CASCADE,
  line_no       INT NOT NULL,
  product_id    BIGINT REFERENCES products(id),
  description   TEXT NOT NULL,
  hsn_code      TEXT NOT NULL,
  quantity      NUMERIC(12,3) NOT NULL CHECK (quantity > 0),
  unit          TEXT NOT NULL DEFAULT 'Pc(s)',
  rate          NUMERIC(14,2) NOT NULL DEFAULT 0,
  discount_pct  NUMERIC(5,2)  NOT NULL DEFAULT 0,
  gst_rate      NUMERIC(5,2)  NOT NULL DEFAULT 0,
  taxable_value NUMERIC(14,2) NOT NULL DEFAULT 0,
  cgst_amount   NUMERIC(14,2) NOT NULL DEFAULT 0,
  sgst_amount   NUMERIC(14,2) NOT NULL DEFAULT 0,
  igst_amount   NUMERIC(14,2) NOT NULL DEFAULT 0,
  line_total    NUMERIC(14,2) NOT NULL DEFAULT 0
);
CREATE INDEX ix_invoice_items_invoice ON invoice_items (invoice_id);

-- =====================================================================
--  9. PAYMENTS, RECEIPTS, OUTSTANDING   (Razorpay: GPay / card / UPI)
-- =====================================================================
CREATE TABLE payments (
  id                   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  business_account_id  BIGINT NOT NULL REFERENCES business_accounts(id),
  sequence_id          BIGINT REFERENCES document_sequences(id),
  seq_no               INT,
  receipt_no           TEXT NOT NULL,                  -- 'RC-001'
  fiscal_year          TEXT NOT NULL,
  party_id             BIGINT NOT NULL REFERENCES parties(id),
  payment_date         DATE NOT NULL DEFAULT CURRENT_DATE,
  amount               NUMERIC(14,2) NOT NULL CHECK (amount > 0),
  method               TEXT NOT NULL CHECK (method IN (
                         'cash','upi','card','bank_transfer','cheque','razorpay')),
  is_advance           BOOLEAN NOT NULL DEFAULT FALSE,
  status               TEXT NOT NULL DEFAULT 'success'
                       CHECK (status IN ('pending','success','failed','refunded')),
  reference_no         TEXT,                           -- cheque / UTR number
  razorpay_order_id    TEXT,
  razorpay_payment_id  TEXT UNIQUE,
  razorpay_signature   TEXT,
  notes                TEXT,
  created_by           BIGINT REFERENCES users(id),
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (sequence_id, seq_no),
  UNIQUE (business_account_id, fiscal_year, receipt_no)
);
CREATE INDEX ix_payments_party ON payments (party_id);

-- which invoice a payment (or advance) settles; one payment can cover many bills
CREATE TABLE payment_allocations (
  id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  payment_id  BIGINT NOT NULL REFERENCES payments(id) ON DELETE CASCADE,
  invoice_id  BIGINT NOT NULL REFERENCES invoices(id),
  amount      NUMERIC(14,2) NOT NULL CHECK (amount > 0),
  UNIQUE (payment_id, invoice_id)
);
CREATE INDEX ix_alloc_invoice ON payment_allocations (invoice_id);

-- =====================================================================
--  10. PURCHASES (suppliers, purchase bills, incoming stock)
-- =====================================================================
CREATE TABLE purchases (
  id                   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  business_account_id  BIGINT NOT NULL REFERENCES business_accounts(id),
  sequence_id          BIGINT REFERENCES document_sequences(id),
  seq_no               INT,
  purchase_no          TEXT NOT NULL,
  fiscal_year          TEXT NOT NULL,
  supplier_id          BIGINT NOT NULL REFERENCES suppliers(id),
  supplier_invoice_no  TEXT,
  purchase_date        DATE NOT NULL DEFAULT CURRENT_DATE,
  taxable_value        NUMERIC(14,2) NOT NULL DEFAULT 0,
  cgst_amount          NUMERIC(14,2) NOT NULL DEFAULT 0,
  sgst_amount          NUMERIC(14,2) NOT NULL DEFAULT 0,
  igst_amount          NUMERIC(14,2) NOT NULL DEFAULT 0,
  grand_total          NUMERIC(14,2) NOT NULL DEFAULT 0,
  amount_paid          NUMERIC(14,2) NOT NULL DEFAULT 0,
  status               TEXT NOT NULL DEFAULT 'received'
                       CHECK (status IN ('draft','received','cancelled')),
  notes                TEXT,
  created_by           BIGINT REFERENCES users(id),
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (sequence_id, seq_no),
  UNIQUE (business_account_id, fiscal_year, purchase_no)
);

CREATE TABLE purchase_items (
  id            BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  purchase_id   BIGINT NOT NULL REFERENCES purchases(id) ON DELETE CASCADE,
  line_no       INT NOT NULL,
  product_id    BIGINT NOT NULL REFERENCES products(id),
  hsn_code      TEXT,
  quantity      NUMERIC(12,3) NOT NULL CHECK (quantity > 0),
  rate          NUMERIC(14,2) NOT NULL DEFAULT 0,
  gst_rate      NUMERIC(5,2)  NOT NULL DEFAULT 0,
  taxable_value NUMERIC(14,2) NOT NULL DEFAULT 0,
  gst_amount    NUMERIC(14,2) NOT NULL DEFAULT 0,
  line_total    NUMERIC(14,2) NOT NULL DEFAULT 0
);

-- =====================================================================
--  11. RETURNS (sales return / purchase return)
-- =====================================================================
CREATE TABLE sales_returns (
  id                   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  business_account_id  BIGINT NOT NULL REFERENCES business_accounts(id),
  sequence_id          BIGINT REFERENCES document_sequences(id),
  seq_no               INT,
  return_no            TEXT NOT NULL,
  fiscal_year          TEXT NOT NULL,
  invoice_id           BIGINT NOT NULL REFERENCES invoices(id),
  party_id             BIGINT NOT NULL REFERENCES parties(id),
  return_date          DATE NOT NULL DEFAULT CURRENT_DATE,
  reason               TEXT,
  taxable_value        NUMERIC(14,2) NOT NULL DEFAULT 0,
  gst_amount           NUMERIC(14,2) NOT NULL DEFAULT 0,
  total_amount         NUMERIC(14,2) NOT NULL DEFAULT 0,
  status               TEXT NOT NULL DEFAULT 'completed'
                       CHECK (status IN ('draft','completed','cancelled')),
  created_by           BIGINT REFERENCES users(id),
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (sequence_id, seq_no),
  UNIQUE (business_account_id, fiscal_year, return_no)
);

CREATE TABLE sales_return_items (
  id               BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  sales_return_id  BIGINT NOT NULL REFERENCES sales_returns(id) ON DELETE CASCADE,
  invoice_item_id  BIGINT REFERENCES invoice_items(id),
  product_id       BIGINT NOT NULL REFERENCES products(id),
  quantity         NUMERIC(12,3) NOT NULL CHECK (quantity > 0),
  rate             NUMERIC(14,2) NOT NULL DEFAULT 0,
  gst_rate         NUMERIC(5,2)  NOT NULL DEFAULT 0,
  line_total       NUMERIC(14,2) NOT NULL DEFAULT 0
);

CREATE TABLE purchase_returns (
  id                   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  business_account_id  BIGINT NOT NULL REFERENCES business_accounts(id),
  sequence_id          BIGINT REFERENCES document_sequences(id),
  seq_no               INT,
  return_no            TEXT NOT NULL,
  fiscal_year          TEXT NOT NULL,
  purchase_id          BIGINT NOT NULL REFERENCES purchases(id),
  supplier_id          BIGINT NOT NULL REFERENCES suppliers(id),
  return_date          DATE NOT NULL DEFAULT CURRENT_DATE,
  reason               TEXT,
  taxable_value        NUMERIC(14,2) NOT NULL DEFAULT 0,
  gst_amount           NUMERIC(14,2) NOT NULL DEFAULT 0,
  total_amount         NUMERIC(14,2) NOT NULL DEFAULT 0,
  status               TEXT NOT NULL DEFAULT 'completed'
                       CHECK (status IN ('draft','completed','cancelled')),
  created_by           BIGINT REFERENCES users(id),
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (sequence_id, seq_no),
  UNIQUE (business_account_id, fiscal_year, return_no)
);

CREATE TABLE purchase_return_items (
  id                  BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  purchase_return_id  BIGINT NOT NULL REFERENCES purchase_returns(id) ON DELETE CASCADE,
  product_id          BIGINT NOT NULL REFERENCES products(id),
  quantity            NUMERIC(12,3) NOT NULL CHECK (quantity > 0),
  rate                NUMERIC(14,2) NOT NULL DEFAULT 0,
  gst_rate            NUMERIC(5,2)  NOT NULL DEFAULT 0,
  line_total          NUMERIC(14,2) NOT NULL DEFAULT 0
);

-- =====================================================================
--  12. AUDIT, NOTIFICATIONS, SETTINGS
-- =====================================================================
CREATE TABLE audit_logs (                             -- auditor page (#13)
  id           BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id      BIGINT REFERENCES users(id),
  business_account_id BIGINT REFERENCES business_accounts(id),
  action       TEXT NOT NULL,                          -- create/update/delete/cancel/login
  entity_type  TEXT NOT NULL,                          -- 'invoice','user',...
  entity_id    BIGINT,
  old_data     JSONB,
  new_data     JSONB,
  ip_address   TEXT,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX ix_audit_entity ON audit_logs (entity_type, entity_id);
CREATE INDEX ix_audit_time   ON audit_logs (created_at);

CREATE TABLE notifications (                          -- low-stock alerts etc.
  id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  business_account_id BIGINT REFERENCES business_accounts(id),
  type        TEXT NOT NULL,                           -- 'low_stock'
  product_id  BIGINT REFERENCES products(id),
  message     TEXT NOT NULL,
  is_read     BOOLEAN NOT NULL DEFAULT FALSE,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE app_settings (
  business_account_id  BIGINT REFERENCES business_accounts(id),
  key                  TEXT NOT NULL,
  value                JSONB NOT NULL,
  PRIMARY KEY (business_account_id, key)
);

-- =====================================================================
--  13. VIEWS (reports / dashboard)
-- =====================================================================
-- balance of every issued invoice
CREATE VIEW v_invoice_balance AS
SELECT i.id AS invoice_id, i.business_account_id, i.party_id,
       i.invoice_no, i.invoice_date, i.grand_total, i.advance_adjusted,
       COALESCE(SUM(pa.amount) FILTER (WHERE p.status = 'success'), 0) AS paid_amount,
       i.grand_total - i.advance_adjusted
         - COALESCE(SUM(pa.amount) FILTER (WHERE p.status = 'success'), 0) AS balance_due
FROM invoices i
LEFT JOIN payment_allocations pa ON pa.invoice_id = i.id
LEFT JOIN payments p ON p.id = pa.payment_id
WHERE i.status = 'issued'
GROUP BY i.id;

-- how much each customer / dealer still has to pay
CREATE VIEW v_party_outstanding AS
SELECT pt.id AS party_id, pt.name, pt.party_type,
       pt.opening_balance + COALESCE(SUM(b.balance_due), 0) AS outstanding
FROM parties pt
LEFT JOIN v_invoice_balance b ON b.party_id = pt.id
GROUP BY pt.id;

-- products at or below the minimum level (low-stock notification)
CREATE VIEW v_low_stock AS
SELECT acs.business_account_id, ba.display_name AS account_name,
       p.id AS product_id, p.code, p.name,
       acs.quantity,
       COALESCE(acs.min_stock_level, p.min_stock_level) AS min_level
FROM account_stock acs
JOIN products p           ON p.id = acs.product_id AND p.is_active
JOIN business_accounts ba ON ba.id = acs.business_account_id
WHERE acs.quantity <= COALESCE(acs.min_stock_level, p.min_stock_level);

-- =====================================================================
--  14. SAFE CANCEL / DELETE FUNCTIONS   (numbering rules - see top)
-- =====================================================================
-- Cancel any invoice: number is kept, stock is returned, status = cancelled.
CREATE OR REPLACE FUNCTION cancel_invoice(p_invoice_id BIGINT, p_user BIGINT, p_reason TEXT)
RETURNS VOID AS $$
DECLARE
  inv invoices%ROWTYPE;
BEGIN
  SELECT * INTO inv FROM invoices WHERE id = p_invoice_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Invoice % not found', p_invoice_id; END IF;
  IF inv.status = 'cancelled' THEN RAISE EXCEPTION 'Invoice % is already cancelled', inv.invoice_no; END IF;

  -- put the stock back
  INSERT INTO stock_movements (business_account_id, product_id, movement_type, quantity,
                               ref_type, ref_id, notes, created_by)
  SELECT m.business_account_id, m.product_id, 'reversal', -m.quantity,
         'invoice', inv.id, 'Invoice ' || inv.invoice_no || ' cancelled', p_user
  FROM stock_movements m
  WHERE m.ref_type = 'invoice' AND m.ref_id = inv.id AND m.movement_type = 'sale_out';

  UPDATE invoices SET status = 'cancelled', cancelled_at = now(),
         cancelled_by = p_user, cancel_reason = p_reason WHERE id = inv.id;

  INSERT INTO audit_logs (user_id, business_account_id, action, entity_type, entity_id, old_data)
  VALUES (p_user, inv.business_account_id, 'cancel', 'invoice', inv.id, jsonb_build_object('invoice_no', inv.invoice_no, 'reason', p_reason));
END;
$$ LANGUAGE plpgsql;

-- Delete ONLY the latest invoice of its series; its number is given back.
CREATE OR REPLACE FUNCTION delete_latest_invoice(p_invoice_id BIGINT, p_user BIGINT, p_reason TEXT)
RETURNS VOID AS $$
DECLARE
  inv invoices%ROWTYPE;
  seq document_sequences%ROWTYPE;
BEGIN
  SELECT * INTO inv FROM invoices WHERE id = p_invoice_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Invoice % not found', p_invoice_id; END IF;

  SELECT * INTO seq FROM document_sequences WHERE id = inv.sequence_id FOR UPDATE;

  IF inv.seq_no <> seq.last_number THEN
    RAISE EXCEPTION 'Only the latest invoice (% %) can be deleted. Cancel invoice % instead.',
      seq.prefix, seq.last_number, inv.invoice_no;
  END IF;
  IF inv.irn IS NOT NULL OR inv.eway_bill_no IS NOT NULL THEN
    RAISE EXCEPTION 'Invoice % has an e-invoice / e-way bill. Cancel it instead of deleting.', inv.invoice_no;
  END IF;
  IF EXISTS (SELECT 1 FROM payment_allocations WHERE invoice_id = inv.id) THEN
    RAISE EXCEPTION 'Invoice % has payments linked. Remove the payments first or cancel it.', inv.invoice_no;
  END IF;
  IF EXISTS (SELECT 1 FROM sales_returns WHERE invoice_id = inv.id) THEN
    RAISE EXCEPTION 'Invoice % has a sales return. Cancel it instead of deleting.', inv.invoice_no;
  END IF;

  -- keep a full copy for the auditor
  INSERT INTO deleted_documents (doc_type, doc_no, seq_no, business_account_id,
                                 snapshot, reason, deleted_by)
  VALUES ('invoice', inv.invoice_no, inv.seq_no, inv.business_account_id,
          to_jsonb(inv) || jsonb_build_object('items',
            (SELECT COALESCE(jsonb_agg(to_jsonb(i)), '[]'::jsonb)
               FROM invoice_items i WHERE i.invoice_id = inv.id)),
          p_reason, p_user);

  -- give the stock back (only if the invoice was not already cancelled)
  IF inv.status = 'issued' THEN
    INSERT INTO stock_movements (business_account_id, product_id, movement_type, quantity,
                                 ref_type, ref_id, notes, created_by)
    SELECT m.business_account_id, m.product_id, 'reversal', -m.quantity,
           'invoice', inv.id, 'Invoice ' || inv.invoice_no || ' deleted', p_user
    FROM stock_movements m
    WHERE m.ref_type = 'invoice' AND m.ref_id = inv.id AND m.movement_type = 'sale_out';
  END IF;

  DELETE FROM invoices WHERE id = inv.id;
  UPDATE document_sequences SET last_number = last_number - 1, updated_at = now()
   WHERE id = seq.id;                                  -- number is free again

  INSERT INTO audit_logs (user_id, business_account_id, action, entity_type, entity_id, old_data)
  VALUES (p_user, inv.business_account_id, 'delete', 'invoice', inv.id,
          jsonb_build_object('invoice_no', inv.invoice_no, 'reason', p_reason));
END;
$$ LANGUAGE plpgsql;

-- Same rule for quotations (no stock / GST filing involved).
CREATE OR REPLACE FUNCTION delete_latest_quotation(p_quotation_id BIGINT, p_user BIGINT, p_reason TEXT)
RETURNS VOID AS $$
DECLARE
  q   quotations%ROWTYPE;
  seq document_sequences%ROWTYPE;
BEGIN
  SELECT * INTO q FROM quotations WHERE id = p_quotation_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Quotation % not found', p_quotation_id; END IF;

  SELECT * INTO seq FROM document_sequences WHERE id = q.sequence_id FOR UPDATE;

  IF q.seq_no <> seq.last_number THEN
    RAISE EXCEPTION 'Only the latest quotation (% %) can be deleted. Cancel quotation % instead.',
      seq.prefix, seq.last_number, q.quotation_no;
  END IF;
  IF EXISTS (SELECT 1 FROM invoices WHERE quotation_id = q.id) THEN
    RAISE EXCEPTION 'Quotation % is already converted to an invoice.', q.quotation_no;
  END IF;

  INSERT INTO deleted_documents (doc_type, doc_no, seq_no, business_account_id,
                                 snapshot, reason, deleted_by)
  VALUES ('quotation', q.quotation_no, q.seq_no, q.business_account_id,
          to_jsonb(q) || jsonb_build_object('items',
            (SELECT COALESCE(jsonb_agg(to_jsonb(i)), '[]'::jsonb)
               FROM quotation_items i WHERE i.quotation_id = q.id)),
          p_reason, p_user);

  DELETE FROM quotations WHERE id = q.id;
  UPDATE document_sequences SET last_number = last_number - 1, updated_at = now()
   WHERE id = seq.id;

  INSERT INTO audit_logs (user_id, business_account_id, action, entity_type, entity_id, old_data)
  VALUES (p_user, q.business_account_id, 'delete', 'quotation', q.id,
          jsonb_build_object('quotation_no', q.quotation_no, 'reason', p_reason));
END;
$$ LANGUAGE plpgsql;

-- =====================================================================
--  15. updated_at triggers
-- =====================================================================
DO $$
DECLARE t TEXT;
BEGIN
  FOREACH t IN ARRAY ARRAY['business_accounts','users','parties','suppliers',
    'products','sales_orders','quotations','invoices','payments','purchases'] LOOP
    EXECUTE format('CREATE TRIGGER trg_%I_updated BEFORE UPDATE ON %I
                    FOR EACH ROW EXECUTE FUNCTION set_updated_at()', t, t);
  END LOOP;
END $$;

-- =====================================================================
--  16. SEED DATA
-- =====================================================================
INSERT INTO roles (code, label) VALUES
  ('owner','Owner / Main Admin'),
  ('sub_admin','Sub Admin'),
  ('billing_staff','Billing Staff'),
  ('auditor','Auditor');

INSERT INTO modules (code, sort_order) VALUES
  ('Dashboard',1),('Products',2),('Inventory',3),('Customers',4),
  ('Sales Orders',5),('Quotations',6),('Invoices',7),('Payments',8),
  ('Purchases',9),('Returns',10),('Reports',11),('Settings',12),
  ('User Management',13);

-- Fill the bank / address / GSTIN of each account from the admin screen later.
INSERT INTO business_accounts (code, display_name, legal_name, gstin, state_code) VALUES
  ('VAL','Valarmathi Industries',                     'Valarmathi Industries',                     '33JIYPS4565R1ZP', '33'),
  ('SRI','Sri Valarmathi Industries',                 'Sri Valarmathi Industries',                 NULL,              '33'),
  ('SFA','Sri Valarmathi Furnitures and Appliances',  'Sri Valarmathi Furnitures and Appliances',  NULL,              '33');

INSERT INTO product_categories (name) VALUES
  ('Sofa'),('Bed'),('Table'),('Chair'),('Storage'),('Other');


-- Bank accounts / product prices / payment links (same as migrations/009)

-- 1. Bank accounts (Quotation / Invoice pick one of these)
CREATE TABLE IF NOT EXISTS public.bank_accounts (
  id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  bank_name            VARCHAR(100) NOT NULL,
  account_holder_name  VARCHAR(150) NOT NULL,
  account_number       VARCHAR(34)  NOT NULL UNIQUE
                       CHECK (account_number ~ '^[0-9]{9,18}$'),
  ifsc_code            VARCHAR(11)  NOT NULL
                       CHECK (ifsc_code ~ '^[A-Z]{4}0[A-Z0-9]{6}$'),
  branch_name          VARCHAR(100) NOT NULL,
  account_type         VARCHAR(30)  NOT NULL
                       CHECK (account_type IN ('Savings Account','Current Account','Overdraft Account')),
  created_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at           TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS ix_bank_accounts_created_at ON public.bank_accounts (created_at DESC);
DROP TRIGGER IF EXISTS trg_bank_accounts_updated_at ON public.bank_accounts;
CREATE TRIGGER trg_bank_accounts_updated_at BEFORE UPDATE ON public.bank_accounts
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- Default (sample) bank accounts. NOT real numbers - replace with the real ones.
INSERT INTO public.bank_accounts
  (bank_name, account_holder_name, account_number, ifsc_code, branch_name, account_type)
VALUES
  ('State Bank of India','Valarmathi Industries',                    '100000000001','SBIN0000001','Salem Main','Current Account'),
  ('Indian Bank',        'Sri Valarmathi Industries',                '200000000002','IDIB000S001','Salem',     'Current Account'),
  ('Canara Bank',        'Sri Valarmathi Furnitures and Appliances', '300000000003','CNRB0000003','Salem',     'Current Account')
ON CONFLICT (account_number) DO NOTHING;

-- 2. Quotation price = products.production_cost, Invoice price = products.selling_price (no new columns).

-- 3. Which bank account is printed on the quotation / invoice
ALTER TABLE quotations ADD COLUMN IF NOT EXISTS bank_account_id UUID REFERENCES bank_accounts(id);
ALTER TABLE invoices   ADD COLUMN IF NOT EXISTS bank_account_id UUID REFERENCES bank_accounts(id);

-- 4. Payments: may belong to a quotation (advance) and remember the bank account used
ALTER TABLE payments ADD COLUMN IF NOT EXISTS quotation_id     BIGINT REFERENCES quotations(id);
ALTER TABLE payments ADD COLUMN IF NOT EXISTS bank_account_id  UUID   REFERENCES bank_accounts(id);
CREATE INDEX IF NOT EXISTS ix_payments_quotation ON payments (quotation_id);

-- Per-product Advance / Rent / own note kept exactly as typed on the Quotation and
-- Invoice screens (totals still use discount_pct etc.; these only restore the form).
ALTER TABLE quotation_items ADD COLUMN IF NOT EXISTS line_discount NUMERIC(14,2);
ALTER TABLE quotation_items ADD COLUMN IF NOT EXISTS line_advance  NUMERIC(14,2) NOT NULL DEFAULT 0;
ALTER TABLE quotation_items ADD COLUMN IF NOT EXISTS line_rent     NUMERIC(14,2) NOT NULL DEFAULT 0;
ALTER TABLE quotation_items ADD COLUMN IF NOT EXISTS line_note     TEXT;
ALTER TABLE invoice_items   ADD COLUMN IF NOT EXISTS line_discount NUMERIC(14,2);
ALTER TABLE invoice_items   ADD COLUMN IF NOT EXISTS line_advance  NUMERIC(14,2) NOT NULL DEFAULT 0;
ALTER TABLE invoice_items   ADD COLUMN IF NOT EXISTS line_rent     NUMERIC(14,2) NOT NULL DEFAULT 0;
ALTER TABLE invoice_items   ADD COLUMN IF NOT EXISTS line_note     TEXT;

-- Colour of each product line on Quotation / Invoice.
ALTER TABLE quotation_items ADD COLUMN IF NOT EXISTS line_color TEXT;
ALTER TABLE invoice_items   ADD COLUMN IF NOT EXISTS line_color TEXT;

-- Payment status of every invoice: unpaid / partial / paid
CREATE OR REPLACE VIEW v_invoice_payment_status AS
SELECT i.id AS invoice_id, i.grand_total, i.advance_adjusted,
       COALESCE(SUM(pa.amount) FILTER (WHERE p.status='success'),0) AS paid_amount,
       CASE
         WHEN COALESCE(SUM(pa.amount) FILTER (WHERE p.status='success'),0) <= 0 THEN 'unpaid'
         WHEN COALESCE(SUM(pa.amount) FILTER (WHERE p.status='success'),0) + i.advance_adjusted >= i.grand_total THEN 'paid'
         ELSE 'partial' END AS payment_status
FROM invoices i
LEFT JOIN payment_allocations pa ON pa.invoice_id = i.id
LEFT JOIN payments p ON p.id = pa.payment_id
GROUP BY i.id;

COMMIT;

-- Owner forgot-password email codes.
CREATE TABLE IF NOT EXISTS owner_email_codes (
  id         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id    BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  code_hash  TEXT   NOT NULL,
  expires_at TIMESTAMPTZ NOT NULL,
  attempts   INT    NOT NULL DEFAULT 0,
  used_at    TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS ix_owner_email_codes_user ON owner_email_codes (user_id, created_at DESC);


-- ---------------------------------------------------------------------
--  PART 2 : DEMO USERS  (same as npm run seed; passwords are bcrypt hashes)
-- ---------------------------------------------------------------------
INSERT INTO users (full_name, username, mobile, email, password_hash, role_code) VALUES
  ('Valarmathi Owner', 'owner',    '9000000001', 'dinesh20010921@gmail.com',  '$2a$10$TfQ1/L8RTiPuEH.HkcG0ruX9o43ev/DKMEAkTrbXjIC.QOa4f8b8m', 'owner'),  -- EMAIL: Owner forgot-password code goes here
  ('Sub Admin',        'subadmin', '9000000002', 'subadmin@valarmathi.com',   '$2a$10$Sxy3ChOVZFAWLiP5qw1pF.x6MvU63qowed70PRhzGbpxr7JlSt8KO', 'sub_admin'),
  ('Billing Staff',    'billing',  '9000000003', 'billing@valarmathi.com',    '$2a$10$L2pcaGxrpsEJSqbScbf7hu12yYlTC.OwAWTYyXpj3RL7bBCOFzQhS', 'billing_staff');

-- every demo user may use all 3 business accounts
INSERT INTO user_business_accounts (user_id, business_account_id)
SELECT u.id, a.id FROM users u CROSS JOIN business_accounts a;

-- modules of Sub Admin and Billing Staff (the Owner has every module)
INSERT INTO user_module_permissions (user_id, module_code, can_view, can_create, can_edit)
SELECT u.id, m.code, TRUE, TRUE, TRUE FROM users u JOIN modules m ON m.code IN ('Dashboard','Products','Inventory','Customers','Sales Orders','Quotations','Invoices','Payments','Returns','Reports')
 WHERE u.username = 'subadmin';
INSERT INTO user_module_permissions (user_id, module_code, can_view, can_create, can_edit)
SELECT u.id, m.code, TRUE, TRUE, TRUE FROM users u JOIN modules m ON m.code IN ('Dashboard','Customers','Sales Orders','Quotations','Invoices','Payments')
 WHERE u.username = 'billing';

-- check: should show 33 tables, 3 accounts, 3 users
SELECT (SELECT count(*) FROM information_schema.tables WHERE table_schema='public' AND table_type='BASE TABLE') AS tables,
       (SELECT count(*) FROM business_accounts) AS accounts,
       (SELECT count(*) FROM users) AS users;
