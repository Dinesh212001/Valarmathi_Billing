const db = require('../../config/db');
const ApiError = require('../../utils/ApiError');

const getId = (value) => {
  const id = Number(value);
  if (!Number.isSafeInteger(id) || id <= 0) {
    throw ApiError.badRequest('Invalid raw material ID');
  }
  return id;
};

const materialSelect = `
  SELECT
    m.id,
    m.code,
    m.name,
    m.category,
    m.dimensions,
    m.unit,
    m.is_active AS "isActive",
    COALESCE(p.total_purchased, 0) AS "totalPurchased",
    COALESCE(u.total_used, 0) AS "totalUsed",
    COALESCE(p.total_purchased, 0) - COALESCE(u.total_used, 0) AS balance
  FROM raw_materials m
  LEFT JOIN (
    SELECT material_id, SUM(quantity) AS total_purchased
    FROM raw_material_purchases
    GROUP BY material_id
  ) p ON p.material_id = m.id
  LEFT JOIN (
    SELECT material_id, SUM(quantity) AS total_used
    FROM raw_material_usages
    GROUP BY material_id
  ) u ON u.material_id = m.id
`;

exports.list = async (search) => {
  const { rows } = await db.query(
    `${materialSelect}
      WHERE m.is_active = TRUE
        AND ($1::text IS NULL OR m.name ILIKE '%' || $1 || '%'
             OR m.code ILIKE '%' || $1 || '%')
      ORDER BY m.name`,
    [search]
  );
  return rows;
};

exports.create = async (body) => {
  const { code, name, category, dimensions, unit } = body;

  if (!code || !name || !unit) {
    throw ApiError.badRequest('Code, name and unit are required');
  }

  const { rows } = await db.query(
    `INSERT INTO raw_materials (code, name, category, dimensions, unit)
     VALUES ($1, $2, $3, $4, $5)
     RETURNING id, code, name, category, dimensions, unit,
               is_active AS "isActive"`,
    [
      String(code).trim(),
      String(name).trim(),
      category || null,
      dimensions || null,
      String(unit).trim(),
    ]
  );

  return rows[0];
};

exports.update = async (idValue, body) => {
  const id = getId(idValue);
  const { code, name, category, dimensions, unit } = body;

  if (!code || !name || !unit) {
    throw ApiError.badRequest('Code, name and unit are required');
  }

  const { rows } = await db.query(
    `UPDATE raw_materials
        SET code = $1, name = $2, category = $3,
            dimensions = $4, unit = $5, updated_at = now()
      WHERE id = $6 AND is_active = TRUE
      RETURNING id, code, name, category, dimensions, unit,
                is_active AS "isActive"`,
    [
      String(code).trim(),
      String(name).trim(),
      category || null,
      dimensions || null,
      String(unit).trim(),
      id,
    ]
  );

  if (!rows.length) throw ApiError.notFound('Raw material not found');
  return rows[0];
};

exports.remove = async (idValue) => {
  const id = getId(idValue);
  const { rows } = await db.query(
    `UPDATE raw_materials
        SET is_active = FALSE, updated_at = now()
      WHERE id = $1 AND is_active = TRUE
      RETURNING id, code, name, is_active AS "isActive"`,
    [id]
  );

  if (!rows.length) throw ApiError.notFound('Raw material not found');
  return rows[0];
};

exports.addPurchase = async (idValue, body) => {
  const id = getId(idValue);
  const { supplierName, invoiceNumber, purchaseDate, quantity, rate, notes } = body;

  if (!Number.isFinite(Number(quantity)) || Number(quantity) <= 0) {
    throw ApiError.badRequest('Purchase quantity must be greater than zero');
  }
  if (rate !== undefined && (!Number.isFinite(Number(rate)) || Number(rate) < 0)) {
    throw ApiError.badRequest('Rate cannot be negative');
  }

  const { rows: materialRows } = await db.query(
    'SELECT id FROM raw_materials WHERE id = $1 AND is_active = TRUE',
    [id]
  );
  if (!materialRows.length) throw ApiError.notFound('Raw material not found');

  const { rows } = await db.query(
    `INSERT INTO raw_material_purchases
       (material_id, supplier_name, invoice_number, purchase_date, quantity, rate, notes)
     VALUES ($1, $2, $3, COALESCE($4::date, CURRENT_DATE), $5, $6, $7)
     RETURNING id, material_id AS "materialId", supplier_name AS "supplierName",
               invoice_number AS "invoiceNumber", purchase_date AS "purchaseDate",
               quantity, rate, total_amount AS "totalAmount", notes`,
    [
      id,
      supplierName || null,
      invoiceNumber || null,
      purchaseDate || null,
      Number(quantity),
      Number(rate || 0),
      notes || null,
    ]
  );

  return rows[0];
};

exports.addUsage = async (idValue, body) => {
  const id = getId(idValue);
  const { usageDate, quantity, purpose, notes } = body;

  if (!Number.isFinite(Number(quantity)) || Number(quantity) <= 0) {
    throw ApiError.badRequest('Usage quantity must be greater than zero');
  }

  const client = await db.pool.connect();

  try {
    await client.query('BEGIN');

    const { rows: materialRows } = await client.query(
      'SELECT id FROM raw_materials WHERE id = $1 AND is_active = TRUE FOR UPDATE',
      [id]
    );
    if (!materialRows.length) throw ApiError.notFound('Raw material not found');

    const { rows: balanceRows } = await client.query(
      `SELECT
         COALESCE((SELECT SUM(quantity) FROM raw_material_purchases WHERE material_id = $1), 0)
         -
         COALESCE((SELECT SUM(quantity) FROM raw_material_usages WHERE material_id = $1), 0)
         AS balance`,
      [id]
    );

    const balance = Number(balanceRows[0].balance);
    if (Number(quantity) > balance) {
      throw ApiError.badRequest(`Insufficient balance. Available: ${balance}`);
    }

    const { rows } = await client.query(
      `INSERT INTO raw_material_usages
         (material_id, usage_date, quantity, purpose, notes)
       VALUES ($1, COALESCE($2::date, CURRENT_DATE), $3, $4, $5)
       RETURNING id, material_id AS "materialId", usage_date AS "usageDate",
                 quantity, purpose, notes`,
      [id, usageDate || null, Number(quantity), purpose || null, notes || null]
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
