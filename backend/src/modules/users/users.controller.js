const asyncHandler = require('../../utils/asyncHandler');
const { ok } = require('../../utils/response');
const service = require('./users.service');

const actorOf = (req) => ({ id: req.user.id, ip: req.ip });

exports.list = asyncHandler(async (req, res) => {
  const data = await service.list();
  return ok(res, data, { count: data.length });
});

exports.meta = asyncHandler(async (req, res) => ok(res, await service.meta()));

exports.create = asyncHandler(async (req, res) => {
  const data = await service.create(req.body, actorOf(req));
  return res.status(201).json({ success: true, data });
});

exports.update = asyncHandler(async (req, res) =>
  ok(res, await service.update(Number(req.params.id), req.body, actorOf(req))));

exports.setStatus = asyncHandler(async (req, res) =>
  ok(res, await service.setStatus(Number(req.params.id), req.body.isActive === true, actorOf(req))));
