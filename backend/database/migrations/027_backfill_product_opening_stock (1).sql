-- 027: copy old product quantities into the stock ledger.
--
-- Before this fix, adding a product saved its quantity only in
-- products.total_stock, which Inventory never reads (it reads account_stock,
-- fed by stock_movements). So those products showed 0 in Inventory.
--
-- This inserts one 'opening' movement per product per linked business account
-- (same rule as the product form: stock 10 + 3 accounts = 10 in each).
-- The trigger then updates account_stock automatically.
--
-- Safe to run again: only products with NO stock_movements at all are touched,
-- so a product is never backfilled twice, even if its stock later drops to 0.
INSERT INTO stock_movements
  (business_account_id, product_id, movement_type, quantity, ref_type, notes)
SELECT pba.business_account_id,
       p.id,
       'opening',
       p.total_stock,
       'product_create',
       'Backfill from products.total_stock'
  FROM products p
  JOIN product_business_accounts pba ON pba.product_id = p.id
 WHERE p.total_stock > 0
   AND NOT EXISTS (SELECT 1 FROM stock_movements m WHERE m.product_id = p.id);
