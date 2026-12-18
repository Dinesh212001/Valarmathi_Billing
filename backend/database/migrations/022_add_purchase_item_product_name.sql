-- 022: Add purchase item display and dimension fields
-- Safe to run more than once. Existing purchase records are preserved.

BEGIN;

ALTER TABLE public.purchase_items
  ADD COLUMN IF NOT EXISTS item_code TEXT,
  ADD COLUMN IF NOT EXISTS product_name TEXT,
  ADD COLUMN IF NOT EXISTS discount_amount NUMERIC(14,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS returned_quantity NUMERIC(12,3) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS width_ft NUMERIC(8,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS height_ft NUMERIC(8,2) NOT NULL DEFAULT 0;

-- Fill display fields for older purchase rows from their linked products.
UPDATE public.purchase_items AS pi
SET product_name = p.name
FROM public.products AS p
WHERE p.id = pi.product_id
  AND (pi.product_name IS NULL OR btrim(pi.product_name) = '');

UPDATE public.purchase_items AS pi
SET item_code = p.code
FROM public.products AS p
WHERE p.id = pi.product_id
  AND (pi.item_code IS NULL OR btrim(pi.item_code) = '');

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'chk_pi_dimension'
      AND conrelid = 'public.purchase_items'::regclass
  ) THEN
    ALTER TABLE public.purchase_items
      ADD CONSTRAINT chk_pi_dimension
      CHECK (width_ft >= 0 AND width_ft <= 100 AND height_ft >= 0 AND height_ft <= 100);
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'chk_pi_discount'
      AND conrelid = 'public.purchase_items'::regclass
  ) THEN
    ALTER TABLE public.purchase_items
      ADD CONSTRAINT chk_pi_discount CHECK (discount_amount >= 0);
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'chk_pi_returned'
      AND conrelid = 'public.purchase_items'::regclass
  ) THEN
    ALTER TABLE public.purchase_items
      ADD CONSTRAINT chk_pi_returned
      CHECK (returned_quantity >= 0 AND returned_quantity <= quantity);
  END IF;
END $$;

COMMIT;
