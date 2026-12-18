const router = require('express').Router();
const { authenticate } = require('../../middlewares/auth');
const controller = require('./lookups.controller');
const asyncHandler = require('../../utils/asyncHandler');
const { ok } = require('../../utils/response');
const db = require('../../config/db');

// Bank accounts are shared lookup data used by quotation and invoice forms.
// Any authenticated user can read them; only the owner can manage them.
router.use(authenticate);

router.get('/bank-accounts', controller.listBankAccounts);
router.post('/bank-accounts', controller.createBankAccount);
router.put('/bank-accounts/:id', controller.updateBankAccount);
router.delete('/bank-accounts/:id', controller.deleteBankAccount);

// GET /api/lookups/business-accounts: GST / address of the accounts this user may use
// (printed in the PDF header of Quotation / Invoice). Edited in Settings > Business Accounts.
const ACCOUNT_COLUMNS = `a.id, a.code, a.display_name AS name, COALESCE(a.legal_name,'') AS "legalName",
       COALESCE(a.gstin,'') AS gstin, COALESCE(a.pan,'') AS pan, a.state_code AS "stateCode",
       COALESCE(a.address_line,'') AS "addressLine", COALESCE(a.city,'') AS city,
       COALESCE(a.pincode,'') AS pincode, COALESCE(a.phone,'') AS phone,
       COALESCE(a.email,'') AS email, a.is_active AS "isActive"`;

router.get('/business-accounts', asyncHandler(async (req, res) => {
  const { rows } = req.user.isOwner
    ? await db.query(`SELECT ${ACCOUNT_COLUMNS} FROM business_accounts a ORDER BY a.id`)
    : await db.query(
        `SELECT ${ACCOUNT_COLUMNS} FROM business_accounts a
           JOIN user_business_accounts ua ON ua.business_account_id = a.id
          WHERE ua.user_id = $1 ORDER BY a.id`, [req.user.id]);
  return ok(res, rows, { count: rows.length });
}));

module.exports = router;
