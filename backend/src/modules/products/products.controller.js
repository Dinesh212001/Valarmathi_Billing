const asyncHandler = require('../../utils/asyncHandler');
const { ok } = require('../../utils/response');
const service = require('./products.service');

exports.list = asyncHandler(async (req, res) => {
  const data = await service.list({
    user: req.user,
    businessAccountIds: req.businessAccountIds,
    hasAccountFilter: Boolean(req.hasExplicitAccountFilter),
    search: req.query.search || null,
  });
  return ok(res, data, { count: data.length });
});

exports.categories = asyncHandler(async (req, res) => {
  const data = await service.categories();
  return ok(res, data, { count: data.length });
});

exports.create = asyncHandler(async (req, res) => {
  const data = await service.create(req.body || {}, {
    authorizedAccountIds: req.user?.businessAccountIds || req.businessAccountIds || [],
    scopedAccountIds: req.businessAccountIds || [],
    hasAccountFilter: Boolean(req.hasExplicitAccountFilter),
    userId: req.user?.id,
  });
  return ok(res, data);
});

exports.update = asyncHandler(async (req, res) => {
  const data = await service.update(req.params.id, req.body || {}, {
    authorizedAccountIds: req.user?.businessAccountIds || req.businessAccountIds || [],
    accountId: req.accountId || null,
    userId: req.user?.id,
  });
  return ok(res, data);
});

exports.remove = asyncHandler(async (req, res) => {
  const data = await service.remove(req.params.id);
  return ok(res, data);
});