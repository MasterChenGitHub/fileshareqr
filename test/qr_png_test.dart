import 'package:fileshareqr/share/qr_png.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('qr png starts with a png header', () {
    final bytes = qrPngBytes('http://192.168.1.23:8080/项目资料/');
    expect(bytes.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);
    expect(String.fromCharCodes(bytes.sublist(12, 16)), 'IHDR');
  });

  test('png file name keeps the folder and a png suffix', () {
    expect(qrPngFileName('项目资料'), '项目资料.png');
    expect(qrPngFileName('a/b:c'), 'a_b_c.png');
    expect(qrPngFileName('   '), 'share.png');
  });
}
