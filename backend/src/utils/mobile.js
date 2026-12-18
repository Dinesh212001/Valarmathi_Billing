/** Keeps the 10 digits of an Indian mobile number (removes +91, 0, spaces). */
const normalizeMobile = (input = '') => {
  let digits = String(input).replace(/[^0-9]/g, '');
  if (digits.length === 12 && digits.startsWith('91')) digits = digits.slice(2);
  else if (digits.length === 11 && digits.startsWith('0')) digits = digits.slice(1);
  return digits;
};

const looksLikeMobile = (input = '') => /^[+\d\s-]+$/.test(String(input).trim());

module.exports = { normalizeMobile, looksLikeMobile };
