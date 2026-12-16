import 'dart:convert';

import 'share_url.dart';

class ListingEntry {
  const ListingEntry({
    required this.name,
    required this.isDirectory,
    required this.size,
    required this.modified,
  });

  final String name;
  final bool isDirectory;
  final int size;
  final DateTime modified;
}

String renderDirectoryListing({
  required String folderName,
  required String relativePosix,
  required List<ListingEntry> entries,
}) {
  final title = relativePosix.isEmpty
      ? folderName
      : '$folderName/$relativePosix';
  final sorted = [...entries]
    ..sort((a, b) {
      if (a.isDirectory != b.isDirectory) return a.isDirectory ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

  final buffer = StringBuffer()
    ..writeln('<!DOCTYPE html>')
    ..writeln('<html lang="zh-CN">')
    ..writeln('<head>')
    ..writeln('<meta charset="utf-8">')
    ..writeln(
      '<meta name="viewport" content="width=device-width, initial-scale=1">',
    )
    ..writeln('<title>${_escape(title)}</title>')
    ..writeln('<style>')
    ..writeln(
      'body{margin:0;font:16px/1.5 -apple-system,BlinkMacSystemFont,"Segoe UI",sans-serif;color:#1c1917;background:#f5f5f4}',
    )
    ..writeln(
      'header{padding:18px 16px 14px;background:#fff;border-bottom:1px solid #e7e5e4}',
    )
    ..writeln(
      '.kicker{margin:0 0 4px;color:#065f46;font-size:13px;font-weight:600}',
    )
    ..writeln(
      'h1{margin:0;font-size:20px;font-weight:600;word-break:break-all}',
    )
    ..writeln('p{margin:16px;color:#78716c}')
    ..writeln(
      'a{color:inherit;text-decoration:none;display:block;padding:14px 16px}',
    )
    ..writeln('a:active{background:#f5f5f4}')
    ..writeln('li{list-style:none;border-top:1px solid #e7e5e4}')
    ..writeln('ul{margin:12px 0 24px;padding:0;background:#fff}')
    ..writeln('.row{display:flex;justify-content:space-between;gap:12px}')
    ..writeln('.name{min-width:0;overflow-wrap:anywhere}')
    ..writeln('.meta{flex:none;color:#78716c;font-size:13px}')
    ..writeln('</style>')
    ..writeln('</head>')
    ..writeln('<body>')
    ..writeln(
      '<header><p class="kicker">File Share QR</p><h1>${_escape(title)}</h1></header>',
    )
    ..writeln('<ul>');

  if (relativePosix.isNotEmpty) {
    final parent = _parentRelative(relativePosix);
    buffer.writeln(
      '<li><a href="${_href(folderName, parent, null)}">../ 上级目录</a></li>',
    );
  }

  if (sorted.isEmpty && relativePosix.isEmpty) {
    buffer.writeln('<p>这个文件夹是空的</p>');
  }

  for (final entry in sorted) {
    final href = _href(
      folderName,
      relativePosix,
      entry.isDirectory ? '${entry.name}/' : entry.name,
    );
    final label = entry.isDirectory ? '${entry.name}/' : entry.name;
    final meta = entry.isDirectory ? '文件夹' : formatSize(entry.size);
    buffer.writeln(
      '<li><a href="$href"><span class="row"><span class="name">${_escape(label)}</span><span class="meta">${_escape(meta)}</span></span></a></li>',
    );
  }

  buffer
    ..writeln('</ul>')
    ..writeln('</body>')
    ..writeln('</html>');
  return buffer.toString();
}

String formatSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  const units = ['KB', 'MB', 'GB', 'TB'];
  var value = bytes / 1024;
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit += 1;
  }
  return '${value.toStringAsFixed(1)} ${units[unit]}';
}

String contentDispositionAttachment(String filename) {
  final encoded = Uri.encodeComponent(filename);
  return 'attachment; filename="${_asciiFallback(filename)}"; filename*=UTF-8\'\'$encoded';
}

String _href(String folderName, String relativePosix, String? name) {
  final segments = <String>[
    folderName,
    ...relativePosix.split('/').where((segment) => segment.isNotEmpty),
  ];
  var directory = name == null;
  if (name != null && name.endsWith('/')) {
    segments.add(name.substring(0, name.length - 1));
    directory = true;
  } else if (name != null) {
    segments.add(name);
  }
  return sharePath(segments, directory: directory);
}

String _parentRelative(String relativePosix) {
  final segments = relativePosix.split('/')..removeLast();
  return segments.join('/');
}

String _asciiFallback(String name) {
  final dot = name.lastIndexOf('.');
  final ext = dot > 0 ? name.substring(dot) : '';
  final extOk = RegExp(r'^\.[A-Za-z0-9]{1,16}$').hasMatch(ext);
  final stem = dot > 0 ? name.substring(0, dot) : name;
  final cleaned = stem.replaceAll(RegExp(r'[^A-Za-z0-9._ -]'), '_');
  final base = cleaned.replaceAll(RegExp(r'^[_. -]+|[_. -]+$'), '');
  return '${base.isEmpty ? 'download' : base}${extOk ? ext : ''}';
}

String _escape(String value) =>
    const HtmlEscape(HtmlEscapeMode.element).convert(value);
