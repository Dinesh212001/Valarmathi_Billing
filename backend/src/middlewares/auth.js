const jwt = require('jsonwebtoken');
const env = require('../config/env');
const db = require('../config/db');
const ApiError = require('../utils/ApiError');
const asyncHandler = require('../utils/asyncHandler');

/** Reads "Authorization: Bearer <access token>" and loads the user into req.user. */
const authenticate = asyncHandler(async (req, res, next) => {
  const header = req.headers.authorization || '';
  const token = header.startsWith('Bearer ') ? header.slice(7) : null;
  if (!token) throw ApiError.unauthorized('Please login');

  let payload;
  try {
    payload = jwt.verify(token, env.jwtSecret);
  } catch (e) {
    // The app calls /auth/refresh when it sees this 401 and retries the request.
    throw ApiError.unauthorized('Session expired, please login again');
  }

  // Re-check the DB every time: a deactivated user, or a user whose password was
  // changed by the Owner (token_version changed), is blocked immediately.
  const { rows } = await db.query(
    `SELECT id, full_name, username, mobile, role_code, is_active, token_version
       FROM users WHERE id = $1`,
    [payload.sub]
  );
  const user = rows[0];
  if (!user || !user.is_active) throw ApiError.unauthorized('Account is inactive');
  if (user.token_version !== payload.tv) {
    throw ApiError.unauthorized('Session expired, please login again');
  }

  req.user = {
    id: Number(user.id),
    fullName: user.full_name,
    username: user.username,
    mobile: user.mobile,
    role: user.role_code,
    isOwner: user.role_code === 'owner',
  };
  next();
});

module.exports = { authenticate };
