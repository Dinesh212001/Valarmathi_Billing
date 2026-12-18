const router = require('express').Router();

const { authenticate } = require('../../middlewares/auth');
const { requireModule } = require('../../middlewares/permission');
const { accountScope } = require('../../middlewares/accountScope');
const { resolveCustomer } = require('../../middlewares/resolveCustomer');
const controller = require('./sales-orders.controller');

// Main module API: login + "Sales Orders" permission + selected business account (req.accountId).
// Reading needs "view"; create / edit / delete need their own permission.
router.use(authenticate, requireModule('Sales Orders'), accountScope);

router.get('/', controller.list);
router.get('/:id', controller.getById);
router.post('/', requireModule('Sales Orders', 'create'), resolveCustomer, controller.create);
router.put('/:id', requireModule('Sales Orders', 'edit'), resolveCustomer, controller.update);
router.delete('/:id', requireModule('Sales Orders', 'delete'), controller.remove);

module.exports = router;
