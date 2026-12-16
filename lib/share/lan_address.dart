import 'dart:io';

int scoreLanCandidate(String name, String address) {
  var score = 0;
  if (_isRfc1918(address)) {
    score += 100;
  } else if (_isCgnat(address)) {
    score += 40;
  } else {
    score += 10;
  }
  final lower = name.toLowerCase();
  if (lower.contains('wi-fi') ||
      lower.contains('wifi') ||
      lower.contains('wlan') ||
      lower.contains('wireless') ||
      lower == 'en0') {
    score += 30;
  }
  return score;
}

Future<InternetAddress?> pickLanAddress() async {
  final interfaces = await NetworkInterface.list(
    includeLoopback: false,
    type: InternetAddressType.IPv4,
  );
  InternetAddress? best;
  var bestScore = -1;
  for (final interface in interfaces) {
    for (final address in interface.addresses) {
      if (address.isLoopback || address.address == '0.0.0.0') continue;
      if (address.address.startsWith('169.254.')) continue;
      final score = scoreLanCandidate(interface.name, address.address);
      if (score > bestScore) {
        best = address;
        bestScore = score;
      }
    }
  }
  return best;
}

bool _isRfc1918(String address) {
  final parts = _octets(address);
  if (parts == null) return false;
  if (parts[0] == 10) return true;
  if (parts[0] == 192 && parts[1] == 168) return true;
  if (parts[0] == 172 && parts[1] >= 16 && parts[1] <= 31) return true;
  return false;
}

bool _isCgnat(String address) {
  final parts = _octets(address);
  if (parts == null) return false;
  return parts[0] == 100 && parts[1] >= 64 && parts[1] <= 127;
}

List<int>? _octets(String address) {
  final parts = address.split('.');
  if (parts.length != 4) return null;
  final octets = <int>[];
  for (final part in parts) {
    final value = int.tryParse(part);
    if (value == null || value < 0 || value > 255) return null;
    octets.add(value);
  }
  return octets;
}
