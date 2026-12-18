const asyncHandler = require('../../utils/asyncHandler');
const { ok } = require('../../utils/response');
const service = require('./payment-reminders.service');

exports.send = asyncHandler(async (req, res) => {
  const data = await service.sendWhatsAppReminder({
    partyId: req.params.id,
    businessAccountId: req.accountId,
    accountIds: req.accountIds,
    userId: req.user?.id,
  });
  return ok(res, data);
});
