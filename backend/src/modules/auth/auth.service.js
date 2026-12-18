
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const env = require('../../config/env');
const db = require('../../config/db');
const ApiError = require('../../utils/ApiError');
const {
  normalizeMobile,
  looksLikeMobile,
} = require('../../utils/mobile');
const {
  sha256,
  signAccessToken,
  newRefreshToken,
} = require('../../utils/tokens');
const mailer = require('../../utils/mailer');
const crypto = require('crypto');

const EMAIL_CODE_MINUTES = 15;
const EMAIL_CODE_MAX_TRIES = 5;
const MAX_FAILED_ATTEMPTS = 5;
const LOCK_MINUTES = 15;
const REUSE_GRACE_MS = 10 * 1000;

// ============================================================
// BUILD USER PAYLOAD
// ============================================================

const buildUserPayload = async (userRow) => {
  const isOwner = userRow.role_code === 'owner';

  const modules = isOwner
    ? await db.query(
        'SELECT code AS module FROM modules ORDER BY sort_order'
      )
    : await db.query(
        `SELECT module_code AS module
           FROM user_module_permissions
          WHERE user_id = $1 AND can_view
          ORDER BY module_code`,
        [userRow.id]
      );

  const accounts = isOwner
    ? await db.query(
        `SELECT id, code, display_name AS name
           FROM business_accounts
          WHERE is_active
          ORDER BY id`
      )
    : await db.query(
        `SELECT a.id, a.code, a.display_name AS name
           FROM user_business_accounts ua
           JOIN business_accounts a
             ON a.id = ua.business_account_id
            AND a.is_active
          WHERE ua.user_id = $1
          ORDER BY a.id`,
        [userRow.id]
      );

  const accountList = accounts.rows.map((account) => ({
    id: Number(account.id),
    code: account.code,
    name: account.name,
    displayName: account.name,
  }));

  return {
    id: Number(userRow.id),
    fullName: userRow.full_name,
    username: userRow.username,
    mobile: userRow.mobile,
    email: userRow.email,
    role: userRow.role_code,
    modules: modules.rows.map((row) => row.module),

    // Current account response format.
    accounts: accountList,

    // Legacy-compatible account response format.
    businessAccounts: accountList.map((account) => ({
      id: account.id,
      code: account.code,
      name: account.name,
      displayName: account.name,
    })),
  };
};

// ============================================================
// CREATE ACCESS AND REFRESH TOKENS
// ============================================================

const issueTokens = async (user, meta = {}) => {
  const accessToken = signAccessToken(user);
  const { raw, hash } = newRefreshToken();

  const expiresAt = new Date(
    Date.now() + env.refreshDays * 24 * 60 * 60 * 1000
  );

  const { rows } = await db.query(
    `INSERT INTO refresh_tokens
      (user_id, token_hash, user_agent, ip_address, expires_at)
     VALUES ($1, $2, $3, $4, $5)
     RETURNING id`,
    [
      user.id,
      hash,
      (meta.userAgent || '').slice(0, 250),
      meta.ip || null,
      expiresAt,
    ]
  );

  return {
    accessToken,
    refreshToken: raw,
    refreshId: rows[0].id,
  };
};

// ============================================================
// LOGIN WITH USERNAME OR MOBILE
// ============================================================

exports.login = async ({ identifier, password }, meta = {}) => {
  if (!identifier || !password) {
    throw ApiError.badRequest(
      'Username / mobile number and password are required'
    );
  }

  const input = String(identifier).trim();

  const mobile = looksLikeMobile(input)
    ? normalizeMobile(input)
    : null;

  const { rows } = await db.query(
    `SELECT *
       FROM users
      WHERE lower(username) = lower($1)
         OR ($2::text IS NOT NULL AND mobile = $2)
      LIMIT 1`,
    [input, mobile]
  );

  const user = rows[0];

  if (!user) {
    throw ApiError.unauthorized(
      'Invalid username or password'
    );
  }

  if (
    user.locked_until &&
    new Date(user.locked_until) > new Date()
  ) {
    throw ApiError.unauthorized(
      'Too many wrong attempts. Try again after some time.'
    );
  }

  const passwordOk = await bcrypt.compare(
    String(password),
    user.password_hash
  );

  if (!passwordOk) {
    await db.query(
      `UPDATE users
          SET failed_attempts = failed_attempts + 1,
              locked_until = CASE
                WHEN failed_attempts + 1 >= $2
                THEN now() + ($3 || ' minutes')::interval
              END
        WHERE id = $1`,
      [
        user.id,
        MAX_FAILED_ATTEMPTS,
        String(LOCK_MINUTES),
      ]
    );

    throw ApiError.unauthorized(
      'Invalid username or password'
    );
  }

  if (!user.is_active) {
    throw ApiError.unauthorized(
      'This account is inactive. Please contact the Owner.'
    );
  }

  const payload = await buildUserPayload(user);

  if (payload.accounts.length === 0) {
    throw ApiError.forbidden(
      'No business account is assigned to you. Please contact the Owner.'
    );
  }

  await db.query(
    `UPDATE users
        SET failed_attempts = 0,
            locked_until = NULL,
            last_login_at = now()
      WHERE id = $1`,
    [user.id]
  );

  const tokens = await issueTokens(user, meta);

  return {
    token: tokens.accessToken,
    refreshToken: tokens.refreshToken,
    user: payload,
  };
};

// ============================================================
// REFRESH TOKEN
// ============================================================

exports.refresh = async (rawToken, meta = {}) => {
  if (!rawToken) {
    throw ApiError.unauthorized('Please login');
  }

  const { rows } = await db.query(
    'SELECT * FROM refresh_tokens WHERE token_hash = $1',
    [sha256(rawToken)]
  );

  const row = rows[0];

  if (!row) {
    throw ApiError.unauthorized('Please login');
  }

  const claim = await db.query(
    `UPDATE refresh_tokens
        SET revoked_at = now()
      WHERE id = $1
        AND revoked_at IS NULL
        AND expires_at > now()
      RETURNING id`,
    [row.id]
  );

  if (claim.rowCount === 0) {
    const justRotated =
      row.revoked_at &&
      row.replaced_by &&
      Date.now() - new Date(row.revoked_at) < REUSE_GRACE_MS;

    if (row.revoked_at && !justRotated) {
      await db.query(
        `UPDATE refresh_tokens
            SET revoked_at = now()
          WHERE user_id = $1
            AND revoked_at IS NULL`,
        [row.user_id]
      );
    }

    throw ApiError.unauthorized(
      'Session expired, please login again'
    );
  }

  const found = await db.query(
    'SELECT * FROM users WHERE id = $1',
    [row.user_id]
  );

  const user = found.rows[0];

  if (!user || !user.is_active) {
    throw ApiError.unauthorized('Account is inactive');
  }

  const payload = await buildUserPayload(user);

  if (payload.accounts.length === 0) {
    throw ApiError.forbidden(
      'No business account is assigned to you.'
    );
  }

  const tokens = await issueTokens(user, meta);

  await db.query(
    `UPDATE refresh_tokens
        SET replaced_by = $2
      WHERE id = $1`,
    [row.id, tokens.refreshId]
  );

  return {
    token: tokens.accessToken,
    refreshToken: tokens.refreshToken,
    user: payload,
  };
};

// ============================================================
// LOGOUT
// ============================================================

exports.logout = async (rawToken) => {
  if (!rawToken) return;

  await db.query(
    `UPDATE refresh_tokens
        SET revoked_at = now()
      WHERE token_hash = $1
        AND revoked_at IS NULL`,
    [sha256(rawToken)]
  );
};

// ============================================================
// GET CURRENT USER
// ============================================================

exports.me = async (userId) => {
  const { rows } = await db.query(
    'SELECT * FROM users WHERE id = $1',
    [userId]
  );

  if (!rows[0]) {
    throw ApiError.unauthorized('User not found');
  }

  return buildUserPayload(rows[0]);
};

// ============================================================
// OWNER PASSWORD RESET COMMON FUNCTION
// ============================================================

const applyOwnerReset = async (
  client,
  ownerId,
  newPassword,
  meta,
  via
) => {
  const hash = await bcrypt.hash(
    String(newPassword),
    10
  );

  await client.query(
    `UPDATE users
        SET password_hash = $2,
            failed_attempts = 0,
            locked_until = NULL,
            token_version = token_version + 1
      WHERE id = $1`,
    [ownerId, hash]
  );

  await client.query(
    `UPDATE refresh_tokens
        SET revoked_at = now()
      WHERE user_id = $1
        AND revoked_at IS NULL`,
    [ownerId]
  );

  await client.query(
    `UPDATE owner_email_codes
        SET used_at = now()
      WHERE user_id = $1
        AND used_at IS NULL`,
    [ownerId]
  );

  await client.query(
    `INSERT INTO audit_logs
      (user_id, action, entity_type, entity_id, new_data, ip_address)
     VALUES ($1, 'password_reset', 'user', $1, $2, $3)`,
    [
      ownerId,
      JSON.stringify({ via }),
      meta.ip || null,
    ]
  );
};

// ============================================================
// OWNER FORGOT PASSWORD - SEND EMAIL OTP
// ============================================================

exports.sendOwnerEmailCode = async (
  { username },
  meta = {}
) => {
  if (!mailer.isConfigured()) {
    throw ApiError.unavailable(
      'Email is not set up on the server. Ask the administrator to configure MAIL_USER / MAIL_PASS.'
    );
  }

  const input = String(username || '').trim();

  if (!input) {
    throw ApiError.badRequest(
      'Owner username is required'
    );
  }

  const generic = { sent: true };

  const { rows } = await db.query(
    `SELECT id, email, locked_until
       FROM users
      WHERE (
        lower(username) = lower($1)
        OR lower(email) = lower($1)
        OR mobile = $1
      )
        AND role_code = 'owner'
        AND is_active`,
    [input]
  );

  const owner = rows[0];

  if (!owner) {
    console.warn(
      `[forgot-email] no active owner with username / email / mobile "${input}"`
    );

    return generic;
  }

  if (!owner.email) {
    console.warn(
      '[forgot-email] owner has no email. Run: npm run set-owner-email -- <username> <email>'
    );

    return generic;
  }

  if (
    owner.locked_until &&
    new Date(owner.locked_until) > new Date()
  ) {
    console.warn(
      '[forgot-email] owner account is locked'
    );

    return generic;
  }

  const recent = await db.query(
    `SELECT
       count(*) FILTER (
         WHERE created_at > now() - interval '1 minute'
       )::int AS last_min,
       count(*)::int AS last_hour
     FROM owner_email_codes
     WHERE user_id = $1
       AND created_at > now() - interval '1 hour'`,
    [owner.id]
  );

  if (
    recent.rows[0].last_min > 0 ||
    recent.rows[0].last_hour >= 5
  ) {
    console.warn(
      '[forgot-email] too many requests (1 per minute, 5 per hour) - wait and try again'
    );

    return generic;
  }

  const code = String(
    crypto.randomInt(0, 1000000)
  ).padStart(6, '0');

  const hash = await bcrypt.hash(code, 10);

  await db.query(
    `UPDATE owner_email_codes
        SET used_at = now()
      WHERE user_id = $1
        AND used_at IS NULL`,
    [owner.id]
  );

  const saved = await db.query(
    `INSERT INTO owner_email_codes
      (user_id, code_hash, expires_at)
     VALUES ($1, $2, now() + ($3 || ' minutes')::interval)
     RETURNING id`,
    [
      owner.id,
      hash,
      String(EMAIL_CODE_MINUTES),
    ]
  );

  try {
    await mailer.sendMail({
      to: owner.email,
      ...mailer.otpMail({
        code,
        minutes: EMAIL_CODE_MINUTES,
      }),
    });
  } catch (e) {
    console.error(
      '[mail] could not send owner reset code:',
      e.message
    );

    await db.query(
      'DELETE FROM owner_email_codes WHERE id = $1',
      [saved.rows[0].id]
    );

    throw ApiError.unavailable(
      'Could not send the email now. Try again later.'
    );
  }

  console.log(
    `[forgot-email] code mailed to ${owner.email.replace(
      /^(.).*(@.*)$/,
      '$1***$2'
    )}`
  );

  return generic;
};

// ============================================================
// OWNER FORGOT PASSWORD - VERIFY OTP AND RESET
// ============================================================

exports.ownerResetWithEmail = async (
  { username, otp, newPassword },
  meta = {}
) => {
  const fail = () =>
    ApiError.badRequest('Invalid or expired code');

  const input = String(username || '').trim();

  const digits = String(otp || '').replace(/\D/g, '');

  if (!input || digits.length !== 6) {
    throw ApiError.badRequest(
      'Username and the 6-digit code are required'
    );
  }

  if (
    !newPassword ||
    String(newPassword).length < 8
  ) {
    throw ApiError.badRequest(
      'New password must be at least 8 characters'
    );
  }

  const client = await db.pool.connect();

  try {
    await client.query('BEGIN');

    const found = await client.query(
      `SELECT *
         FROM users
        WHERE (
          lower(username) = lower($1)
          OR lower(email) = lower($1)
          OR mobile = $1
        )
          AND role_code = 'owner'
        FOR UPDATE`,
      [input]
    );

    const owner = found.rows[0];

    if (!owner) {
      await client.query('ROLLBACK');
      throw fail();
    }

    if (
      owner.locked_until &&
      new Date(owner.locked_until) > new Date()
    ) {
      await client.query('ROLLBACK');

      throw ApiError.tooMany(
        'Too many wrong attempts. Try again after some time.'
      );
    }

    const latest = await client.query(
      `SELECT *
         FROM owner_email_codes
        WHERE user_id = $1
          AND used_at IS NULL
          AND expires_at > now()
        ORDER BY id DESC
        LIMIT 1`,
      [owner.id]
    );

    const row = latest.rows[0];

    if (!row) {
      await client.query('ROLLBACK');
      throw fail();
    }

    if (!(await bcrypt.compare(digits, row.code_hash))) {
      await client.query(
        `UPDATE owner_email_codes
            SET attempts = attempts + 1,
                used_at = CASE
                  WHEN attempts + 1 >= $2 THEN now()
                END
          WHERE id = $1`,
        [
          row.id,
          EMAIL_CODE_MAX_TRIES,
        ]
      );

      await client.query(
        `UPDATE users
            SET failed_attempts = failed_attempts + 1,
                locked_until = CASE
                  WHEN failed_attempts + 1 >= $2
                  THEN now() + ($3 || ' minutes')::interval
                END
          WHERE id = $1`,
        [
          owner.id,
          MAX_FAILED_ATTEMPTS,
          String(LOCK_MINUTES),
        ]
      );

      await client.query('COMMIT');

      throw fail();
    }

    await client.query(
      `UPDATE owner_email_codes
          SET used_at = now()
        WHERE id = $1`,
      [row.id]
    );

    await applyOwnerReset(
      client,
      owner.id,
      newPassword,
      meta,
      'email_code'
    );

    await client.query('COMMIT');

    return { reset: true };
  } catch (e) {
    try {
      await client.query('ROLLBACK');
    } catch (_) {}

    throw e;
  } finally {
    client.release();
  }
};

// ============================================================
// LEGACY LOGIN FROM SECOND FILE
// Retained for older controllers that expect a JWT-only response.
// ============================================================

exports.loginLegacy = async ({
  identifier,
  password,
}) => {
  if (!identifier || !password) {
    throw ApiError.badRequest(
      'Username / mobile number and password are required'
    );
  }

  const input = String(identifier).trim();

  const mobile = looksLikeMobile(input)
    ? normalizeMobile(input)
    : null;

  const { rows } = await db.query(
    `SELECT *
       FROM users
      WHERE lower(username) = lower($1)
         OR ($2::text IS NOT NULL AND mobile = $2)
      LIMIT 1`,
    [input, mobile]
  );

  const user = rows[0];

  if (!user) {
    throw ApiError.unauthorized(
      'Invalid username or password'
    );
  }

  if (
    user.locked_until &&
    new Date(user.locked_until) > new Date()
  ) {
    throw ApiError.unauthorized(
      'Too many wrong attempts. Try again after some time.'
    );
  }

  const passwordOk = await bcrypt.compare(
    String(password),
    user.password_hash
  );

  if (!passwordOk) {
    await db.query(
      `UPDATE users
          SET failed_attempts = failed_attempts + 1,
              locked_until = CASE
                WHEN failed_attempts + 1 >= $2
                THEN now() + ($3 || ' minutes')::interval
              END
        WHERE id = $1`,
      [
        user.id,
        MAX_FAILED_ATTEMPTS,
        String(LOCK_MINUTES),
      ]
    );

    throw ApiError.unauthorized(
      'Invalid username or password'
    );
  }

  if (!user.is_active) {
    throw ApiError.unauthorized(
      'This account is inactive. Please contact the Owner.'
    );
  }

  await db.query(
    `UPDATE users
        SET failed_attempts = 0,
            locked_until = NULL,
            last_login_at = now()
      WHERE id = $1`,
    [user.id]
  );

  const token = jwt.sign(
    { sub: String(user.id) },
    env.jwtSecret,
    { expiresIn: env.jwtExpiresIn }
  );

  return {
    token,
    user: await buildUserPayload(user),
  };
};
