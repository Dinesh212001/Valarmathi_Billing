-- Recovery codes were removed (owner reset is by email code only).
-- Cleans databases that still have the old table. Safe to run twice.
DROP TABLE IF EXISTS owner_recovery_codes;
