-- Colour of each product line on Quotation / Invoice.
ALTER TABLE quotation_items ADD COLUMN IF NOT EXISTS line_color TEXT;
ALTER TABLE invoice_items   ADD COLUMN IF NOT EXISTS line_color TEXT;
