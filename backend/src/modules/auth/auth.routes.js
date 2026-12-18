
const router = require('express').Router();

const { authenticate } = require('../../middlewares/auth');
const { rateLimit } = require('../../middlewares/rateLimit');
const controller = require('./auth.controller');

/*
|--------------------------------------------------------------------------
| LOGIN RATE LIMITER
|--------------------------------------------------------------------------
| Maximum 20 login attempts per IP within 15 minutes.
*/
const loginLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 20,
  message: 'Too many login attempts. Please try again after some time.',
});

/*
|--------------------------------------------------------------------------
| PASSWORD RESET RATE LIMITER
|--------------------------------------------------------------------------
| Maximum 10 password reset attempts per IP within 15 minutes.
*/
const resetLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 10,
  message: 'Too many attempts. Please try again after some time.',
});

/*
|--------------------------------------------------------------------------
| LOGIN ROUTE
|--------------------------------------------------------------------------
| Public route with rate limiting.
*/
router.post(
  '/login',
  loginLimiter,
  controller.login
);

/*
|--------------------------------------------------------------------------
| OWNER FORGOT PASSWORD - SEND EMAIL OTP
|--------------------------------------------------------------------------
*/
router.post(
  '/owner/forgot-email',
  resetLimiter,
  controller.ownerSendEmailCode
);

/*
|--------------------------------------------------------------------------
| OWNER FORGOT PASSWORD - VERIFY OTP AND RESET
|--------------------------------------------------------------------------
*/
router.post(
  '/owner/forgot-email-reset',
  resetLimiter,
  controller.ownerResetWithEmail
);

/*
|--------------------------------------------------------------------------
| REFRESH TOKEN
|--------------------------------------------------------------------------
| Uses the refresh cookie or refresh token from the request body.
*/
router.post(
  '/refresh',
  controller.refresh
);

/*
|--------------------------------------------------------------------------
| LOGOUT
|--------------------------------------------------------------------------
*/
router.post(
  '/logout',
  controller.logout
);

/*
|--------------------------------------------------------------------------
| GET LOGGED-IN USER DETAILS
|--------------------------------------------------------------------------
| Requires authentication.
*/
router.get(
  '/me',
  authenticate,
  controller.me
);

/*
|--------------------------------------------------------------------------
| EXPORT ROUTER
|--------------------------------------------------------------------------
*/
module.exports = router;
