import 'dart:io';

import 'package:path/path.dart' as p;

class ResolvedSharePath {
  const ResolvedSharePath({
    required this.absolutePath,
    required this.isDirectory,
    required this.size,
    required this.modified,
  });

  final String absolutePath;
  final bool isDirectory;
  final int size;
  final DateTime modified;
}

class SharePaths {
  static String decodeRequestPath(String path) {
    if (!path.contains('%')) return path;
    try {
      return Uri.decodeComponent(path);
    } on ArgumentError {
      return path;
    }
  }

  static String? relativeFromRequest({
    required String folderName,
    required String requestPath,
  }) {
    final prefix = '/$folderName';
    if (requestPath == prefix || requestPath == '$prefix/') return '';
    final nested = '$prefix/';
    if (!requestPath.startsWith(nested)) return null;
    var rest = requestPath.substring(nested.length);
    if (rest.endsWith('/')) rest = rest.substring(0, rest.length - 1);
    if (rest.isEmpty) return '';
    final segments = rest.split('/');
    for (final segment in segments) {
      if (segment.isEmpty || segment == '.' || segment == '..') return null;
      if (segment.contains(r'\') || segment.contains('\u0000')) return null;
    }
    return segments.join('/');
  }

  static Future<ResolvedSharePath?> resolve({
    required String canonicalRoot,
    required String relativePosix,
  }) async {
    final segments = relativePosix.isEmpty
        ? const <String>[]
        : relativePosix.split('/');
    final joined = segments.isEmpty
        ? canonicalRoot
        : p.normalize(p.join(canonicalRoot, p.joinAll(segments)));
    if (!isInside(canonicalRoot, joined)) return null;

    final directType = await FileSystemEntity.type(joined, followLinks: false);
    if (directType == FileSystemEntityType.notFound) return null;

    final String canonical;
    try {
      canonical = directType == FileSystemEntityType.link
          ? await Link(joined).resolveSymbolicLinks()
          : await File(joined).resolveSymbolicLinks();
    } catch (_) {
      return null;
    }
    if (!isInside(canonicalRoot, canonical)) return null;

    final followed = await FileSystemEntity.type(canonical);
    if (followed == FileSystemEntityType.notFound ||
        followed == FileSystemEntityType.link) {
      return null;
    }
    final stat = await FileStat.stat(canonical);
    return ResolvedSharePath(
      absolutePath: canonical,
      isDirectory: followed == FileSystemEntityType.directory,
      size: stat.size,
      modified: stat.modified,
    );
  }

  static bool isInside(String root, String candidate) {
    final context = p.context;
    final left = _forCompare(root, context);
    final right = _forCompare(candidate, context);
    if (right == left) return true;
    return right.startsWith('$left${context.separator}');
  }

  static String _forCompare(String raw, p.Context context) {
    var value = context.normalize(raw);
    if (context.style == p.Style.windows) value = value.toLowerCase();
    while (value.length > 1 && (value.endsWith('/') || value.endsWith(r'\'))) {
      value = value.substring(0, value.length - 1);
    }
    return value;
  }
}
