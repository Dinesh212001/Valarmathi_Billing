# Changes (Sales Order / Quotation / Invoice only)

DB: run `npm run migrate` (adds 009 bank accounts + 010 per-product Advance/Rent/note columns)  - or fresh schema.sql/full_reset.sql.
Old note: `backend/database/migrations/009_bank_accounts_prices_payments.sql` (or fresh schema.sql / full_reset.sql). Restart backend.
Copy your own `.env` into `backend/` (not in this zip).

1. From Address / To Address - Quotation & Invoice (From address editable, saved in browser; To address editable).
2. GST 5/9/18 chips + manual entry, auto GST amount - Quotation & Invoice.
3. Print button at bottom - Quotation & Invoice.
4. Per-item Advance (-), Discount (-), Rent (+), Empty (note) columns - Quotation & Invoice.
5. Products come from the DB `products` table (Products page is teammates' work; not touched).
   Quotation Amount = products.selling_price, Invoice Amount = products.production_cost (product cost). Sales Order shows product cost. HSN = products.hsn_code.
   Backend: GET /api/lookups/products. Sales Order: Category dropdown -> Product ID dropdown -> fills name, HSN, cost.
   Quotation fills Quotation Amount; Invoice fills Invoice Amount (by product code/name).
6. Bank account dropdown + details in PDF/print. Owner: "Manage bank accounts" (add/edit/delete) -> backend /api/lookups/bank-accounts.
Also: Account dropdown in Sales Order / Quotation / Invoice; With/Without Price; Amount Paid -> payments table.
Not touched: Payments, Users, Reports, products.service.js. Left/right PDF images excluded.

Status (Quotation & Invoice): Draft, Confirmed, Partially Paid, Paid, Cancelled. Paid/Partially Paid -> payments row (notes = 'Invoice <no>' or 'Quotation <no>'; invoice payments also linked via payment_allocations.invoice_id, quotation via payments.quotation_id).
DB pool max 5 (avoids 'too many clients').

Latest changes:
- GST chips: 5 / 12 / 18 / 28 + manual (Quotation & Invoice).
- Rent only per product (no extra rent field). Invoice: 'Additional Charges & Advance' card removed.
- Per-product Advance/Discount/Rent/own note now saved exactly (migration 010) and restored on reopen.
- PDF / Print asks 'Save first?' (Save & continue / Don't save, only print / Cancel).
- Delete: only the LATEST quotation / invoice of a series can be deleted (number is reused); older -> set Cancelled. Its payments are deleted with it.

Latest:
- Cancel/Delete only when no payment (Draft / Confirmed). Partially Paid / Paid -> use Returns module (backend blocks both).
- Color column per product (Quotation & Invoice form, PDF, DB migration 011).
- Fixed: editing a saved invoice no longer drops per-product Advance/Rent/note.
Run: cd backend && npm run migrate (010 + 011)
