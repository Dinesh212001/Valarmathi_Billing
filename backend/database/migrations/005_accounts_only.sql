
-- 005: SAFE BRANCH-TO-ACCOUNT MIGRATION
-- Preserves existing billing transactions, account stock,
-- stock movement history, document numbers and user access.

BEGIN;

-- Stop if required account assignments are missing.
DO $$
BEGIN
    IF to_regclass('public.branches') IS NULL THEN
        RAISE NOTICE 'Branches table does not exist. Migration already completed.';
        RETURN;
    END IF;

    IF EXISTS (
        SELECT 1
        FROM user_branches ub
        JOIN branches b ON b.id = ub.branch_id
        LEFT JOIN business_account_branches bab
          ON bab.branch_id = b.id
        LEFT JOIN user_business_accounts uba
          ON uba.user_id = ub.user_id
         AND uba.business_account_id = bab.business_account_id
        WHERE uba.user_id IS NULL
    ) THEN
        RAISE EXCEPTION
          'Migration stopped: some user branch assignments have no matching account assignment.';
    END IF;

    IF EXISTS (
        SELECT 1 FROM branch_stock
    ) THEN
        RAISE EXCEPTION
          'Migration stopped: branch_stock contains records. Manual stock mapping is required.';
    END IF;

    IF EXISTS (
        SELECT 1 FROM stock_movements
        WHERE business_account_id IS NULL
    ) THEN
        RAISE EXCEPTION
          'Migration stopped: stock movements contain unmapped account IDs.';
    END IF;
END $$;

-- Remove old views before changing their source columns.
DROP VIEW IF EXISTS v_party_outstanding CASCADE;
DROP VIEW IF EXISTS v_invoice_balance CASCADE;
DROP VIEW IF EXISTS v_low_stock CASCADE;

-- Remove obsolete numbering function signature, if present.
DROP FUNCTION IF EXISTS
    next_document_number(bigint, bigint, text, text);

-- Preserve document_sequences rows and numbering.
ALTER TABLE document_sequences
    DROP CONSTRAINT IF EXISTS
    document_sequences_account_key_branch_key_doc_type_fiscal_y_key;

ALTER TABLE document_sequences
    DROP COLUMN IF EXISTS branch_key CASCADE;

ALTER TABLE document_sequences
    DROP COLUMN IF EXISTS branch_id CASCADE;

ALTER TABLE document_sequences
    DROP CONSTRAINT IF EXISTS document_sequences_doc_type_check;

ALTER TABLE document_sequences
    ADD CONSTRAINT document_sequences_doc_type_check
    CHECK (
        doc_type IN (
            'invoice',
            'quotation',
            'sales_order',
            'receipt',
            'purchase',
            'sales_return',
            'purchase_return'
        )
    );

-- Keep the existing account-level unique index:
-- uq_document_sequences_account_type_year
-- Do not reset last_number or delete sequence rows.

-- Remove branch references from transaction tables.
ALTER TABLE sales_orders
    DROP COLUMN IF EXISTS branch_id CASCADE;

ALTER TABLE quotations
    DROP COLUMN IF EXISTS branch_id CASCADE;

ALTER TABLE invoices
    DROP COLUMN IF EXISTS branch_id CASCADE;

ALTER TABLE payments
    DROP COLUMN IF EXISTS branch_id CASCADE;

ALTER TABLE purchases
    DROP COLUMN IF EXISTS branch_id CASCADE;

ALTER TABLE sales_returns
    DROP COLUMN IF EXISTS branch_id CASCADE;

ALTER TABLE purchase_returns
    DROP COLUMN IF EXISTS branch_id CASCADE;

ALTER TABLE deleted_documents
    DROP COLUMN IF EXISTS branch_id CASCADE;

-- Audit and notifications now belong to business accounts.
ALTER TABLE audit_logs
    ADD COLUMN IF NOT EXISTS business_account_id
    BIGINT REFERENCES business_accounts(id);

ALTER TABLE audit_logs
    DROP COLUMN IF EXISTS branch_id CASCADE;

ALTER TABLE notifications
    ADD COLUMN IF NOT EXISTS business_account_id
    BIGINT REFERENCES business_accounts(id);

ALTER TABLE notifications
    DROP COLUMN IF EXISTS branch_id CASCADE;

-- stock_movements already has business_account_id.
-- account_stock already contains the current account stock.
-- Do not recreate either table or alter their existing records.

-- Remove obsolete branch-based assignment and stock tables.
DROP TABLE IF EXISTS user_branches CASCADE;
DROP TABLE IF EXISTS business_account_branches CASCADE;
DROP TABLE IF EXISTS branch_stock CASCADE;

-- Remove empty transfer tables from the old branch design.
DROP TABLE IF EXISTS stock_transfer_items CASCADE;
DROP TABLE IF EXISTS stock_transfers CASCADE;

-- Remove branches only after all dependent columns and tables
-- have been handled.
DROP TABLE IF EXISTS branches CASCADE;

-- Account-level invoice lookup index.
CREATE INDEX IF NOT EXISTS ix_invoices_account
    ON invoices (business_account_id, invoice_date);

COMMIT;
