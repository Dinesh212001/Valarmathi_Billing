
const app = require('./app');
const env = require('./config/env');
const { pool, testConnection } = require('./config/db');
const { inspectPort } = require('./utils/serverProcess');

// Check whether the configured port is already occupied.
const occupants = inspectPort(env.port);

if (occupants.length > 0) {
  const ours = occupants.find((p) => p.isThisProject);

  if (ours) {
    console.log(
      `[server] Valarmathi backend is already running on http://localhost:${env.port}/api (PID ${ours.pid}). Skipping duplicate startup.`
    );

    console.log('[server] Run "npm run restart" to stop and restart it.');

    pool.end().finally(() => process.exit(0));
  } else {
    const other = occupants[0];

    console.error(
      `[server] Port ${env.port} is already in use by another process (PID ${other.pid}: ${other.command || 'unknown'}).`
    );

    console.error(
      '[server] Refusing to stop an unrelated process. Free the port or change PORT in backend/.env.'
    );

    pool.end().finally(() => process.exit(1));
  }
} else {
  // Start the Valarmathi Industries backend server.
  const server = app.listen(env.port, async () => {
    console.log(
      `Valarmathi API running on http://localhost:${env.port}/api`
    );

    // Test PostgreSQL connection.
    try {
      console.log(`[db] connected to "${await testConnection()}"`);
    } catch (e) {
      console.error(`[db] CANNOT CONNECT: ${e.message}`);

      console.error(
        '[db] Check DATABASE_URL in backend/.env (user, password, db name) and that PostgreSQL is running.'
      );
    }
  });

  // Handle server errors.
  server.on('error', async (err) => {
    if (err && err.code === 'EADDRINUSE') {
      console.error(
        `[server] Listen EADDRINUSE: Port ${env.port} is already in use. Run "npm run restart" if this project's backend is running.`
      );
    } else {
      console.error(`[server] Server error: ${err.message}`);
    }

    try {
      await pool.end();
    } catch (_) {
      // Ignore database pool shutdown errors.
    }

    process.exit(1);
  });

  // Graceful server shutdown.
  let shuttingDown = false;

  const shutdown = (signal) => {
    if (shuttingDown) return;

    shuttingDown = true;

    console.log(
      `[server] Received ${signal}. Shutting down gracefully...`
    );

    server.close(async () => {
      try {
        await pool.end();
      } catch (_) {
        // Ignore database pool shutdown errors.
      }

      process.exit(0);
    });
  };

  // Handle termination signals.
  process.on('SIGINT', () => shutdown('SIGINT'));
  process.on('SIGTERM', () => shutdown('SIGTERM'));
}
