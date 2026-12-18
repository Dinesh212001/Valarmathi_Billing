// Picks the right HTTP client for the platform:
//   web    -> BrowserClient with cookies enabled (refresh-token cookie)
//   mobile -> normal client
export 'http_client_stub.dart'
    if (dart.library.js_interop) 'http_client_web.dart';
