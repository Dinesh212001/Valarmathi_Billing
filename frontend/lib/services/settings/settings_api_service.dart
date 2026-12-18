
import '../../core/network/api_client.dart';

class SettingsApiService {
  SettingsApiService._();

  static final SettingsApiService instance = SettingsApiService._();

  Future<List<Map<String, dynamic>>> fetchBusinessAccounts() async {
    final response = await ApiClient.instance.get('/settings');

    if (response is! Map) {
      throw const FormatException('Invalid Settings API response');
    }

    final accounts = response['businessAccounts'];

    if (accounts is! List) {
      throw const FormatException('Business Accounts list not found');
    }

    return accounts
        .whereType<Map>()
        .map((account) => Map<String, dynamic>.from(account))
        .toList();
  }

  Future<Map<String, dynamic>> updateBusinessAccount({
    required int id,
    required String displayName,
    String? gstin,
  }) async {
    final response = await ApiClient.instance.put(
      '/settings/business-accounts/$id',
      {
        'displayName': displayName,
        'gstin': gstin,
      },
    );

    if (response is! Map) {
      throw const FormatException('Invalid account update response');
    }

    return Map<String, dynamic>.from(response);
  }
  Future<Map<String, dynamic>> createBusinessAccount({
  required String displayName,
  required String code,
  String? gstin,
}) async {
  final response = await ApiClient.instance.post(
    '/settings/business-accounts',
    {
      'displayName': displayName,
      'code': code,
      'gstin': gstin,
    },
  );

  if (response is! Map) {
    throw const FormatException('Invalid account creation response');
  }

    return Map<String, dynamic>.from(response);
}

Future<Map<String, dynamic>> setBusinessAccountActive({
    required int id,
    required bool isActive,
  }) async {
    final response = await ApiClient.instance.patch(
      '/settings/business-accounts/$id/status',
      {'isActive': isActive},
    );

    if (response is! Map) {
      throw const FormatException('Invalid account status response');
    }

    return Map<String, dynamic>.from(response);
  }

  Future<Map<String, dynamic>> deleteBusinessAccount({
    required int id,
  }) async {
    final response = await ApiClient.instance.delete(
      '/settings/business-accounts/$id',
    );

    if (response is! Map) {
      throw const FormatException('Invalid account deletion response');
    }

        return Map<String, dynamic>.from(response);
  }
}