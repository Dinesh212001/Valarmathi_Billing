-- Invoice "Mark Delivered": products go out of the stock of the invoice's business account.
ALTER TABLE invoices
  ADD COLUMN IF NOT EXISTS delivered_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS delivered_by BIGINT REFERENCES users(id);

-- Stock reversal must be NET (sale_out + earlier reversals) because delivery can be undone.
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
    SELECT m.business_account_id, m.product_id, 'reversal', -SUM(m.quantity),
           'invoice', inv.id, 'Invoice ' || inv.invoice_no || ' deleted', p_user
    FROM stock_movements m
    WHERE m.ref_type = 'invoice' AND m.ref_id = inv.id
      AND m.movement_type IN ('sale_out','reversal')
    GROUP BY m.business_account_id, m.product_id
    HAVING SUM(m.quantity) <> 0;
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

CREATE OR REPLACE FUNCTION cancel_invoice(
    p_invoice_id BIGINT,
    p_user BIGINT,
    p_reason TEXT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    inv invoices%ROWTYPE;
BEGIN

    SELECT *
      INTO inv
      FROM invoices
     WHERE id = p_invoice_id
     FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Invoice % not found', p_invoice_id;
    END IF;

    IF inv.status = 'cancelled' THEN
        RAISE EXCEPTION
            'Invoice % is already cancelled',
            inv.invoice_no;
    END IF;

    -- Reverse stock issued by this invoice.
    INSERT INTO stock_movements (
        business_account_id,
        product_id,
        movement_type,
        quantity,
        ref_type,
        ref_id,
        notes,
        created_by
    )
    SELECT
        m.business_account_id,
        m.product_id,
        'reversal',
        -SUM(m.quantity),
        'invoice',
        inv.id,
        'Invoice ' || inv.invoice_no || ' cancelled',
        p_user
    FROM stock_movements m
    WHERE m.ref_type = 'invoice'
      AND m.ref_id = inv.id
      AND m.movement_type IN ('sale_out','reversal')
    GROUP BY m.business_account_id, m.product_id
    HAVING SUM(m.quantity) <> 0;

    UPDATE invoices
       SET status = 'cancelled',
           cancelled_at = now(),
           cancelled_by = p_user,
           cancel_reason = p_reason
     WHERE id = inv.id;

    INSERT INTO audit_logs (
        user_id,
        business_account_id,
        action,
        entity_type,
        entity_id,
        old_data
    )
    VALUES (
        p_user,
        inv.business_account_id,
        'cancel',
        'invoice',
        inv.id,
        jsonb_build_object(
            'invoice_no', inv.invoice_no,
            'reason', p_reason
        )
    );

END;
$$;

-- ---------------------------------------------------------------------------
-- Fix: 017 created a 2nd trigger on stock_movements (trg_sync_account_stock_movement)
-- next to schema.sql's trg_apply_stock_movement, so every stock movement was applied
-- TWICE (e.g. delivering 4 pcs reduced 8). Keep exactly one trigger, and if there
-- were two, rebuild account_stock from the stock_movements ledger.
-- ---------------------------------------------------------------------------
DO $$
DECLARE
  n INT;
BEGIN
  SELECT COUNT(*) INTO n
    FROM pg_trigger t
   WHERE t.tgrelid = 'public.stock_movements'::regclass
     AND NOT t.tgisinternal
     AND t.tgfoid = 'public.apply_stock_movement()'::regprocedure;

  IF n > 1 THEN
    DROP TRIGGER IF EXISTS trg_sync_account_stock_movement ON stock_movements;
    UPDATE account_stock s
       SET quantity = GREATEST(COALESCE((
             SELECT SUM(m.quantity) FROM stock_movements m
              WHERE m.business_account_id = s.business_account_id
                AND m.product_id = s.product_id), 0), 0),
           updated_at = now();
  END IF;
END $$;
