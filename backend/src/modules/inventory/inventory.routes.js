const router = require('express').Router();

const { authenticate } = require('../../middlewares/auth');
const {
  requireModule,
  requirePermission,
} = require('../../middlewares/permission');
const { accountScope } = require('../../middlewares/accountScope');
const controller = require('./inventory.controller');

// Main module API: login + "Inventory" permission + business-account scope.
router.use(authenticate, requireModule('Inventory'), accountScope);

router.get('/', controller.list);
router.get('/movements', controller.listMovements);

router.post(
  '/movements',
  requirePermission('Inventory', 'can_edit'),
  controller.createMovement
);

router.post(
  '/transfers',
  requirePermission('Inventory', 'can_edit'),
  controller.transferStock
);

module.exports = router;
