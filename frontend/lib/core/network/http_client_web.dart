import 'package:http/browser_client.dart';
import 'package:http/http.dart' as http;

/// Web: send / receive cookies, so the HttpOnly refresh-token cookie works.
http.Client createHttpClient() => BrowserClient()..withCredentials = true;
