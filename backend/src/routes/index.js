const router = require('express').Router();

// Health check
router.get('/health', (req, res) =>
  res.json({
    success: true,
    message: 'Valarmathi API is running',
  })
);

// Authentication
router.use('/auth', require('../modules/auth/auth.routes'));

// Dashboard
router.use('/dashboard', require('../modules/dashboard/dashboard.routes'));

// Lookups
router.use('/lookups', require('../modules/lookups/lookups.routes'));

// Products
router.use('/products', require('../modules/products/products.routes'));

// Inventory
router.use('/inventory', require('../modules/inventory/inventory.routes'));

// Raw Materials
router.use('/raw-materials', require('../modules/raw-materials/raw-materials.routes'));

// Customers
router.use('/customers', require('../modules/customers/customers.routes'));

// Sales Orders
router.use('/sales-orders', require('../modules/sales-orders/sales-orders.routes'));

// Quotations
router.use('/quotations', require('../modules/quotations/quotations.routes'));

// Invoices
router.use('/invoices', require('../modules/invoices/invoices.routes'));

// Payments
router.use('/payments', require('../modules/payments/payments.routes'));

// Purchases
router.use('/purchases', require('../modules/purchases/purchases.routes'));

// Returns
router.use('/returns', require('../modules/returns/returns.routes'));

// Reports
router.use('/reports', require('../modules/reports/reports.routes'));

// Settings
router.use('/settings', require('../modules/settings/settings.routes'));

// Users
router.use('/users', require('../modules/users/users.routes'));

module.exports = router;