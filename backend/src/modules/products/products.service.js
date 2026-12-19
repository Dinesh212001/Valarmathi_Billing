const db = require('../../config/db');
const ApiError = require('../../utils/ApiError');

const productFields = `
  id, code, name, category_id AS "categoryId",
  inventory_type AS "inventoryType",
  material, dimensions,
  length, width, depth, height,
  dimension_unit AS "dimensionUnit",
  hsn_code AS "hsnCode",
  gst_rate AS "gstRate", unit,
  selling_price AS "sellingPrice",
  production_cost AS "productionCost",
  min_stock_level AS "minStockLevel",
  total_stock AS stock,
  is_active AS "isActive"
`;

const getId = (value) => {
  const id = Number(value);
  if (!Number.isSafeInteger(id) || id <= 0) {
    throw ApiError.badRequest('Invalid product ID');
  }
  return id;
};

const getProductData = (body) => {
  const code = typeof body.code === 'string' ? body.code.trim() : '';
  const name = typeof body.name === 'string' ? body.name.trim() : '';
  const hsnCode = typeof body.hsnCode === 'string' ? body.hsnCode.trim() : '';

  if (!code || !name || !hsnCode) {
    throw ApiError.badRequest('Code, name and HSN code are required');
  }

  const numberValue = (value, field, fallback) => {
    const number = value === undefined || value === null || value === ''
      ? fallback
      : Number(value);

    if (number !== null && !Number.isFinite(number)) {
      throw ApiError.badRequest(`Invalid ${field}`);
    }
    return number;
  };

  const gstRate = numberValue(body.gstRate, 'GST rate', null);
  const sellingPrice = numberValue(body.sellingPrice, 'selling price', 0);
  const productionCost = numberValue(body.productionCost, 'production cost', 0);
  const minStockLevel = numberValue(body.minStockLevel, 'minimum stock level', 0);
  const totalStock = numberValue(body.stock, 'stock', 0);

  if (gstRate === null || gstRate < 0 || gstRate > 28) {
    throw ApiError.badRequest('GST rate must be between 0 and 28');
  }

  if (
    sellingPrice < 0 ||
    productionCost < 0 ||
    minStockLevel < 0 ||
    totalStock < 0
  ) {
    throw ApiError.badRequest('Prices and stock cannot be negative');
  }

  let categoryId = null;
  if (body.categoryId !== undefined && body.categoryId !== null && body.categoryId !== '') {
    categoryId = Number(body.categoryId);
    if (!Number.isSafeInteger(categoryId) || categoryId <= 0) {
      throw ApiError.badRequest('Invalid category ID');
    }
  }

  const dimensionFieldsProvided = [
    'length',
    'width',
    'depth',
    'height',
    'dimensionUnit',
  ].some((field) => Object.prototype.hasOwnProperty.call(body, field));

  const length = numberValue(body.length, 'length', null);
  const width = numberValue(body.width, 'width', null);
  const height = numberValue(body.height, 'height', null);
  const depth = numberValue(body.depth, 'depth', null);

  const dimensionValues = [length, width, depth, height];
  if (dimensionValues.some((value) => value !== null && value <= 0)) {
    throw ApiError.badRequest('Dimensions must be greater than zero');
  }

  const businessAccountIds = Array.isArray(body.businessAccountIds)
    ? [...new Set(body.businessAccountIds.map(Number))]
    : [];

  if (businessAccountIds.some((id) => !Number.isSafeInteger(id) || id <= 0)) {
    throw ApiError.badRequest('Invalid business account IDs');
  }

  const inventoryType = body.inventoryType || 'finished_furniture';
  if (!['finished_furniture', 'hardware', 'accessories'].includes(inventoryType)) {
    throw ApiError.badRequest('Invalid inventory type');
  }

  const dimensionUnit = (
    typeof body.dimensionUnit === 'string'
      ? body.dimensionUnit.trim().toLowerCase()
      : 'cm'
  );

  if (!['cm', 'inches', 'feet'].includes(dimensionUnit)) {
    throw ApiError.badRequest('Dimension unit must be cm, inches or feet');
  }

  return {
    code,
    name,
    categoryId,
    businessAccountIds,
    inventoryType,
    material: body.material || null,
    dimensions: body.dimensions || null,
    length,
    width,
    depth,
    height,
    dimensionUnit,
    dimensionFieldsProvided,
    categoryName: typeof body.categoryName === 'string' ? body.categoryName.trim().slice(0, 80) : '',
    hsnCode,
    gstRate,
    unit: body.unit || 'Pc(s)',
    sellingPrice,
    productionCost,
    minStockLevel,
    totalStock,
  };
};

// Typed-in category: reuse the existing one (any letter case) or create it.
const resolveCategoryId = async (client, p) => {
  if (p.categoryId || !p.categoryName) return p.categoryId;
  const found = await client.query(
    'SELECT id FROM product_categories WHERE lower(name) = lower($1)',
    [p.categoryName]
  );
  if (found.rows.length) return Number(found.rows[0].id);
  const created = await client.query(
    `INSERT INTO product_categories (name) VALUES ($1)
     ON CONFLICT DO NOTHING RETURNING id`,
    [p.categoryName]
  );
  if (created.rows.length) return Number(created.rows[0].id);
  const again = await client.query(
    'SELECT id FROM product_categories WHERE lower(name) = lower($1)',
    [p.categoryName]
  );
  return Number(again.rows[0].id);
};

exports.categories = async () => {
  const { rows } = await db.query(
    `SELECT id, name
       FROM product_categories
      ORDER BY name`
  );
  return rows;
};

exports.list = async ({ search, businessAccountIds = [], hasAccountFilter = false }) => {
  const filterByAccounts =
    hasAccountFilter && Array.isArray(businessAccountIds) && businessAccountIds.length > 0;

  const { rows } = await db.query(
    `SELECT p.id, p.code, p.name, c.name AS category,
            p.category_id AS "categoryId",
            p.inventory_type AS "inventoryType",
            p.material, p.dimensions,
            p.length, p.width, p.depth, p.height,
            p.dimension_unit AS "dimensionUnit",
            p.hsn_code AS "hsnCode",
            p.gst_rate AS "gstRate", p.unit,
            p.selling_price AS "sellingPrice",
            p.production_cost AS "productionCost",
            p.min_stock_level AS "minStockLevel",
            CASE
  WHEN $2::boolean AND array_length($3::bigint[], 1) = 1
    THEN COALESCE((
      SELECT ast.quantity
      FROM account_stock ast
      WHERE ast.product_id = p.id
        AND ast.business_account_id = $3[1]
    ), 0)
  ELSE COALESCE((
      SELECT SUM(ast.quantity)
      FROM account_stock ast
      WHERE ast.product_id = p.id
        AND ast.business_account_id = ANY($3::bigint[])
    ), 0)
END AS stock,
            p.is_active AS "isActive",
            COALESCE(
              (
                SELECT array_agg(pba.business_account_id ORDER BY pba.business_account_id)
                FROM product_business_accounts pba
                WHERE pba.product_id = p.id
              ),
              ARRAY[]::bigint[]
            ) AS "businessAccountIds"
       FROM products p
       LEFT JOIN product_categories c ON c.id = p.category_id
      WHERE (
        $1::text IS NULL
        OR p.name ILIKE '%' || $1 || '%'
        OR p.code ILIKE '%' || $1 || '%'
      )
        AND (
          NOT $2::boolean
          OR EXISTS (
            SELECT 1
              FROM product_business_accounts pba
             WHERE pba.product_id = p.id
               AND pba.business_account_id = ANY($3::bigint[])
          )
        )
      ORDER BY p.name
      LIMIT 200`,
    [search, filterByAccounts, businessAccountIds]
  );
  return rows;
};

const resolveAuthorizedAccountIds = (requestedIds, { authorizedAccountIds, defaultAccountIds }) => {
  const ids = requestedIds.length > 0 ? requestedIds : (defaultAccountIds || []);
  if (
    Array.isArray(authorizedAccountIds) &&
    authorizedAccountIds.length > 0 &&
    ids.some((id) => !authorizedAccountIds.includes(id))
  ) {
    throw ApiError.forbidden('You cannot assign products to this business account');
  }
  return ids;
};

exports.create = async (body, context = {}) => {
  const p = getProductData(body);
  const businessAccountIds = resolveAuthorizedAccountIds(p.businessAccountIds, {
    authorizedAccountIds: context.authorizedAccountIds,
    defaultAccountIds: context.hasAccountFilter ? context.scopedAccountIds : [],
  });
  if (businessAccountIds.length === 0) {
    throw ApiError.badRequest('Select at least one business account for this product');
  }

  const client = await db.pool.connect();

  try {
    await client.query('BEGIN');
    p.categoryId = await resolveCategoryId(client, p);

    const { rows } = await client.query(
      `INSERT INTO products (
         code, name, category_id, inventory_type, material, dimensions,
         length, width, height, dimension_unit,
         hsn_code, gst_rate, unit, selling_price,
         production_cost, min_stock_level, total_stock, depth
       )
       VALUES (
         $1,$2,$3,$4,$5,$6,$7,$8,$9,$10,
         $11,$12,$13,$14,$15,$16,$17,$18
       )
       RETURNING ${productFields}`,
      [
        p.code, p.name, p.categoryId, p.inventoryType,
        p.material, p.dimensions, p.length, p.width, p.height,
        p.dimensionUnit, p.hsnCode, p.gstRate, p.unit,
        p.sellingPrice, p.productionCost, p.minStockLevel, p.totalStock, p.depth,
      ]
    );

    const product = rows[0];

    for (const accountId of businessAccountIds) {
      await client.query(
        `INSERT INTO product_business_accounts
           (product_id, business_account_id)
         VALUES ($1, $2)`,
        [product.id, accountId]
      );
    }

    // Opening stock goes to EVERY selected account (stock 10 + 3 accounts
    // = 10 in each). It is written to the stock ledger, which updates
    // account_stock, which is what Inventory reads.
    if (p.totalStock > 0) {
      for (const accountId of businessAccountIds) {
        await client.query(
          `INSERT INTO stock_movements (
             business_account_id, product_id, movement_type, quantity,
             ref_type, notes, created_by
           )
           VALUES ($1, $2, 'opening', $3, 'product_create',
                   'Opening stock on product creation', $4)`,
          [accountId, product.id, p.totalStock, context.userId || null]
        );
      }
    }

    await client.query('COMMIT');
    return { ...product, stock: p.totalStock * businessAccountIds.length, businessAccountIds };
  } catch (error) {
    await client.query('ROLLBACK');
    throw error;
  } finally {
    client.release();
  }
};

exports.update = async (idValue, body, context = {}) => {
  const id = getId(idValue);
  const p = getProductData(body);
  p.businessAccountIds = resolveAuthorizedAccountIds(p.businessAccountIds, {
    authorizedAccountIds: context.authorizedAccountIds,
  });
  const client = await db.pool.connect();

  try {
    await client.query('BEGIN');
    p.categoryId = await resolveCategoryId(client, p);

    const { rows } = await client.query(
      `UPDATE products
       SET code = $1,
           name = $2,
           category_id = $3,
           inventory_type = $4,
           material = $5,
           dimensions = $6,
           length = CASE WHEN $18 THEN $7 ELSE length END,
           width = CASE WHEN $18 THEN $8 ELSE width END,
           height = CASE WHEN $18 THEN $9 ELSE height END,
           depth = CASE WHEN $18 THEN $20 ELSE depth END,
           dimension_unit = CASE
             WHEN $18 THEN $10
             ELSE dimension_unit
           END,
           hsn_code = $11,
           gst_rate = $12,
           unit = $13,
           selling_price = $14,
           production_cost = $15,
           min_stock_level = $16,
           updated_at = now()
       WHERE id = $19 AND $17::numeric IS NOT NULL
       RETURNING ${productFields}`,
      [
        p.code,
        p.name,
        p.categoryId,
        p.inventoryType,
        p.material,
        p.dimensions,
        p.length,
        p.width,
        p.height,
        p.dimensionUnit,
        p.hsnCode,
        p.gstRate,
        p.unit,
        p.sellingPrice,
        p.productionCost,
        p.minStockLevel,
        p.totalStock,
        p.dimensionFieldsProvided,
        id,
        p.depth,
      ]
    );

    if (!rows.length) {
      throw ApiError.notFound('Product not found');
    }

    // Stock is edited per account: only when one account is selected, so the
    // quantity shown in the form is that account's stock.
    if (context.accountId) {
      const cur = await client.query(
        `SELECT quantity FROM account_stock
          WHERE business_account_id = $1 AND product_id = $2`,
        [context.accountId, id]
      );
      const current = cur.rows.length ? Number(cur.rows[0].quantity) : 0;
      const delta = p.totalStock - current;
      if (delta !== 0) {
        await client.query(
          `INSERT INTO stock_movements (
             business_account_id, product_id, movement_type, quantity,
             ref_type, notes, created_by
           )
           VALUES ($1, $2, 'adjustment', $3, 'product_edit',
                   'Stock changed from product edit', $4)`,
          [context.accountId, id, delta, context.userId || null]
        );
      }
    }

    await client.query(
      `DELETE FROM product_business_accounts
       WHERE product_id = $1`,
      [id]
    );

    for (const accountId of p.businessAccountIds) {
      await client.query(
        `INSERT INTO product_business_accounts
           (product_id, business_account_id)
         VALUES ($1, $2)`,
        [id, accountId]
      );
    }

    await client.query('COMMIT');

    return {
      ...rows[0],
      businessAccountIds: p.businessAccountIds,
    };
  } catch (error) {
    await client.query('ROLLBACK');
    throw error;
  } finally {
    client.release();
  }
};

exports.remove = async (idValue) => {
  const id = getId(idValue);

  const { rows } = await db.query(
    `UPDATE products
        SET is_active = FALSE,
            updated_at = now()
      WHERE id = $1 AND is_active = TRUE
      RETURNING id, code, name, is_active AS "isActive"`,
    [id]
  );

  if (!rows.length) {
    throw ApiError.notFound('Active product not found');
  }

  return rows[0];
};