import 'package:flutter/foundation.dart';

/// Backend settings.
///
/// Run against the Node.js API (default):
///   flutter run -d chrome
/// Use another server address:
///   flutter run -d chrome --dart-define=API_BASE_URL=http://192.168.1.10:5000/api
/// Work offline with the old mock data:
///   flutter run -d chrome --dart-define=USE_BACKEND=false
class AppConfig {
  AppConfig._();

  /// A release build (flutter build web --release) ALWAYS uses the real backend:
  /// the offline mock users / demo passwords can never be switched on in production.
  static const bool useBackend =
      kReleaseMode || bool.fromEnvironment('USE_BACKEND', defaultValue: true);

  static const String _apiBaseUrlOverride = String.fromEnvironment(
    'API_BASE_URL',
  );

  static String get baseUrl {
    if (_apiBaseUrlOverride.isNotEmpty) return _apiBaseUrlOverride;

    // Android emulator reaches the PC through 10.0.2.2
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:5000/api';
    }
    return 'http://localhost:5000/api';
  }
}
