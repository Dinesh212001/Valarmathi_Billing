
const asyncHandler = require('../../utils/asyncHandler');
const { ok } = require('../../utils/response');
const {
  setRefreshCookie,
  clearRefreshCookie,
  readCookie,
} = require('../../utils/refreshCookie');
const service = require('./auth.service');

const metaOf = (req) => ({
  ip: req.ip,
  userAgent: req.headers['user-agent'],
});

const sendSession = (req, res, result) => {
  setRefreshCookie(res, result.refreshToken);

  const data = {
    token: result.token,
    user: result.user,
  };

  if (req.body && req.body.client === 'app') {
    data.refreshToken = result.refreshToken;
  }

  return ok(res, data);
};

// LOGIN
exports.login = asyncHandler(async (req, res) => {
  const { identifier, password } = req.body || {};

  const result = await service.login(
    { identifier, password },
    metaOf(req)
  );

  return sendSession(req, res, result);
});

// REFRESH TOKEN
exports.refresh = asyncHandler(async (req, res) => {
  const raw =
    readCookie(req) ||
    (req.body && req.body.refreshToken) ||
    null;

  try {
    const result = await service.refresh(raw, metaOf(req));
    return sendSession(req, res, result);
  } catch (e) {
    if (e.statusCode === 401) {
      clearRefreshCookie(res);
    }
    throw e;
  }
});

// LOGOUT
exports.logout = asyncHandler(async (req, res) => {
  const raw =
    readCookie(req) ||
    (req.body && req.body.refreshToken) ||
    null;

  await service.logout(raw);
  clearRefreshCookie(res);

  return ok(res, { loggedOut: true });
});

// GET CURRENT USER
exports.me = asyncHandler(async (req, res) => {
  const user = await service.me(req.user.id);
  return ok(res, user);
});

// OWNER EMAIL OTP
exports.ownerSendEmailCode = asyncHandler(async (req, res) => {
  await service.sendOwnerEmailCode(
    { username: (req.body || {}).username },
    metaOf(req)
  );

  return ok(res, { sent: true });
});

// OWNER PASSWORD RESET
exports.ownerResetWithEmail = asyncHandler(async (req, res) => {
  const { username, otp, newPassword } = req.body || {};

  await service.ownerResetWithEmail(
    { username, otp, newPassword },
    metaOf(req)
  );

  return ok(res, { reset: true });
});

// LEGACY LOGIN HANDLER
exports.loginLegacy = asyncHandler(async (req, res) => {
  const { identifier, password } = req.body || {};

  const data = await service.login({
    identifier,
    password,
  });

  return ok(res, data);
});

// LEGACY ME HANDLER
exports.meLegacy = asyncHandler(async (req, res) => {
  const user = await service.me(req.user.id);
  return ok(res, user);
});
