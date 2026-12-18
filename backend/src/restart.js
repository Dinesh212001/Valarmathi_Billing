const { spawn } = require('child_process');
const path = require('path');
const env = require('./config/env');
const { inspectPort, findListeningPids } = require('./utils/serverProcess');

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

(async () => {
  const occupants = inspectPort(env.port);
  const unrelated = occupants.filter((p) => !p.isThisProject);
  if (unrelated.length > 0) {
    const first = unrelated[0];
    console.error(
      `[restart] Port ${env.port} is occupied by an unrelated process (PID ${first.pid}: ${first.command || 'unknown'}). Refusing to stop it.`
    );
    process.exit(1);
  }

  const ours = occupants.filter((p) => p.isThisProject);
  if (ours.length > 0) {
    for (const proc of ours) {
      console.log(`[restart] Stopping existing Valarmathi backend (PID ${proc.pid})...`);
      try {
        process.kill(proc.pid, 'SIGTERM');
      } catch (err) {
        if (err.code !== 'ESRCH') throw err;
      }
    }

    const deadline = Date.now() + 10000;
    while (Date.now() < deadline) {
      if (findListeningPids(env.port).length === 0) break;
      await sleep(200);
    }

    if (findListeningPids(env.port).length > 0) {
      console.error(`[restart] Timed out waiting for port ${env.port} to be released.`);
      process.exit(1);
    }
    console.log(`[restart] Port ${env.port} released.`);
  } else {
    console.log(`[restart] No existing Valarmathi backend running on port ${env.port}. Starting fresh...`);
  }

  const child = spawn(process.execPath, [path.join(__dirname, 'server.js')], {
    stdio: 'inherit',
  });

  const forwardSignal = (sig) => {
    if (!child.killed) child.kill(sig);
  };
  process.on('SIGINT', () => forwardSignal('SIGINT'));
  process.on('SIGTERM', () => forwardSignal('SIGTERM'));

  child.on('exit', (code, signal) => {
    if (signal) process.exit(0);
    process.exit(code ?? 0);
  });
})();
