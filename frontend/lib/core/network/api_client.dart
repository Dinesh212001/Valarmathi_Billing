import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import 'http_client.dart';

/// Error returned by the backend or when the server cannot be reached.
class ApiException implements Exception {
  final int statusCode; // 0 means the server could not be reached.
  final String message;

  const ApiException(this.statusCode, this.message);

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;

  @override
  String toString() => message;
}

/// Shared HTTP client used by frontend services.
class ApiClient {
  ApiClient._();

  static final ApiClient instance = ApiClient._();

  final http.Client _client = createHttpClient();

  String? token;
  String? refreshToken;

  int? businessAccountId;
  Map<String, int> businessAccountIdByName = {};

  int? branchId;
  Map<String, int> branchIdByName = {};

  String? accountScope;

  VoidCallback? onSessionExpired;
  Future<Map<String, dynamic>?>? _refreshing;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (token != null && token!.isNotEmpty)
          'Authorization': 'Bearer $token',
        if (businessAccountId != null)
          'x-business-account-id': '$businessAccountId',
        if (accountScope != null && accountScope!.isNotEmpty)
          'x-account-id': accountScope!,
        if (branchId != null) 'x-branch-id': '$branchId',
      };

  /// Headers for operations that must not inherit the selected account scope.
  /// Authentication and branch context are retained.
  Map<String, String> get _headersWithoutBusinessAccountScope {
    final headers = Map<String, String>.from(_headers);
    headers.remove('x-business-account-id');
    headers.remove('x-account-id');
    return headers;
  }

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = AppConfig.baseUrl.endsWith('/')
        ? AppConfig.baseUrl.substring(0, AppConfig.baseUrl.length - 1)
        : AppConfig.baseUrl;
    final normalizedPath = path.startsWith('/') ? path : '/$path';

    return Uri.parse('$base$normalizedPath').replace(
      queryParameters: query == null || query.isEmpty ? null : query,
    );
  }

  Future<dynamic> get(
    String path, {
    Map<String, String>? query,
  }) {
    return _send(
      () => _client.get(_uri(path, query), headers: _headers),
    );
  }

  Future<dynamic> post(String path, Map<String, dynamic> body) {
    return _send(
      () => _client.post(
        _uri(path),
        headers: _headers,
        body: jsonEncode(body),
      ),
    );
  }

  /// POST without the selected business-account headers.
  /// Used for endpoints that receive the account ID in the request body.
  Future<dynamic> postWithoutBusinessAccountScope(
    String path,
    Map<String, dynamic> body,
  ) {
    return _send(
      () => _client.post(
        _uri(path),
        headers: _headersWithoutBusinessAccountScope,
        body: jsonEncode(body),
      ),
    );
  }

  Future<dynamic> put(String path, Map<String, dynamic> body) {
    return _send(
      () => _client.put(
        _uri(path),
        headers: _headers,
        body: jsonEncode(body),
      ),
    );
  }

  Future<dynamic> patch(String path, Map<String, dynamic> body) {
    return _send(
      () => _client.patch(
        _uri(path),
        headers: _headers,
        body: jsonEncode(body),
      ),
    );
  }

  Future<dynamic> delete(String path) {
    return _send(
      () => _client.delete(_uri(path), headers: _headers),
    );
  }

  /// Clears authentication and account-selection state on logout.
  void clear() {
    token = null;
    refreshToken = null;
    businessAccountId = null;
    businessAccountIdByName = {};
    branchId = null;
    branchIdByName = {};
    accountScope = null;
  }

  /// Attempts to renew the access token.
  /// Concurrent requests share one refresh operation.
  Future<Map<String, dynamic>?> refreshSession() {
    return _refreshing ??=
        _doRefresh().whenComplete(() => _refreshing = null);
  }

  Future<Map<String, dynamic>?> _doRefresh() async {
    try {
      final response = await _client
          .post(
            _uri('/auth/refresh'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              if (!kIsWeb) 'client': 'app',
              if (!kIsWeb && refreshToken != null)
                'refreshToken': refreshToken,
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) return null;

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return null;

      final data = decoded['data'];
      if (data is! Map<String, dynamic>) return null;

      final newToken = data['token'];
      if (newToken is! String || newToken.isEmpty) return null;

      token = newToken;

      final newRefreshToken = data['refreshToken'];
      if (newRefreshToken is String && newRefreshToken.isNotEmpty) {
        refreshToken = newRefreshToken;
      }

      return data;
    } catch (_) {
      return null;
    }
  }

  Future<http.Response> _execute(
    Future<http.Response> Function() request,
  ) async {
    try {
      return await request().timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const ApiException(
        0,
        'Server is not responding. Please try again.',
      );
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        0,
        'Cannot reach the server. Check that the backend is running.',
      );
    }
  }

  Future<dynamic> _send(
    Future<http.Response> Function() request,
  ) async {
    var response = await _execute(request);

    // If the access token expired, refresh once and retry the original request.
    if (response.statusCode == 401 && token != null) {
      final renewed = await refreshSession();
      if (renewed != null) {
        response = await _execute(request);
      } else {
        onSessionExpired?.call();
      }
    }

    Map<String, dynamic>? body;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        body = decoded;
      }
    } catch (_) {
      body = null;
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return body?['data'];
    }

    throw ApiException(
      response.statusCode,
      (body?['message'] as String?) ??
          'Request failed (${response.statusCode})',
    );
  }
}
