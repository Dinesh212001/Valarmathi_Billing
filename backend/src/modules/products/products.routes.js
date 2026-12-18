const router = require('express').Router();

const { authenticate } = require('../../middlewares/auth');
const {
  requireModule,
  requirePermission,
} = require('../../middlewares/permission');
const { accountScope } = require('../../middlewares/accountScope');
const controller = require('./products.controller');

// Main module API: login + "Products" permission + business-account scope.
router.use(authenticate, requireModule('Products'), accountScope);

router.get('/categories', controller.categories);
router.get('/', controller.list);

router.post(
  '/',
  requirePermission('Products', 'can_create'),
  controller.create
);

router.put(
  '/:id',
  requirePermission('Products', 'can_edit'),
  controller.update
);

router.delete(
  '/:id',
  requirePermission('Products', 'can_delete'),
  controller.remove
);

module.exports = router;
