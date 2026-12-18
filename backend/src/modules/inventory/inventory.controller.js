const asyncHandler = require('../../utils/asyncHandler');
const { ok } = require('../../utils/response');
const service = require('./inventory.service');

exports.list = asyncHandler(async (req, res) => {
  const data = await service.list({
    user: req.user,
    businessAccountIds: req.businessAccountIds,
    search: req.query.search || null,
  });
  return ok(res, data, { count: data.length });
});

exports.createMovement = asyncHandler(async (req, res) => {
  const data = await service.createMovement({
    body: req.body || {},
    businessAccountIds: req.businessAccountIds,
    userId: req.user.id,
  });
  return ok(res, data);
});

exports.listMovements = asyncHandler(async (req, res) => {
  const data = await service.listMovements({
    businessAccountIds: req.businessAccountIds,
    search: req.query.search || null,
  });
  return ok(res, data, { count: data.length });
});

exports.transferStock = asyncHandler(async (req, res) => {
  const authorizedAccountIds =
    req.user &&
    Array.isArray(req.user.businessAccountIds) &&
    req.user.businessAccountIds.length > 0
      ? req.user.businessAccountIds
      : req.businessAccountIds;

  const data = await service.transferStock({
    body: req.body || {},
    businessAccountIds: authorizedAccountIds,
    userId: req.user.id,
  });
  return ok(res, data);
});
