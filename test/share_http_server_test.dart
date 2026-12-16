import 'dart:convert';
import 'dart:io';

import 'package:fileshareqr/share/client_label.dart';
import 'package:fileshareqr/share/lan_address.dart';
import 'package:fileshareqr/share/share_http_server.dart';
import 'package:fileshareqr/share/share_paths.dart';
import 'package:fileshareqr/share/share_url.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  test('device label prefers a name and otherwise keeps the address', () {
    expect(displayClient('10.0.0.8', '客厅的 iPhone.local'), '客厅的 iPhone');
    expect(displayClient('192.168.1.20', null), '192.168.1.20');
    expect(displayClient('192.168.1.20', '192.168.1.20'), '192.168.1.20');
    expect(displayClient('', 'phone'), '未知设备');
  });

  test('wifi addresses outrank public and link-local addresses', () {
    expect(
      scoreLanCandidate('en0', '192.168.1.23') >
          scoreLanCandidate('en1', '8.8.8.8'),
      isTrue,
    );
    expect(scoreLanCandidate('utun0', '169.254.1.1'), 10);
  });

  test('share url keeps the folder name and a trailing slash', () {
    expect(
      buildShareUrl(address: '192.168.1.23', port: 8080, folderName: '项目资料'),
      'http://192.168.1.23:8080/%E9%A1%B9%E7%9B%AE%E8%B5%84%E6%96%99/',
    );
  });

  test('request paths stay inside the shared folder', () {
    expect(
      SharePaths.relativeFromRequest(folderName: '项目资料', requestPath: '/项目资料/'),
      '',
    );
    expect(
      SharePaths.relativeFromRequest(
        folderName: '项目资料',
        requestPath: '/项目资料/合同/说明.txt',
      ),
      '合同/说明.txt',
    );
    expect(
      SharePaths.relativeFromRequest(
        folderName: '项目资料',
        requestPath: '/项目资料/../secret',
      ),
      isNull,
    );
    expect(SharePaths.isInside('/tmp/root', '/tmp/root/合同'), isTrue);
    expect(SharePaths.isInside('/tmp/root', '/tmp/rootish'), isFalse);
  });

  test('phone can list a folder and download a file', () async {
    final root = await Directory.systemTemp.createTemp('fileshareqr');
    addTearDown(() => root.delete(recursive: true));
    await File(p.join(root.path, '说明.txt')).writeAsString('hello file');
    await File(p.join(root.path, '<note>.txt')).writeAsString('note');
    await Directory(p.join(root.path, '合同')).create();
    await File(p.join(root.path, '合同', '报价.txt')).writeAsString('quote');
    final outside = await Directory.systemTemp.createTemp('fileshareqr-out');
    addTearDown(() => outside.delete(recursive: true));
    await File(p.join(outside.path, 'secret.txt')).writeAsString('secret');
    await Link(p.join(root.path, 'leak')).create(outside.path);

    final server = ShareHttpServer(
      bindAddress: InternetAddress.loopbackIPv4,
      preferredPort: 0,
    );
    addTearDown(server.stop);
    final session = await server.start(root.path);
    final client = HttpClient();
    addTearDown(client.close);
    final seen = <ShareDownload>[];
    final subscription = server.downloads.listen(seen.add);
    addTearDown(subscription.cancel);

    final listing = await _get(client, session.url);
    expect(listing.status, 200);
    expect(listing.contentType, contains('text/html'));
    expect(listing.body, contains('<meta charset="utf-8">'));
    expect(listing.body, contains('说明.txt'));
    expect(listing.body, contains('合同/'));
    expect(listing.body, isNot(contains('secret.txt')));
    expect(listing.body, isNot(contains('leak')));
    expect(listing.body, contains('&lt;note&gt;.txt'));
    expect(seen, isEmpty);

    final fileUrl = session.url + Uri.encodeComponent('说明.txt');
    final file = await _get(client, fileUrl);
    expect(file.status, 200);
    expect(file.body, 'hello file');
    expect(file.disposition, contains("filename*=UTF-8''"));
    expect(file.disposition, contains(Uri.encodeComponent('说明.txt')));
    expect(seen, hasLength(1));
    expect(seen.single.address, '127.0.0.1');
    expect(seen.single.fileName, '说明.txt');

    final nested = await _get(
      client,
      '${session.url}${Uri.encodeComponent('合同')}/',
    );
    expect(nested.status, 200);
    expect(nested.body, contains('报价.txt'));
    expect(nested.body, contains('上级目录'));

    final escaped = await _get(
      client,
      '${session.url}${Uri.encodeComponent('leak')}/secret.txt',
    );
    expect(escaped.status, 404);

    final bare = session.url.substring(0, session.url.length - 1);
    final redirected = await _get(client, bare, followRedirects: false);
    expect(redirected.status, 302);
    expect(redirected.location, endsWith('/'));
  });

  test('empty folder page says the folder is empty', () async {
    final root = await Directory.systemTemp.createTemp('fileshareqr-empty');
    addTearDown(() => root.delete(recursive: true));
    final server = ShareHttpServer(
      bindAddress: InternetAddress.loopbackIPv4,
      preferredPort: 0,
    );
    addTearDown(server.stop);
    final session = await server.start(root.path);
    final client = HttpClient();
    addTearDown(client.close);
    final listing = await _get(client, session.url);
    expect(listing.body, contains('这个文件夹是空的'));
  });
}

class _Response {
  const _Response({
    required this.status,
    required this.body,
    required this.contentType,
    required this.disposition,
    required this.location,
  });

  final int status;
  final String body;
  final String contentType;
  final String disposition;
  final String location;
}

Future<_Response> _get(
  HttpClient client,
  String url, {
  bool followRedirects = true,
}) async {
  final request = await client.getUrl(Uri.parse(url));
  request.followRedirects = followRedirects;
  final response = await request.close();
  final body = await response.transform(utf8.decoder).join();
  return _Response(
    status: response.statusCode,
    body: body,
    contentType: response.headers.contentType?.mimeType ?? '',
    disposition: response.headers.value(HttpHeaders.contentDisposition) ?? '',
    location: response.headers.value(HttpHeaders.locationHeader) ?? '',
  );
}
