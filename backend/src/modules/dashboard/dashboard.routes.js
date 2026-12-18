const router = require('express').Router();
const { authenticate } = require('../../middlewares/auth');
const { requireModule } = require('../../middlewares/permission');
const { accountScope } = require('../../middlewares/accountScope');
const controller = require('./dashboard.controller');

// schema(4).sql has no branches or branch_id columns.
// Dashboard is scoped only to the business accounts assigned to the user.
router.use(authenticate, requireModule('Dashboard'), accountScope);
router.get('/', controller.summary);

module.exports = router;
