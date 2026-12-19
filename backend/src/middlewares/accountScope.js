const db = require('../config/db');
const ApiError = require('../utils/ApiError');
const asyncHandler = require('../utils/asyncHandler');

/**
 * Works out which BUSINESS ACCOUNT(s) this request is for.
 *
 * Header: x-account-id: <id>
 * Query:  ?accountId=<id>
 *
 * x-account-id: all means Overall mode.
 * Overall mode is view-only for new records.
 *
 * Rules:
 * - Owner can access every active business account.
 * - Other users can access only assigned accounts.
 * - If only one account is assigned, it is selected automatically.
 * - If multiple accounts exist, the app must send the selected account.
 * - POST body businessAccountId can select an account for a new document.
 *
 * Result:
 * req.accountId  = selected account ID, or null in Overall mode.
 * req.accountIds = selected account IDs for reading.
 */
const accountScope = asyncHandler(async (req, res, next) => {
  // 1. Get all business accounts available to this user.
  const { rows } = req.user.isOwner
    ? await db.query(
        'SELECT id FROM business_accounts WHERE is_active ORDER BY id'
      )
    : await db.query(
        `SELECT a.id
           FROM user_business_accounts ua
           JOIN business_accounts a
             ON a.id = ua.business_account_id
            AND a.is_active
          WHERE ua.user_id = $1
          ORDER BY a.id`,
        [req.user.id]
      );

  const allowed = rows.map((r) => Number(r.id));

  if (allowed.length === 0) {
    throw ApiError.forbidden(
      'No account assigned to this user'
    );
  }

  // 2. Read the requested account from header or query.
  const requested =
    req.headers['x-account-id'] || req.query.accountId;

  req.allowedAccountIds = allowed;

  // 3. Allow account selection from the request body.
  // This supports new documents and invoice-number settings.
  const allowsBodyAccount =
    req.method === 'POST' ||
    (
      req.method === 'PUT' &&
      req.originalUrl.startsWith(
        '/api/settings/invoice-number'
      )
    );

  const chosen =
    allowsBodyAccount && req.body
      ? Number(req.body.businessAccountId)
      : NaN;

  if (Number.isInteger(chosen) && chosen > 0) {
    if (!allowed.includes(chosen)) {
      throw ApiError.forbidden(
        'You cannot use that account'
      );
    }

    req.accountId = chosen;
    req.accountIds = [chosen];

  } else if (requested === 'all') {
    // 4. Overall mode.
    // Reading all allowed accounts is permitted.
    // Creating new records in Overall mode is not permitted.
    const editsDocument =
      req.method !== 'POST' ||
      /\/(cancel|payments|status|approve|reject|settle|complete|receive-stock|stock|deliver|undeliver)\/?$/.test(
        req.path
      );

    const documentRoute =
      /\/(quotations|invoices|sales-orders|purchases|returns|products|raw-materials|inventory)(\/|$)/.test(
        req.originalUrl
      ) ||
      (
        ['PUT', 'PATCH'].includes(req.method) &&
        (req.originalUrl || '').startsWith(
          '/api/settings/business-accounts'
        )
      );

    // Creating a product is allowed in Overall mode: the form picks the
    // business account(s) and the service links the product to them.
    const createsProduct =
      req.method === 'POST' &&
      /^\/api\/products\/?(\?.*)?$/.test(req.originalUrl);

    if (
      !['GET', 'HEAD'].includes(req.method) &&
      !(editsDocument && documentRoute) &&
      !createsProduct
    ) {
      throw ApiError.badRequest(
        'Select one account to create or change anything (Overall is view only)'
      );
    }

    req.accountId = null;
    req.accountIds = allowed;

  } else if (requested) {
    // 5. A specific account was requested.
    const id = Number(requested);

    if (!allowed.includes(id)) {
      throw ApiError.forbidden(
        'You cannot access this account'
      );
    }

    req.accountId = id;
    req.accountIds = [id];

  } else if (allowed.length === 1) {
    // 6. Automatically select the only available account.
    req.accountId = allowed[0];
    req.accountIds = [allowed[0]];

  } else {
    // 7. Multiple accounts exist, but none was selected.
    throw ApiError.badRequest(
      'Please select an account'
    );
  }

  // 8. Compatibility fields used by existing modules.
  // These contain the same business-account scope.
  req.businessAccountIds = req.accountIds;
  req.hasExplicitAccountFilter = req.accountId != null;
  req.user.businessAccountIds = allowed;

  next();
});

module.exports = { accountScope };