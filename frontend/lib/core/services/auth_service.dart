
import 'package:flutter/foundation.dart';

import '../../models/auth/app_user.dart';
import '../network/api_client.dart';

/// Login and session management for the Valarmathi Industries application.
///
/// Backend endpoints:
/// POST /api/auth/login
/// POST /api/auth/refresh
/// POST /api/auth/logout
///
/// Also handles owner password reset using email OTP.
class AuthService {
  AuthService._();

  // ============================================================
  // LOGIN
  // ============================================================

  /// Login using username or mobile number and password.
  ///
  /// Returns the authenticated AppUser.
  static Future<AppUser> login(
    String identifier,
    String password,
  ) async {
    final response = await ApiClient.instance.post(
      '/auth/login',
      {
        'identifier': identifier.trim(),
        'password': password,
        if (!kIsWeb) 'client': 'app',
      },
    );

    final data = _asMap(response, 'Invalid login response');

    // Save access token.
    final token = data['token'];

    if (token is! String || token.isEmpty) {
      throw const FormatException(
        'Access token is missing from the server response.',
      );
    }

    ApiClient.instance.token = token;

    // Save mobile refresh token when provided.
    if (data['refreshToken'] is String) {
      ApiClient.instance.refreshToken =
          data['refreshToken'] as String;
    }

    // Read logged-in user.
    final userData = _asMap(
      data['user'],
      'User information is missing from the login response.',
    );

    return _userFrom(userData);
  }

  // ============================================================
  // RESTORE SESSION
  // ============================================================

  /// Restores the existing login when the application starts.
  ///
  /// Returns null when the session has expired.
  static Future<AppUser?> restore() async {
    final response = await ApiClient.instance.refreshSession();

    if (response == null) {
      return null;
    }

    final data = Map<String, dynamic>.from(response);

    // Update access token if returned.
    if (data['token'] is String) {
      ApiClient.instance.token = data['token'] as String;
    }

    // Update refresh token if returned.
    if (data['refreshToken'] is String) {
      ApiClient.instance.refreshToken =
          data['refreshToken'] as String;
    }

    final userData = _asMap(
      data['user'],
      'User information is missing from the session response.',
    );

    return _userFrom(userData);
  }

  // ============================================================
  // LOGOUT
  // ============================================================

  /// Logs out the user from the backend.
  static Future<void> logout(String? refreshToken) async {
    try {
      await ApiClient.instance.post(
        '/auth/logout',
        {
          if (refreshToken != null)
            'refreshToken': refreshToken,
        },
      );
    } catch (error) {
      debugPrint('Logout request failed: $error');
    }
  }

  // ============================================================
  // OWNER FORGOT PASSWORD - SEND EMAIL OTP
  // ============================================================

  /// Sends a six-digit verification code to the owner's email.
  static Future<void> ownerSendEmailCode(
    String username,
  ) async {
    await ApiClient.instance.post(
      '/auth/owner/forgot-email',
      {
        'username': username.trim(),
      },
    );
  }

  // ============================================================
  // OWNER FORGOT PASSWORD - VERIFY OTP AND RESET
  // ============================================================

  /// Verifies the email OTP and updates the owner's password.
  static Future<void> ownerResetWithEmail({
    required String username,
    required String otp,
    required String newPassword,
  }) async {
    await ApiClient.instance.post(
      '/auth/owner/forgot-email-reset',
      {
        'username': username.trim(),
        'otp': otp.trim(),
        'newPassword': newPassword,
      },
    );
  }

  // ============================================================
  // USER RESPONSE CONVERSION
  // ============================================================

  /// Converts backend user JSON into the Flutter AppUser model.
  ///
  /// Supports both response formats:
  ///
  /// accounts:
  /// [
  ///   {
  ///     "id": 1,
  ///     "code": "VAL",
  ///     "name": "VALARMATHI INDUSTRIES"
  ///   }
  /// ]
  ///
  /// businessAccounts:
  /// [
  ///   {
  ///     "id": 1,
  ///     "code": "VAL",
  ///     "displayName": "VALARMATHI INDUSTRIES"
  ///   }
  /// ]
  static AppUser _userFrom(
    Map<String, dynamic> json,
  ) {
    final normalized = Map<String, dynamic>.from(json);

    // Read current or legacy account response.
    final currentAccounts = json['accounts'];
    final legacyAccounts = json['businessAccounts'];

    final List<dynamic> rawAccounts;

    if (currentAccounts is List &&
        currentAccounts.isNotEmpty) {
      rawAccounts = currentAccounts;
    } else if (legacyAccounts is List) {
      rawAccounts = legacyAccounts;
    } else if (currentAccounts is List) {
      rawAccounts = currentAccounts;
    } else {
      rawAccounts = [];
    }

    // Normalize account names.
    final accounts = <Map<String, dynamic>>[];

    for (final item in rawAccounts) {
      if (item is! Map) {
        continue;
      }

      final account = Map<String, dynamic>.from(item);

      final dynamic accountName =
          account['name'] ??
          account['displayName'] ??
          account['display_name'] ??
          '';

      account['name'] = accountName.toString();
      account['displayName'] = accountName.toString();

      accounts.add(account);
    }

    // Provide both properties for compatibility with AppUser models.
    normalized['accounts'] = accounts;
    normalized['businessAccounts'] = accounts;

    return AppUser.fromJson(normalized);
  }

  // ============================================================
  // SAFE JSON CONVERSION
  // ============================================================

  /// Safely converts a dynamic JSON object into a Map.
  static Map<String, dynamic> _asMap(
    dynamic value,
    String errorMessage,
  ) {
    if (value is Map<String, dynamic>) {
      return value;
    }

    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }

    throw FormatException(errorMessage);
  }
}