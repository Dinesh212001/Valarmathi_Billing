const db = require('../config/db');
const asyncHandler = require('../utils/asyncHandler');

/**
 * The Flutter forms type the customer name (there is no customer picker yet).
 * When a request has customerName but no partyId, find the active customer
 * with that name (case-insensitive) or create one, then set req.body.partyId.
 * Used on POST / PUT of Sales Orders, Quotations and Invoices.
 */
const resolveCustomer = asyncHandler(async (req, res, next) => {
  const body = req.body || {};
  const name = String(body.customerName || '').trim();
  if (body.partyId || !name) return next();

  const found = await db.query(
    `SELECT id FROM parties
      WHERE party_type = 'customer' AND is_active = TRUE
        AND LOWER(name) = LOWER($1)
      ORDER BY id LIMIT 1`,
    [name]
  );
  if (found.rows.length) {
    body.partyId = found.rows[0].id;
    return next();
  }

  const created = await db.query(
    `INSERT INTO parties (party_type, party_kind, name, address_line, gstin, created_by)
     VALUES ('customer', 'individual', $1, $2, $3, $4)
     RETURNING id`,
    [name, body.customerAddress || null, body.customerGstin || null, req.user.id]
  );
  body.partyId = created.rows[0].id;
  next();
});

module.exports = { resolveCustomer };
