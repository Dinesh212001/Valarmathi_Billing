// Sets / changes the Owner email (the "forgot password" code is sent here).
//   npm run set-owner-email -- <owner-username> <email>
require('dotenv').config();
const { pool } = require('../src/config/db');

(async () => {
  const [username, email] = process.argv.slice(2);
  if (!username || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email || '')) {
    console.error('Usage: npm run set-owner-email -- <owner-username> <email>');
    process.exit(1);
  }
  try {
    const r = await pool.query(
      `UPDATE users SET email = $2 WHERE lower(username) = lower($1) AND role_code = 'owner' RETURNING id`,
      [username, email.trim()]
    );
    console.log(r.rowCount ? `Owner email set to ${email.trim()}` : 'No owner with that username.');
    if (!r.rowCount) process.exitCode = 1;
  } catch (e) {
    console.error('Failed:', e.message);
    process.exitCode = 1;
  } finally {
    await pool.end();
  }
})();
