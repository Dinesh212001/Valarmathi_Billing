const router = require('express').Router();

const { authenticate } = require('../../middlewares/auth');
const {
  requireModule,
  requirePermission,
} = require('../../middlewares/permission');
const { accountScope } = require('../../middlewares/accountScope');

const controller = require('./raw-materials.controller');

router.use(authenticate, requireModule('Inventory'), accountScope);

router.get('/', controller.list);

router.post(
  '/',
  requirePermission('Inventory', 'can_create'),
  controller.create
);

router.put(
  '/:id',
  requirePermission('Inventory', 'can_edit'),
  controller.update
);

router.delete(
  '/:id',
  requirePermission('Inventory', 'can_delete'),
  controller.remove
);

router.post(
  '/:id/purchases',
  requirePermission('Inventory', 'can_create'),
  controller.addPurchase
);

router.post(
  '/:id/usages',
  requirePermission('Inventory', 'can_edit'),
  controller.addUsage
);

module.exports = router;
