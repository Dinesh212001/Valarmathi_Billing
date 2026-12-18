const { execFileSync } = require('child_process');
const path = require('path');

const BACKEND_ROOT = path.resolve(__dirname, '../..');

function findListeningPids(port) {
  try {
    const out = execFileSync(
      'lsof',
      ['-nP', `-iTCP:${port}`, '-sTCP:LISTEN', '-Fp'],
      { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }
    );
    return out
      .split('\n')
      .filter((line) => line.startsWith('p'))
      .map((line) => Number(line.slice(1)))
      .filter((pid) => Number.isInteger(pid) && pid > 0 && pid !== process.pid);
  } catch {
    return [];
  }
}

function getProcessCwd(pid) {
  try {
    const out = execFileSync(
      'lsof',
      ['-a', '-p', String(pid), '-d', 'cwd', '-Fn'],
      { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }
    );
    const line = out.split('\n').find((l) => l.startsWith('n'));
    return line ? path.resolve(line.slice(1)) : null;
  } catch {
    return null;
  }
}

function getProcessCommand(pid) {
  try {
    return execFileSync('ps', ['-p', String(pid), '-o', 'command='], {
      encoding: 'utf8',
      stdio: ['ignore', 'pipe', 'ignore'],
    }).trim();
  } catch {
    return '';
  }
}

function isProjectBackendProcess(pid) {
  const cwd = getProcessCwd(pid);
  const cmd = getProcessCommand(pid);
  if (cwd && cwd === BACKEND_ROOT) {
    return /\bnode\b/i.test(cmd) && cmd.includes('server.js');
  }
  return cmd.includes(path.join(BACKEND_ROOT, 'src', 'server.js'));
}

function inspectPort(port) {
  const pids = findListeningPids(port);
  return pids.map((pid) => ({
    pid,
    isThisProject: isProjectBackendProcess(pid),
    cwd: getProcessCwd(pid),
    command: getProcessCommand(pid),
  }));
}

module.exports = {
  BACKEND_ROOT,
  findListeningPids,
  isProjectBackendProcess,
  inspectPort,
};
