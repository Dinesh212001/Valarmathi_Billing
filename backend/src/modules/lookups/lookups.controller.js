const asyncHandler = require('../../utils/asyncHandler');
const service = require('./lookups.service');

function ownerOnly(req, res) {
  const isOwner = req.user?.isOwner === true || req.user?.role === 'owner' ||
    req.user?.role_code === 'owner';

  if (!isOwner) {
    res.status(403).json({
      success: false,
      message: 'Only the owner can manage bank accounts.',
    });
    return false;
  }
  return true;
}

exports.listBankAccounts = asyncHandler(async (_req, res) => {
  const rows = await service.listBankAccounts();
  return res.json({ success: true, data: rows });
});

exports.createBankAccount = asyncHandler(async (req, res) => {
  if (!ownerOnly(req, res)) return;
  const row = await service.createBankAccount(req.body || {});
  return res.status(201).json({ success: true, data: row });
});

exports.updateBankAccount = asyncHandler(async (req, res) => {
  if (!ownerOnly(req, res)) return;
  const row = await service.updateBankAccount(req.params.id, req.body || {});
  if (!row) {
    return res.status(404).json({ success: false, message: 'Bank account not found.' });
  }
  return res.json({ success: true, data: row });
});

exports.deleteBankAccount = asyncHandler(async (req, res) => {
  if (!ownerOnly(req, res)) return;
  const deleted = await service.deleteBankAccount(req.params.id);
  if (!deleted) {
    return res.status(404).json({ success: false, message: 'Bank account not found.' });
  }
  return res.json({ success: true, data: { deleted: true } });
});
