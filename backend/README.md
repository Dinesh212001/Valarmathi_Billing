# Valarmathi Industries - Backend (Node.js + Express + PostgreSQL)

Module based structure. Every main module of the Flutter app has its own folder with
`routes -> controller -> service`:

```
valarmathi_backend/
  database/
    schema.sql            <- all tables, numbering + delete functions (run once)
    numbering_test.sql    <- optional self-test of invoice numbering
    seed.js               <- creates the 3 demo users
  src/
    server.js             <- starts the server
    app.js                <- express, cors, helmet, json, routes, error handler
    config/               <- env.js (.env values), db.js (PostgreSQL pool)
    middlewares/
      auth.js             <- reads the JWT token, loads the user
      permission.js       <- module permission (Owner gave "view"?)
      branchScope.js      <- which branch(es) this request may read
      errorHandler.js
    utils/                <- ApiError, asyncHandler, response, mobile helper
    routes/index.js       <- mounts every module under /api
    modules/
      auth/               <- POST /login, GET /me
      dashboard/          <- GET /api/dashboard
      products/ inventory/ customers/ sales-orders/ quotations/ invoices/
      payments/ purchases/ returns/ reports/ settings/ users/
        <name>.routes.js      URL + middlewares
        <name>.controller.js  reads the request, sends the response
        <name>.service.js     SQL / business logic
```

## Run

```bash
# 1. database (once)
createdb valarmathi
psql -d valarmathi -f database/schema.sql

# 2. settings
cp .env.example .env        # edit DATABASE_URL and JWT_SECRET

# 3. start
npm install
npm run seed                # demo users (owner / subadmin / billing)
npm run dev                 # http://localhost:5001/api/health
```

Demo logins (username or mobile): `owner / owner123` (9000000001),
`subadmin / sub123` (9000000002), `billing / bill123` (9000000003).
Login works with **username or mobile number**, not email.

## APIs (main module only)

| Method | URL | Module permission |
|---|---|---|
| POST | `/api/auth/login` `{ identifier, password }` | public |
| GET  | `/api/auth/me` | login |
| GET  | `/api/dashboard` | Dashboard |
| GET  | `/api/products` `?search=` | Products |
| GET  | `/api/inventory` `?search=` | Inventory |
| GET  | `/api/customers` `?search=` | Customers |
| GET  | `/api/sales-orders` | Sales Orders |
| GET  | `/api/quotations` | Quotations |
| GET  | `/api/invoices` | Invoices |
| GET  | `/api/payments` | Payments |
| GET  | `/api/purchases` | Purchases |
| GET  | `/api/returns` | Returns |
| GET  | `/api/reports` | Reports |
| GET  | `/api/settings` | Settings |
| GET  | `/api/users` | User Management |

* Send `Authorization: Bearer <token>` on every call except login.
* Send header `x-branch-id: <id>` to see one branch only. Without it the user sees all
  of their branches. A branch the user does not own gives `403`.
* The Owner always has every module. Others need a row in `user_module_permissions`.
* Answers look like `{ "success": true, "data": ..., "meta": { "count": 3 } }`.

## Adding a new API to a module (later)

1. add the function in `<module>.service.js` (SQL),
2. add the handler in `<module>.controller.js`,
3. add one line in `<module>.routes.js`, e.g. `router.get('/:id', controller.getOne)`.

## Document numbers (invoice / quotation ...)

Never create numbers in Node. Inside the same DB transaction that saves the document call
`SELECT * FROM next_document_number(account_id, NULL, 'invoice', '2026-27')`.
To delete use `delete_latest_invoice(...)` (only the newest number, it becomes free again)
or `cancel_invoice(...)` for older ones. See the comments at the top of `database/schema.sql`.
