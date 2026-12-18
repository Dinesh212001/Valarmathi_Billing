-- Demo / self-test for the numbering + delete rules.
-- Run on a FRESH database right after valarmathi_schema.sql (it uses id 1 for the demo rows).
-- Everything is rolled back at the end, nothing is saved.
\set ON_ERROR_STOP off
BEGIN;

INSERT INTO users (full_name, username, mobile, password_hash, role_code)
VALUES ('Test Owner','owner','9000000001','x','owner');
INSERT INTO parties (party_type, party_kind, name, gstin) VALUES ('customer','company','SRI KUMARAN STORE','33BORPS5795C1ZD');
INSERT INTO products (code, name, hsn_code, gst_rate, selling_price) VALUES ('P1','Chair','94036000',18,2000);
INSERT INTO stock_movements (branch_id, product_id, movement_type, quantity) VALUES (1,1,'opening',100);

-- helper that creates one invoice exactly like the backend should (ONE transaction)
CREATE OR REPLACE FUNCTION demo_make_invoice(p_acc BIGINT, p_branch BIGINT) RETURNS TEXT AS $$
DECLARE n RECORD; v_id BIGINT;
BEGIN
  SELECT * INTO n FROM next_document_number(p_acc, NULL, 'invoice', '2026-27');
  INSERT INTO invoices (business_account_id, branch_id, sequence_id, seq_no, invoice_no, fiscal_year,
                        party_id, taxable_value, cgst_amount, sgst_amount, grand_total)
  VALUES (p_acc, p_branch, n.out_sequence_id, n.out_seq_no, n.out_doc_no, '2026-27',
          1, 2000, 180, 180, 2360) RETURNING id INTO v_id;
  INSERT INTO invoice_items (invoice_id, line_no, product_id, description, hsn_code, quantity, rate, gst_rate, taxable_value, line_total)
  VALUES (v_id, 1, 1, 'Chair', '94036000', 1, 2000, 18, 2000, 2360);
  INSERT INTO stock_movements (branch_id, product_id, movement_type, quantity, ref_type, ref_id)
  VALUES (p_branch, 1, 'sale_out', -1, 'invoice', v_id);
  RETURN n.out_doc_no;
END $$ LANGUAGE plpgsql;

\echo '--- 1. three invoices for account VAL / branch 1'
SELECT demo_make_invoice(1,1) AS invoice_no;
SELECT demo_make_invoice(1,1) AS invoice_no;
SELECT demo_make_invoice(1,1) AS invoice_no;

\echo '--- 2. other account (SRI) has its own series'
SELECT demo_make_invoice(2,1) AS invoice_no;

\echo '--- 3. delete the LATEST (F/3) and make a new one -> must be F/3 again'
SELECT delete_latest_invoice((SELECT id FROM invoices WHERE invoice_no='F/3' AND business_account_id=1), 1, 'wrong party');
SELECT demo_make_invoice(1,1) AS invoice_no;

\echo '--- 4. try to delete an OLD invoice (F/1) -> must fail'
SAVEPOINT sp;
SELECT delete_latest_invoice((SELECT id FROM invoices WHERE invoice_no='F/1' AND business_account_id=1), 1, 'test');
ROLLBACK TO sp;

\echo '--- 5. cancel F/1 instead -> allowed, number stays, stock returns'
SELECT cancel_invoice((SELECT id FROM invoices WHERE invoice_no='F/1' AND business_account_id=1), 1, 'customer cancelled');
SELECT invoice_no, status FROM invoices WHERE business_account_id=1 ORDER BY seq_no;

\echo '--- 6. stock: 100 - sold + returned'
SELECT quantity FROM branch_stock WHERE branch_id=1 AND product_id=1;

\echo '--- 7. deleted copy kept for auditor'
SELECT doc_type, doc_no, reason FROM deleted_documents;

\echo '--- 8. duplicate number is blocked by the database'
SAVEPOINT sp;
INSERT INTO invoices (business_account_id, branch_id, sequence_id, seq_no, invoice_no, fiscal_year, party_id)
SELECT business_account_id, branch_id, sequence_id, seq_no, invoice_no, fiscal_year, party_id FROM invoices WHERE invoice_no='F/2' AND business_account_id=1;
ROLLBACK TO sp;

\echo '--- 9. stock cannot go negative'
SAVEPOINT sp;
INSERT INTO stock_movements (branch_id, product_id, movement_type, quantity) VALUES (1,1,'sale_out',-9999);
ROLLBACK TO sp;

ROLLBACK;
