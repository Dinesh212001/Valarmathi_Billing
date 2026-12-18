-- Fields the Flutter screens already use for Sales Orders and Quotations.
-- Safe to run again.

-- Sales orders: delivery date + the status steps shown in the app.
ALTER TABLE sales_orders ADD COLUMN IF NOT EXISTS delivery_date DATE;
ALTER TABLE sales_orders DROP CONSTRAINT IF EXISTS sales_orders_status_check;
ALTER TABLE sales_orders ADD CONSTRAINT sales_orders_status_check
  CHECK (status IN ('open','quoted','invoiced','cancelled',
                    'new','confirmed','production','quality_check',
                    'ready_for_delivery','delivered'));

-- Quotations: the app also has Rejected and Expired.
ALTER TABLE quotations DROP CONSTRAINT IF EXISTS quotations_status_check;
ALTER TABLE quotations ADD CONSTRAINT quotations_status_check
  CHECK (status IN ('draft','issued','accepted','converted','cancelled',
                    'rejected','expired'));
