const asyncHandler = require('../../utils/asyncHandler');
const { ok } = require('../../utils/response');
const service = require('./settings.service');

exports.overview = asyncHandler(async (req, res) => {
  const data = await service.overview({
    user: req.user,
    accountIds: req.accountIds, // selected account, or all of the user's accounts (Overall)
    search: req.query.search || null,
  });
  return ok(res, data, Array.isArray(data) ? { count: data.length } : undefined);
});

exports.listBusinessAccounts = asyncHandler(async (req, res) => {
  const data = await service.listBusinessAccounts({
    allowedAccountIds: req.allowedAccountIds,
  });
  return ok(res, data, { count: data.length });
});

exports.getBusinessAccount = asyncHandler(async (req, res) => {
  const data = await service.getBusinessAccount({
    id: req.params.id,
    allowedAccountIds: req.allowedAccountIds,
  });
  return ok(res, data);
});

exports.updateBusinessAccount = asyncHandler(async (req, res) => {
  const data = await service.updateBusinessAccount({
    id: req.params.id,
    allowedAccountIds: req.allowedAccountIds,
    displayName: req.body?.displayName,
    gstin: req.body?.gstin,
  });
  return ok(res, data);
});

exports.getInvoiceNumberSettings = asyncHandler(async (req, res) => {
  const data = await service.getInvoiceNumberSettings({
    accountId: req.accountId,
    allowedAccountIds: req.allowedAccountIds,
    requestedAccountId: req.query.businessAccountId,
  });
  return ok(res, data);
});

exports.saveInvoiceNumberSettings = asyncHandler(async (req, res) => {
  const data = await service.saveInvoiceNumberSettings({
    accountId: req.accountId,
    allowedAccountIds: req.allowedAccountIds,
    body: req.body || {},
  });
  return ok(res, data);
});
