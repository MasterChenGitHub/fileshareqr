import 'package:fileshareqr/app.dart';
import 'package:flutter/material.dart';
import 'package:fileshareqr/share/folder_picker.dart';
import 'package:fileshareqr/share/share_http_server.dart';
import 'package:fileshareqr/share/share_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  testWidgets('choose, change, and stop sharing from the page', (tester) async {
    await tester.binding.setSurfaceSize(const Size(440, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final picker = _Picker([
      '/Users/chen/Documents/项目资料',
      '/Users/chen/Downloads',
    ]);
    final server = _Server();
    await tester.pumpWidget(FileShareApp(picker: picker, server: server));

    expect(find.text('选择文件夹'), findsOneWidget);
    await tester.tap(find.text('选择文件夹'));
    await tester.pumpAndSettle();

    expect(find.text('正在分享'), findsOneWidget);
    expect(find.text('项目资料'), findsOneWidget);
    expect(find.text('http://192.168.1.23:8080/项目资料/'), findsOneWidget);
    expect(find.text('保存图片'), findsOneWidget);
    expect(server.started, '/Users/chen/Documents/项目资料');

    final qrCard = tester.getSize(find.byKey(const Key('folder-share-card')));
    await tester.tap(find.text('链接'));
    await tester.pumpAndSettle();
    expect(find.text('链接分享'), findsOneWidget);
    expect(find.text('http://192.168.1.23:8080/项目资料/'), findsOneWidget);
    expect(find.text('保存图片'), findsNothing);
    expect(tester.getSize(find.byKey(const Key('folder-share-card'))), qrCard);

    await tester.tap(find.text('二维码'));
    await tester.pumpAndSettle();
    expect(find.text('保存图片'), findsOneWidget);
    expect(tester.getSize(find.byKey(const Key('folder-share-card'))), qrCard);

    await tester.tap(find.text('更换文件夹'));
    await tester.pumpAndSettle();
    expect(find.text('Downloads'), findsOneWidget);
    expect(server.started, '/Users/chen/Downloads');

    await tester.tap(find.text('停止分享'));
    await tester.pumpAndSettle();
    expect(find.text('选择文件夹'), findsOneWidget);
    expect(server.stopCount, 1);
  });

  testWidgets('a file link becomes a qr without a connection log', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(440, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final server = _Server();
    await tester.pumpWidget(
      FileShareApp(picker: _Picker([null]), server: server),
    );

    expect(find.text('文件夹分享'), findsOneWidget);
    expect(find.text('链接二维码'), findsOneWidget);
    expect(find.text('连接日志'), findsNothing);

    await tester.enterText(find.byType(TextField), 'not a link');
    await tester.tap(find.text('生成二维码'));
    await tester.pumpAndSettle();
    expect(find.text('请输入有效的链接，以 http:// 或 https:// 开头。'), findsOneWidget);
    expect(server.started, isNull);

    await tester.enterText(
      find.byType(TextField),
      'cdn.example.com/reports/a.zip',
    );
    await tester.tap(find.text('生成二维码'));
    await tester.pumpAndSettle();

    expect(find.text('cdn.example.com'), findsOneWidget);
    expect(find.text('https://cdn.example.com/reports/a.zip'), findsOneWidget);
    expect(find.text('保存图片'), findsOneWidget);
    expect(find.text('复制链接'), findsOneWidget);
    expect(find.text('连接日志'), findsNothing);
    expect(find.text('正在分享'), findsNothing);
    expect(server.started, isNull);

    await tester.tap(find.text('返回'));
    await tester.pumpAndSettle();
    expect(find.text('选择文件夹'), findsOneWidget);
    expect(find.text('生成二维码'), findsOneWidget);
  });
}

class _Picker implements FolderPicker {
  _Picker(this.paths);

  final List<String?> paths;
  var index = 0;

  @override
  Future<String?> pickDirectory() async => paths[index++];
}

class _Server implements ShareServer {
  String? started;
  var stopCount = 0;
  ShareSession? current;

  @override
  Stream<ShareDownload> get downloads => const Stream.empty();

  @override
  bool get isRunning => current != null;

  @override
  Future<ShareSession> start(String directoryPath) async {
    final normalized = p.normalize(directoryPath);
    started = normalized;
    current = ShareSession(
      folderName: p.basename(normalized),
      diskPath: normalized,
      url: 'http://192.168.1.23:8080/${p.basename(normalized)}/',
    );
    return current!;
  }

  @override
  Future<void> stop() async {
    stopCount += 1;
    current = null;
  }
}
