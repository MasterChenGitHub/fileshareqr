import 'qr_png.dart';

const invalidShareLinkMessage = '请输入有效的链接，以 http:// 或 https:// 开头。';

/// An http(s) URL suitable for a QR code, or null when [input] is not one.
///
/// A host without a scheme, such as a CDN path, is treated as https.
String? normalizeShareLink(String input) {
  var text = input.trim();
  if (text.isEmpty || text.contains(RegExp(r'\s'))) return null;
  if (!text.contains('://')) text = 'https://$text';
  final uri = Uri.tryParse(text);
  if (uri == null) return null;
  if (uri.scheme != 'http' && uri.scheme != 'https') return null;
  if (!_usableHost(uri.host)) return null;
  return uri.toString();
}

bool _usableHost(String host) {
  if (host.isEmpty) return false;
  if (host == 'localhost') return true;
  return host.contains('.');
}

String linkQrTitle(String url) {
  final host = Uri.tryParse(url)?.host ?? '';
  return host.isEmpty ? '链接' : host;
}

String linkQrFileName(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null) return qrPngFileName('');
  final segments = uri.pathSegments.where((part) => part.isNotEmpty).toList();
  final base = segments.isEmpty ? uri.host : segments.last;
  return qrPngFileName(base);
}
