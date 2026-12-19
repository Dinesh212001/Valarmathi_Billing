-- Customer / Dealer Added On date support.
-- Existing created_at values are preserved. New records default to database time.
ALTER TABLE public.parties
  ADD COLUMN IF NOT EXISTS created_at TIMESTAMPTZ NOT NULL DEFAULT now();

ALTER TABLE public.parties
  ALTER COLUMN created_at SET DEFAULT now();

CREATE INDEX IF NOT EXISTS ix_parties_created_at
  ON public.parties (created_at DESC);
