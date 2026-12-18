
const router = require('express').Router();

const { authenticate } = require('../../middlewares/auth');

const {
  requireModule,
  requireAction,
} = require('../../middlewares/permission');

const controller = require('./customers.controller');
const reminderController = require('./payment-reminders.controller');
const { accountScope } = require('../../middlewares/accountScope');

// Authentication and module permission.
router.use(
  authenticate,
  requireModule('Customers')
);

// Get customers and dealers.
router.get(
  '/',
  controller.list
);

// Send an approved WhatsApp payment-reminder template.
router.post('/:id/payment-reminder', accountScope, reminderController.send);

// Create customer / dealer.
router.post(
  '/',
  requireAction('Customers', 'can_create'),
  controller.create
);

// Update customer / dealer.
router.put(
  '/:id',
  requireAction('Customers', 'can_edit'),
  controller.update
);

// Activate / deactivate customer.
router.patch(
  '/:id/status',
  requireAction('Customers', 'can_edit'),
  controller.setActive
);

// Delete customer / dealer.
router.delete(
  '/:id',
  requireAction('Customers', 'can_delete'),
  controller.remove
);

module.exports = router;
