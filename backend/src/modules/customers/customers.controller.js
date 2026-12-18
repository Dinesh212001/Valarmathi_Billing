
const asyncHandler = require('../../utils/asyncHandler');
const { ok } = require('../../utils/response');
const service = require('./customers.service');

// GET customers and dealers with report filters.
exports.list = asyncHandler(async (req, res) => {
  const data = await service.list({
    search: req.query.search || null,
    period: req.query.period || 'all',
    year: req.query.year,
    month: req.query.month,
    date: req.query.date,
    status: req.query.status,
    type: req.query.type,
  });

  return ok(res, data, {
    count: data.length,
  });
});

// Create customer / dealer.
exports.create = asyncHandler(async (req, res) => {
  const data = await service.create({
    body: req.body,
    user: req.user,
  });

  return ok(res, data);
});

// Update customer / dealer.
exports.update = asyncHandler(async (req, res) => {
  const data = await service.update({
    id: req.params.id,
    body: req.body,
  });

  return ok(res, data);
});

// Activate / deactivate customer.
exports.setActive = asyncHandler(async (req, res) => {
  const data = await service.setActive({
    id: req.params.id,
    isActive: req.body?.isActive,
  });

  return ok(res, data);
});

// Delete customer / dealer.
exports.remove = asyncHandler(async (req, res) => {
  const data = await service.remove({
    id: req.params.id,
  });

  return ok(res, data);
});
