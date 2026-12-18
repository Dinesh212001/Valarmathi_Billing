const router = require('express').Router();

const { authenticate } = require('../../middlewares/auth');
const { requireModule } = require('../../middlewares/permission');
const { accountScope } = require('../../middlewares/accountScope');
const controller = require('./reports.controller');

// Main module API: login + "Reports" permission + selected business account (req.accountId).
router.use(authenticate, requireModule('Reports'), accountScope);

router.get('/', controller.list);

module.exports = router;
