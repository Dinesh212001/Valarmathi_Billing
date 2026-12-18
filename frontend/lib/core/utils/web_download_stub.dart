import 'dart:typed_data';

/// Triggers a browser file download on web; no-op on non-web platforms.
void downloadWebBytes(Uint8List bytes, String mimeType, String fileName) {}

/// Opens HTML content in a new browser tab on web; returns false elsewhere.
bool openWebHtmlInNewTab(
  List<int> contentBytes,
  String mimeType, {
  Duration? revokeAfter,
}) =>
    false;
