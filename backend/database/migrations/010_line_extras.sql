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
