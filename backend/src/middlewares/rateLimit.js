const ApiError = require('../utils/ApiError');

/** Tiny in-memory limiter (per IP). Enough for one server; no extra package. */
const rateLimit = ({ windowMs, max, message }) => {
  const hits = new Map(); // ip -> { count, resetAt }

  setInterval(() => {
    const now = Date.now();
    for (const [ip, h] of hits) if (h.resetAt <= now) hits.delete(ip);
  }, windowMs).unref();

  return (req, res, next) => {
    const now = Date.now();
    const h = hits.get(req.ip);
    if (!h || h.resetAt <= now) {
      hits.set(req.ip, { count: 1, resetAt: now + windowMs });
      return next();
    }
    h.count += 1;
    if (h.count > max) return next(ApiError.tooMany(message));
    return next();
  };
};

module.exports = { rateLimit };
