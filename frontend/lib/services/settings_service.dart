import '../core/config/app_config.dart';
import '../core/network/api_client.dart';

/// Settings <-> /api/settings/invoice-number
class SettingsService {
  SettingsService._();

  static final ApiClient _api = ApiClient.instance;

  static Future<List<Map<String, dynamic>>> getBusinessAccounts() async {
    if (!AppConfig.useBackend) return const [];
    final data = await _api.get('/settings');
    if (data is Map<String, dynamic> && data['businessAccounts'] is List) {
      return (data['businessAccounts'] as List)
          .whereType<Map<String, dynamic>>()
          .where((a) => a['isActive'] != false)
          .toList();
    }
    return const [];
  }

  static Future<bool> isCurrentUserOwner() async {
    if (!AppConfig.useBackend) return true;
    try {
      final data = await _api.get('/auth/me');
      if (data is Map<String, dynamic>) {
        final user = data['user'] is Map<String, dynamic>
            ? data['user'] as Map<String, dynamic>
            : data;
        return user['role'] == 'owner' || user['isOwner'] == true;
      }
    } catch (_) {}
    return false;
  }

  static Future<Map<String, dynamic>?> getInvoiceNumberSettings({
    int? businessAccountId,
  }) async {
    if (!AppConfig.useBackend) return null;
    final query = businessAccountId == null
        ? null
        : {'businessAccountId': '$businessAccountId'};
    final data = await _api.get('/settings/invoice-number', query: query);
    if (data is Map<String, dynamic>) return data;
    if (data is List && data.isNotEmpty && data.first is Map<String, dynamic>) {
      return data.first as Map<String, dynamic>;
    }
    return null;
  }

  static Future<Map<String, dynamic>> saveInvoiceNumberSettings({
    required int businessAccountId,
    required String prefix,
    required int nextNumber,
    required int numberPadding,
  }) async {
    final data = await _api.postWithoutBusinessAccountScope('/settings/invoice-number', {
      'businessAccountId': businessAccountId,
      'prefix': prefix.trim(),
      'nextNumber': nextNumber,
      'numberPadding': numberPadding,
    });
    return data is Map<String, dynamic> ? data : <String, dynamic>{};
  }
}
