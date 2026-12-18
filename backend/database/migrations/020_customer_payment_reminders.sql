CREATE TABLE IF NOT EXISTS customer_payment_reminders (
  id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  party_id BIGINT NOT NULL REFERENCES parties(id),
  business_account_id BIGINT NOT NULL REFERENCES business_accounts(id),
  phone TEXT NOT NULL,
  outstanding_amount NUMERIC(14,2) NOT NULL DEFAULT 0,
  status TEXT NOT NULL CHECK (status IN ('sent','failed')),
  whatsapp_message_id TEXT,
  error_message TEXT,
  created_by BIGINT REFERENCES users(id),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS ix_customer_payment_reminders_party
  ON customer_payment_reminders (party_id, created_at DESC);
