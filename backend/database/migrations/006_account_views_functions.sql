-- 006 : views + functions for the accounts-only design (safe to run many times).
-- Same code as the end of schema.sql; it is repeated here so OLD databases get it too.

CREATE OR REPLACE FUNCTION apply_stock_movement() RETURNS trigger AS $$
BEGIN
  UPDATE account_stock
     SET quantity = quantity + NEW.quantity, updated_at = now()
   WHERE business_account_id = NEW.business_account_id AND product_id = NEW.product_id;

  IF NOT FOUND THEN
    IF NEW.quantity < 0 THEN
      RAISE EXCEPTION 'Insufficient stock: product % has no stock in account %',
        NEW.product_id, NEW.business_account_id;
    END IF;
    INSERT INTO account_stock (business_account_id, product_id, quantity)
    VALUES (NEW.business_account_id, NEW.product_id, NEW.quantity)
    ON CONFLICT (business_account_id, product_id)
    DO UPDATE SET quantity = account_stock.quantity + EXCLUDED.quantity,
                  updated_at = now();
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION next_document_number(
  p_account BIGINT, p_type TEXT, p_fy TEXT)
RETURNS TABLE (out_sequence_id BIGINT, out_seq_no INT, out_doc_no TEXT) AS $$
DECLARE
  v_seq document_sequences%ROWTYPE;
BEGIN
  INSERT INTO document_sequences
         (business_account_id, doc_type, fiscal_year, prefix, pad_length)
  VALUES (p_account, p_type, p_fy,
          CASE p_type WHEN 'invoice'         THEN 'F/'
                      WHEN 'quotation'       THEN left(p_fy,4) || '/'
                      WHEN 'sales_order'     THEN 'SO-'
                      WHEN 'receipt'         THEN 'RC-'
                      WHEN 'purchase'        THEN 'PU-'
                      WHEN 'sales_return'    THEN 'SR-'
                      WHEN 'purchase_return' THEN 'PR-' END,
          CASE p_type WHEN 'invoice' THEN 0 WHEN 'quotation' THEN 4 ELSE 3 END)
  ON CONFLICT (account_key, doc_type, fiscal_year) DO NOTHING;

  UPDATE document_sequences
     SET last_number = last_number + 1, updated_at = now()
   WHERE account_key = COALESCE(p_account,0)
     AND doc_type = p_type AND fiscal_year = p_fy
  RETURNING * INTO v_seq;

  RETURN QUERY SELECT v_seq.id, v_seq.last_number,
         v_seq.prefix || CASE WHEN v_seq.pad_length > 0
                              THEN lpad(v_seq.last_number::text, v_seq.pad_length, '0')
                              ELSE v_seq.last_number::text END;
END;
$$ LANGUAGE plpgsql;

-- balance of every issued invoice
CREATE OR REPLACE VIEW v_invoice_balance AS
SELECT i.id AS invoice_id, i.business_account_id, i.party_id,
       i.invoice_no, i.invoice_date, i.grand_total, i.advance_adjusted,
       COALESCE(SUM(pa.amount) FILTER (WHERE p.status = 'success'), 0) AS paid_amount,
       i.grand_total - i.advance_adjusted
         - COALESCE(SUM(pa.amount) FILTER (WHERE p.status = 'success'), 0) AS balance_due
FROM invoices i
LEFT JOIN payment_allocations pa ON pa.invoice_id = i.id
LEFT JOIN payments p ON p.id = pa.payment_id
WHERE i.status = 'issued'
GROUP BY i.id;

-- how much each customer / dealer still has to pay
CREATE OR REPLACE VIEW v_party_outstanding AS
SELECT pt.id AS party_id, pt.name, pt.party_type,
       pt.opening_balance + COALESCE(SUM(b.balance_due), 0) AS outstanding
FROM parties pt
LEFT JOIN v_invoice_balance b ON b.party_id = pt.id
GROUP BY pt.id;

-- products at or below the minimum level (low-stock notification)
CREATE OR REPLACE VIEW v_low_stock AS
SELECT acs.business_account_id, ba.display_name AS account_name,
       p.id AS product_id, p.code, p.name,
       acs.quantity,
       COALESCE(acs.min_stock_level, p.min_stock_level) AS min_level
FROM account_stock acs
JOIN products p           ON p.id = acs.product_id AND p.is_active
JOIN business_accounts ba ON ba.id = acs.business_account_id
WHERE acs.quantity <= COALESCE(acs.min_stock_level, p.min_stock_level);


-- Cancel any invoice: number is kept, stock is returned, status = cancelled.
CREATE OR REPLACE FUNCTION cancel_invoice(p_invoice_id BIGINT, p_user BIGINT, p_reason TEXT)
RETURNS VOID AS $$
DECLARE
  inv invoices%ROWTYPE;
BEGIN
  SELECT * INTO inv FROM invoices WHERE id = p_invoice_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Invoice % not found', p_invoice_id; END IF;
  IF inv.status = 'cancelled' THEN RAISE EXCEPTION 'Invoice % is already cancelled', inv.invoice_no; END IF;

  -- put the stock back
  INSERT INTO stock_movements (business_account_id, product_id, movement_type, quantity,
                               ref_type, ref_id, notes, created_by)
  SELECT m.business_account_id, m.product_id, 'reversal', -m.quantity,
         'invoice', inv.id, 'Invoice ' || inv.invoice_no || ' cancelled', p_user
  FROM stock_movements m
  WHERE m.ref_type = 'invoice' AND m.ref_id = inv.id AND m.movement_type = 'sale_out';

  UPDATE invoices SET status = 'cancelled', cancelled_at = now(),
         cancelled_by = p_user, cancel_reason = p_reason WHERE id = inv.id;

  INSERT INTO audit_logs (user_id, business_account_id, action, entity_type, entity_id, old_data)
  VALUES (p_user, inv.business_account_id, 'cancel', 'invoice', inv.id, jsonb_build_object('invoice_no', inv.invoice_no, 'reason', p_reason));
END;
$$ LANGUAGE plpgsql;

-- Delete ONLY the latest invoice of its series; its number is given back.
CREATE OR REPLACE FUNCTION delete_latest_invoice(p_invoice_id BIGINT, p_user BIGINT, p_reason TEXT)
RETURNS VOID AS $$
DECLARE
  inv invoices%ROWTYPE;
  seq document_sequences%ROWTYPE;
BEGIN
  SELECT * INTO inv FROM invoices WHERE id = p_invoice_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Invoice % not found', p_invoice_id; END IF;

  SELECT * INTO seq FROM document_sequences WHERE id = inv.sequence_id FOR UPDATE;

  IF inv.seq_no <> seq.last_number THEN
    RAISE EXCEPTION 'Only the latest invoice (% %) can be deleted. Cancel invoice % instead.',
      seq.prefix, seq.last_number, inv.invoice_no;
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

  -- keep a full copy for the auditor
  INSERT INTO deleted_documents (doc_type, doc_no, seq_no, business_account_id,
                                 snapshot, reason, deleted_by)
  VALUES ('invoice', inv.invoice_no, inv.seq_no, inv.business_account_id,
          to_jsonb(inv) || jsonb_build_object('items',
            (SELECT COALESCE(jsonb_agg(to_jsonb(i)), '[]'::jsonb)
               FROM invoice_items i WHERE i.invoice_id = inv.id)),
          p_reason, p_user);

  -- give the stock back (only if the invoice was not already cancelled)
  IF inv.status = 'issued' THEN
    INSERT INTO stock_movements (business_account_id, product_id, movement_type, quantity,
                                 ref_type, ref_id, notes, created_by)
    SELECT m.business_account_id, m.product_id, 'reversal', -m.quantity,
           'invoice', inv.id, 'Invoice ' || inv.invoice_no || ' deleted', p_user
    FROM stock_movements m
    WHERE m.ref_type = 'invoice' AND m.ref_id = inv.id AND m.movement_type = 'sale_out';
  END IF;

  DELETE FROM invoices WHERE id = inv.id;
  UPDATE document_sequences SET last_number = last_number - 1, updated_at = now()
   WHERE id = seq.id;                                  -- number is free again

  INSERT INTO audit_logs (user_id, business_account_id, action, entity_type, entity_id, old_data)
  VALUES (p_user, inv.business_account_id, 'delete', 'invoice', inv.id,
          jsonb_build_object('invoice_no', inv.invoice_no, 'reason', p_reason));
END;
$$ LANGUAGE plpgsql;

-- Same rule for quotations (no stock / GST filing involved).
CREATE OR REPLACE FUNCTION delete_latest_quotation(p_quotation_id BIGINT, p_user BIGINT, p_reason TEXT)
RETURNS VOID AS $$
DECLARE
  q   quotations%ROWTYPE;
  seq document_sequences%ROWTYPE;
BEGIN
  SELECT * INTO q FROM quotations WHERE id = p_quotation_id FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Quotation % not found', p_quotation_id; END IF;

  SELECT * INTO seq FROM document_sequences WHERE id = q.sequence_id FOR UPDATE;

  IF q.seq_no <> seq.last_number THEN
    RAISE EXCEPTION 'Only the latest quotation (% %) can be deleted. Cancel quotation % instead.',
      seq.prefix, seq.last_number, q.quotation_no;
  END IF;
  IF EXISTS (SELECT 1 FROM invoices WHERE quotation_id = q.id) THEN
    RAISE EXCEPTION 'Quotation % is already converted to an invoice.', q.quotation_no;
  END IF;

  INSERT INTO deleted_documents (doc_type, doc_no, seq_no, business_account_id,
                                 snapshot, reason, deleted_by)
  VALUES ('quotation', q.quotation_no, q.seq_no, q.business_account_id,
          to_jsonb(q) || jsonb_build_object('items',
            (SELECT COALESCE(jsonb_agg(to_jsonb(i)), '[]'::jsonb)
               FROM quotation_items i WHERE i.quotation_id = q.id)),
          p_reason, p_user);

  DELETE FROM quotations WHERE id = q.id;
  UPDATE document_sequences SET last_number = last_number - 1, updated_at = now()
   WHERE id = seq.id;

  INSERT INTO audit_logs (user_id, business_account_id, action, entity_type, entity_id, old_data)
  VALUES (p_user, q.business_account_id, 'delete', 'quotation', q.id,
          jsonb_build_object('quotation_no', q.quotation_no, 'reason', p_reason));
END;
$$ LANGUAGE plpgsql;
