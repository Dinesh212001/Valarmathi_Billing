const express = require('express');
const cors = require('cors');
const helmet = require('helmet');

const env = require('./config/env');
const routes = require('./routes');
const { notFound, errorHandler } = require('./middlewares/errorHandler');

const app = express();

// Security middleware
app.use(helmet());

// CORS configuration for Flutter web and refresh-token cookies.
// The refresh token travels in an HttpOnly cookie, so credentials must be enabled.
// In development, origin: true reflects the caller's origin.
// In production, set CORS_ORIGIN to the exact Flutter web address.
app.use(
  cors({
    origin:
      env.corsOrigin === '*'
        ? true
        : env.corsOrigin.split(',').map((origin) => origin.trim()),

    credentials: true,

    // Allow all required headers from both original files.
    allowedHeaders: [
      'Content-Type',
      'Authorization',
      'x-account-id',
      'x-branch-id',
      'x-business-account-id',
    ],
  })
);

// Trust proxy in production.
// This supports real client IP detection behind nginx or a hosting provider.
if (env.nodeEnv === 'production') {
  app.set('trust proxy', 1);
}

// JSON request body limit
app.use(express.json({ limit: '1mb' }));

// API routes
app.use('/api', routes);

// Handle unknown routes
app.use(notFound);

// Centralized error handling
app.use(errorHandler);

// Export Express application
module.exports = app;