-- Recreate v_low_stock against account_stock / business_accounts so
-- dashboard queries can filter by business_account_id.
DROP VIEW IF EXISTS v_low_stock;

CREATE VIEW v_low_stock AS
SELECT acs.business_account_id, ba.display_name AS account_name,
       p.id AS product_id, p.code, p.name,
       acs.quantity,
       COALESCE(acs.min_stock_level, p.min_stock_level) AS min_level
FROM account_stock acs
JOIN products p           ON p.id = acs.product_id AND p.is_active
JOIN business_accounts ba ON ba.id = acs.business_account_id
WHERE acs.quantity <= COALESCE(acs.min_stock_level, p.min_stock_level);
