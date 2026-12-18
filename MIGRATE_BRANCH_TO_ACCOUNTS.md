# Team guide: moving from "branches" to "business accounts"

The software no longer has branches. Everything is separated by **business account**
(Valarmathi Industries / Sri Valarmathi Industries / Sri Valarmathi Furnitures and Appliances).
"Overall" in the header = all accounts the user may use (view only).

## 1. What changed (old -> new)

| Old (branch)                          | New (account)                                   |
|---------------------------------------|-------------------------------------------------|
| `branches`, `user_branches`           | removed (`user_business_accounts` already exists) |
| `branch_stock`                        | `account_stock` (`business_account_id`, `product_id`) |
| `stock_transfers`, `stock_transfer_items` | removed                                     |
| `password_reset_tokens`               | removed (owner reset = email code) |
| `x.branch_id` on invoices, quotations, sales_orders, payments, purchases, returns, stock_movements, deleted_documents | removed. Use `business_account_id` |
| `audit_logs.branch_id`, `notifications.branch_id` | `business_account_id`             |
| `next_document_number(account, branch, type, fy)` | `next_document_number(account, type, fy)` |
| `v_low_stock.branch_id / branch_name` | `business_account_id / account_name`            |
| header `x-branch-id`                  | removed. Only `x-account-id` (id or `all`)      |
| `req.branchIds` / `branchScope`       | removed. Use `req.accountIds` (array) / `req.accountId` (create) |
| login response `branches`             | removed (`accounts` stays)                      |

## 2. Your code

Backend service rules:
- read:   `WHERE x.business_account_id = ANY($1)`  with `[accountIds]`
- create: save `business_account_id = req.accountId` (it is `null` in Overall, which is view only)
- numbering: `SELECT * FROM next_document_number($account, 'invoice', $fiscalYear)` inside the saving transaction
- stock: insert into `stock_movements (business_account_id, product_id, ...)`; `account_stock` updates by trigger
- routes: `router.use(authenticate, requireModule('X'), accountScope)` (no `branchScope`)
- delete the file `src/middlewares/branchScope.js`

Flutter:
- do not send `x-branch-id`; `ApiClient.accountScope` is the only scope header
- show `accountName` instead of `branchName` in lists

## 3. Your database

Take a backup first:  `pg_dump -U postgres valarmathi > backup.sql`

A) Development DB with only demo data (normal case)
   `cd backend && npm run migrate`
   Migration 005 converts it. It STOPS with an error if invoices / stock already exist.

B) Easiest for everyone: drop and recreate
   `DROP DATABASE valarmathi;`  then  `npm run setup`   (fresh schema + demo users)

C) A database that already has real invoices / stock by branch
   Branch data can not be mapped to accounts automatically. Decide which account each
   branch belongs to, then convert by hand (ask before running migration 005 there).

## 4. Git tip
Merge the new branch into your work first, then fix compile errors by searching the code for
`branch` (`grep -ri branch backend/src frontend/lib`). Remaining hits in the Flutter mock screens
(Returns, Reports, Settings) are mock data only.
