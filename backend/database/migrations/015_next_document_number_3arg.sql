-- Add the 3-argument account-scoped next_document_number(p_account, p_type, p_fy)
-- expected by all backend services, while preserving existing document_sequences rows.
CREATE OR REPLACE FUNCTION public.next_document_number(
  p_account BIGINT, p_type TEXT, p_fy TEXT)
RETURNS TABLE (out_sequence_id BIGINT, out_seq_no INT, out_doc_no TEXT) AS $$
DECLARE
  v_seq document_sequences%ROWTYPE;
  v_id  BIGINT;
BEGIN
  SELECT id INTO v_id
    FROM document_sequences
   WHERE account_key = COALESCE(p_account, 0)
     AND doc_type = p_type
     AND fiscal_year = p_fy
   ORDER BY last_number DESC, id ASC
   LIMIT 1
   FOR UPDATE;

  IF v_id IS NULL THEN
    INSERT INTO document_sequences
           (business_account_id, doc_type, fiscal_year, prefix, pad_length)
    VALUES (p_account, p_type, p_fy,
            CASE p_type WHEN 'invoice'          THEN 'F/'
                        WHEN 'quotation'        THEN left(p_fy,4) || '/'
                        WHEN 'sales_order'      THEN 'SO-'
                        WHEN 'receipt'          THEN 'RC-'
                        WHEN 'purchase'         THEN 'PUR-' || left(p_fy,4) || '-'
                        WHEN 'sales_return'     THEN 'SR-'
                        WHEN 'purchase_return'  THEN 'PR-'  || left(p_fy,4) || '-'
                        WHEN 'purchase_payment' THEN 'PP-' END,
            CASE p_type WHEN 'invoice' THEN 0 WHEN 'quotation' THEN 4 ELSE 3 END)
    ON CONFLICT DO NOTHING;

    SELECT id INTO v_id
      FROM document_sequences
     WHERE account_key = COALESCE(p_account, 0)
       AND doc_type = p_type
       AND fiscal_year = p_fy
     ORDER BY last_number DESC, id ASC
     LIMIT 1
     FOR UPDATE;
  END IF;

  UPDATE document_sequences
     SET last_number = last_number + 1, updated_at = now()
   WHERE id = v_id
  RETURNING * INTO v_seq;

  RETURN QUERY SELECT v_seq.id, v_seq.last_number,
         v_seq.prefix || CASE WHEN v_seq.pad_length > 0
                              THEN lpad(v_seq.last_number::text, v_seq.pad_length, '0')
                              ELSE v_seq.last_number::text END;
END;
$$ LANGUAGE plpgsql;
