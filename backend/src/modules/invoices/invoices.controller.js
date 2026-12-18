const asyncHandler = require('../../utils/asyncHandler');
const ApiError = require('../../utils/ApiError');
const { ok } = require('../../utils/response');
const service = require('./invoices.service');

// req.accountId  = the selected account (null in Overall mode - view only)
// req.accountIds = accounts to read from: [selected id] or all of the user's accounts (Overall)

exports.list = asyncHandler(async (req, res) => {
  const data = await service.list({
    user: req.user,
    accountIds: req.accountIds,
  });
  return ok(res, data, Array.isArray(data) ? { count: data.length } : undefined);
});

exports.getById = asyncHandler(async (req, res) => {
  const data = await service.getById({
    id: Number(req.params.id),
    user: req.user,
    accountIds: req.accountIds,
  });
  if (!data) throw ApiError.notFound('Invoice not found');
  return ok(res, data);
});

exports.create = asyncHandler(async (req, res) => {
  const data = await service.create({
    data: req.body,
    user: req.user,
    accountId: req.accountId,
  });
  return ok(res.status(201), data);
});

exports.update = asyncHandler(async (req, res) => {
  const data = await service.update({
    id: Number(req.params.id),
    data: req.body,
    user: req.user,
    accountIds: req.accountIds,
  });
  return ok(res, data);
});

exports.deliver = asyncHandler(async (req, res) => {
  const data = await service.deliver({
    id: Number(req.params.id),
    accountIds: req.accountIds,
    user: req.user,
  });
  return ok(res, data);
});

exports.undeliver = asyncHandler(async (req, res) => {
  const data = await service.undeliver({
    id: Number(req.params.id),
    accountIds: req.accountIds,
    user: req.user,
  });
  return ok(res, data);
});

exports.remove = asyncHandler(async (req, res) => {
  const data = await service.remove({
    id: Number(req.params.id),
    accountIds: req.accountIds,
    userId: req.user.id,
  });
  return ok(res, data);
});
