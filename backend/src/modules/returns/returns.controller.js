const asyncHandler = require('../../utils/asyncHandler');
const { ok } = require('../../utils/response');
const service = require('./returns.service');
const purchaseService = require('./purchase_returns.service');

exports.list = asyncHandler(async (req, res) => {
  const data = await service.list({
    user: req.user,
    accountIds: req.accountIds,
    search: req.query.search || null,
  });
  return ok(res, data, Array.isArray(data) ? { count: data.length } : undefined);
});

exports.listSalesReturns = asyncHandler(async (req, res) => {
  const { items, meta } = await service.listSalesReturns({
    user: req.user,
    accountIds: req.accountIds,
    query: req.validatedQuery,
  });
  return ok(res, items, meta);
});

exports.listEligibleSalesInvoices = asyncHandler(async (req, res) => {
  const { items, meta } = await service.listEligibleSalesInvoices({
    user: req.user,
    accountIds: req.accountIds,
    businessAccountIds: req.businessAccountIds,
    query: req.validatedQuery,
  });
  return ok(res, items, meta);
});

exports.getSalesReturnById = asyncHandler(async (req, res) => {
  const data = await service.getSalesReturnById({
    user: req.user,
    accountIds: req.accountIds,
    returnId: req.validatedParams.returnId,
  });
  return ok(res, data);
});

exports.getSalesReturnStockAdjustments = asyncHandler(async (req, res) => {
  const data = await service.getSalesReturnStockAdjustments({
    user: req.user,
    accountIds: req.accountIds,
    returnId: req.validatedParams.returnId,
  });
  return ok(res, data);
});

exports.createSalesReturn = asyncHandler(async (req, res) => {
  const { returnRecord, idempotentReplay } = await service.createSalesReturn({
    user: req.user,
    accountIds: req.accountIds,
    ipAddress: req.ip,
    payload: req.validatedBody,
  });
  return res.status(idempotentReplay ? 200 : 201).json({
    success: true,
    data: returnRecord,
    ...(idempotentReplay ? { meta: { idempotentReplay: true } } : {}),
  });
});

exports.approveSalesReturn = asyncHandler(async (req, res) => {
  const data = await service.approveSalesReturn({
    user: req.user,
    accountIds: req.accountIds,
    ipAddress: req.ip,
    returnId: req.validatedParams.returnId,
    payload: req.validatedBody,
  });
  return ok(res, data);
});

exports.rejectSalesReturn = asyncHandler(async (req, res) => {
  const data = await service.rejectSalesReturn({
    user: req.user,
    accountIds: req.accountIds,
    ipAddress: req.ip,
    returnId: req.validatedParams.returnId,
    payload: req.validatedBody,
  });
  return ok(res, data);
});

exports.cancelSalesReturn = asyncHandler(async (req, res) => {
  const data = await service.cancelSalesReturn({
    user: req.user,
    accountIds: req.accountIds,
    ipAddress: req.ip,
    returnId: req.validatedParams.returnId,
    payload: req.validatedBody,
  });
  return ok(res, data);
});

exports.receiveSalesReturnStock = asyncHandler(async (req, res) => {
  const data = await service.receiveSalesReturnStock({
    user: req.user,
    accountIds: req.accountIds,
    ipAddress: req.ip,
    returnId: req.validatedParams.returnId,
    payload: req.validatedBody,
  });
  return ok(res, data);
});

exports.settleSalesReturn = asyncHandler(async (req, res) => {
  const { returnRecord, settlement, idempotentReplay } = await service.settleSalesReturn({
    user: req.user,
    accountIds: req.accountIds,
    ipAddress: req.ip,
    returnId: req.validatedParams.returnId,
    payload: req.validatedBody,
  });
  return res.status(idempotentReplay ? 200 : 201).json({
    success: true,
    data: {
      ...returnRecord,
      settlement,
    },
    ...(idempotentReplay ? { meta: { idempotentReplay: true } } : {}),
  });
});

exports.completeSalesReturn = asyncHandler(async (req, res) => {
  const data = await service.completeSalesReturn({
    user: req.user,
    accountIds: req.accountIds,
    ipAddress: req.ip,
    returnId: req.validatedParams.returnId,
    payload: req.validatedBody,
  });
  return ok(res, data);
});

exports.getBranchStockBalances = asyncHandler(async (req, res) => {
  const data = await purchaseService.getBranchStockBalances({
    accountIds: req.accountIds,
    branchId: req.validatedParams.branchId,
  });
  return ok(res, data);
});

exports.listPurchaseReturns = asyncHandler(async (req, res) => {
  const { items, meta } = await purchaseService.listPurchaseReturns({
    user: req.user,
    accountIds: req.accountIds,
    query: req.validatedQuery,
  });
  return ok(res, items, meta);
});

exports.listEligiblePurchaseInvoices = asyncHandler(async (req, res) => {
  const { items, meta } = await purchaseService.listEligiblePurchaseInvoices({
    user: req.user,
    accountIds: req.accountIds,
    businessAccountIds: req.businessAccountIds,
    query: req.validatedQuery,
  });
  return ok(res, items, meta);
});

exports.getPurchaseReturnById = asyncHandler(async (req, res) => {
  const data = await purchaseService.getPurchaseReturnById({
    user: req.user,
    accountIds: req.accountIds,
    returnId: req.validatedParams.returnId,
  });
  return ok(res, data);
});

exports.getPurchaseReturnStockAdjustments = asyncHandler(async (req, res) => {
  const data = await purchaseService.getPurchaseReturnStockAdjustments({
    user: req.user,
    accountIds: req.accountIds,
    returnId: req.validatedParams.returnId,
  });
  return ok(res, data);
});

exports.createPurchaseReturn = asyncHandler(async (req, res) => {
  const { returnRecord, idempotentReplay } = await purchaseService.createPurchaseReturn({
    user: req.user,
    accountIds: req.accountIds,
    ipAddress: req.ip,
    payload: req.validatedBody,
  });
  return res.status(idempotentReplay ? 200 : 201).json({
    success: true,
    data: returnRecord,
    ...(idempotentReplay ? { meta: { idempotentReplay: true } } : {}),
  });
});

exports.approvePurchaseReturn = asyncHandler(async (req, res) => {
  const data = await purchaseService.approvePurchaseReturn({
    user: req.user,
    accountIds: req.accountIds,
    ipAddress: req.ip,
    returnId: req.validatedParams.returnId,
    payload: req.validatedBody,
  });
  return ok(res, data);
});

exports.rejectPurchaseReturn = asyncHandler(async (req, res) => {
  const data = await purchaseService.rejectPurchaseReturn({
    user: req.user,
    accountIds: req.accountIds,
    ipAddress: req.ip,
    returnId: req.validatedParams.returnId,
    payload: req.validatedBody,
  });
  return ok(res, data);
});

exports.cancelPurchaseReturn = asyncHandler(async (req, res) => {
  const data = await purchaseService.cancelPurchaseReturn({
    user: req.user,
    accountIds: req.accountIds,
    ipAddress: req.ip,
    returnId: req.validatedParams.returnId,
    payload: req.validatedBody,
  });
  return ok(res, data);
});

exports.preparePurchaseReturnDispatch = asyncHandler(async (req, res) => {
  const data = await purchaseService.preparePurchaseReturnDispatch({
    user: req.user,
    accountIds: req.accountIds,
    ipAddress: req.ip,
    returnId: req.validatedParams.returnId,
    payload: req.validatedBody,
  });
  return ok(res, data);
});

exports.dispatchPurchaseReturn = asyncHandler(async (req, res) => {
  const data = await purchaseService.dispatchPurchaseReturn({
    user: req.user,
    accountIds: req.accountIds,
    ipAddress: req.ip,
    returnId: req.validatedParams.returnId,
    payload: req.validatedBody,
  });
  return ok(res, data);
});

exports.settlePurchaseReturn = asyncHandler(async (req, res) => {
  const { returnRecord, settlement, idempotentReplay } = await purchaseService.settlePurchaseReturn({
    user: req.user,
    accountIds: req.accountIds,
    ipAddress: req.ip,
    returnId: req.validatedParams.returnId,
    payload: req.validatedBody,
  });
  return res.status(idempotentReplay ? 200 : 201).json({
    success: true,
    data: {
      ...returnRecord,
      settlement,
    },
    ...(idempotentReplay ? { meta: { idempotentReplay: true } } : {}),
  });
});

exports.completePurchaseReturn = asyncHandler(async (req, res) => {
  const data = await purchaseService.completePurchaseReturn({
    user: req.user,
    accountIds: req.accountIds,
    ipAddress: req.ip,
    returnId: req.validatedParams.returnId,
    payload: req.validatedBody,
  });
  return ok(res, data);
});
