// Owner forgot the password?  Run this ON THE SERVER (needs DB access):
//   npm run reset-owner -- owner NewPassword123
// Sets a new password, unlocks the account, logs the owner out everywhere.
require('dotenv').config();
const bcrypt = require('bcryptjs');
const { pool } = require('../src/config/db');

(async () => {
  const [username, password] = process.argv.slice(2);
  if (!username || !password || password.length < 6) {
    console.error('Usage: npm run reset-owner -- <owner-username> <new-password (min 6 chars)>');
    process.exit(1);
  }
  try {
    const hash = await bcrypt.hash(password, 10);
    const { rows } = await pool.query(
      `UPDATE users
          SET password_hash = $2, token_version = token_version + 1,
              failed_attempts = 0, locked_until = NULL, is_active = TRUE
        WHERE lower(username) = lower($1) AND role_code = 'owner'
        RETURNING id`,
      [username, hash]
    );
    if (rows.length === 0) {
      console.error(`No owner found with username "${username}"`);
      process.exitCode = 1;
    } else {
      await pool.query(
        'UPDATE refresh_tokens SET revoked_at = now() WHERE user_id = $1 AND revoked_at IS NULL',
        [rows[0].id]
      );
      console.log(`Password changed for owner "${username}". Login with the new password.`);
    }
  } catch (e) {
    console.error('Failed:', e.message);
    process.exitCode = 1;
  } finally {
    await pool.end();
  }
})();
