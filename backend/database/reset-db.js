// DANGER: deletes EVERY table and ALL data in the database of DATABASE_URL.
// Then run the normal setup, so the tables are exactly the ones of schema.sql:
//   npm run reset-db          (asks you to type RESET, then drops + setup + seed)
// Only for development. It refuses to run when NODE_ENV=production.
require('dotenv').config();
const readline = require('readline');
const { Client } = require('pg');
const env = require('../src/config/env');

(async () => {
  if (process.env.NODE_ENV === 'production') {
    console.error('Refused: NODE_ENV=production. Never reset a live database.');
    process.exit(1);
  }
  const url = new URL(env.databaseUrl);
  const dbName = decodeURIComponent(url.pathname.slice(1));
  console.log(`\nThis will DELETE ALL TABLES AND DATA in database "${dbName}" (${url.hostname}).`);

  const rl = readline.createInterface({ input: process.stdin, output: process.stdout });
  const answer = await new Promise((res) => rl.question('Type RESET to continue: ', res));
  rl.close();
  if (answer.trim() !== 'RESET') {
    console.log('Cancelled. Nothing was changed.');
    process.exit(1);
  }

  const db = new Client({ connectionString: env.databaseUrl });
  try {
    await db.connect();
  } catch (e) {
    console.error('\nCannot connect to PostgreSQL:', e.message);
    process.exit(1);
  }
  try {
    await db.query('DROP SCHEMA IF EXISTS public CASCADE');
    await db.query('CREATE SCHEMA public');
    console.log('All old tables removed. Creating the new tables...\n');
  } catch (e) {
    console.error('Reset failed:', e.message, '\n=> Stop the running backend (Ctrl+C) and try again.');
    process.exit(1);
  } finally {
    await db.end();
  }
})();
