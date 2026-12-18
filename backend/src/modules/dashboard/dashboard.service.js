const db = require('../../config/db');

const toNumber = (value) => Number(value || 0);

/**
 * Read-only dashboard snapshot.
 * This implementation follows schema(4).sql:
 * - there is no branches table or branch_id column;
 * - stock is held per business account in account_stock;
 * - customers and dealers are shared in parties;
 * - invoice balances come from v_invoice_balance.
 */
exports.summary = async ({ businessAccountIds }) => {
  const accountIds = (Array.isArray(businessAccountIds) ? businessAccountIds : [])
    .map((id) => Number(id))
    .filter((id) => Number.isInteger(id) && id > 0);

  if (accountIds.length === 0) {
    const error = new Error('No business account is assigned to this user.');
    error.statusCode = 403;
    throw error;
  }

  const accountParam = [accountIds];

  const [
    summaryResult,
    pendingResult,
    lowStockResult,
    ordersResult,
    trendResult,
    processingResult,
    salesOrderBillingPersonsResult,
    invoiceBillingPersonsResult,
    quotationBillingPersonsResult,
  ] = await Promise.all([
    db.query(
      `SELECT
        COALESCE((SELECT SUM(i.grand_total)
          FROM invoices i
          WHERE i.status = 'issued'
            AND i.business_account_id = ANY($1::bigint[])), 0) AS total_sales,

        COALESCE((SELECT SUM(i.grand_total)
          FROM invoices i
          WHERE i.status = 'issued'
            AND i.invoice_date >= date_trunc('month', CURRENT_DATE)
            AND i.business_account_id = ANY($1::bigint[])), 0) AS month_sales,

        (SELECT COUNT(*) FROM sales_orders so
          WHERE so.status IN ('open', 'quoted')
            AND so.business_account_id = ANY($1::bigint[])) AS active_orders,

        COALESCE((SELECT SUM(v.balance_due)
          FROM v_invoice_balance v
          WHERE v.balance_due > 0
            AND v.business_account_id = ANY($1::bigint[])), 0)
          + COALESCE((SELECT SUM(p.opening_balance)
            FROM parties p
            WHERE p.opening_balance > 0), 0) AS outstanding,

        (SELECT COUNT(*) FROM products p WHERE p.is_active = TRUE) AS total_products,
        (SELECT COUNT(*) FROM products p WHERE p.is_active = FALSE) AS inactive_products,

        (SELECT COUNT(*) FROM parties p
          WHERE p.party_type = 'customer' AND p.is_active = TRUE) AS active_customers,
        (SELECT COUNT(*) FROM parties p
          WHERE p.party_type = 'customer' AND p.is_active = FALSE) AS inactive_customers,
        (SELECT COUNT(*) FROM parties p
          WHERE p.party_type = 'dealer' AND p.is_active = TRUE) AS active_dealers,
        (SELECT COUNT(*) FROM parties p
          WHERE p.party_type = 'dealer' AND p.is_active = FALSE) AS inactive_dealers,

        (SELECT COUNT(*) FROM quotations q
          WHERE q.business_account_id = ANY($1::bigint[])
            AND q.status <> 'cancelled') AS total_quotations,
        (SELECT COUNT(*) FROM invoices i
          WHERE i.business_account_id = ANY($1::bigint[])
            AND i.status = 'issued') AS total_invoices,

        COALESCE((SELECT SUM(p.amount) FROM payments p
          WHERE p.status = 'success'
            AND p.business_account_id = ANY($1::bigint[])), 0) AS total_collected,

        COALESCE((SELECT SUM(p.grand_total) FROM purchases p
          WHERE p.status = 'received'
            AND p.business_account_id = ANY($1::bigint[])), 0) AS total_purchases,

        (SELECT COUNT(*) FROM sales_returns r
          WHERE r.status = 'completed'
            AND r.business_account_id = ANY($1::bigint[])) AS sales_returns,
        (SELECT COUNT(*) FROM purchase_returns r
          WHERE r.status = 'completed'
            AND r.business_account_id = ANY($1::bigint[])) AS purchase_returns,
        (SELECT COUNT(*) FROM suppliers s WHERE s.is_active = TRUE) AS active_suppliers,

        (SELECT COUNT(*) FROM sales_orders so
          WHERE so.status = 'open'
            AND so.business_account_id = ANY($1::bigint[])) AS open_orders,
        (SELECT COUNT(*) FROM sales_orders so
          WHERE so.status = 'quoted'
            AND so.business_account_id = ANY($1::bigint[])) AS quoted_orders,
        (SELECT COUNT(*) FROM sales_orders so
          WHERE so.status = 'invoiced'
            AND so.business_account_id = ANY($1::bigint[])) AS invoiced_orders,
        (SELECT COUNT(*) FROM sales_orders so
          WHERE so.status = 'cancelled'
            AND so.business_account_id = ANY($1::bigint[])) AS cancelled_orders`,
      accountParam
    ),

    // Includes customer and dealer parties, active and inactive.
    // Opening balance is shared party-level data; invoice balances are scoped
    // to the business accounts the logged-in user can access.
    db.query(
      `SELECT
          p.id AS party_id,
          p.name AS customer_name,
          p.party_type,
          p.is_active,
          p.phone,
          (p.opening_balance + COALESCE(b.invoice_balance, 0)) AS pending_amount,
          COALESCE(b.invoice_count, 0) AS invoice_count,
          COALESCE(b.invoice_numbers,
            CASE WHEN p.opening_balance > 0 THEN 'Opening balance' ELSE '' END
          ) AS invoice_number
        FROM parties p
        LEFT JOIN LATERAL (
          SELECT
            SUM(v.balance_due) FILTER (WHERE v.balance_due > 0) AS invoice_balance,
            COUNT(*) FILTER (WHERE v.balance_due > 0) AS invoice_count,
            string_agg(v.invoice_no, ', ' ORDER BY v.invoice_date DESC)
              FILTER (WHERE v.balance_due > 0) AS invoice_numbers
          FROM v_invoice_balance v
          WHERE v.party_id = p.id
            AND v.business_account_id = ANY($1::bigint[])
        ) b ON TRUE
        WHERE p.opening_balance + COALESCE(b.invoice_balance, 0) > 0
        ORDER BY pending_amount DESC, p.name`,
      accountParam
    ),

    // account_stock is the authoritative per-business-account stock table.
    db.query(
      `SELECT
          p.id AS product_id,
          p.code AS product_code,
          p.name AS product_name,
          acs.quantity AS stock_quantity,
          COALESCE(acs.min_stock_level, p.min_stock_level) AS minimum_stock,
          ba.display_name AS branch_name,
          ba.display_name AS account_name,
          acs.business_account_id
        FROM account_stock acs
        JOIN products p ON p.id = acs.product_id AND p.is_active = TRUE
        JOIN business_accounts ba ON ba.id = acs.business_account_id
        WHERE acs.business_account_id = ANY($1::bigint[])
          AND acs.quantity <= COALESCE(acs.min_stock_level, p.min_stock_level)
        ORDER BY
          (COALESCE(acs.min_stock_level, p.min_stock_level) - acs.quantity) DESC,
          p.name`,
      accountParam
    ),

    db.query(
      `SELECT
          so.id,
          so.order_no AS order_number,
          so.order_date,
          pt.name AS customer_name,
          pt.party_type,
          so.status,
          COALESCE(
            string_agg(DISTINCT COALESCE(pr.name, soi.description), ', '),
            '-'
          ) AS product_name,
          COALESCE(
            SUM(soi.quantity * soi.rate * (1 + soi.gst_rate / 100.0)),
            0
          ) AS total_amount
        FROM sales_orders so
        JOIN parties pt ON pt.id = so.party_id
        LEFT JOIN sales_order_items soi ON soi.sales_order_id = so.id
        LEFT JOIN products pr ON pr.id = soi.product_id
        WHERE so.business_account_id = ANY($1::bigint[])
          AND so.status <> 'cancelled'
        GROUP BY so.id, pt.name, pt.party_type
        ORDER BY so.order_date DESC, so.id DESC
        LIMIT 20`,
      accountParam
    ),

    db.query(
      `SELECT
          i.invoice_date AS order_date,
          SUM(i.grand_total) AS total_amount
        FROM invoices i
        WHERE i.status = 'issued'
          AND i.invoice_date >= CURRENT_DATE - INTERVAL '6 days'
          AND i.business_account_id = ANY($1::bigint[])
        GROUP BY i.invoice_date
        ORDER BY i.invoice_date`,
      accountParam
    ),

    db.query(
      `SELECT so.status, COUNT(*) AS order_count
        FROM sales_orders so
        WHERE so.business_account_id = ANY($1::bigint[])
        GROUP BY so.status
        ORDER BY so.status`,
      accountParam
    ),

    // Billing person is the authenticated staff member recorded in created_by.
    db.query(
      `SELECT
          so.id,
          so.order_no AS document_number,
          so.order_date AS document_date,
          pt.name AS customer_name,
          so.status,
          COALESCE(u.full_name, 'Not assigned') AS billing_person_name,
          COALESCE(SUM(soi.quantity * soi.rate * (1 + soi.gst_rate / 100.0)), 0) AS total_amount
        FROM sales_orders so
        JOIN parties pt ON pt.id = so.party_id
        LEFT JOIN users u ON u.id = so.created_by
        LEFT JOIN sales_order_items soi ON soi.sales_order_id = so.id
        WHERE so.business_account_id = ANY($1::bigint[])
          AND so.status <> 'cancelled'
        GROUP BY so.id, pt.name, u.full_name
        ORDER BY so.order_date DESC, so.id DESC
        LIMIT 8`,
      accountParam
    ),

    db.query(
      `SELECT
          i.id,
          i.invoice_no AS document_number,
          i.invoice_date AS document_date,
          pt.name AS customer_name,
          i.status,
          COALESCE(u.full_name, 'Not assigned') AS billing_person_name,
          i.grand_total AS total_amount
        FROM invoices i
        JOIN parties pt ON pt.id = i.party_id
        LEFT JOIN users u ON u.id = i.created_by
        WHERE i.business_account_id = ANY($1::bigint[])
          AND i.status <> 'cancelled'
        ORDER BY i.invoice_date DESC, i.id DESC
        LIMIT 8`,
      accountParam
    ),

    db.query(
      `SELECT
          q.id,
          q.quotation_no AS document_number,
          q.quotation_date AS document_date,
          pt.name AS customer_name,
          q.status,
          COALESCE(u.full_name, 'Not assigned') AS billing_person_name,
          q.grand_total AS total_amount
        FROM quotations q
        JOIN parties pt ON pt.id = q.party_id
        LEFT JOIN users u ON u.id = q.created_by
        WHERE q.business_account_id = ANY($1::bigint[])
          AND q.status <> 'cancelled'
        ORDER BY q.quotation_date DESC, q.id DESC
        LIMIT 8`,
      accountParam
    ),
  ]);

  const s = summaryResult.rows[0] || {};
  const pendingPayments = pendingResult.rows.map((row) => ({
    ...row,
    party_type_label: row.party_type === 'dealer' ? 'Dealer' : 'Customer',
    status_label: row.is_active ? 'Active' : 'Inactive',
    // The schema has no payment due-date field, so do not invent overdue days.
    overdue_days: null,
    pending_amount: toNumber(row.pending_amount),
    invoice_count: Number(row.invoice_count || 0),
  }));

  const totalPending = pendingPayments.reduce(
    (sum, row) => sum + toNumber(row.pending_amount),
    0
  );

  const summary = {};
  for (const [key, value] of Object.entries(s)) {
    summary[key] = value === null ? 0 : value;
  }
  for (const key of [
    'total_sales', 'month_sales', 'active_orders', 'total_products',
    'active_customers', 'inactive_customers', 'active_dealers',
    'inactive_dealers', 'total_quotations', 'total_invoices',
    'total_collected', 'total_purchases', 'sales_returns',
    'purchase_returns', 'active_suppliers', 'inactive_products',
    'open_orders', 'quoted_orders', 'invoiced_orders', 'cancelled_orders',
  ]) {
    summary[key] = toNumber(summary[key]);
  }
  summary.outstanding = totalPending;
  summary.order_processing = summary.open_orders + summary.quoted_orders;

  return {
    summary,
    pendingPayments: {
      total_pending: totalPending,
      count: pendingPayments.length,
      payments: pendingPayments,
      customer_pending: pendingPayments
        .filter((p) => p.party_type === 'customer')
        .reduce((sum, p) => sum + toNumber(p.pending_amount), 0),
      dealer_pending: pendingPayments
        .filter((p) => p.party_type === 'dealer')
        .reduce((sum, p) => sum + toNumber(p.pending_amount), 0),
    },
    lowStockProducts: lowStockResult.rows,
    recentOrders: ordersResult.rows,
    salesTrend: trendResult.rows,
    orderProcessing: processingResult.rows.map((row) => ({
      status: row.status,
      count: Number(row.order_count || 0),
    })),
    salesOrderBillingPersons: salesOrderBillingPersonsResult.rows,
    invoiceBillingPersons: invoiceBillingPersonsResult.rows,
    quotationBillingPersons: quotationBillingPersonsResult.rows,
  };
};
