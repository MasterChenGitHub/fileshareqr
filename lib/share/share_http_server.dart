import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:mime/mime.dart';
import 'package:path/path.dart' as p;

import 'directory_listing.dart';
import 'lan_address.dart';
import 'share_paths.dart';
import 'share_session.dart';
import 'share_start_exception.dart';
import 'share_url.dart';

class ShareDownload {
  const ShareDownload({required this.address, required this.fileName});

  final String address;
  final String fileName;
}

abstract class ShareServer {
  bool get isRunning;

  Stream<ShareDownload> get downloads;

  Future<ShareSession> start(String directoryPath);

  Future<void> stop();
}

class ShareHttpServer implements ShareServer {
  ShareHttpServer({this.bindAddress, this.preferredPort = 8080});

  /// Used by tests. Production leaves this null and picks a LAN address.
  final InternetAddress? bindAddress;
  final int preferredPort;

  HttpServer? _server;
  String? _canonicalRoot;
  String? _folderName;
  final _downloadEvents = StreamController<ShareDownload>.broadcast();

  @override
  bool get isRunning => _server != null;

  @override
  Stream<ShareDownload> get downloads => _downloadEvents.stream;

  @override
  Future<ShareSession> start(String directoryPath) async {
    final prepared = await _prepare(directoryPath);
    final address = bindAddress ?? await pickLanAddress();
    if (address == null) {
      throw const ShareStartException('没有可用的局域网 IPv4 地址。请连接 Wi-Fi 或以太网后再试。');
    }

    await stop();
    final server = await _bind(address, preferredPort);
    _server = server;
    _canonicalRoot = prepared.canonicalRoot;
    _folderName = prepared.folderName;
    server.listen(_onRequest);

    return ShareSession(
      folderName: prepared.folderName,
      diskPath: prepared.diskPath,
      url: buildShareUrl(
        address: address.address,
        port: server.port,
        folderName: prepared.folderName,
      ),
    );
  }

  @override
  Future<void> stop() async {
    final server = _server;
    _server = null;
    _canonicalRoot = null;
    _folderName = null;
    await server?.close(force: true);
  }

  Future<_Prepared> _prepare(String directoryPath) async {
    final normalized = p.normalize(directoryPath);
    final name = p.basename(normalized);
    if (name.isEmpty || name == '.' || name == '..') {
      throw const ShareStartException('不能分享这个位置，请选择一个具体文件夹。');
    }
    final directory = Directory(normalized);
    if (!await directory.exists()) {
      throw const ShareStartException('文件夹不存在或已被移动。');
    }
    final String canonical;
    try {
      canonical = await directory.resolveSymbolicLinks();
    } catch (_) {
      throw const ShareStartException('无法读取该文件夹。请重新选择，并在系统提示中允许访问。');
    }
    try {
      await Directory(canonical).list(followLinks: false).take(1).toList();
    } on FileSystemException {
      throw const ShareStartException('无法读取该文件夹。请重新选择，并在系统提示中允许访问。');
    }
    return _Prepared(
      folderName: name,
      diskPath: normalized,
      canonicalRoot: canonical,
    );
  }

  Future<HttpServer> _bind(InternetAddress address, int preferredPort) async {
    if (preferredPort == 0) return HttpServer.bind(address, 0);
    for (var port = preferredPort; port < preferredPort + 30; port++) {
      try {
        return await HttpServer.bind(address, port);
      } on SocketException catch (error) {
        if (_isAddressInUse(error)) continue;
        throw const ShareStartException('无法启动服务。');
      }
    }
    throw ShareStartException('从 $preferredPort 起连续 30 个端口都被占用，无法启动服务。');
  }

  Future<void> _onRequest(HttpRequest request) async {
    final response = request.response;
    try {
      response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
      response.headers.set('x-content-type-options', 'nosniff');
      final root = _canonicalRoot;
      final folderName = _folderName;
      if (root == null || folderName == null) {
        response.statusCode = HttpStatus.notFound;
        await response.close();
        return;
      }
      if (request.method != 'GET' && request.method != 'HEAD') {
        response.statusCode = HttpStatus.methodNotAllowed;
        await response.close();
        return;
      }

      final path = SharePaths.decodeRequestPath(request.uri.path);
      if (path == '/$folderName') {
        await _redirect(response, _location(folderName, ''));
        return;
      }
      final relative = SharePaths.relativeFromRequest(
        folderName: folderName,
        requestPath: path,
      );
      if (relative == null) {
        response.statusCode = HttpStatus.notFound;
        await response.close();
        return;
      }
      final resolved = await SharePaths.resolve(
        canonicalRoot: root,
        relativePosix: relative,
      );
      if (resolved == null) {
        response.statusCode = HttpStatus.notFound;
        await response.close();
        return;
      }
      if (resolved.isDirectory) {
        if (!path.endsWith('/')) {
          await _redirect(response, _location(folderName, relative));
          return;
        }
        await _sendListing(
          request,
          root: root,
          folderName: folderName,
          relative: relative,
          directoryPath: resolved.absolutePath,
        );
        return;
      }
      await _sendFile(request, resolved, displayName: relative);
    } catch (_) {
      try {
        response.statusCode = HttpStatus.internalServerError;
        await response.close();
      } catch (_) {}
    }
  }

  Future<void> _sendListing(
    HttpRequest request, {
    required String root,
    required String folderName,
    required String relative,
    required String directoryPath,
  }) async {
    final entries = <ListingEntry>[];
    await for (final entity in Directory(
      directoryPath,
    ).list(followLinks: false)) {
      final name = p.basename(entity.path);
      final childRelative = relative.isEmpty ? name : '$relative/$name';
      final resolved = await SharePaths.resolve(
        canonicalRoot: root,
        relativePosix: childRelative,
      );
      if (resolved == null) continue;
      entries.add(
        ListingEntry(
          name: name,
          isDirectory: resolved.isDirectory,
          size: resolved.size,
          modified: resolved.modified,
        ),
      );
    }
    final html = renderDirectoryListing(
      folderName: folderName,
      relativePosix: relative,
      entries: entries,
    );
    final body = utf8.encode(html);
    final response = request.response;
    response.headers.contentType = ContentType(
      'text',
      'html',
      charset: 'utf-8',
    );
    response.headers.contentLength = body.length;
    if (request.method != 'HEAD') response.add(body);
    await response.close();
  }

  Future<void> _sendFile(
    HttpRequest request,
    ResolvedSharePath file, {
    required String displayName,
  }) async {
    final name = p.basename(file.absolutePath);
    final response = request.response;
    response.headers.contentType = ContentType.parse(_contentType(name));
    response.headers.contentLength = file.size;
    response.headers.set(
      HttpHeaders.contentDisposition,
      contentDispositionAttachment(name),
    );
    if (request.method == 'HEAD') {
      await response.close();
      return;
    }
    await response.addStream(File(file.absolutePath).openRead());
    await response.close();
    final shown = displayName.isEmpty ? name : displayName;
    _downloadEvents.add(
      ShareDownload(address: _clientAddress(request), fileName: shown),
    );
  }

  String _clientAddress(HttpRequest request) {
    final raw = request.connectionInfo?.remoteAddress.address;
    if (raw == null || raw.isEmpty) return '';
    const mapped = '::ffff:';
    if (raw.startsWith(mapped)) return raw.substring(mapped.length);
    return raw;
  }

  Future<void> _redirect(HttpResponse response, String location) async {
    response.statusCode = HttpStatus.found;
    response.headers.set(HttpHeaders.locationHeader, location);
    await response.close();
  }

  String _location(String folderName, String relativePosix) {
    return sharePath([
      folderName,
      ...relativePosix.split('/').where((segment) => segment.isNotEmpty),
    ], directory: true);
  }

  String _contentType(String filename) {
    const forced = {
      'text/html',
      'application/xhtml+xml',
      'image/svg+xml',
      'text/xml',
      'application/xml',
      'text/javascript',
      'application/javascript',
    };
    final lookedUp = lookupMimeType(filename) ?? 'application/octet-stream';
    final base = lookedUp.split(';').first.toLowerCase();
    if (forced.contains(base) || base.endsWith('+xml')) {
      return 'application/octet-stream';
    }
    return base;
  }

  bool _isAddressInUse(SocketException error) {
    final code = error.osError?.errorCode;
    return code == 48 ||
        code == 98 ||
        code == 10048 ||
        error.message.toLowerCase().contains('address already in use');
  }
}

class _Prepared {
  const _Prepared({
    required this.folderName,
    required this.diskPath,
    required this.canonicalRoot,
  });

  final String folderName;
  final String diskPath;
  final String canonicalRoot;
}
