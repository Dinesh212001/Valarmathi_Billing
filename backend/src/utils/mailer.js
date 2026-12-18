const env = require('../config/env');

let transporter = null;

/** Email is optional: without MAIL_USER / MAIL_PASS the email option is switched off. */
const isConfigured = () => Boolean(env.smtp.user && env.smtp.pass);

const getTransporter = () => {
  if (!transporter) {
    const nodemailer = require('nodemailer'); // loaded only when email is really used
    const auth = { user: env.smtp.user, pass: env.smtp.pass }; // Gmail App Password, not the login password
    transporter = env.smtp.host
      ? nodemailer.createTransport({ host: env.smtp.host, port: env.smtp.port, secure: env.smtp.secure, auth })
      : nodemailer.createTransport({ service: 'gmail', auth });
  }
  return transporter;
};

const sendMail = ({ to, subject, text, html }) =>
  getTransporter().sendMail({
    from: env.smtp.from || `"Valarmathi Industries" <${env.smtp.user}>`,
    to,
    subject,
    text,
    html,
  });

/** HTML mail with the 6-digit code (plain text version is sent too). */
const otpMail = ({ code, minutes }) => ({
  subject: 'Valarmathi Industries - Your password reset code',
  text:
    `Your password reset code is ${code}\n\n` +
    `It is valid for ${minutes} minutes and works only once.\n` +
    'If you did not ask for this, ignore this email - your password is not changed.',
  html: `<!DOCTYPE html>
<html><body style="margin:0;padding:0;background:#F5F5F5;font-family:Arial,sans-serif;">
<table width="100%" cellpadding="0" cellspacing="0"><tr><td align="center" style="padding:40px 0;">
  <table width="480" cellpadding="0" cellspacing="0" style="background:#fff;border-radius:12px;overflow:hidden;border:1px solid #D9E2EC;">
    <tr><td style="background:#0B3C5D;padding:26px 36px;">
      <h1 style="margin:0;color:#fff;font-size:21px;letter-spacing:1px;">Valarmathi Industries</h1>
      <p style="margin:4px 0 0;color:#B8C7D6;font-size:12px;">Billing &amp; ERP</p>
    </td></tr>
    <tr><td style="padding:30px 36px;">
      <h2 style="margin:0 0 14px;color:#111;font-size:18px;">Reset your Owner password</h2>
      <p style="color:#555;font-size:13px;line-height:1.7;margin:0 0 22px;">
        Use the code below to set a new password. It is valid for
        <strong style="color:#111;">${minutes} minutes</strong> and works only once.
      </p>
      <table width="100%" cellpadding="0" cellspacing="0" style="background:#F1F6FA;border-radius:8px;border:1px solid #D9E2EC;margin-bottom:20px;">
        <tr><td align="center" style="padding:22px;">
          <p style="margin:0 0 8px;font-size:11px;color:#8A99A8;text-transform:uppercase;letter-spacing:1px;">Your code</p>
          <p style="margin:0;font-size:32px;font-weight:bold;color:#0B3C5D;letter-spacing:8px;">${code}</p>
        </td></tr>
      </table>
      <table width="100%" cellpadding="0" cellspacing="0" style="background:#FFF8E8;border-radius:8px;border:1px solid #F0D890;">
        <tr><td style="padding:12px 18px;">
          <p style="margin:0;font-size:12px;color:#7A5C00;line-height:1.6;">
            Do not share this code with anyone. We will never ask for it.
          </p>
        </td></tr>
      </table>
    </td></tr>
    <tr><td style="background:#F1F6FA;padding:18px 36px;border-top:1px solid #D9E2EC;">
      <p style="margin:0;font-size:11px;color:#8A99A8;line-height:1.6;">
        Did not request this? Ignore this email - your password is not changed.
      </p>
    </td></tr>
  </table>
</td></tr></table></body></html>`,
});

module.exports = { isConfigured, sendMail, otpMail };
