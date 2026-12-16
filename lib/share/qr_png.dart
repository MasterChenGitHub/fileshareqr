import 'dart:io';
import 'dart:typed_data';

import 'package:qr_flutter/qr_flutter.dart';

String qrPngFileName(String folderName) {
  final cleaned = folderName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
  final base = cleaned.isEmpty ? 'share' : cleaned;
  return '$base.png';
}

/// Renders [data] as a PNG with the same error correction as the on-screen code.
Uint8List qrPngBytes(String data) {
  final code = QrCode.fromData(
    data: data,
    errorCorrectLevel: QrErrorCorrectLevel.M,
  );
  final image = QrImage(code);
  const modulePx = 12;
  const quiet = 4;
  final count = image.moduleCount;
  final size = (count + quiet * 2) * modulePx;
  final raw = BytesBuilder(copy: false);
  for (var y = 0; y < size; y++) {
    raw.addByte(0);
    final moduleY = y ~/ modulePx - quiet;
    for (var x = 0; x < size; x++) {
      final moduleX = x ~/ modulePx - quiet;
      final dark =
          moduleX >= 0 &&
          moduleY >= 0 &&
          moduleX < count &&
          moduleY < count &&
          image.isDark(moduleY, moduleX);
      raw.add(dark ? const [0x1C, 0x19, 0x17] : const [0xFF, 0xFF, 0xFF]);
    }
  }
  final compressed = ZLibEncoder().convert(raw.toBytes());
  return _png(size, size, compressed);
}

Uint8List _png(int width, int height, List<int> zlibData) {
  final out = BytesBuilder(copy: false);
  out.add(const [137, 80, 78, 71, 13, 10, 26, 10]);
  out.add(_chunk('IHDR', [..._u32(width), ..._u32(height), 8, 2, 0, 0, 0]));
  out.add(_chunk('IDAT', zlibData));
  out.add(_chunk('IEND', const []));
  return out.toBytes();
}

Uint8List _chunk(String type, List<int> data) {
  final typeBytes = type.codeUnits;
  final crc = _crc32([...typeBytes, ...data]);
  return Uint8List.fromList([
    ..._u32(data.length),
    ...typeBytes,
    ...data,
    ..._u32(crc),
  ]);
}

List<int> _u32(int value) => [
  (value >> 24) & 0xff,
  (value >> 16) & 0xff,
  (value >> 8) & 0xff,
  value & 0xff,
];

int _crc32(List<int> data) {
  var crc = 0xffffffff;
  for (final byte in data) {
    crc ^= byte;
    for (var bit = 0; bit < 8; bit++) {
      if ((crc & 1) != 0) {
        crc = 0xedb88320 ^ (crc >> 1);
      } else {
        crc >>= 1;
      }
    }
  }
  return (crc ^ 0xffffffff) & 0xffffffff;
}
