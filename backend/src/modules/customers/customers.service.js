const db = require('../../config/db');

const badRequest = (message) =>
  Object.assign(new Error(message), { statusCode: 400 });

const notFound = (message) =>
  Object.assign(new Error(message), { statusCode: 404 });

const cleanText = (value) => {
  if (value === undefined || value === null) return null;

  const text = String(value).trim();
  return text.length ? text : null;
};

const parseParty = (body = {}) => {
  const type = String(body.type || 'customer').trim().toLowerCase();

  const name = cleanText(body.name);
  const phone = cleanText(body.phone);
  const email = cleanText(body.email);
  const gstin = cleanText(body.gstin);
  const address = cleanText(body.address);
  const city = cleanText(body.city);
  const state = cleanText(body.state);

  const deliveryAddress = cleanText(body.deliveryAddress);
  const deliveryCity = cleanText(body.deliveryCity);
  const deliveryState = cleanText(body.deliveryState);

  const creditLimit =
    body.creditLimit === '' || body.creditLimit == null
      ? null
      : Number(body.creditLimit);

  const openingBalance =
    body.openingBalance == null || body.openingBalance === ''
      ? 0
      : Number(body.openingBalance);

  if (!['customer', 'dealer'].includes(type)) {
    throw badRequest('Type must be customer or dealer');
  }

  if (!name) {
    throw badRequest('Customer / dealer name is required');
  }

  if (
    creditLimit !== null &&
    (!Number.isFinite(creditLimit) || creditLimit < 0)
  ) {
    throw badRequest(
      'Credit limit must be a valid non-negative amount'
    );
  }

  if (!Number.isFinite(openingBalance) || openingBalance < 0) {
    throw badRequest(
      'Opening balance must be a valid non-negative amount'
    );
  }

  if (email && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
    throw badRequest('Enter a valid email address');
  }

  return {
    type,
    name,
    phone,
    email,
    gstin,
    address,
    city,
    state,
    deliveryAddress,
    deliveryCity,
    deliveryState,
    creditLimit,
    openingBalance,
    createdAt: parseDate(body.createdAt),
    isActive: body.isActive !== false,
  };
};

const parseInteger = (value, field, min, max) => {
  if (value === undefined || value === null || value === '') {
    return null;
  }

  const parsed = Number(value);

  if (!Number.isInteger(parsed) || parsed < min || parsed > max) {
    throw badRequest(
      `${field} must be an integer between ${min} and ${max}`
    );
  }

  return parsed;
};

const parseDate = (value) => {
  if (value === undefined || value === null || value === '') {
    return null;
  }

  const date = String(value).trim();

  if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) {
    throw badRequest('Date must use YYYY-MM-DD format');
  }

  const parsed = new Date(`${date}T00:00:00.000Z`);

  if (
    Number.isNaN(parsed.getTime()) ||
    parsed.toISOString().slice(0, 10) !== date
  ) {
    throw badRequest('Date is not a valid calendar date');
  }

  return date;
};

// =====================================================
// LIST CUSTOMERS AND DEALERS
//
// GET /api/customers
//
// Weekly:
// ?period=weekly&date=2026-12-07
//
// Monthly:
// ?period=monthly&year=2026&month=12
//
// Yearly:
// ?period=yearly&year=2026
//
// All Time:
// ?period=all
//
// Optional filters:
// &status=active
// &status=inactive
// &type=customer
// &type=dealer
// &search=name
// =====================================================

exports.list = async ({
  search,
  period = 'all',
  year,
  month,
  date,
  status,
  type,
}) => {
  const selectedPeriod = String(period || 'all')
    .trim()
    .toLowerCase();

  if (!['all', 'weekly', 'monthly', 'yearly'].includes(selectedPeriod)) {
    throw badRequest(
      'Period must be all, weekly, monthly or yearly'
    );
  }

  const selectedYear = parseInteger(
    year,
    'Year',
    2000,
    2050
  );

  const selectedMonth = parseInteger(
    month,
    'Month',
    1,
    12
  );

  const selectedDate = parseDate(date);

  if (
    (selectedPeriod === 'yearly' ||
      selectedPeriod === 'monthly') &&
    selectedYear === null
  ) {
    throw badRequest(
      `${selectedPeriod} reports require a selected year`
    );
  }

  if (
    selectedPeriod === 'monthly' &&
    selectedMonth === null
  ) {
    throw badRequest(
      'Monthly reports require a selected month'
    );
  }

  if (
    selectedPeriod === 'weekly' &&
    selectedDate === null
  ) {
    throw badRequest(
      'Weekly reports require a selected week date'
    );
  }

  const selectedStatus = status
    ? String(status).trim().toLowerCase()
    : null;

  if (
    selectedStatus &&
    !['active', 'inactive'].includes(selectedStatus)
  ) {
    throw badRequest(
      'Status must be active or inactive'
    );
  }

  const selectedType = type
    ? String(type).trim().toLowerCase()
    : null;

  if (
    selectedType &&
    !['customer', 'dealer'].includes(selectedType)
  ) {
    throw badRequest(
      'Type must be customer or dealer'
    );
  }

  const searchText = cleanText(search);

  const { rows } = await db.query(
    `
    SELECT
      p.id,
      p.party_type AS "type",
      p.party_kind AS "kind",
      p.name,
      p.dealer_contact AS "dealerContact",
      p.phone,
      p.email,
      p.address_line AS "address",
      p.city,
      p.state,
      p.delivery_address_line AS "deliveryAddress",
      p.delivery_city AS "deliveryCity",
      p.delivery_state AS "deliveryState",
      p.gstin,
      p.credit_limit AS "creditLimit",
      p.opening_balance AS "openingBalance",

      COALESCE(
        o.outstanding,
        p.opening_balance
      ) AS "outstanding",

      COALESCE(
        s.total_sales,
        0
      ) AS "totalSales",

      p.is_active AS "isActive",
      p.created_at AS "createdAt"

    FROM parties p

    LEFT JOIN v_party_outstanding o
      ON o.party_id = p.id

    LEFT JOIN LATERAL (
      SELECT
        SUM(i.grand_total) AS total_sales
      FROM invoices i
      WHERE
        i.party_id = p.id
        AND i.status = 'issued'
    ) s ON TRUE

    WHERE
      (
        $1::text IS NULL
        OR p.name ILIKE '%' || $1 || '%'
        OR COALESCE(p.phone, '') ILIKE '%' || $1 || '%'
        OR COALESCE(p.email, '') ILIKE '%' || $1 || '%'
        OR COALESCE(p.gstin, '') ILIKE '%' || $1 || '%'
        OR COALESCE(p.city, '') ILIKE '%' || $1 || '%'
        OR COALESCE(p.address_line, '') ILIKE '%' || $1 || '%'
      )

      AND (
        $2::text = 'all'

        OR (
          $2::text = 'weekly'
          AND p.created_at >=
            date_trunc('week', $5::date)
          AND p.created_at <
            date_trunc('week', $5::date) + INTERVAL '1 week'
        )

        OR (
          $2::text = 'monthly'
          AND p.created_at >=
            make_date($3::integer, $4::integer, 1)
          AND p.created_at <
            make_date($3::integer, $4::integer, 1)
            + INTERVAL '1 month'
        )

        OR (
          $2::text = 'yearly'
          AND p.created_at >=
            make_date($3::integer, 1, 1)
          AND p.created_at <
            make_date($3::integer + 1, 1, 1)
        )
      )

      AND (
        $6::text IS NULL
        OR p.is_active = ($6::text = 'active')
      )

      AND (
        $7::text IS NULL
        OR p.party_type = $7
      )

    ORDER BY
      p.created_at DESC,
      p.name ASC
    `,
    [
      searchText,
      selectedPeriod,
      selectedYear,
      selectedMonth,
      selectedDate,
      selectedStatus,
      selectedType,
    ]
  );

  return rows;
};

// =====================================================
// CREATE CUSTOMER / DEALER
// =====================================================

exports.create = async ({ body, user }) => {
  const p = parseParty(body);

  const { rows } = await db.query(
    `
    INSERT INTO parties (
      party_type,
      party_kind,
      name,
      phone,
      email,
      address_line,
      city,
      state,
      delivery_address_line,
      delivery_city,
      delivery_state,
      gstin,
      credit_limit,
      opening_balance,
      is_active,
      created_by,
      created_at
    )
    VALUES (
      $1,
      'individual',
      $2,
      $3,
      $4,
      $5,
      $6,
      $7,
      $8,
      $9,
      $10,
      $11,
      $12,
      $13,
      $14,
      $15,
      COALESCE($16::date::timestamptz, now())
    )
    RETURNING id
    `,
    [
      p.type,
      p.name,
      p.phone,
      p.email,
      p.address,
      p.city,
      p.state,
      p.deliveryAddress,
      p.deliveryCity,
      p.deliveryState,
      p.gstin,
      p.creditLimit,
      p.openingBalance,
      p.isActive,
      user.id,
      p.createdAt,
    ]
  );

  return {
    id: Number(rows[0].id),
  };
};

// =====================================================
// UPDATE CUSTOMER / DEALER
// =====================================================

exports.update = async ({ id, body }) => {
  const partyId = Number(id);

  if (!Number.isSafeInteger(partyId) || partyId <= 0) {
    throw badRequest('Invalid customer / dealer ID');
  }

  const p = parseParty(body);

  const { rows } = await db.query(
    `
    UPDATE parties
    SET
      party_type = $1,
      name = $2,
      phone = $3,
      email = $4,
      address_line = $5,
      city = $6,
      state = $7,
      delivery_address_line = $8,
      delivery_city = $9,
      delivery_state = $10,
      gstin = $11,
      credit_limit = $12,
      is_active = $13,
      created_at = COALESCE($14::date::timestamptz, created_at),
      updated_at = now()
    WHERE id = $15
    RETURNING id
    `,
    [
      p.type,
      p.name,
      p.phone,
      p.email,
      p.address,
      p.city,
      p.state,
      p.deliveryAddress,
      p.deliveryCity,
      p.deliveryState,
      p.gstin,
      p.creditLimit,
      p.isActive,
      p.createdAt,
      partyId,
    ]
  );

  if (!rows.length) {
    throw notFound('Customer / dealer not found');
  }

  return {
    id: Number(rows[0].id),
  };
};

// =====================================================
// ACTIVATE / DEACTIVATE CUSTOMER
// =====================================================

exports.setActive = async ({ id, isActive }) => {
  const partyId = Number(id);

  if (!Number.isSafeInteger(partyId) || partyId <= 0) {
    throw badRequest('Invalid customer / dealer ID');
  }

  if (typeof isActive !== 'boolean') {
    throw badRequest('isActive must be true or false');
  }

  const { rows } = await db.query(
    `
    UPDATE parties
    SET
      is_active = $1,
      updated_at = now()
    WHERE id = $2
    RETURNING id
    `,
    [isActive, partyId]
  );

  if (!rows.length) {
    throw notFound('Customer / dealer not found');
  }

  return {
    id: Number(rows[0].id),
    isActive,
  };
};

// =====================================================
// DELETE CUSTOMER / DEALER
// =====================================================

exports.remove = async ({ id }) => {
  const partyId = Number(id);

  if (!Number.isSafeInteger(partyId) || partyId <= 0) {
    throw badRequest('Invalid customer / dealer ID');
  }

  try {
    const { rows } = await db.query(
      `
      DELETE FROM parties
      WHERE id = $1
      RETURNING id, name
      `,
      [partyId]
    );

    if (!rows.length) {
      throw notFound('Customer / dealer not found');
    }

    return {
      id: Number(rows[0].id),
      name: rows[0].name,
      deleted: true,
    };
  } catch (error) {
    if (error.statusCode) {
      throw error;
    }

    if (error.code === '23503') {
      const conflict = new Error(
        'This customer has linked invoices, sales orders, quotations, payments or other transaction records. For safety, it cannot be permanently deleted. Deactivate the customer instead.'
      );

      conflict.statusCode = 409;
      throw conflict;
    }

    throw error;
  }
};