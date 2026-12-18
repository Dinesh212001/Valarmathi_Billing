const db = require('../../config/db');

const fail = (message, statusCode = 400) => {
  const error = new Error(message);
  error.statusCode = statusCode;
  return error;
};

const digitsOnly = (value) => String(value || '').replace(/\D/g, '');

exports.sendWhatsAppReminder = async ({ partyId, businessAccountId, accountIds, userId }) => {
  const ids = (Array.isArray(accountIds) ? accountIds : [businessAccountId])
    .map(Number).filter((id) => Number.isSafeInteger(id) && id > 0);
  if (!ids.length) throw fail('Select a business account before sending a reminder.', 403);

  const { rows } = await db.query(
    `SELECT pt.id, pt.name, pt.phone, pt.opening_balance AS "openingBalance",
            COALESCE(inv.invoice_total, 0) AS "invoiceTotal",
            COALESCE(inv.paid_total, 0) AS "paidTotal"
       FROM parties pt
       LEFT JOIN LATERAL (
         SELECT SUM(i.grand_total) AS invoice_total,
                SUM(COALESCE(pa.paid, 0)) AS paid_total
           FROM invoices i
           LEFT JOIN LATERAL (
             SELECT SUM(pal.amount) AS paid
               FROM payment_allocations pal
               JOIN payments pay ON pay.id = pal.payment_id
              WHERE pal.invoice_id = i.id
                AND pay.business_account_id = i.business_account_id
                AND pay.status = 'success'
           ) pa ON TRUE
          WHERE i.party_id = pt.id
            AND i.business_account_id = ANY($2::bigint[])
            AND i.status = 'issued'
       ) inv ON TRUE
      WHERE pt.id = $1 AND pt.party_type IN ('customer','dealer')`,
    [Number(partyId), ids],
  );

  if (!rows.length) throw fail('Customer was not found.', 404);
  const customer = rows[0];
  const phone = digitsOnly(customer.phone);
  if (!phone || phone.length < 10) throw fail('Customer mobile number is missing or invalid. Update the customer phone number first.');

  // Outstanding is calculated from issued invoices less successful allocations,
  // plus the customer's opening balance. Never trust a UI/demo amount.
  const outstanding = Math.max(0,
    Number(customer.invoiceTotal || 0) - Number(customer.paidTotal || 0) + Number(customer.openingBalance || 0));
  if (outstanding <= 0) throw fail('This customer has no outstanding balance.');

  const token = process.env.WHATSAPP_ACCESS_TOKEN;
  const phoneNumberId = process.env.WHATSAPP_PHONE_NUMBER_ID;
  const templateName = process.env.WHATSAPP_PAYMENT_TEMPLATE || 'payment_reminder';
  const languageCode = process.env.WHATSAPP_TEMPLATE_LANGUAGE || 'en';
  const graphVersion = process.env.WHATSAPP_GRAPH_VERSION || 'v22.0';
  if (!token || !phoneNumberId) {
    throw fail('WhatsApp is not configured. Add WHATSAPP_ACCESS_TOKEN and WHATSAPP_PHONE_NUMBER_ID to backend .env.', 503);
  }

  const to = phone.length === 10 ? `91${phone}` : phone;
  const payload = {
    messaging_product: 'whatsapp',
    recipient_type: 'individual',
    to,
    type: 'template',
    template: {
      name: templateName,
      language: { code: languageCode },
      components: [{
        type: 'body',
        parameters: [
          { type: 'text', text: String(customer.name || 'Customer') },
          { type: 'text', text: `₹${outstanding.toFixed(2)}` },
          { type: 'text', text: 'Valarmathi Industries' },
        ],
      }],
    },
  };

  let apiResponse;
  let responseBody = {};
  try {
    apiResponse = await fetch(`https://graph.facebook.com/${graphVersion}/${phoneNumberId}/messages`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
      body: JSON.stringify(payload),
    });
    responseBody = await apiResponse.json().catch(() => ({}));
  } catch (error) {
    await db.query(
      `INSERT INTO customer_payment_reminders
         (party_id, business_account_id, phone, outstanding_amount, status, error_message, created_by)
       VALUES ($1,$2,$3,$4,'failed',$5,$6)`,
      [Number(partyId), ids[0], to, outstanding, error.message, userId || null],
    );
    throw fail(`Could not connect to WhatsApp: ${error.message}`, 502);
  }

  const messageId = responseBody?.messages?.[0]?.id || null;
  const status = apiResponse.ok && messageId ? 'sent' : 'failed';
  await db.query(
    `INSERT INTO customer_payment_reminders
       (party_id, business_account_id, phone, outstanding_amount, status, whatsapp_message_id, error_message, created_by)
     VALUES ($1,$2,$3,$4,$5,$6,$7,$8)`,
    [Number(partyId), ids[0], to, outstanding, status, messageId,
      status === 'failed' ? JSON.stringify(responseBody.error || responseBody) : null, userId || null],
  );

  if (!apiResponse.ok || !messageId) {
    const detail = responseBody?.error?.message || 'WhatsApp rejected the message. Check the approved template and Meta credentials.';
    throw fail(detail, 502);
  }

  return { status, messageId, customerName: customer.name, phone: to, outstanding };
};
