const router = require('express').Router();

const { authenticate } = require('../../middlewares/auth');
const { requireModule } = require('../../middlewares/permission');
const { accountScope } = require('../../middlewares/accountScope');
const { resolveCustomer } = require('../../middlewares/resolveCustomer');
const controller = require('./quotations.controller');

// Main module API: login + "Quotations" permission + selected business account (req.accountId).
// Reading needs "view"; create / edit / delete need their own permission.
router.use(authenticate, requireModule('Quotations'), accountScope);

router.get('/', controller.list);
router.get('/:id', controller.getById);
router.post('/', requireModule('Quotations', 'create'), resolveCustomer, controller.create);
router.put('/:id', requireModule('Quotations', 'edit'), resolveCustomer, controller.update);
router.delete('/:id', requireModule('Quotations', 'delete'), controller.remove);

module.exports = router;
