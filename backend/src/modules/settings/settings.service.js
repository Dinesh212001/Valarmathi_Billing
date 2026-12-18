const db = require('../../config/db');
const ApiError = require('../../utils/ApiError');

function escapeRegex(value) {
  return String(value).replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

function formatInvoiceNumber(prefix, seqNo, padding) {
  return `${prefix}${String(seqNo).padStart(padding, '0')}`;
}

async function findMaxHistoricalNumber(queryable, accountId, prefix) {
  const escaped = escapeRegex(prefix);
  const fullRegex = `^${escaped}([0-9]+)$`;
  const { rows } = await queryable.query(
    `SELECT COALESCE(MAX(substring(invoice_no FROM $3)::bigint), 0) AS max_num
       FROM invoices
      WHERE business_account_id = $1
        AND invoice_no ~ $2`,
    [accountId, fullRegex, fullRegex]
  );
  return Number(rows[0]?.max_num || 0);
}

function resolveTargetAccountId({ accountId, allowedAccountIds, requestedAccountId }) {
  if (requestedAccountId !== undefined && requestedAccountId !== null && requestedAccountId !== '') {
    const parsed = Number(requestedAccountId);
    if (!Number.isInteger(parsed) || parsed <= 0) {
      throw ApiError.badRequest('Invalid businessAccountId');
    }
    if (!allowedAccountIds.includes(parsed)) {
      throw ApiError.forbidden('You cannot access or modify that account');
    }
    return parsed;
  }
  if (Number.isInteger(accountId) && accountId > 0) {
    return accountId;
  }
  return null;
}

async function serializeSettingRow(queryable, row) {
  const maxHist = await findMaxHistoricalNumber(queryable, Number(row.business_account_id), row.prefix);
  const effectiveNext = Math.max(Number(row.next_number), maxHist + 1);
  return {
    id: Number(row.id),
    businessAccountId: Number(row.business_account_id),
    prefix: row.prefix,
    nextNumber: Number(row.next_number),
    effectiveNextNumber: effectiveNext,
    numberPadding: Number(row.number_padding),
    preview: formatInvoiceNumber(row.prefix, effectiveNext, Number(row.number_padding)),
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

exports.overview = async () => {
  const { rows } = await db.query(
    `SELECT id, code, display_name AS "displayName", gstin, state_code AS "stateCode",
            is_active AS "isActive"
       FROM business_accounts ORDER BY id`);
  return { businessAccounts: rows };
};

const GSTIN_REGEX = /^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$/;

exports.listBusinessAccounts = async ({ allowedAccountIds }) => {
  const { rows } = await db.query(
    `SELECT id, code, display_name AS "displayName", gstin, state_code AS "stateCode",
            is_active AS "isActive"
       FROM business_accounts
      WHERE id = ANY($1)
      ORDER BY id`,
    [allowedAccountIds]
  );
  return rows;
};

exports.getBusinessAccount = async ({ id, allowedAccountIds }) => {
  const accountId = Number(id);
  if (!Number.isInteger(accountId) || accountId <= 0) {
    throw ApiError.badRequest('Invalid business account ID');
  }
  if (!allowedAccountIds.includes(accountId)) {
    throw ApiError.forbidden('You cannot access that business account');
  }
  const { rows } = await db.query(
    `SELECT id, code, display_name AS "displayName", gstin, state_code AS "stateCode",
            is_active AS "isActive"
       FROM business_accounts
      WHERE id = $1`,
    [accountId]
  );
  if (!rows.length) {
    throw ApiError.notFound('Business account not found');
  }
  return rows[0];
};

exports.updateBusinessAccount = async ({ id, allowedAccountIds, displayName, gstin }) => {
  const accountId = Number(id);
  if (!Number.isInteger(accountId) || accountId <= 0) {
    throw ApiError.badRequest('Invalid business account ID');
  }
  if (!allowedAccountIds.includes(accountId)) {
    throw ApiError.forbidden('You cannot modify that business account');
  }

  let nextName = null;
  if (displayName !== undefined) {
    const trimmed = String(displayName || '').trim();
    if (!trimmed) {
      throw ApiError.badRequest('Account name is required');
    }
    nextName = trimmed;
  }

  const rawGstin = gstin === undefined || gstin === null ? '' : String(gstin).trim().toUpperCase();
  let gstNumber = null;
  if (rawGstin.length > 0) {
    if (!GSTIN_REGEX.test(rawGstin)) {
      throw ApiError.badRequest('Invalid GSTIN format (expected 15-character GSTIN, e.g. 33AABCU9603R1ZM)');
    }
    gstNumber = rawGstin;
  }

  if (gstNumber) {
    const dup = await db.query(
      `SELECT id FROM business_accounts WHERE UPPER(gstin) = $1 AND id <> $2 LIMIT 1`,
      [gstNumber, accountId]
    );
    if (dup.rows.length) {
      throw ApiError.conflict('GSTIN is already assigned to another business account');
    }
  }

  try {
    const { rows } = await db.query(
      `UPDATE business_accounts
          SET display_name = COALESCE($1, display_name),
              gstin = $2,
              state_code = COALESCE($3, state_code),
              updated_at = NOW()
        WHERE id = $4
        RETURNING id, code, display_name AS "displayName",
                  gstin, state_code AS "stateCode", is_active AS "isActive"`,
      [nextName, gstNumber, gstNumber ? gstNumber.slice(0, 2) : null, accountId]
    );
    if (!rows.length) {
      throw ApiError.notFound('Business account not found');
    }
    return rows[0];
  } catch (err) {
    if (err.code === '23505') {
      throw ApiError.conflict('GSTIN is already assigned to another business account');
    }
    throw err;
  }
};

exports.getInvoiceNumberSettings = async ({ accountId, allowedAccountIds, requestedAccountId }) => {
  const targetId = resolveTargetAccountId({ accountId, allowedAccountIds, requestedAccountId });
  if (targetId != null) {
    const { rows } = await db.query(
      `SELECT id, business_account_id, prefix, next_number, number_padding, created_at, updated_at
         FROM invoice_settings
        WHERE business_account_id = $1`,
      [targetId]
    );
    if (!rows.length) {
      return {
        id: null,
        businessAccountId: targetId,
        prefix: 'INV',
        nextNumber: 1,
        effectiveNextNumber: 1,
        numberPadding: 3,
        preview: formatInvoiceNumber('INV', 1, 3),
        isDefault: true,
      };
    }
    return serializeSettingRow(db, rows[0]);
  }

  // Overall mode: return settings for all allowed accounts
  const { rows } = await db.query(
    `SELECT id, business_account_id, prefix, next_number, number_padding, created_at, updated_at
       FROM invoice_settings
      WHERE business_account_id = ANY($1)
      ORDER BY business_account_id`,
    [allowedAccountIds]
  );
  return Promise.all(rows.map((r) => serializeSettingRow(db, r)));
};

exports.saveInvoiceNumberSettings = async ({ accountId, allowedAccountIds, body }) => {
  const targetId = resolveTargetAccountId({
    accountId,
    allowedAccountIds,
    requestedAccountId: body.businessAccountId,
  });
  if (targetId == null) {
    throw ApiError.badRequest('Select one business account to configure invoice numbering');
  }

  const prefix = String(body.prefix ?? '').trim();
  if (!prefix || prefix.length > 20) {
    throw ApiError.badRequest('Invoice prefix must be between 1 and 20 characters');
  }
  if (/[\r\n]/.test(prefix)) {
    throw ApiError.badRequest('Invoice prefix cannot contain line breaks');
  }

  const rawNext = body.nextNumber ?? body.startingNumber;
  const requestedNext = Number(rawNext);
  if (!Number.isInteger(requestedNext) || requestedNext < 1) {
    throw ApiError.badRequest('Starting / next number must be an integer >= 1');
  }

  const rawPadding = body.numberPadding ?? 3;
  const padding = Number(rawPadding);
  if (!Number.isInteger(padding) || padding < 0 || padding > 10) {
    throw ApiError.badRequest('Number padding must be an integer between 0 and 10');
  }

  const client = await db.pool.connect();
  try {
    await client.query('BEGIN');
    const maxHist = await findMaxHistoricalNumber(client, targetId, prefix);
    const safeNext = Math.max(requestedNext, maxHist + 1);

    const { rows } = await client.query(
      `INSERT INTO invoice_settings (business_account_id, prefix, next_number, number_padding)
       VALUES ($1, $2, $3, $4)
       ON CONFLICT (business_account_id)
       DO UPDATE SET prefix = EXCLUDED.prefix,
                     next_number = EXCLUDED.next_number,
                     number_padding = EXCLUDED.number_padding,
                     updated_at = NOW()
       RETURNING id, business_account_id, prefix, next_number, number_padding, created_at, updated_at`,
      [targetId, prefix, safeNext, padding]
    );
    await client.query('COMMIT');
    const result = await serializeSettingRow(db, rows[0]);
    return {
      ...result,
      adjustedFromHistorical: safeNext > requestedNext,
    };
  } catch (err) {
    await client.query('ROLLBACK');
    throw err;
  } finally {
    client.release();
  }
};

/**
 * Allocates and increments the next invoice number inside an active transaction.
 * Locks the account's invoice_settings row (FOR UPDATE) and checks historical
 * invoices (including cancelled ones) so numbers are never duplicated or reused.
 */
exports.allocateNextInvoiceNumber = async (client, accountId) => {
  let { rows } = await client.query(
    `SELECT id, prefix, next_number, number_padding
       FROM invoice_settings
      WHERE business_account_id = $1
      FOR UPDATE`,
    [accountId]
  );

  if (!rows.length) {
    await client.query(
      `INSERT INTO invoice_settings (business_account_id, prefix, next_number, number_padding)
       VALUES ($1, 'INV', 1, 3)
       ON CONFLICT (business_account_id) DO NOTHING`,
      [accountId]
    );
    ({ rows } = await client.query(
      `SELECT id, prefix, next_number, number_padding
         FROM invoice_settings
        WHERE business_account_id = $1
        FOR UPDATE`,
      [accountId]
    ));
  }

  const setting = rows[0];
  const maxHist = await findMaxHistoricalNumber(client, accountId, setting.prefix);
  const seqNo = Math.max(Number(setting.next_number), maxHist + 1);
  const invoiceNo = formatInvoiceNumber(setting.prefix, seqNo, Number(setting.number_padding));

  await client.query(
    `UPDATE invoice_settings
        SET next_number = $2,
            updated_at = NOW()
      WHERE id = $1`,
    [setting.id, seqNo + 1]
  );

  return { seqNo, invoiceNo };
};
