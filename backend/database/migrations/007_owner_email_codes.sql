-- 007 : 6-digit email codes for the Owner "forgot password" (safe to run many times).
-- Only a bcrypt hash is stored. A code lives 15 minutes, 5 wrong tries kill it.
CREATE TABLE IF NOT EXISTS owner_email_codes (
  id         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id    BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  code_hash  TEXT   NOT NULL,
  expires_at TIMESTAMPTZ NOT NULL,
  attempts   INT    NOT NULL DEFAULT 0,
  used_at    TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS ix_owner_email_codes_user ON owner_email_codes (user_id, created_at DESC);
