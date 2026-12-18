require('dotenv').config();

const env = {
  nodeEnv: process.env.NODE_ENV || 'development',
  port: Number(process.env.PORT) || 5000,
  databaseUrl:
    process.env.DATABASE_URL ||
    'postgresql://postgres:root@localhost:5432/valarmathi',
  jwtSecret: process.env.JWT_SECRET || 'dev-secret-change-me',
  // short-lived access token; the refresh cookie keeps the user logged in
  accessExpiresIn: process.env.JWT_ACCESS_EXPIRES_IN || '15m',
  refreshDays: Number(process.env.REFRESH_TOKEN_DAYS) || 30,
  // refresh cookie: HttpOnly always. Secure only over https (production).
  cookieSecure: process.env.COOKIE_SECURE
    ? process.env.COOKIE_SECURE === 'true'
    : (process.env.NODE_ENV === 'production'),
  cookieSameSite: process.env.COOKIE_SAMESITE || 'lax', // 'none' only if app and API are on different sites (needs https)
  corsOrigin: process.env.CORS_ORIGIN || '*',
  dbSsl: process.env.DB_SSL === 'true', // true only for cloud DB (Neon/Supabase)
  // Owner "forgot password" email code. Gmail + App Password (needs 2-Step Verification).
  // Same names as the THIRAA project: MAIL_USER, MAIL_PASS. (SMTP_USER / SMTP_PASS also work.)
  smtp: {
    user: process.env.MAIL_USER || process.env.SMTP_USER || '',
    pass: (process.env.MAIL_PASS || process.env.SMTP_PASS || '').replace(/\s+/g, ''), // Google shows it with spaces
    from: process.env.MAIL_FROM || '',
    host: process.env.SMTP_HOST || '',   // empty = nodemailer's built-in Gmail settings
    port: Number(process.env.SMTP_PORT) || 465,
    secure: process.env.SMTP_SECURE ? process.env.SMTP_SECURE === 'true' : (Number(process.env.SMTP_PORT) || 465) === 465,
  },
};

if (env.nodeEnv === 'production' && env.jwtSecret === 'dev-secret-change-me') {
  throw new Error('Set JWT_SECRET in .env before running in production');
}

module.exports = env;