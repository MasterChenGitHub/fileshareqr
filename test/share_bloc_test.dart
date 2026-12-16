import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:fileshareqr/share/folder_picker.dart';
import 'package:fileshareqr/share/share_bloc.dart';
import 'package:fileshareqr/share/share_event.dart';
import 'package:fileshareqr/share/share_link.dart';
import 'package:fileshareqr/share/share_http_server.dart';
import 'package:fileshareqr/share/share_session.dart';
import 'package:fileshareqr/share/share_start_exception.dart';
import 'package:fileshareqr/share/share_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  blocTest<ShareBloc, ShareState>(
    'selecting a folder starts sharing',
    build: () => ShareBloc(
      picker: _Picker(['/Users/chen/Documents/项目资料']),
      server: _Server(),
    ),
    act: (bloc) => bloc.add(const SelectFolderPressed()),
    expect: () => [
      ShareStarting(p.normalize('/Users/chen/Documents/项目资料')),
      const ShareServing(
        session: ShareSession(
          folderName: '项目资料',
          diskPath: '/Users/chen/Documents/项目资料',
          url: 'http://192.168.1.23:8080/项目资料/',
        ),
      ),
    ],
  );

  blocTest<ShareBloc, ShareState>(
    'cancelling the picker leaves the idle screen',
    build: () => ShareBloc(picker: _Picker([null]), server: _Server()),
    act: (bloc) => bloc.add(const SelectFolderPressed()),
    expect: () => const <ShareState>[],
  );

  blocTest<ShareBloc, ShareState>(
    'stopping the server returns to idle',
    build: () => ShareBloc(
      picker: _Picker(['/Users/chen/Downloads']),
      server: _Server(),
    ),
    act: (bloc) async {
      bloc.add(const SelectFolderPressed());
      await bloc.stream.firstWhere((state) => state is ShareServing);
      bloc.add(const StopSharingPressed());
    },
    expect: () => [
      ShareStarting(p.normalize('/Users/chen/Downloads')),
      const ShareServing(
        session: ShareSession(
          folderName: 'Downloads',
          diskPath: '/Users/chen/Downloads',
          url: 'http://192.168.1.23:8080/Downloads/',
        ),
      ),
      const ShareIdle(),
    ],
  );

  blocTest<ShareBloc, ShareState>(
    'cancelling a folder change keeps the current share',
    build: () => ShareBloc(
      picker: _Picker(['/Users/chen/Documents/项目资料', null]),
      server: _Server(),
    ),
    act: (bloc) async {
      bloc.add(const SelectFolderPressed());
      await bloc.stream.firstWhere((state) => state is ShareServing);
      bloc.add(const ChangeFolderPressed());
    },
    expect: () => [
      ShareStarting(p.normalize('/Users/chen/Documents/项目资料')),
      const ShareServing(
        session: ShareSession(
          folderName: '项目资料',
          diskPath: '/Users/chen/Documents/项目资料',
          url: 'http://192.168.1.23:8080/项目资料/',
        ),
      ),
    ],
  );

  blocTest<ShareBloc, ShareState>(
    'a failed folder change keeps the running share and reports the error',
    build: () => ShareBloc(
      picker: _Picker(['/Users/chen/Documents/项目资料', '/tmp/missing']),
      server: _Server(),
    ),
    act: (bloc) async {
      bloc.add(const SelectFolderPressed());
      await bloc.stream.firstWhere((state) => state is ShareServing);
      bloc.add(const ChangeFolderPressed());
    },
    expect: () => [
      ShareStarting(p.normalize('/Users/chen/Documents/项目资料')),
      const ShareServing(
        session: ShareSession(
          folderName: '项目资料',
          diskPath: '/Users/chen/Documents/项目资料',
          url: 'http://192.168.1.23:8080/项目资料/',
        ),
      ),
      ShareStarting(p.normalize('/tmp/missing')),
      const ShareServing(
        session: ShareSession(
          folderName: '项目资料',
          diskPath: '/Users/chen/Documents/项目资料',
          url: 'http://192.168.1.23:8080/项目资料/',
        ),
        notice: '文件夹不存在或已被移动。',
        noticeId: 1,
      ),
    ],
  );

  test('stopping calls the server stop method', () async {
    final server = _Server();
    final bloc = ShareBloc(
      picker: _Picker(['/Users/chen/Downloads']),
      server: server,
    );
    bloc.add(const SelectFolderPressed());
    await bloc.stream.firstWhere((state) => state is ShareServing);
    bloc.add(const StopSharingPressed());
    await bloc.stream.firstWhere((state) => state is ShareIdle);
    expect(server.stopCount, 1);
    await bloc.close();
    expect(server.stopCount, 2);
  });

  test('a download shows a device name, or the address alone', () async {
    final server = _Server();
    final bloc = ShareBloc(
      picker: _Picker(['/Users/chen/Documents/项目资料']),
      server: server,
      clientLabel: (address) async =>
          address == '10.0.0.8' ? '客厅的 iPhone' : address,
    );
    bloc.add(const SelectFolderPressed());
    await bloc.stream.firstWhere((state) => state is ShareServing);
    server.noteDownload(
      const ShareDownload(address: '10.0.0.8', fileName: '说明.txt'),
    );
    server.noteDownload(
      const ShareDownload(address: '192.168.1.20', fileName: '合同/报价.txt'),
    );
    final serving = await bloc.stream.firstWhere(
      (state) => state is ShareServing && state.log.length == 2,
    );
    final log = (serving as ShareServing).log;
    expect(log.first.line, '192.168.1.20 下载 合同/报价.txt');
    expect(log.last.line, '客厅的 iPhone 下载 说明.txt');
    await bloc.close();
  });

  blocTest<ShareBloc, ShareState>(
    'a file link replaces folder sharing with a qr and stops the server',
    build: () => ShareBloc(
      picker: _Picker(['/Users/chen/Documents/项目资料']),
      server: _heldServer = _Server(),
    ),
    act: (bloc) async {
      bloc.add(const SelectFolderPressed());
      await bloc.stream.firstWhere((state) => state is ShareServing);
      bloc.add(const CreateLinkQrPressed('https://cdn.example.com/a.zip'));
      await bloc.stream.firstWhere((state) => state is ShareLinkQr);
      expect(_heldServer.isRunning, isFalse);
      expect(_heldServer.stopCount, 1);
    },
    expect: () => [
      ShareStarting(p.normalize('/Users/chen/Documents/项目资料')),
      const ShareServing(
        session: ShareSession(
          folderName: '项目资料',
          diskPath: '/Users/chen/Documents/项目资料',
          url: 'http://192.168.1.23:8080/项目资料/',
        ),
      ),
      const ShareLinkQr('https://cdn.example.com/a.zip'),
    ],
  );

  blocTest<ShareBloc, ShareState>(
    'a bad link stays on the idle screen',
    build: () => ShareBloc(picker: _Picker([null]), server: _Server()),
    act: (bloc) => bloc.add(const CreateLinkQrPressed('notaurl')),
    expect: () => [const ShareIdle(notice: invalidShareLinkMessage)],
  );
}

late _Server _heldServer;

class _Picker implements FolderPicker {
  _Picker(this.paths);

  final List<String?> paths;
  var index = 0;

  @override
  Future<String?> pickDirectory() async {
    final path = paths[index];
    index += 1;
    return path;
  }
}

class _Server implements ShareServer {
  ShareSession? current;
  var stopCount = 0;
  final _downloads = StreamController<ShareDownload>.broadcast();

  void noteDownload(ShareDownload download) => _downloads.add(download);

  @override
  Stream<ShareDownload> get downloads => _downloads.stream;

  @override
  bool get isRunning => current != null;

  @override
  Future<ShareSession> start(String directoryPath) async {
    final normalized = p.normalize(directoryPath);
    if (p.basename(normalized) == 'missing') {
      throw const ShareStartException('文件夹不存在或已被移动。');
    }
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
