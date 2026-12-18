import '../core/network/api_client.dart';

/// Loads the dashboard's complete business snapshot from Node.js / PostgreSQL.
class DashboardService {
  DashboardService._();

  static Future<Map<String, dynamic>> fetchDashboard() async {
    final response = await ApiClient.instance.get('/dashboard');
    if (response is Map<String, dynamic>) return response;
    if (response is Map) return Map<String, dynamic>.from(response);
    throw const FormatException('The dashboard API returned an invalid response.');
  }
}
