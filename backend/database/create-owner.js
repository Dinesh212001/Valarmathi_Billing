// Creates the REAL Owner (Super Admin) when you deploy. Run ONCE on the server:
//
//   npm run create-owner -- <username> "<Full Name>" <10-digit mobile> <password>
//   e.g.  npm run create-owner -- sakthi "Sakthi Vel" 9876543210 "Str0ng#Pass" sakthi@gmail.com
// - the last argument (owner email) is where the "forgot password" email code goes
//
// - use this INSTEAD of "npm run seed" (the seed has demo passwords like owner123)
// - the owner gets every business account + every module
//   (asked at the first login, or Settings > Security) so only the Owner sees them
// - password is stored as a bcrypt hash; nobody (not even you) can read it back
require('dotenv').config();
const bcrypt = require('bcryptjs');
const { pool } = require('../src/config/db');

(async () => {
  const [username, fullName, mobileRaw, password, emailRaw] = process.argv.slice(2);
  const email = (emailRaw || '').trim() || null;
  const mobile = String(mobileRaw || '').replace(/\D/g, '').slice(-10);

  if (!username || !fullName || !/^[6-9][0-9]{9}$/.test(mobile) || !password || password.length < 8 ||
      (email && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email))) {
    console.error('Usage: npm run create-owner -- <username> "<Full Name>" <10-digit mobile> <password (min 8 chars)> [owner-email]');
    process.exit(1);
  }

  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const hash = await bcrypt.hash(password, 10);
    const { rows } = await client.query(
      `INSERT INTO users (full_name, username, mobile, email, password_hash, role_code)
       VALUES ($1,$2,$3,$5,$4,'owner')
       ON CONFLICT (lower(username)) DO UPDATE
         SET full_name = EXCLUDED.full_name, mobile = EXCLUDED.mobile,
             email = COALESCE(EXCLUDED.email, users.email),
             password_hash = EXCLUDED.password_hash, role_code = 'owner',
             is_active = TRUE, failed_attempts = 0, locked_until = NULL,
             token_version = users.token_version + 1
       RETURNING id`,
      [fullName, username, mobile, hash, email]
    );
    const id = rows[0].id;
    await client.query(
      `INSERT INTO user_business_accounts (user_id, business_account_id)
       SELECT $1, id FROM business_accounts ON CONFLICT DO NOTHING`, [id]);
    await client.query('COMMIT');
    console.log(`Owner "${username}" is ready. Login with that username (or the mobile number) and your password.`);
    console.log('Forgot-password codes are mailed to the owner email (MAIL_USER / MAIL_PASS in .env).');
  } catch (e) {
    await client.query('ROLLBACK');
    console.error('Failed:', e.message);
    process.exitCode = 1;
  } finally {
    client.release();
    await pool.end();
  }
})();
