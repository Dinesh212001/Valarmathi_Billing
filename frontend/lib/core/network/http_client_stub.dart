import 'package:http/http.dart' as http;

/// Mobile / desktop: normal client (the refresh token is kept in memory).
http.Client createHttpClient() => http.Client();
