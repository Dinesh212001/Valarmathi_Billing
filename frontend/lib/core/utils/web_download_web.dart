// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'dart:typed_data';

/// Triggers a browser file download for [bytes] with [mimeType] and [fileName].
void downloadWebBytes(Uint8List bytes, String mimeType, String fileName) {
  final blob = html.Blob([bytes], mimeType);
  final downloadUrl = html.Url.createObjectUrlFromBlob(blob);
  final anchor = html.AnchorElement(href: downloadUrl)
    ..download = fileName
    ..style.display = 'none';

  html.document.body?.children.add(anchor);
  anchor.click();
  anchor.remove();
  html.Url.revokeObjectUrl(downloadUrl);
}

/// Opens [contentBytes] (UTF-8 HTML bytes or string) in a new tab via a Blob URL.
/// Returns `false` if the browser blocked the pop-up.
bool openWebHtmlInNewTab(
  List<int> contentBytes,
  String mimeType, {
  Duration? revokeAfter,
}) {
  final blob = html.Blob([contentBytes], mimeType);
  final url = html.Url.createObjectUrlFromBlob(blob);
  html.window.open(url, '_blank');

  if (revokeAfter != null) {
    Future.delayed(revokeAfter, () {
      html.Url.revokeObjectUrl(url);
    });
  }
  return true;
}
