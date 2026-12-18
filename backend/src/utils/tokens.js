const crypto = require('crypto');
const jwt = require('jsonwebtoken');
const env = require('../config/env');

const sha256 = (text) => crypto.createHash('sha256').update(text).digest('hex');

/** Short-lived access token. tv = users.token_version (changes on password reset / deactivate). */
const signAccessToken = (user) =>
  jwt.sign({ sub: String(user.id), tv: user.token_version }, env.jwtSecret, {
    expiresIn: env.accessExpiresIn,
  });

/** Random refresh token. Only the hash is stored in the database. */
const newRefreshToken = () => {
  const raw = crypto.randomBytes(48).toString('hex');
  return { raw, hash: sha256(raw) };
};

module.exports = { sha256, signAccessToken, newRefreshToken };
