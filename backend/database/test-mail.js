// Checks the Gmail settings in .env and tells you exactly what is wrong.
//   npm run test-mail -- dineskg2109@gmail.com
require('dotenv').config();
const env = require('../src/config/env');

(async () => {
  const to = process.argv[2];
  if (!to) { console.error('Usage: npm run test-mail -- <receiver-email>'); process.exit(1); }

  console.log('MAIL_USER :', env.smtp.user || '(EMPTY - add MAIL_USER in .env)');
  console.log('MAIL_PASS :', env.smtp.pass ? `(set, ${env.smtp.pass.length} letters - Gmail app password must be 16)` : '(EMPTY - add MAIL_PASS in .env)');
  if (!env.smtp.user || !env.smtp.pass) process.exit(1);

  let nodemailer;
  try { nodemailer = require('nodemailer'); }
  catch (_) { console.error('nodemailer is not installed. Run:  npm install'); process.exit(1); }

  const auth = { user: env.smtp.user, pass: env.smtp.pass };
  const t = env.smtp.host
    ? nodemailer.createTransport({ host: env.smtp.host, port: env.smtp.port, secure: env.smtp.secure, auth })
    : nodemailer.createTransport({ service: 'gmail', auth });
  try {
    await t.verify();
    console.log('Login to Gmail OK');
    const info = await t.sendMail({
      from: env.smtp.from || `"Valarmathi Industries" <${env.smtp.user}>`,
      to, subject: 'Valarmathi test mail', text: 'If you can read this, Gmail works.',
    });
    console.log('Mail sent to', to, '-', info.response, '\nCheck Inbox and Spam.');
  } catch (e) {
    console.error('FAILED:', e.message);
    if (/535|Invalid login|BadCredentials|Username and Password not accepted/i.test(e.message))
      console.error('-> Wrong MAIL_USER / app password. Use a Gmail APP PASSWORD (not the normal password); 2-Step Verification must be ON.');
    if (/ENOTFOUND|ECONNREFUSED|ETIMEDOUT|ESOCKET/i.test(e.message))
      console.error('-> Cannot reach Gmail. Check internet / firewall / VPN, remove SMTP_HOST from .env.');
    process.exitCode = 1;
  }
})();
