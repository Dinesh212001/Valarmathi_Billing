const asyncHandler = require('../../utils/asyncHandler');
const { ok } = require('../../utils/response');
const service = require('./reports.service');

exports.list = asyncHandler(async (req, res) => {
  const data = await service.list({
    user: req.user,
    accountIds: req.accountIds, // selected account, or all of the user's accounts (Overall)
    search: req.query.search || null,
  });
  return ok(res, data, Array.isArray(data) ? { count: data.length } : undefined);
});
