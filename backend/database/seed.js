// Creates the 3 demo users (same logins as the Flutter mock data).
// Run AFTER database/schema.sql :   npm run seed
// Safe to run again - existing users are updated, not duplicated.
require('dotenv').config();
const bcrypt = require('bcryptjs');
const { pool } = require('../src/config/db');

const SUB_ADMIN_MODULES = ['Dashboard','Products','Inventory','Customers','Sales Orders',
  'Quotations','Invoices','Payments','Returns','Reports'];
const BILLING_MODULES = ['Dashboard','Customers','Sales Orders','Quotations','Invoices','Payments'];

const USERS = [
  { fullName: 'Valarmathi Owner', username: 'owner',    mobile: '9000000001',
    // OWNER_EMAIL in .env = where the owner's "forgot password" email code goes (testing)
    email: process.env.OWNER_EMAIL || 'owner@valarmathi.com', password: 'owner123', role: 'owner',         modules: [] },
  { fullName: 'Sub Admin',        username: 'subadmin', mobile: '9000000002',
    email: 'subadmin@valarmathi.com', password: 'sub123',   role: 'sub_admin',     modules: SUB_ADMIN_MODULES },
  { fullName: 'Billing Staff',    username: 'billing',  mobile: '9000000003',
    email: 'billing@valarmathi.com',  password: 'bill123',  role: 'billing_staff', modules: BILLING_MODULES },
];

// Demo passwords (owner123 ...) must never reach a live server.
if (process.env.NODE_ENV === 'production' && !process.argv.includes('--force')) {
  console.error('Refusing to run the DEMO seed in production.\n' +
    'Create the real owner instead:  npm run create-owner -- <username> "<Full Name>" <mobile> <password>');
  process.exit(1);
}

(async () => {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const accounts = (await client.query('SELECT id FROM business_accounts ORDER BY id')).rows;

    for (const u of USERS) {
      const hash = await bcrypt.hash(u.password, 10);
      const { rows } = await client.query(
        `INSERT INTO users (full_name, username, mobile, email, password_hash, role_code)
         VALUES ($1,$2,$3,$4,$5,$6)
         ON CONFLICT (lower(username)) DO UPDATE
           SET full_name = EXCLUDED.full_name, mobile = EXCLUDED.mobile,
               email = CASE WHEN $7 THEN EXCLUDED.email ELSE COALESCE(users.email, EXCLUDED.email) END,
               password_hash = EXCLUDED.password_hash,
               role_code = EXCLUDED.role_code, is_active = TRUE
         RETURNING id`,
        [u.fullName, u.username, u.mobile, u.email, hash, u.role,
         u.role === 'owner' && !!process.env.OWNER_EMAIL]  // keep the email you set; OWNER_EMAIL overrides
      );
      const userId = rows[0].id;

      await client.query('DELETE FROM user_module_permissions WHERE user_id = $1', [userId]);
      for (const m of u.modules) {
        await client.query(
          `INSERT INTO user_module_permissions (user_id, module_code, can_view, can_create, can_edit)
           VALUES ($1,$2,TRUE,TRUE,TRUE)`, [userId, m]);
      }
      for (const a of accounts) {
        await client.query(
          'INSERT INTO user_business_accounts (user_id, business_account_id) VALUES ($1,$2) ON CONFLICT DO NOTHING',
          [userId, a.id]);
      }
    }
    await client.query('COMMIT');
    console.log('Seed done. Logins: owner/owner123, subadmin/sub123, billing/bill123');
  } catch (e) {
    await client.query('ROLLBACK');
    console.error('Seed failed:', e.message);
    process.exitCode = 1;
  } finally {
    client.release();
    await pool.end();
  }
})();
