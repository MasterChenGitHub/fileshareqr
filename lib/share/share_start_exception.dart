class ShareStartException implements Exception {
  const ShareStartException(this.message);

  final String message;

  @override
  String toString() => message;
}
