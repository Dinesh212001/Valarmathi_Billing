const asyncHandler = require('../../utils/asyncHandler');
const { ok } = require('../../utils/response');
const service = require('./sales-orders.service');

// req.accountId  = the selected account (null in Overall mode - view only)
// req.accountIds = accounts to read from: [selected id] or all of the user's accounts (Overall)

exports.list = asyncHandler(async (req, res) => {
  const data = await service.list({
    user: req.user,
    accountIds: req.accountIds,
    search: req.query.search || null,
  });
  return ok(res, data, Array.isArray(data) ? { count: data.length } : undefined);
});

exports.getById = asyncHandler(async (req, res) => {
  const data = await service.getById({
    id: req.params.id,
    user: req.user,
    accountIds: req.accountIds,
  });
  return ok(res, data);
});

exports.create = asyncHandler(async (req, res) => {
  const data = await service.create({
    body: req.body,
    user: req.user,
    accountId: req.accountId,
    accountIds: req.accountIds,
  });
  return ok(res.status(201), data);
});

exports.update = asyncHandler(async (req, res) => {
  const data = await service.update({
    id: req.params.id,
    body: req.body,
    user: req.user,
    accountIds: req.accountIds,
  });
  return ok(res, data);
});

exports.remove = asyncHandler(async (req, res) => {
  const data = await service.remove({
    id: req.params.id,
    accountIds: req.accountIds,
  });
  return ok(res, data);
});
