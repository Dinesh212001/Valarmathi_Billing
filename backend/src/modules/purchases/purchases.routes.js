const router = require("express").Router();

const { authenticate } = require("../../middlewares/auth");
const { requireModule } = require("../../middlewares/permission");
const { accountScope } = require("../../middlewares/accountScope");

const controller = require("./purchases.controller");

router.use(
  authenticate,
  requireModule("Purchases"),
  accountScope
);

// --------------------------------------------------
// PURCHASE RETURN ROUTES
// Keep these before /:id routes.
// --------------------------------------------------

router.get("/returns", controller.listReturns);
router.post("/returns", controller.createReturn);
router.put("/returns/:id/status", controller.changeReturnStatus);

// --------------------------------------------------
// PURCHASE ROUTES
// --------------------------------------------------

router.get("/", controller.list);
router.get("/:id", controller.getById);
router.post("/", controller.create);
router.put("/:id", controller.update);
router.delete("/:id", controller.softDelete);
router.post("/:id/payments", controller.recordPayments);

module.exports = router;