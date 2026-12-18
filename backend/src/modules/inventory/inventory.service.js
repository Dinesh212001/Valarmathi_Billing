
const db = require('../../config/db');
const ApiError = require('../../utils/ApiError');

const getId = (value, field) => {
  const id = Number(value);

  if (!Number.isSafeInteger(id) || id <= 0) {
    throw ApiError.badRequest(`Invalid ${field}`);
  }

  return id;
};

const getQuantity = (value) => {
  const quantity = Number(value);

  if (!Number.isFinite(quantity) || quantity <= 0) {
    throw ApiError.badRequest('Quantity must be greater than zero');
  }

  return quantity;
};

const getNotes = (value) => {
  if (value == null || value === '') return null;

  if (typeof value !== 'string') {
    throw ApiError.badRequest('Notes must be text');
  }

  return value.trim() || null;
};

const checkAccount = (accountId, businessAccountIds) => {
  if (!businessAccountIds.includes(accountId)) {
    throw ApiError.forbidden(
      'You cannot access this business account'
    );
  }
};

// GET INVENTORY LIST
exports.list = async ({ businessAccountIds, search }) => {
  const { rows } = await db.query(
    `SELECT
        ba.id AS "businessAccountId",
        ba.display_name AS "businessAccountName",
        p.id AS "productId",
        p.code,
        p.name,
        pc.name AS category,

        'finished_product'::text AS "inventoryType",

        p.material,
        p.dimensions,
        p.hsn_code AS "hsnCode",
        p.gst_rate AS "gstRate",
        p.unit,
        p.selling_price AS "sellingPrice",
        p.production_cost AS "productionCost",

        COALESCE(ast.quantity, 0) AS quantity,

        COALESCE(
          ast.min_stock_level,
          p.min_stock_level,
          0
        ) AS "minLevel",

        COALESCE(ast.quantity, 0) <= COALESCE(
          ast.min_stock_level,
          p.min_stock_level,
          0
        ) AS "isLow"

     FROM products p

     JOIN business_accounts ba
       ON ba.id = ANY($1)
      AND ba.is_active = TRUE

     LEFT JOIN account_stock ast
       ON ast.product_id = p.id
      AND ast.business_account_id = ba.id

     LEFT JOIN product_categories pc
       ON pc.id = p.category_id

     WHERE p.is_active = TRUE

       AND (
         $2::text IS NULL
         OR p.name ILIKE '%' || $2 || '%'
         OR p.code ILIKE '%' || $2 || '%'
       )

     ORDER BY ba.display_name, p.name
     LIMIT 500`,
    [businessAccountIds, search]
  );

  return rows;
};

// CREATE STOCK MOVEMENT
exports.createMovement = async ({
  body,
  businessAccountIds,
  userId,
}) => {
  const accountId = getId(
    body.businessAccountId,
    'business account ID'
  );

  const productId = getId(
    body.productId,
    'product ID'
  );

  const quantity = getQuantity(body.quantity);
  const direction = body.direction;
  const notes = getNotes(body.notes);

  checkAccount(accountId, businessAccountIds);

  if (!['in', 'out'].includes(direction)) {
    throw ApiError.badRequest(
      'Direction must be in or out'
    );
  }

  const client = await db.pool.connect();

  try {
    await client.query('BEGIN');

    const product = await client.query(
      `SELECT id
       FROM products
       WHERE id = $1
         AND is_active = TRUE`,
      [productId]
    );

    if (!product.rowCount) {
      throw ApiError.notFound(
        'Active product not found'
      );
    }

    const signedQuantity =
      direction === 'in' ? quantity : -quantity;

    const movementType =
      direction === 'in' ? 'purchase_in' : 'sale_out';

    const { rows } = await client.query(
      `INSERT INTO stock_movements (
         business_account_id,
         product_id,
         movement_type,
         quantity,
         ref_type,
         notes,
         created_by
       )
       VALUES ($1, $2, $3, $4, 'manual', $5, $6)

       RETURNING
         id,
         business_account_id AS "businessAccountId",
         product_id AS "productId",
         movement_type AS "movementType",
         quantity,
         notes,
         created_at AS "createdAt"`,
      [
        accountId,
        productId,
        movementType,
        signedQuantity,
        notes,
        userId,
      ]
    );

    await client.query('COMMIT');

    return rows[0];

  } catch (error) {
    await client.query('ROLLBACK');
    throw error;

  } finally {
    client.release();
  }
};

// GET STOCK MOVEMENTS
exports.listMovements = async ({
  businessAccountIds,
  search,
}) => {
  const { rows } = await db.query(
    `SELECT
        sm.id,
        sm.business_account_id AS "businessAccountId",
        ba.display_name AS "businessAccountName",
        sm.product_id AS "productId",
        p.code,
        p.name AS "productName",
        sm.quantity,

        CASE
          WHEN sm.quantity > 0 THEN 'in'
          ELSE 'out'
        END AS direction,

        sm.movement_type AS "movementType",
        sm.ref_type AS "refType",
        sm.ref_id AS "refId",
        sm.notes,
        sm.created_at AS "createdAt"

     FROM stock_movements sm

     JOIN products p
       ON p.id = sm.product_id

     LEFT JOIN business_accounts ba
       ON ba.id = sm.business_account_id

     WHERE sm.business_account_id = ANY($1)

       AND (
         $2::text IS NULL
         OR p.name ILIKE '%' || $2 || '%'
         OR p.code ILIKE '%' || $2 || '%'
       )

     ORDER BY sm.created_at DESC, sm.id DESC
     LIMIT 500`,
    [businessAccountIds, search]
  );

  return rows;
};

// TRANSFER STOCK BETWEEN BUSINESS ACCOUNTS
exports.transferStock = async ({
  body,
  businessAccountIds,
  userId,
}) => {
  const fromAccountId = getId(
    body.fromBusinessAccountId,
    'source account ID'
  );

  const toAccountId = getId(
    body.toBusinessAccountId,
    'destination account ID'
  );

  const productId = getId(
    body.productId,
    'product ID'
  );

  const quantity = getQuantity(body.quantity);
  const notes = getNotes(body.notes);

  checkAccount(fromAccountId, businessAccountIds);
  checkAccount(toAccountId, businessAccountIds);

  if (fromAccountId === toAccountId) {
    throw ApiError.badRequest(
      'Source and destination accounts must be different'
    );
  }

  const client = await db.pool.connect();

  try {
    await client.query('BEGIN');

    const product = await client.query(
      `SELECT id
       FROM products
       WHERE id = $1
         AND is_active = TRUE`,
      [productId]
    );

    if (!product.rowCount) {
      throw ApiError.notFound(
        'Active product not found'
      );
    }

    const refResult = await client.query(
      `SELECT nextval(
        pg_get_serial_sequence('stock_movements', 'id')
      ) AS id`
    );

    const transferId = refResult.rows[0].id;

    // Remove stock from source account
    await client.query(
      `INSERT INTO stock_movements (
         business_account_id,
         product_id,
         movement_type,
         quantity,
         ref_type,
         ref_id,
         notes,
         created_by
       )
       VALUES (
         $1, $2, 'adjustment', $3,
         'stock_transfer', $4, $5, $6
       )`,
      [
        fromAccountId,
        productId,
        -quantity,
        transferId,
        notes,
        userId,
      ]
    );

    // Add stock to destination account
    await client.query(
      `INSERT INTO stock_movements (
         business_account_id,
         product_id,
         movement_type,
         quantity,
         ref_type,
         ref_id,
         notes,
         created_by
       )
       VALUES (
         $1, $2, 'adjustment', $3,
         'stock_transfer', $4, $5, $6
       )`,
      [
        toAccountId,
        productId,
        quantity,
        transferId,
        notes,
        userId,
      ]
    );

    await client.query('COMMIT');

    return {
      transferId,
      fromAccountId,
      toAccountId,
      productId,
      quantity,
    };

  } catch (error) {
    await client.query('ROLLBACK');
    throw error;

  } finally {
    client.release();
  }
};
