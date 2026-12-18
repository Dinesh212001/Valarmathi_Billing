const router = require('express').Router();

const { authenticate } = require('../../middlewares/auth');
const { requireModule, requireOwner } = require('../../middlewares/permission');
const { accountScope } = require('../../middlewares/accountScope');
const controller = require('./settings.controller');

// Main module API: login + "Settings" permission + selected business account (req.accountId).
router.use(authenticate, requireModule('Settings'), accountScope);

router.get('/', controller.overview);
router.get('/business-accounts', controller.listBusinessAccounts);
router.get('/business-accounts/:id', controller.getBusinessAccount);
router.put('/business-accounts/:id', requireOwner, controller.updateBusinessAccount);
router.patch('/business-accounts/:id/gstin', requireOwner, controller.updateBusinessAccount);
router.get('/invoice-number', controller.getInvoiceNumberSettings);
router.post('/invoice-number', requireOwner, controller.saveInvoiceNumberSettings);
router.put('/invoice-number', requireOwner, controller.saveInvoiceNumberSettings);

module.exports = router;
