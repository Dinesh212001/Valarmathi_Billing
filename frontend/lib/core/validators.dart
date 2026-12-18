import 'package:flutter/services.dart';

import '../models/auth/app_user.dart' show isValidMobile, looksLikeMobile;

/// One place for every form rule (Login + User Management).
/// A validator returns null when the value is OK, otherwise the message.
/// The backend checks the same rules again, so these are only for fast feedback.
class Validators {
  Validators._();

  static final RegExp _usernameRe = RegExp(r'^[A-Za-z0-9._-]{3,30}$');
  static final RegExp _nameRe = RegExp(r"^[\p{L}\p{M}][\p{L}\p{M}\s.'-]*$", unicode: true);
  static final RegExp _emailRe = RegExp(
    r'^[A-Za-z0-9](?:[A-Za-z0-9._%+-]*[A-Za-z0-9])?@'
    r'[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?)*'
    r'\.[A-Za-z]{2,}$',
  );

  // ---------------- Login ----------------

  /// Login box: a username OR a mobile number (not an email).
  static String? loginIdentifier(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'Enter your username or mobile number';
    if (t.contains('@')) return 'Use your username or mobile number, not email';
    if (looksLikeMobile(t)) {
      return isValidMobile(t) ? null : 'Enter a valid 10-digit mobile number';
    }
    if (t.length < 3) return 'Username is at least 3 characters';
    if (!_usernameRe.hasMatch(t)) {
      return 'Username can have only letters, numbers, . _ -';
    }
    return null;
  }

  /// Login never checks the password length (old passwords must still work).
  static String? loginPassword(String? v) {
    final t = v ?? '';
    if (t.isEmpty) return 'Enter your password';
    if (t.trim().isEmpty) return 'Password cannot be only spaces';
    if (t.length > 72) return 'Password is too long';
    return null;
  }

  // ---------------- User Management ----------------

  static String? fullName(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'Full name is required';
    if (t.length < 2) return 'Full name is too short';
    if (t.length > 60) return 'Full name is too long (max 60)';
    if (!_nameRe.hasMatch(t)) return 'Use only letters, spaces and . \' -';
    return null;
  }

  static String? username(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'Username is required';
    if (t.contains(' ')) return 'Username cannot contain spaces';
    if (t.length < 3) return 'Username must be at least 3 characters';
    if (t.length > 30) return 'Username is too long (max 30)';
    if (!_usernameRe.hasMatch(t)) {
      return 'Only letters, numbers, . _ - are allowed';
    }
    return null;
  }

  static String? mobile(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'Mobile number is required';
    if (!isValidMobile(t)) {
      return 'Enter a valid 10-digit mobile number (starts with 6-9)';
    }
    return null;
  }

  static String? email(String? v, {bool required = true}) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return required ? 'Email is required' : null;
    if (t.length > 100) return 'Email is too long';
    if (t.contains(' ') || !t.contains('@')) return 'Enter a valid email like name@gmail.com';
    if (t.contains('..') || !_emailRe.hasMatch(t)) {
      return 'Enter a valid email like name@gmail.com';
    }
    return null;
  }

  /// New password: 8-64 characters with at least one letter and one number.
  /// [required] is false while editing a user (blank = keep the old password).
  static String? newPassword(String? v, {bool required = true}) {
    final t = v ?? '';
    if (t.isEmpty) return required ? 'Password is required' : null;
    if (t.length < 8) return 'Minimum 8 characters';
    if (t.length > 64) return 'Maximum 64 characters';
    if (t.contains(' ')) return 'Password cannot contain spaces';
    if (!RegExp(r'[A-Za-z]').hasMatch(t) || !RegExp(r'[0-9]').hasMatch(t)) {
      return 'Use at least one letter and one number';
    }
    return null;
  }

  static String? confirmPassword(String? v, String password) {
    if (password.isEmpty) return null;
    if ((v ?? '').isEmpty) return 'Confirm the password';
    return v == password ? null : 'Passwords do not match';
  }

  // ---------------- Input formatters (stop wrong typing) ----------------

  static final List<TextInputFormatter> noSpaces30 = [
    FilteringTextInputFormatter.deny(RegExp(r'\s')),
    LengthLimitingTextInputFormatter(30),
  ];
  static final List<TextInputFormatter> loginIdentifierInput = [
    FilteringTextInputFormatter.deny(RegExp(r'\s')),
    LengthLimitingTextInputFormatter(20),
  ];
  static final List<TextInputFormatter> mobileInput = [
    FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s-]')),
    LengthLimitingTextInputFormatter(16),
  ];
  static final List<TextInputFormatter> emailInput = [
    FilteringTextInputFormatter.deny(RegExp(r'\s')),
    LengthLimitingTextInputFormatter(100),
  ];
  static final List<TextInputFormatter> nameInput = [
    LengthLimitingTextInputFormatter(60),
  ];
  static final List<TextInputFormatter> passwordInput = [
    FilteringTextInputFormatter.deny(RegExp(r'\s')),
    LengthLimitingTextInputFormatter(64),
  ];
}
