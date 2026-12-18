
-- 009: Bank accounts, separate quotation / invoice product prices,
-- and payments linked to quotations + bank accounts.
-- Safe to run again.

BEGIN;

-- =========================================================
-- 1. BANK ACCOUNTS
-- =========================================================

CREATE TABLE IF NOT EXISTS public.bank_accounts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    bank_name VARCHAR(100) NOT NULL,
    account_holder_name VARCHAR(150) NOT NULL,
    account_number VARCHAR(34) NOT NULL UNIQUE
        CHECK (account_number ~ '^[0-9]{9,18}$'),
    ifsc_code VARCHAR(11) NOT NULL
        CHECK (ifsc_code ~ '^[A-Z]{4}0[A-Z0-9]{6}$'),
    branch_name VARCHAR(100) NOT NULL,
    account_type VARCHAR(30) NOT NULL
        CHECK (
            account_type IN (
                'Savings Account',
                'Current Account',
                'Overdraft Account'
            )
        ),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS ix_bank_accounts_created_at
    ON public.bank_accounts (created_at DESC);

DROP TRIGGER IF EXISTS trg_bank_accounts_updated_at
    ON public.bank_accounts;

CREATE TRIGGER trg_bank_accounts_updated_at
BEFORE UPDATE ON public.bank_accounts
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();


-- =========================================================
-- 2. DEFAULT SAMPLE BANK ACCOUNTS
-- Replace sample details with actual bank details.
-- =========================================================

INSERT INTO public.bank_accounts (
    bank_name,
    account_holder_name,
    account_number,
    ifsc_code,
    branch_name,
    account_type
)
VALUES
(
    'State Bank of India',
    'Valarmathi Industries',
    '100000000001',
    'SBIN0000001',
    'Salem Main',
    'Current Account'
),
(
    'Indian Bank',
    'Sri Valarmathi Industries',
    '200000000002',
    'IDIB000S001',
    'Salem',
    'Current Account'
),
(
    'Canara Bank',
    'Sri Valarmathi Furnitures and Appliances',
    '300000000003',
    'CNRB0000003',
    'Salem',
    'Current Account'
)
ON CONFLICT (account_number) DO NOTHING;


-- =========================================================
-- 3. QUOTATION AND INVOICE BANK ACCOUNT REFERENCES
-- =========================================================

ALTER TABLE public.quotations
    ADD COLUMN IF NOT EXISTS bank_account_id UUID
    REFERENCES public.bank_accounts(id);

ALTER TABLE public.invoices
    ADD COLUMN IF NOT EXISTS bank_account_id UUID
    REFERENCES public.bank_accounts(id);


-- =========================================================
-- 4. PAYMENT BANK ACCOUNT AND QUOTATION REFERENCES
-- =========================================================

ALTER TABLE public.payments
    ADD COLUMN IF NOT EXISTS quotation_id BIGINT
    REFERENCES public.quotations(id);

ALTER TABLE public.payments
    ADD COLUMN IF NOT EXISTS bank_account_id UUID
    REFERENCES public.bank_accounts(id);

CREATE INDEX IF NOT EXISTS ix_payments_quotation
    ON public.payments (quotation_id);


-- =========================================================
-- 5. RECREATE INVOICE PAYMENT STATUS VIEW
--
-- Required because advance_adjusted changed from NUMERIC
-- to NUMERIC(14,2). CREATE OR REPLACE VIEW cannot change
-- an existing view column's data type.
-- =========================================================

DROP VIEW IF EXISTS public.v_invoice_payment_status;

CREATE VIEW public.v_invoice_payment_status AS
SELECT
    i.id AS invoice_id,
    i.grand_total,
    i.advance_adjusted::NUMERIC(14,2) AS advance_adjusted,

    COALESCE(
        SUM(pa.amount) FILTER (
            WHERE p.status = 'success'
        ),
        0
    ) AS paid_amount,

    CASE
        WHEN COALESCE(
            SUM(pa.amount) FILTER (
                WHERE p.status = 'success'
            ),
            0
        ) <= 0
        THEN 'unpaid'

        WHEN COALESCE(
            SUM(pa.amount) FILTER (
                WHERE p.status = 'success'
            ),
            0
        ) + i.advance_adjusted >= i.grand_total
        THEN 'paid'

        ELSE 'partial'
    END AS payment_status

FROM public.invoices i

LEFT JOIN public.payment_allocations pa
    ON pa.invoice_id = i.id

LEFT JOIN public.payments p
    ON p.id = pa.payment_id

GROUP BY i.id;

COMMIT;
