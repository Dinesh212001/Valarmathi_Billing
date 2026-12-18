const env = require('../config/env');

const notFound = (req, res) => {
  res.status(404).json({ success: false, message: `Route not found: ${req.method} ${req.originalUrl}` });
};

// eslint-disable-next-line no-unused-vars
const errorHandler = (err, req, res, next) => {
  let status = err.statusCode || 500;
  let message = err.message || 'Server error';

  // PostgreSQL errors -> friendly messages
  if (err.code === '23505') { status = 409; message = 'This record already exists'; }
  if (err.code === '23503') { status = 409; message = 'Linked record not found / still in use'; }
  if (err.code === '23514') { status = 400; message = 'Invalid value'; }
  if (err.code === '22P02') { status = 400; message = 'Invalid input'; }

  if (status >= 500) console.error(err);

  res.status(status).json({
    success: false,
    message: status >= 500 && env.nodeEnv === 'production' ? 'Server error' : message,
  });
};

module.exports = { notFound, errorHandler };
