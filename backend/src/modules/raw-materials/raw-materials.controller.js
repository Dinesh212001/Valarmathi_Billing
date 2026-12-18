const asyncHandler = require('../../utils/asyncHandler');
const { ok } = require('../../utils/response');
const service = require('./raw-materials.service');

exports.list = asyncHandler(async (req, res) => {
  const data = await service.list(req.query.search || null);
  return ok(res, data, { count: data.length });
});

exports.create = asyncHandler(async (req, res) => {
  const data = await service.create(req.body || {});
  return ok(res, data);
});

exports.update = asyncHandler(async (req, res) => {
  const data = await service.update(req.params.id, req.body || {});
  return ok(res, data);
});

exports.remove = asyncHandler(async (req, res) => {
  const data = await service.remove(req.params.id);
  return ok(res, data);
});

exports.addPurchase = asyncHandler(async (req, res) => {
  const data = await service.addPurchase(req.params.id, req.body || {});
  return ok(res, data);
});

exports.addUsage = asyncHandler(async (req, res) => {
  const data = await service.addUsage(req.params.id, req.body || {});
  return ok(res, data);
});
