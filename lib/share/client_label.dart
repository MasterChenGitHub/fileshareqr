import 'dart:io';

/// Turns a reverse-DNS host into a short device name.
/// An address, an empty answer, or a numeric host stays as the IP address.
String displayClient(String address, String? host) {
  if (address.isEmpty) return '未知设备';
  if (host == null) return address;
  var name = host.trim();
  while (name.endsWith('.')) {
    name = name.substring(0, name.length - 1);
  }
  const localSuffix = '.local';
  if (name.toLowerCase().endsWith(localSuffix) &&
      name.length > localSuffix.length) {
    name = name.substring(0, name.length - localSuffix.length);
  }
  if (name.isEmpty ||
      name == address ||
      InternetAddress.tryParse(name) != null) {
    return address;
  }
  return name;
}

Future<String> lookupClientLabel(String address) async {
  if (address.isEmpty) return '未知设备';
  try {
    final resolved = await InternetAddress(
      address,
    ).reverse().timeout(const Duration(milliseconds: 400));
    return displayClient(address, resolved.host);
  } catch (_) {
    return address;
  }
}
