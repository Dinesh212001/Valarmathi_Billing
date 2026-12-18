-- Create account-scoped invoice_settings table and update invoices / delete_latest_invoice
-- so invoice numbering uses invoice_settings instead of document_sequences.

CREATE TABLE IF NOT EXISTS public.invoice_settings (
  id                  BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  business_account_id BIGINT NOT NULL UNIQUE REFERENCES business_accounts(id) ON DELETE CASCADE,
  prefix              TEXT NOT NULL DEFAULT 'INV'
                      CHECK (char_length(trim(prefix)) > 0 AND char_length(prefix) <= 20),
  next_number         INTEGER NOT NULL DEFAULT 1
                      CHECK (next_number >= 1),
  number_padding      INTEGER NOT NULL DEFAULT 3
                      CHECK (number_padding >= 0 AND number_padding <= 10),
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS ix_invoice_settings_account
  ON public.invoice_settings (business_account_id);

DROP TRIGGER IF EXISTS trg_invoice_settings_updated_at ON public.invoice_settings;
CREATE TRIGGER trg_invoice_settings_updated_at
  BEFORE UPDATE ON public.invoice_settings
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- Seed one default configuration per existing business account
INSERT INTO public.invoice_settings (business_account_id, prefix, next_number, number_padding)
SELECT id, 'INV', 1, 3
  FROM business_accounts
ON CONFLICT (business_account_id) DO NOTHING;

-- New invoice_settings-based invoices do not use document_sequences
ALTER TABLE public.invoices
  ALTER COLUMN sequence_id DROP NOT NULL;

-- Support deleting the latest invoice whether it came from document_sequences (legacy)
-- or from invoice_settings (sequence_id IS NULL), without ever reusing cancelled numbers.
CREATE OR REPLACE FUNCTION public.delete_latest_invoice(p_invoice_id BIGINT, p_user BIGINT, p_reason TEXT)
RETURNS VOID AS $$
DECLARE
  inv       invoices%ROWTYPE;
  seq       document_sequences%ROWTYPE;
  latest_id BIGINT;
BEGIN
  SELECT * INTO inv FROM invoices WHERE id = p_invoice_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Invoice % not found', p_invoice_id; END IF;

  IF inv.sequence_id IS NOT NULL THEN
    SELECT * INTO seq FROM document_sequences WHERE id = inv.sequence_id FOR UPDATE;
    IF inv.seq_no <> seq.last_number THEN
      RAISE EXCEPTION 'Only the latest invoice (% %) can be deleted. Cancel invoice % instead.',
        seq.prefix, seq.last_number, inv.invoice_no;
    END IF;
  ELSE
    SELECT id INTO latest_id
      FROM invoices
     WHERE business_account_id = inv.business_account_id
     ORDER BY id DESC
     LIMIT 1;
    IF inv.id <> latest_id THEN
      RAISE EXCEPTION 'Only the latest invoice can be deleted. Cancel invoice % instead.', inv.invoice_no;
    END IF;
  END IF;

  IF inv.irn IS NOT NULL OR inv.eway_bill_no IS NOT NULL THEN
    RAISE EXCEPTION 'Invoice % has an e-invoice / e-way bill. Cancel it instead of deleting.', inv.invoice_no;
  END IF;
  IF EXISTS (SELECT 1 FROM payment_allocations WHERE invoice_id = inv.id) THEN
    RAISE EXCEPTION 'Invoice % has payments linked. Remove the payments first or cancel it.', inv.invoice_no;
  END IF;
  IF EXISTS (SELECT 1 FROM sales_returns WHERE invoice_id = inv.id) THEN
    RAISE EXCEPTION 'Invoice % has a sales return. Cancel it instead of deleting.', inv.invoice_no;
  END IF;

  INSERT INTO deleted_documents (doc_type, doc_no, seq_no, business_account_id,
                                 snapshot, reason, deleted_by)
  VALUES ('invoice', inv.invoice_no, inv.seq_no, inv.business_account_id,
          to_jsonb(inv) || jsonb_build_object('items',
            (SELECT COALESCE(jsonb_agg(to_jsonb(i)), '[]'::jsonb)
               FROM invoice_items i WHERE i.invoice_id = inv.id)),
          p_reason, p_user);

  IF inv.status = 'issued' THEN
    INSERT INTO stock_movements (business_account_id, product_id, movement_type, quantity,
                                 ref_type, ref_id, notes, created_by)
    SELECT m.business_account_id, m.product_id, 'reversal', -m.quantity,
           'invoice', inv.id, 'Invoice ' || inv.invoice_no || ' deleted', p_user
    FROM stock_movements m
    WHERE m.ref_type = 'invoice' AND m.ref_id = inv.id AND m.movement_type = 'sale_out';
  END IF;

  DELETE FROM invoices WHERE id = inv.id;

  IF inv.sequence_id IS NOT NULL THEN
    UPDATE document_sequences SET last_number = last_number - 1, updated_at = now()
     WHERE id = seq.id;
  END IF;

  INSERT INTO audit_logs (user_id, business_account_id, action, entity_type, entity_id, old_data)
  VALUES (p_user, inv.business_account_id, 'delete', 'invoice', inv.id,
          jsonb_build_object('invoice_no', inv.invoice_no, 'reason', p_reason));
END;
$$ LANGUAGE plpgsql;
