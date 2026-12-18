// One-command DB setup (no psql needed):  npm run setup
// 1. creates the database from DATABASE_URL if it does not exist
//    (skipped when SKIP_DB_CREATE=true, e.g. Neon / Render cloud DB)
// 2. runs database/schema.sql (only if the tables are not there yet)
require('dotenv').config();
const fs = require('fs');
const path = require('path');
const { Client } = require('pg');
const env = require('../src/config/env');

(async () => {
  const url = new URL(env.databaseUrl);
  const dbName = decodeURIComponent(url.pathname.slice(1));

  if (process.env.SKIP_DB_CREATE !== 'true') {
    // connect to the default "postgres" database to create ours
    const adminUrl = new URL(env.databaseUrl);
    adminUrl.pathname = '/postgres';
    const admin = new Client({ connectionString: adminUrl.toString() });
    try {
      await admin.connect();
    } catch (e) {
      console.error('\nCannot connect to PostgreSQL:', e.message);
      if (e.code === '28P01') console.error('=> Wrong password. Fix DATABASE_URL in backend/.env');
      else console.error('=> Is PostgreSQL running? Is DATABASE_URL in backend/.env correct?');
      process.exit(1);
    }
    const exists = await admin.query('SELECT 1 FROM pg_database WHERE datname = $1', [dbName]);
    if (exists.rowCount === 0) {
      await admin.query(`CREATE DATABASE "${dbName.replace(/"/g, '""')}"`);
      console.log(`Database "${dbName}" created.`);
    } else {
      console.log(`Database "${dbName}" already exists.`);
    }
    await admin.end();
  }

  const db = new Client({
    connectionString: env.databaseUrl,
    ssl: env.dbSsl ? { rejectUnauthorized: false } : undefined,
  });
  await db.connect();
  const has = await db.query("SELECT to_regclass('public.business_accounts') AS t");
  if (has.rows[0].t) {
    console.log('Tables already exist - schema skipped.');
  } else {
    await db.query(fs.readFileSync(path.join(__dirname, 'schema.sql'), 'utf8'));
    console.log('schema.sql applied.');
  }
  // migrations are safe to repeat (adds columns that older databases miss)
  const dir = path.join(__dirname, 'migrations');
  if (fs.existsSync(dir)) {
    for (const f of fs.readdirSync(dir).filter((x) => x.endsWith('.sql')).sort()) {
      await db.query(fs.readFileSync(path.join(dir, f), 'utf8'));
      console.log(`migration ${f} applied.`);
    }
  }
  await db.end();
  console.log('Setup done. Now seeding users...');
})().catch((e) => {
  console.error('Setup failed:', e.message);
  process.exit(1);
});