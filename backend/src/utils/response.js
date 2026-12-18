/** Every API answers with the same shape: { success, data, meta? } */
const ok = (res, data, meta) => {
  const body = { success: true, data };
  if (meta) body.meta = meta;
  return res.json(body);
};

module.exports = { ok };
