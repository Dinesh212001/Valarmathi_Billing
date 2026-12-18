
const { pool } = require("../../config/db");

// Return service error format: AppError(message, statusCode)
class AppError extends Error {
  constructor(message, statusCode = 400) {
    super(message);
    this.name = "AppError";
    this.statusCode = statusCode;
  }
}

// Execute database operations inside one transaction.
async function withTx(callback) {
  const client = await pool.connect();

  try {
    await client.query("BEGIN");

    const result = await callback(client);

    await client.query("COMMIT");
    return result;
  } catch (error) {
    await client.query("ROLLBACK");
    throw error;
  } finally {
    client.release();
  }
}

const DATE_RE = /^\d{4}-\d{2}-\d{2}$/;

function num(value) {
  const result = Number(value ?? 0);

  if (!Number.isFinite(result) || result < 0) {
    throw new AppError("Invalid numeric value");
  }

  return result;
}

function r2(value) {
  return Math.round((Number(value) + Number.EPSILON) * 100) / 100;
}

function fiscalYear(value) {
  if (!DATE_RE.test(String(value || ""))) {
    throw new AppError("Invalid fiscal year date");
  }

  const [year, month, day] = value.split("-").map(Number);
  const date = new Date(Date.UTC(year, month - 1, day));

  if (
    date.getUTCFullYear() !== year ||
    date.getUTCMonth() !== month - 1 ||
    date.getUTCDate() !== day
  ) {
    throw new AppError("Invalid date");
  }

  const startYear = month >= 4 ? year : year - 1;

  return `${startYear}-${String(startYear + 1).slice(-2)}`;
}

function parseId(value, field = "ID") {
  const id = Number(value);

  if (!Number.isSafeInteger(id) || id <= 0) {
    throw new AppError(`Invalid ${field}`);
  }

  return id;
}

module.exports = {
  pool,
  AppError,
  withTx,
  DATE_RE,
  num,
  r2,
  fiscalYear,
  parseId,
};
