const router = require('express').Router();

const { authenticate } = require('../../middlewares/auth');
const { requireModule, requirePermission } = require('../../middlewares/permission');
const { accountScope } = require('../../middlewares/accountScope');
const {
  validateCreateSalesReturn,
  validateApproveSalesReturn,
  validateRejectSalesReturn,
  validateCancelSalesReturn,
  validateReceiveSalesReturnStock,
  validateSettleSalesReturn,
  validateCompleteSalesReturn,
  validateListSalesReturns,
  validateGetSalesReturnById,
  validateListEligibleInvoices,
} = require('./returns.validation');
const {
  validateCreatePurchaseReturn,
  validateApprovePurchaseReturn,
  validateRejectPurchaseReturn,
  validateCancelPurchaseReturn,
  validatePreparePurchaseReturnDispatch,
  validateDispatchPurchaseReturn,
  validateSettlePurchaseReturn,
  validateCompletePurchaseReturn,
  validateListPurchaseReturns,
  validateGetPurchaseReturnById,
  validateListEligiblePurchases,
  validateGetBranchStock,
} = require('./purchase_returns.validation');
const controller = require('./returns.controller');

// Main module API: login + "Returns" permission + allowed branch(es) + selected account(s).
router.use(authenticate, requireModule('Returns'), accountScope);

router.get('/', controller.list);
router.get('/sales', validateListSalesReturns, controller.listSalesReturns);
router.get('/sales/eligible-invoices', validateListEligibleInvoices, controller.listEligibleSalesInvoices);
router.get('/sales/:returnId/stock-adjustments', validateGetSalesReturnById, controller.getSalesReturnStockAdjustments);
router.get('/sales/:returnId', validateGetSalesReturnById, controller.getSalesReturnById);
router.post(
  '/sales',
  requirePermission('Returns', 'can_create'),
  validateCreateSalesReturn,
  controller.createSalesReturn
);
router.post(
  '/sales/:returnId/approve',
  requirePermission('Returns', 'can_edit'),
  validateApproveSalesReturn,
  controller.approveSalesReturn
);
router.post(
  '/sales/:returnId/reject',
  requirePermission('Returns', 'can_edit'),
  validateRejectSalesReturn,
  controller.rejectSalesReturn
);
router.post(
  '/sales/:returnId/cancel',
  requirePermission('Returns', 'can_edit'),
  validateCancelSalesReturn,
  controller.cancelSalesReturn
);
router.post(
  '/sales/:returnId/receive',
  requirePermission('Returns', 'can_edit'),
  validateReceiveSalesReturnStock,
  controller.receiveSalesReturnStock
);
router.post(
  '/sales/:returnId/settle',
  requirePermission('Returns', 'can_edit'),
  validateSettleSalesReturn,
  controller.settleSalesReturn
);
router.post(
  '/sales/:returnId/complete',
  requirePermission('Returns', 'can_edit'),
  validateCompleteSalesReturn,
  controller.completeSalesReturn
);

router.get('/branch-stock/:branchId', validateGetBranchStock, controller.getBranchStockBalances);

router.get('/purchase', validateListPurchaseReturns, controller.listPurchaseReturns);
router.get('/purchase/eligible-invoices', validateListEligiblePurchases, controller.listEligiblePurchaseInvoices);
router.get('/purchase/:returnId/stock-adjustments', validateGetPurchaseReturnById, controller.getPurchaseReturnStockAdjustments);
router.get('/purchase/:returnId', validateGetPurchaseReturnById, controller.getPurchaseReturnById);
router.post(
  '/purchase',
  requirePermission('Returns', 'can_create'),
  validateCreatePurchaseReturn,
  controller.createPurchaseReturn
);
router.post(
  '/purchase/:returnId/approve',
  requirePermission('Returns', 'can_edit'),
  validateApprovePurchaseReturn,
  controller.approvePurchaseReturn
);
router.post(
  '/purchase/:returnId/reject',
  requirePermission('Returns', 'can_edit'),
  validateRejectPurchaseReturn,
  controller.rejectPurchaseReturn
);
router.post(
  '/purchase/:returnId/cancel',
  requirePermission('Returns', 'can_edit'),
  validateCancelPurchaseReturn,
  controller.cancelPurchaseReturn
);
router.post(
  '/purchase/:returnId/prepare-dispatch',
  requirePermission('Returns', 'can_edit'),
  validatePreparePurchaseReturnDispatch,
  controller.preparePurchaseReturnDispatch
);
router.post(
  '/purchase/:returnId/dispatch',
  requirePermission('Returns', 'can_edit'),
  validateDispatchPurchaseReturn,
  controller.dispatchPurchaseReturn
);
router.post(
  '/purchase/:returnId/settle',
  requirePermission('Returns', 'can_edit'),
  validateSettlePurchaseReturn,
  controller.settlePurchaseReturn
);
router.post(
  '/purchase/:returnId/complete',
  requirePermission('Returns', 'can_edit'),
  validateCompletePurchaseReturn,
  controller.completePurchaseReturn
);

module.exports = router;
