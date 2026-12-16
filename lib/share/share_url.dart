String sharePath(List<String> segments, {required bool directory}) {
  final encoded = segments.map(Uri.encodeComponent).join('/');
  return '/$encoded${directory ? '/' : ''}';
}

String buildShareUrl({
  required String address,
  required int port,
  required String folderName,
}) {
  return 'http://$address:$port${sharePath([folderName], directory: true)}';
}
