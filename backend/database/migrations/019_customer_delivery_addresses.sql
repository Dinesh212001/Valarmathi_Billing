-- Customer / dealer delivery address fields used by the Customers module.
-- Safe to run repeatedly; existing party records are preserved.
ALTER TABLE parties
  ADD COLUMN IF NOT EXISTS delivery_address_line TEXT,
  ADD COLUMN IF NOT EXISTS delivery_city TEXT,
  ADD COLUMN IF NOT EXISTS delivery_state TEXT;

COMMENT ON COLUMN parties.delivery_address_line IS 'Optional delivery address for customer/dealer documents';
COMMENT ON COLUMN parties.delivery_city IS 'Optional delivery city';
COMMENT ON COLUMN parties.delivery_state IS 'Optional delivery state';
