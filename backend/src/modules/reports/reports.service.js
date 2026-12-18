// The Reports module opens with the list of available reports.
// Each report's own data API can be added later, one by one.
const REPORTS = [
  { key: 'sales', name: 'Sales Report' },
  { key: 'purchase', name: 'Purchase Report' },
  { key: 'gst', name: 'GST Report' },
  { key: 'stock', name: 'Stock Report' },
  { key: 'outstanding', name: 'Outstanding Payments' },
  { key: 'customers', name: 'Customer / Dealer Tracking' },
  { key: 'audit', name: 'Audit Trail' },
];

exports.list = async () => REPORTS;
