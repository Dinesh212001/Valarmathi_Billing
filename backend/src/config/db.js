
const { Pool, types } = require('pg');
const env = require('./env');

// PostgreSQL data type conversion
types.setTypeParser(20, (value) => parseInt(value, 10));       // BIGINT
types.setTypeParser(1700, (value) => parseFloat(value));       // NUMERIC
types.setTypeParser(1082, (value) => value);                   // DATE

// PostgreSQL connection pool
const pool = new Pool({
  connectionString: env.databaseUrl,

  ssl: env.dbSsl
    ? { rejectUnauthorized: false }
    : undefined,

  max: 5,
  idleTimeoutMillis: 10000,
  connectionTimeoutMillis: 5001,
});

// Handle unexpected database connection errors
pool.on('error', (err) => {
  console.error('[DB] Unexpected database error:', err.message);
});

// Execute database queries
const query = (text, params) => {
  return pool.query(text, params);
};

// Check database connection and verify products table
const testConnection = async () => {
  try {
    const { rows } = await pool.query(`
      SELECT
        current_database() AS database_name,
        current_schema() AS schema_name,
        current_setting('search_path') AS search_path,
        current_user AS database_user,
        to_regclass('public.products') AS products_table,
        EXISTS (
          SELECT 1
          FROM information_schema.columns
          WHERE table_schema = 'public'
            AND table_name = 'products'
            AND column_name = 'inventory_type'
        ) AS inventory_type_exists
    `);

    console.log('[DB CHECK]', rows[0]);

    if (!rows[0].products_table) {
      throw new Error('Products table does not exist in public schema.');
    }

    if (!rows[0].inventory_type_exists) {
      throw new Error(
        'inventory_type column is missing from public.products.'
      );
    }

    console.log('[DB] PostgreSQL connection successful.');

    return rows[0].database_name;
  } catch (error) {
    console.error('[DB] Connection check failed:', error.message);
    throw error;
  }
};

// Export database functions
module.exports = {
  pool,
  query,
  testConnection,
};
