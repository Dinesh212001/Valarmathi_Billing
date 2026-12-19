-- Product dimensions: Length / Width / DEPTH / Height (Excel price list gives L, W, D, H).
ALTER TABLE products ADD COLUMN IF NOT EXISTS depth NUMERIC(12,3);

-- The form already offers "Feet" but the old check only allowed cm / inches.
ALTER TABLE products DROP CONSTRAINT IF EXISTS products_dimension_unit_check;
ALTER TABLE products ADD CONSTRAINT products_dimension_unit_check
  CHECK (dimension_unit IN ('cm','inches','feet'));

-- Case-insensitive unique category names (categories can now be typed in manually).
CREATE UNIQUE INDEX IF NOT EXISTS ux_product_categories_name_ci
  ON product_categories (lower(name));
