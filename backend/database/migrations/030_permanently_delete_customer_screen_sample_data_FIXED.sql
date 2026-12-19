-- Safe cleanup of demo parties shown in the Customers/Dealers screen.
-- Linked parties are deactivated (hidden from active lists) so transaction history stays intact.
-- Only parties with NO linked records are permanently deleted.

BEGIN;

-- Keep linked sample customers/dealers, but deactivate them.
UPDATE public.parties p
SET is_active = FALSE,
    updated_at = NOW()
WHERE
  (p.party_type = 'dealer' AND LOWER(TRIM(p.name)) IN (
    'annai wood traders',
    'classic wood traders',
    'ganesh trader',
    'mohan furniture agency',
    'royal furniture supplies',
    'sri murugan timber'
  ))
  OR
  (p.party_type = 'customer' AND LOWER(TRIM(p.name)) IN (
    'arun kumar',
    'dffdf',
    'fdgfg',
    'fdfgfg',
    'furniture',
    'ghg',
    'green home interiors',
    'kpn furniture',
    'priya devi',
    'sri lakshmi traders',
    'vijay raj'
  ))
  AND (
    EXISTS (SELECT 1 FROM public.sales_orders so WHERE so.party_id = p.id)
    OR EXISTS (SELECT 1 FROM public.quotations q WHERE q.party_id = p.id)
    OR EXISTS (SELECT 1 FROM public.invoices i WHERE i.party_id = p.id)
    OR EXISTS (SELECT 1 FROM public.payments pay WHERE pay.party_id = p.id)
    OR EXISTS (SELECT 1 FROM public.sales_returns sr WHERE sr.party_id = p.id)
  );

-- Permanently delete only the selected sample parties that have no linked transactions.
DELETE FROM public.parties p
WHERE (
    (p.party_type = 'dealer' AND LOWER(TRIM(p.name)) IN (
      'annai wood traders',
      'classic wood traders',
      'ganesh trader',
      'mohan furniture agency',
      'royal furniture supplies',
      'sri murugan timber'
    ))
    OR
    (p.party_type = 'customer' AND LOWER(TRIM(p.name)) IN (
      'arun kumar',
      'dffdf',
      'fdgfg',
      'fdfgfg',
      'furniture',
      'ghg',
      'green home interiors',
      'kpn furniture',
      'priya devi',
      'sri lakshmi traders',
      'vijay raj'
    ))
  )
  AND NOT (
    EXISTS (SELECT 1 FROM public.sales_orders so WHERE so.party_id = p.id)
    OR EXISTS (SELECT 1 FROM public.quotations q WHERE q.party_id = p.id)
    OR EXISTS (SELECT 1 FROM public.invoices i WHERE i.party_id = p.id)
    OR EXISTS (SELECT 1 FROM public.payments pay WHERE pay.party_id = p.id)
    OR EXISTS (SELECT 1 FROM public.sales_returns sr WHERE sr.party_id = p.id)
  );

COMMIT;

-- Verification: linked sample parties should remain inactive; no linked transactions are deleted.
SELECT id, party_type, name, is_active
FROM public.parties
WHERE
  (party_type = 'dealer' AND LOWER(TRIM(name)) IN (
    'annai wood traders', 'classic wood traders', 'ganesh trader',
    'mohan furniture agency', 'royal furniture supplies', 'sri murugan timber'
  ))
  OR
  (party_type = 'customer' AND LOWER(TRIM(name)) IN (
    'arun kumar', 'dffdf', 'fdgfg', 'fdfgfg', 'furniture', 'ghg',
    'green home interiors', 'kpn furniture', 'priya devi',
    'sri lakshmi traders', 'vijay raj'
  ))
ORDER BY party_type, name;
