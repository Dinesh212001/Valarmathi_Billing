const router = require('express').Router();

const { authenticate } = require('../../middlewares/auth');
const { requireModule } = require('../../middlewares/permission');
const { accountScope } = require('../../middlewares/accountScope');
const { resolveCustomer } = require('../../middlewares/resolveCustomer');
const controller = require('./invoices.controller');

// Main module API: login + "Invoices" permission + selected business account (req.accountId).
// Reading needs "view"; create / edit / delete need their own permission.
router.use(authenticate, requireModule('Invoices'), accountScope);

router.get('/', controller.list);
router.get('/:id', controller.getById);
router.post('/', requireModule('Invoices', 'create'), resolveCustomer, controller.create);
router.put('/:id', requireModule('Invoices', 'edit'), resolveCustomer, controller.update);
router.post('/:id/deliver', requireModule('Invoices', 'edit'), controller.deliver);
router.post('/:id/undeliver', requireModule('Invoices', 'edit'), controller.undeliver);
router.delete('/:id', requireModule('Invoices', 'delete'), controller.remove);

module.exports = router;
