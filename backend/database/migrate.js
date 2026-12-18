// Applies every file in database/migrations/ (all are safe to run again).
//   npm run migrate
require('dotenv').config();
const fs = require('fs');
const path = require('path');
const { pool } = require('../src/config/db');

(async () => {
  const dir = path.join(__dirname, 'migrations');
  const files = fs.readdirSync(dir).filter((f) => f.endsWith('.sql')).sort();
  try {
    for (const f of files) {
      await pool.query(fs.readFileSync(path.join(dir, f), 'utf8'));
      console.log(`applied ${f}`);
    }
    console.log('Migrations done.');
  } catch (e) {
    console.error('Migration failed:', e.message);
    process.exitCode = 1;
  } finally {
    await pool.end();
  }
})();
