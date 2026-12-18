// const asyncHandler = require('../../utils/asyncHandler');
// const { ok } = require('../../utils/response');
// const service = require('./payments.service');

// exports.list = asyncHandler(async (req, res) => {
//   const data = await service.list({
//     user: req.user,
//     accountIds: req.accountIds, // selected account, or all of the user's accounts (Overall)
//     search: req.query.search || null,
//   });
//   return ok(res, data, Array.isArray(data) ? { count: data.length } : undefined);
// });


const asyncHandler = require("../../utils/asyncHandler");
const { ok } = require("../../utils/response");
const service = require("./payments.service");

// Get accessible business account IDs from request
const getAccountIds = (req) =>
  req.businessAccountIds ||
  req.businessAccountId ||
  req.user?.business_account_id ||
  req.user?.businessAccountId;

// List customers
exports.listCustomers = asyncHandler(async (req, res) => {
  const data = await service.listCustomers();

  return ok(res, data, { count: data.length });
});

// List payments
exports.list = asyncHandler(async (req, res) => {
  const data = await service.list({
    businessAccountIds: getAccountIds(req),
    search: req.query.search || null,
  });

  return ok(res, data, { count: data.length });
});

// Get payment by ID
exports.getById = asyncHandler(async (req, res) => {
  const data = await service.getById({
    businessAccountIds: getAccountIds(req),
    id: req.params.id,
  });

  return ok(res, data);
});

// Create payment
exports.create = asyncHandler(async (req, res) => {
  const data = await service.create({
    businessAccountIds: getAccountIds(req),
    userId: req.user.id,
    data: req.body,
  });

  return ok(res, data);
});

// Update payment
exports.update = asyncHandler(async (req, res) => {
  const data = await service.update({
    businessAccountIds: getAccountIds(req),
    id: req.params.id,
    data: req.body,
  });

  return ok(res, data);
});

// Delete payment
exports.remove = asyncHandler(async (req, res) => {
  const data = await service.remove({
    businessAccountIds: getAccountIds(req),
    id: req.params.id,
    userId: req.user?.id,
  });

  return ok(res, data);
});

// List invoices for Record Payment screen
exports.listInvoices = asyncHandler(async (req, res) => {
  const accountIds = getAccountIds(req);

  console.log("PAYMENTS INVOICES API:", {
    accountIds,
    partyId: req.query.partyId || null,
    search: req.query.search || null,
  });

  const data = await service.listInvoices({
    businessAccountIds: accountIds,
    partyId: req.query.partyId || null,
    search: req.query.search || null,
  });

  console.log(
    "PAYMENTS INVOICES RESULT:",
    data.map((invoice) => ({
      invoiceNo: invoice.invoiceNo,
      invoiceId: invoice.invoiceId,
      balance: invoice.balance,
    }))
  );

  return ok(res, data, { count: data.length });
});

// Dashboard - List all issued invoices
exports.listDashboardInvoices = asyncHandler(async (req, res) => {
  const data = await service.listDashboardInvoices({
    businessAccountIds: getAccountIds(req),
    search: req.query.search || null,
  });

  return ok(res, data, { count: data.length });
});