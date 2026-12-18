
-- 017: Account-based stock movement, invoice cancellation/deletion,
-- and quotation deletion functions.
-- Compatible with the accounts-only database structure.
-- Safe to run again.

BEGIN;

-- =========================================================
-- 1. UPDATE STOCK MOVEMENT FUNCTION
-- =========================================================

CREATE OR REPLACE FUNCTION apply_stock_movement()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.business_account_id IS NULL THEN
        RAISE EXCEPTION
            'business_account_id is required for stock movement';
    END IF;

    IF NEW.product_id IS NULL THEN
        RAISE EXCEPTION
            'product_id is required for stock movement';
    END IF;

    UPDATE account_stock
       SET quantity = quantity + NEW.quantity,
           updated_at = now()
     WHERE business_account_id = NEW.business_account_id
       AND product_id = NEW.product_id;

    IF NOT FOUND THEN

        IF NEW.quantity < 0 THEN
            RAISE EXCEPTION
                'Insufficient stock: product % has no stock in account %',
                NEW.product_id,
                NEW.business_account_id;
        END IF;

        INSERT INTO account_stock (
            business_account_id,
            product_id,
            quantity
        )
        VALUES (
            NEW.business_account_id,
            NEW.product_id,
            NEW.quantity
        )
        ON CONFLICT (business_account_id, product_id)
        DO UPDATE
           SET quantity = account_stock.quantity + EXCLUDED.quantity,
               updated_at = now();

    END IF;

    RETURN NEW;
END;
$$;


-- =========================================================
-- 2. RECREATE STOCK MOVEMENT TRIGGER
-- =========================================================

DROP TRIGGER IF EXISTS trg_sync_account_stock_movement
    ON stock_movements;

CREATE TRIGGER trg_sync_account_stock_movement
AFTER INSERT ON stock_movements
FOR EACH ROW
EXECUTE FUNCTION apply_stock_movement();


-- =========================================================
-- 3. CANCEL INVOICE FUNCTION
-- =========================================================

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
        -m.quantity,
        'invoice',
        inv.id,
        'Invoice ' || inv.invoice_no || ' cancelled',
        p_user
    FROM stock_movements m
    WHERE m.ref_type = 'invoice'
      AND m.ref_id = inv.id
      AND m.movement_type = 'sale_out';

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


-- =========================================================
-- 4. DELETE LATEST INVOICE FUNCTION
-- =========================================================

CREATE OR REPLACE FUNCTION delete_latest_invoice(
    p_invoice_id BIGINT,
    p_user BIGINT,
    p_reason TEXT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    inv invoices%ROWTYPE;
    seq document_sequences%ROWTYPE;
BEGIN

    SELECT *
      INTO inv
      FROM invoices
     WHERE id = p_invoice_id
     FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Invoice % not found', p_invoice_id;
    END IF;

    SELECT *
      INTO seq
      FROM document_sequences
     WHERE id = inv.sequence_id
     FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Document sequence not found for invoice %',
            inv.invoice_no;
    END IF;

    IF inv.seq_no <> seq.last_number THEN
        RAISE EXCEPTION
            'Only the latest invoice (% %) can be deleted. Cancel invoice % instead.',
            seq.prefix,
            seq.last_number,
            inv.invoice_no;
    END IF;

    IF inv.irn IS NOT NULL OR inv.eway_bill_no IS NOT NULL THEN
        RAISE EXCEPTION
            'Invoice % has an e-invoice / e-way bill. Cancel it instead of deleting.',
            inv.invoice_no;
    END IF;

    IF EXISTS (
        SELECT 1
          FROM payment_allocations
         WHERE invoice_id = inv.id
    ) THEN
        RAISE EXCEPTION
            'Invoice % has payments linked. Remove the payments first or cancel it.',
            inv.invoice_no;
    END IF;

    IF EXISTS (
        SELECT 1
          FROM sales_returns
         WHERE invoice_id = inv.id
    ) THEN
        RAISE EXCEPTION
            'Invoice % has a sales return. Cancel it instead of deleting.',
            inv.invoice_no;
    END IF;

    -- Preserve a snapshot before deleting the invoice.
    INSERT INTO deleted_documents (
        doc_type,
        doc_no,
        seq_no,
        business_account_id,
        snapshot,
        reason,
        deleted_by
    )
    VALUES (
        'invoice',
        inv.invoice_no,
        inv.seq_no,
        inv.business_account_id,
        to_jsonb(inv) || jsonb_build_object(
            'items',
            (
                SELECT COALESCE(
                    jsonb_agg(to_jsonb(i)),
                    '[]'::jsonb
                )
                FROM invoice_items i
                WHERE i.invoice_id = inv.id
            )
        ),
        p_reason,
        p_user
    );

    -- Reverse stock only for issued invoices.
    IF inv.status = 'issued' THEN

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
            -m.quantity,
            'invoice',
            inv.id,
            'Invoice ' || inv.invoice_no || ' deleted',
            p_user
        FROM stock_movements m
        WHERE m.ref_type = 'invoice'
          AND m.ref_id = inv.id
          AND m.movement_type = 'sale_out';

    END IF;

    DELETE FROM invoices
     WHERE id = inv.id;

    UPDATE document_sequences
       SET last_number = last_number - 1,
           updated_at = now()
     WHERE id = seq.id;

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
        'delete',
        'invoice',
        inv.id,
        jsonb_build_object(
            'invoice_no', inv.invoice_no,
            'reason', p_reason
        )
    );

END;
$$;


-- =========================================================
-- 5. DELETE LATEST QUOTATION FUNCTION
-- =========================================================

CREATE OR REPLACE FUNCTION delete_latest_quotation(
    p_quotation_id BIGINT,
    p_user BIGINT,
    p_reason TEXT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    q quotations%ROWTYPE;
    seq document_sequences%ROWTYPE;
BEGIN

    SELECT *
      INTO q
      FROM quotations
     WHERE id = p_quotation_id
     FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Quotation % not found',
            p_quotation_id;
    END IF;

    SELECT *
      INTO seq
      FROM document_sequences
     WHERE id = q.sequence_id
     FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Document sequence not found for quotation %',
            q.quotation_no;
    END IF;

    IF q.seq_no <> seq.last_number THEN
        RAISE EXCEPTION
            'Only the latest quotation (% %) can be deleted. Cancel quotation % instead.',
            seq.prefix,
            seq.last_number,
            q.quotation_no;
    END IF;

    IF EXISTS (
        SELECT 1
          FROM invoices
         WHERE quotation_id = q.id
    ) THEN
        RAISE EXCEPTION
            'Quotation % is already converted to an invoice.',
            q.quotation_no;
    END IF;

    -- Preserve quotation details before deletion.
    INSERT INTO deleted_documents (
        doc_type,
        doc_no,
        seq_no,
        business_account_id,
        snapshot,
        reason,
        deleted_by
    )
    VALUES (
        'quotation',
        q.quotation_no,
        q.seq_no,
        q.business_account_id,
        to_jsonb(q) || jsonb_build_object(
            'items',
            (
                SELECT COALESCE(
                    jsonb_agg(to_jsonb(i)),
                    '[]'::jsonb
                )
                FROM quotation_items i
                WHERE i.quotation_id = q.id
            )
        ),
        p_reason,
        p_user
    );

    DELETE FROM quotations
     WHERE id = q.id;

    UPDATE document_sequences
       SET last_number = last_number - 1,
           updated_at = now()
     WHERE id = seq.id;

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
        q.business_account_id,
        'delete',
        'quotation',
        q.id,
        jsonb_build_object(
            'quotation_no', q.quotation_no,
            'reason', p_reason
        )
    );

END;
$$;

COMMIT;
