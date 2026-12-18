-- 002 : login / session support  (safe to run many times)
--   users.token_version      -> password change / deactivate logs the user out everywhere
--   refresh_tokens.*         -> rotating refresh tokens (reuse detection)
ALTER TABLE users          ADD COLUMN IF NOT EXISTS token_version INT NOT NULL DEFAULT 0;
ALTER TABLE refresh_tokens ADD COLUMN IF NOT EXISTS ip_address  TEXT;
ALTER TABLE refresh_tokens ADD COLUMN IF NOT EXISTS replaced_by BIGINT;
CREATE INDEX IF NOT EXISTS ix_refresh_tokens_user ON refresh_tokens (user_id);
