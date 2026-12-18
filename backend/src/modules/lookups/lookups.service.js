const db = require('../../config/db');

const BANK_ACCOUNT_FIELDS = `
  id,
  bank_name AS "bankName",
  account_holder_name AS "accountHolderName",
  account_number AS "accountNumber",
  ifsc_code AS "ifscCode",
  branch_name AS "branchName",
  account_type AS "accountType"
`;

function validateBankAccount(data) {
  const values = {
    bankName: String(data.bankName || '').trim(),
    accountHolderName: String(data.accountHolderName || '').trim(),
    accountNumber: String(data.accountNumber || '').trim(),
    ifscCode: String(data.ifscCode || '').trim().toUpperCase(),
    branchName: String(data.branchName || '').trim(),
    accountType: String(data.accountType || '').trim(),
  };

  for (const [key, value] of Object.entries(values)) {
    if (!value) throw new Error(`${key} is required.`);
  }

  if (!/^[0-9]{9,18}$/.test(values.accountNumber)) {
    throw new Error('Account number must contain 9 to 18 digits.');
  }
  if (!/^[A-Z]{4}0[A-Z0-9]{6}$/.test(values.ifscCode)) {
    throw new Error('Invalid IFSC code.');
  }
  if (!['Savings Account', 'Current Account', 'Overdraft Account'].includes(values.accountType)) {
    throw new Error('Invalid bank account type.');
  }

  return values;
}

exports.listBankAccounts = async () => {
  const result = await db.query(
    `SELECT ${BANK_ACCOUNT_FIELDS}
       FROM public.bank_accounts
      ORDER BY created_at ASC, bank_name ASC`
  );
  return result.rows;
};

exports.createBankAccount = async (data) => {
  const v = validateBankAccount(data);
  const result = await db.query(
    `INSERT INTO public.bank_accounts
       (bank_name, account_holder_name, account_number,
        ifsc_code, branch_name, account_type)
     VALUES ($1,$2,$3,$4,$5,$6)
     RETURNING ${BANK_ACCOUNT_FIELDS}`,
    [v.bankName, v.accountHolderName, v.accountNumber,
     v.ifscCode, v.branchName, v.accountType]
  );
  return result.rows[0];
};

exports.updateBankAccount = async (id, data) => {
  const v = validateBankAccount(data);
  const result = await db.query(
    `UPDATE public.bank_accounts
        SET bank_name=$2,
            account_holder_name=$3,
            account_number=$4,
            ifsc_code=$5,
            branch_name=$6,
            account_type=$7,
            updated_at=now()
      WHERE id=$1
      RETURNING ${BANK_ACCOUNT_FIELDS}`,
    [id, v.bankName, v.accountHolderName, v.accountNumber,
     v.ifscCode, v.branchName, v.accountType]
  );
  return result.rows[0] || null;
};

exports.deleteBankAccount = async (id) => {
  const result = await db.query(
    `DELETE FROM public.bank_accounts WHERE id=$1 RETURNING id`,
    [id]
  );
  return result.rowCount > 0;
};
