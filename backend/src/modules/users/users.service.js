const bcrypt = require('bcryptjs');
const db = require('../../config/db');
const { pool } = require('../../config/db');
const ApiError = require('../../utils/ApiError');
const { normalizeMobile } = require('../../utils/mobile');

const ASSIGNABLE_ROLES = ['sub_admin', 'billing_staff']; // the Owner is created by seed only
const USERNAME_RE = /^[A-Za-z0-9._-]{3,30}$/;
const MOBILE_RE = /^[6-9][0-9]{9}$/;
const EMAIL_RE = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;

// One user in the shape the Flutter User Management screen needs.
const USER_SELECT = `
  SELECT u.id, u.full_name AS "fullName", u.username, u.mobile, u.email,
         u.role_code AS role, u.is_active AS "isActive", u.last_login_at AS "lastLoginAt",
         COALESCE((SELECT json_agg(json_build_object('id', a.id, 'code', a.code, 'name', a.display_name)
                                   ORDER BY a.id)
                     FROM user_business_accounts ua
                     JOIN business_accounts a ON a.id = ua.business_account_id
                    WHERE ua.user_id = u.id), '[]'::json) AS accounts,
         CASE WHEN u.role_code = 'owner'
              THEN (SELECT COALESCE(array_agg(code ORDER BY sort_order), '{}') FROM modules)
              ELSE COALESCE((SELECT array_agg(m.module_code ORDER BY m.module_code)
                               FROM user_module_permissions m
                              WHERE m.user_id = u.id AND m.can_view), '{}')
         END AS modules
    FROM users u`;

exports.list = async () => {
  const { rows } = await db.query(`${USER_SELECT} ORDER BY u.id`);
  return rows;
};

const getOne = async (id, client = db) => {
  const { rows } = await client.query(`${USER_SELECT} WHERE u.id = $1`, [id]);
  if (!rows[0]) throw ApiError.notFound('User not found');
  return rows[0];
};

/** Dropdown data for the Add / Edit User form. */
exports.meta = async () => {
  const accounts = await db.query(
    `SELECT id, code, display_name AS name FROM business_accounts WHERE is_active ORDER BY id`
  );
  const modules = await db.query('SELECT code FROM modules ORDER BY sort_order');
  return {
    accounts: accounts.rows,
    modules: modules.rows.map((m) => m.code),
    roles: ASSIGNABLE_ROLES,
  };
};

// ---------- validation ----------
const clean = (body, { isCreate }) => {
  const out = {};
  const err = (m) => { throw ApiError.badRequest(m); };

  if (isCreate || body.fullName !== undefined) {
    out.fullName = String(body.fullName || '').trim();
    if (!out.fullName) err('Full name is required');
  }
  if (isCreate || body.username !== undefined) {
    out.username = String(body.username || '').trim();
    if (!USERNAME_RE.test(out.username)) err('Username: 3-30 letters, numbers, . _ -');
  }
  if (isCreate || body.mobile !== undefined) {
    out.mobile = normalizeMobile(body.mobile || '');
    if (!MOBILE_RE.test(out.mobile)) err('Enter a valid 10-digit mobile number');
  }
  if (body.email !== undefined) {
    out.email = String(body.email || '').trim() || null;
    if (out.email && !EMAIL_RE.test(out.email)) err('Enter a valid email address');
  }
  if (isCreate || body.role !== undefined) {
    out.role = body.role;
    if (!ASSIGNABLE_ROLES.includes(out.role)) err('Role must be Sub Admin or Billing Staff');
  }
  if (body.isActive !== undefined) out.isActive = body.isActive === true;
  if (isCreate || (body.password !== undefined && body.password !== '')) {
    out.password = String(body.password || '');
    if (out.password.length < 8) err('Password must be at least 8 characters');
  }
  if (isCreate || body.accountIds !== undefined) {
    out.accountIds = [...new Set((body.accountIds || []).map(Number))];
    if (out.accountIds.length === 0) err('Select at least one account');
  }
  if (isCreate || body.modules !== undefined) {
    out.modules = [...new Set([...(body.modules || []).map(String), 'Dashboard'])];
  }
  return out;
};

const assertAccountsAndModules = async (client, v) => {
  if (v.accountIds) {
    const r = await client.query(
      'SELECT count(*)::int AS n FROM business_accounts WHERE is_active AND id = ANY($1)',
      [v.accountIds]
    );
    if (r.rows[0].n !== v.accountIds.length) throw ApiError.badRequest('Invalid account selected');
  }
  if (v.modules) {
    const r = await client.query(
      'SELECT count(*)::int AS n FROM modules WHERE code = ANY($1)',
      [v.modules]
    );
    if (r.rows[0].n !== v.modules.length) throw ApiError.badRequest('Invalid module selected');
  }
};

/** Same email on two users would make "forgot password" lookups confusing. */
const assertEmailFree = async (client, email, exceptId = null) => {
  if (!email) return;
  const r = await client.query(
    'SELECT 1 FROM users WHERE lower(email) = lower($1) AND ($2::bigint IS NULL OR id <> $2) LIMIT 1',
    [email, exceptId]
  );
  if (r.rows[0]) throw ApiError.conflict('This email is already used by another user');
};

const saveAccountsAndModules = async (client, userId, v) => {
  if (v.accountIds) {
    await client.query('DELETE FROM user_business_accounts WHERE user_id = $1', [userId]);
    await client.query(
      `INSERT INTO user_business_accounts (user_id, business_account_id)
       SELECT $1, unnest($2::bigint[])`,
      [userId, v.accountIds]
    );
  }
  if (v.modules) {
    await client.query('DELETE FROM user_module_permissions WHERE user_id = $1', [userId]);
    await client.query(
      `INSERT INTO user_module_permissions (user_id, module_code, can_view, can_create, can_edit)
       SELECT $1, unnest($2::text[]), TRUE, TRUE, TRUE`,
      [userId, v.modules]
    );
  }
};

const audit = (client, actorId, action, entityId, data, ip) =>
  client.query(
    `INSERT INTO audit_logs (user_id, action, entity_type, entity_id, new_data, ip_address)
     VALUES ($1, $2, 'user', $3, $4, $5)`,
    [actorId, action, entityId, JSON.stringify(data || {}), ip || null]
  );

/** Wraps one DB transaction; turns duplicate username / mobile into a clear message. */
const inTransaction = async (work) => {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const result = await work(client);
    await client.query('COMMIT');
    return result;
  } catch (e) {
    await client.query('ROLLBACK');
    if (e.code === '23505') {
      if (String(e.constraint).includes('username')) throw ApiError.conflict('This username is already used');
      if (String(e.constraint).includes('mobile')) throw ApiError.conflict('This mobile number is already used');
    }
    throw e;
  } finally {
    client.release();
  }
};

/** Closes every open login of this user (they must login again). */
const logoutEverywhere = async (client, userId) => {
  await client.query('UPDATE users SET token_version = token_version + 1 WHERE id = $1', [userId]);
  await client.query(
    'UPDATE refresh_tokens SET revoked_at = now() WHERE user_id = $1 AND revoked_at IS NULL',
    [userId]
  );
};

exports.create = async (body, actor) =>
  inTransaction(async (client) => {
    const v = clean(body || {}, { isCreate: true });
    await assertAccountsAndModules(client, v);
    await assertEmailFree(client, v.email);

    const hash = await bcrypt.hash(v.password, 10);
    const { rows } = await client.query(
      `INSERT INTO users (full_name, username, mobile, email, password_hash, role_code, is_active, created_by)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8) RETURNING id`,
      [v.fullName, v.username, v.mobile, v.email || null, hash, v.role,
       v.isActive !== false, actor.id]
    );
    const id = rows[0].id;

    await saveAccountsAndModules(client, id, v);
    await audit(client, actor.id, 'create', id,
      { username: v.username, role: v.role, accounts: v.accountIds, modules: v.modules }, actor.ip);
    return getOne(id, client);
  });

exports.update = async (id, body, actor) =>
  inTransaction(async (client) => {
    const target = await client.query('SELECT id, role_code FROM users WHERE id = $1 FOR UPDATE', [id]);
    if (!target.rows[0]) throw ApiError.notFound('User not found');
    if (target.rows[0].role_code === 'owner') {
      throw ApiError.forbidden('The Owner account can not be edited here');
    }

    const v = clean(body || {}, { isCreate: false });
    await assertAccountsAndModules(client, v);
    await assertEmailFree(client, v.email, id);

    await client.query(
      `UPDATE users
          SET full_name = COALESCE($2, full_name),
              username  = COALESCE($3, username),
              mobile    = COALESCE($4, mobile),
              email     = CASE WHEN $5::boolean THEN $6 ELSE email END,
              role_code = COALESCE($7, role_code),
              is_active = COALESCE($8, is_active),
              updated_at = now()
        WHERE id = $1`,
      [id, v.fullName ?? null, v.username ?? null, v.mobile ?? null,
       v.email !== undefined, v.email ?? null, v.role ?? null, v.isActive ?? null]
    );
    await saveAccountsAndModules(client, id, v);

    // Owner typed a new password (staff forgot it) -> save it, unlock, logout everywhere.
    if (v.password) {
      const hash = await bcrypt.hash(v.password, 10);
      await client.query(
        `UPDATE users SET password_hash = $2, failed_attempts = 0, locked_until = NULL WHERE id = $1`,
        [id, hash]
      );
      await logoutEverywhere(client, id);
    } else if (v.isActive === false) {
      await logoutEverywhere(client, id);
    }

    await audit(client, actor.id, 'update', id, {
      fields: Object.keys(v).filter((k) => k !== 'password'),
      passwordChanged: Boolean(v.password),
    }, actor.ip);
    return getOne(id, client);
  });

exports.setStatus = async (id, isActive, actor) =>
  inTransaction(async (client) => {
    if (Number(id) === actor.id) throw ApiError.badRequest('You can not deactivate yourself');
    const target = await client.query('SELECT role_code FROM users WHERE id = $1 FOR UPDATE', [id]);
    if (!target.rows[0]) throw ApiError.notFound('User not found');
    if (target.rows[0].role_code === 'owner') throw ApiError.forbidden('The Owner can not be deactivated');

    await client.query('UPDATE users SET is_active = $2, updated_at = now() WHERE id = $1', [id, isActive]);
    if (!isActive) await logoutEverywhere(client, id); // blocked on the very next click
    await audit(client, actor.id, isActive ? 'activate' : 'deactivate', id, {}, actor.ip);
    return getOne(id, client);
  });
