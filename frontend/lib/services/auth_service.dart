import 'package:flutter/foundation.dart';

import '../models/auth/app_user.dart';
import '../core/network/api_client.dart';

/// Login / session calls to the Node.js backend.
///   POST /api/auth/login    username or mobile + password
///   POST /api/auth/refresh  silent renewal (refresh cookie)  -> used on app start
///   POST /api/auth/logout
class AuthService {
  AuthService._();

  /// Returns the logged-in user. The access token is kept in
  /// [ApiClient] for the next requests. Throws [ApiException] on failure.
  static Future<AppUser> login(String identifier, String password) async {
    final data = await ApiClient.instance.post('/auth/login', {
      'identifier': identifier,
      'password': password,
      if (!kIsWeb) 'client': 'app', // the app can not use cookies
    }) as Map<String, dynamic>;

    ApiClient.instance.token = data['token'] as String;
    if (data['refreshToken'] is String) {
      ApiClient.instance.refreshToken = data['refreshToken'] as String;
    }
    return _userFrom(data['user'] as Map<String, dynamic>);
  }

  /// App start / browser refresh: if the refresh cookie is still valid the user
  /// stays logged in. Returns null when a fresh login is needed.
  static Future<AppUser?> restore() async {
    final data = await ApiClient.instance.refreshSession();
    if (data == null) return null;
    return _userFrom(data['user'] as Map<String, dynamic>);
  }

  /// Tells the server to close this login (best effort).
  static Future<void> logout(String? refreshToken) async {
    try {
      await ApiClient.instance.post('/auth/logout', {
        if (refreshToken != null) 'refreshToken': refreshToken,
      });
    } catch (_) {}
  }

  /// Owner forgot the password (step 1): mails a 6-digit code.
  /// The answer is the same for every username (nothing is revealed).
  static Future<void> ownerSendEmailCode(String username) async {
    await ApiClient.instance.post('/auth/owner/forgot-email', {
      'username': username,
    });
  }

  /// Step 2: username + the 6-digit code from the email + new password.
  static Future<void> ownerResetWithEmail({
    required String username,
    required String otp,
    required String newPassword,
  }) async {
    await ApiClient.instance.post('/auth/owner/forgot-email-reset', {
      'username': username,
      'otp': otp,
      'newPassword': newPassword,
    });
  }

  static AppUser _userFrom(Map<String, dynamic> json) {
    return AppUser.fromJson(json);
  }
}
