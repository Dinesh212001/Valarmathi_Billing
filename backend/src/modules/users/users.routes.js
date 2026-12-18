const router = require('express').Router();

const { authenticate } = require('../../middlewares/auth');
const { requireOwner } = require('../../middlewares/permission');
const controller = require('./users.controller');

// User Management is for the Owner (Super Admin) only.
router.use(authenticate, requireOwner);

router.get('/meta', controller.meta);          // accounts + modules for the form
router.get('/', controller.list);
router.post('/', controller.create);
router.put('/:id', controller.update);         // password field = Owner sets a new password
router.patch('/:id/status', controller.setStatus); // { isActive: true | false }

module.exports = router;
