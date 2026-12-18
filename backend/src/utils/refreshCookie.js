const env = require('../config/env');

const COOKIE_NAME = 'vm_rt';
const COOKIE_PATH = '/api/auth'; // sent only to the auth endpoints

const baseOptions = () => ({
  httpOnly: true, // JavaScript can not read it
  secure: env.cookieSecure,
  sameSite: env.cookieSameSite,
  path: COOKIE_PATH,
});

const setRefreshCookie = (res, token) =>
  res.cookie(COOKIE_NAME, token, {
    ...baseOptions(),
    maxAge: env.refreshDays * 24 * 60 * 60 * 1000,
  });

const clearRefreshCookie = (res) => res.clearCookie(COOKIE_NAME, baseOptions());

/** Reads one cookie from the request (no cookie-parser package needed). */
const readCookie = (req, name = COOKIE_NAME) => {
  const header = req.headers.cookie || '';
  for (const part of header.split(';')) {
    const i = part.indexOf('=');
    if (i > -1 && part.slice(0, i).trim() === name) {
      try {
        return decodeURIComponent(part.slice(i + 1).trim());
      } catch (_) {
        return null;
      }
    }
  }
  return null;
};

module.exports = { setRefreshCookie, clearRefreshCookie, readCookie };
