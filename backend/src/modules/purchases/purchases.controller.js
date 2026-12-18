const asyncHandler = require("../../utils/asyncHandler");
const { ok } = require("../../utils/response");
const service = require("./purchases.service");
const returnService = require("./purchaseReturns.service");

exports.list = asyncHandler(async (req, res) => {
  const result = await service.list({
    businessAccountIds: req.businessAccountIds,
  });

  return ok(res, result);
});


exports.getById = asyncHandler(async (req, res) => {
  const result = await service.getById(
    req.params.id,
    {
      businessAccountIds: req.businessAccountIds,
    },
  );

  return ok(res, result);
});

exports.create = asyncHandler(async (req, res) => {
  const result = await service.create(req.body, {
    businessAccountIds: req.businessAccountIds,
    userId: req.user?.id,
  });

  return ok(res, result);
});

exports.update = asyncHandler(async (req, res) => {
  const result = await service.update(
    req.params.id,
    req.body,
    {
      businessAccountIds: req.businessAccountIds,
      userId: req.user?.id,
    },
  );

  return ok(res, result);
});

exports.softDelete = asyncHandler(async (req, res) => {
  const result = await service.softDelete(
    req.params.id,
    {
      businessAccountIds: req.businessAccountIds,
      userId: req.user?.id,
    },
  );

  return ok(res, result);
});

exports.recordPayments = asyncHandler(async (req, res) => {
  const result = await service.recordPayments(
    req.params.id,
    req.body,
    {
      businessAccountIds: req.businessAccountIds,
      userId: req.user?.id,
    },
  );

  return ok(res, result);
});

// --------------------------------------------------
// PURCHASE RETURN CONTROLLERS
// --------------------------------------------------

exports.listReturns = asyncHandler(async (req, res) => {
  const result = await returnService.listReturns({
    businessAccountIds: req.businessAccountIds,
    status: req.query.status,
    purchaseId: req.query.purchaseId,
  });

  return ok(res, result);
});

exports.createReturn = asyncHandler(async (req, res) => {
  const result = await returnService.createReturn(
    req.body,
    req.user?.id,
    req.businessAccountIds,
  );

  return ok(res, result);
});

exports.changeReturnStatus = asyncHandler(async (req, res) => {
  const result = await returnService.changeReturnStatus(
    req.params.id,
    req.body.status,
    req.user?.id,
    req.businessAccountIds,
  );

  return ok(res, result);
});