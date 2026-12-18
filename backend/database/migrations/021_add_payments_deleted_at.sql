-- Migration 021: Add soft-delete support to payments
-- Safe to run more than once. Existing payment records are preserved.

BEGIN;

ALTER TABLE public.payments
    ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;

-- Helps queries that return only active (not soft-deleted) payments.
CREATE INDEX IF NOT EXISTS ix_payments_active_deleted_at
    ON public.payments (deleted_at)
    WHERE deleted_at IS NULL;

COMMIT;
