
const asyncHandler = require('../../utils/asyncHandler');
const { ok } = require('../../utils/response');
const service = require('./dashboard.service');

exports.summary = asyncHandler(async (req, res) => {
  const data = await service.summary({
    user: req.user,

    // accountScope middleware provides req.accountIds.
    businessAccountIds: req.accountIds || [],
  });

  return ok(res, data);
});
