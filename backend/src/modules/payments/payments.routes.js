const router = require("express").Router();

const { authenticate } = require("../../middlewares/auth");
const { requireModule } = require("../../middlewares/permission");
const { accountScope } = require("../../middlewares/accountScope");
const controller = require("./payments.controller");

// Login + Payments permission + business account access
router.use(authenticate, requireModule("Payments"), accountScope);
router.get("/customers", controller.listCustomers);
router.get("/invoices", controller.listInvoices);
router.get("/dashboard-invoices", controller.listDashboardInvoices);
router.get("/", controller.list);
router.get("/:id", controller.getById);
router.post("/", controller.create);
router.put("/:id", controller.update);
router.delete("/:id", controller.remove);

module.exports = router;
