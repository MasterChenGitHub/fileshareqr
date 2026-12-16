import 'package:fileshareqr/share/share_link.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('normalize accepts a cdn link and adds https when needed', () {
    expect(
      normalizeShareLink('https://cdn.example.com/a.zip'),
      'https://cdn.example.com/a.zip',
    );
    expect(
      normalizeShareLink('  cdn.example.com/reports/a.zip '),
      'https://cdn.example.com/reports/a.zip',
    );
    expect(normalizeShareLink('http://192.168.1.20/file'), isNotNull);
    expect(normalizeShareLink('notaurl'), isNull);
    expect(normalizeShareLink('ftp://cdn.example.com/a.zip'), isNull);
    expect(normalizeShareLink(''), isNull);
  });

  test('link qr title and file name come from the url', () {
    expect(
      linkQrTitle('https://cdn.example.com/reports/a.zip'),
      'cdn.example.com',
    );
    expect(
      linkQrFileName('https://cdn.example.com/reports/a.zip'),
      'a.zip.png',
    );
    expect(linkQrFileName('https://cdn.example.com/a:b.zip'), 'a_b.zip.png');
  });
}
