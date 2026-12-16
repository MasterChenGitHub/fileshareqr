import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path/path.dart' as p;

import 'client_label.dart';
import 'folder_picker.dart';
import 'share_event.dart';
import 'share_http_server.dart';
import 'share_link.dart';
import 'share_session.dart';
import 'share_start_exception.dart';
import 'share_state.dart';

class ShareBloc extends Bloc<ShareEvent, ShareState> {
  ShareBloc({
    required this.picker,
    required this.server,
    this.clientLabel = lookupClientLabel,
  }) : super(const ShareIdle()) {
    on<SelectFolderPressed>(_onPick, transformer: droppable());
    on<ChangeFolderPressed>(_onPick, transformer: droppable());
    on<StopSharingPressed>(_onStop, transformer: droppable());
    on<CreateLinkQrPressed>(_onCreateLink, transformer: droppable());
    on<DownloadNoted>(_onDownload, transformer: sequential());
    _downloads = server.downloads.listen((download) {
      add(
        DownloadNoted(address: download.address, fileName: download.fileName),
      );
    });
  }

  final FolderPicker picker;
  final ShareServer server;
  final Future<String> Function(String address) clientLabel;
  ShareSession? _session;
  var _noticeId = 0;
  List<ShareLogEntry> _log = const [];
  late final StreamSubscription<ShareDownload> _downloads;

  Future<void> _onPick(ShareEvent event, Emitter<ShareState> emit) async {
    final path = await picker.pickDirectory();
    if (path == null || emit.isDone) return;

    emit(ShareStarting(p.normalize(path)));
    try {
      final session = await server.start(path);
      _session = session;
      _log = const [];
      if (emit.isDone) return;
      emit(ShareServing(session: session));
    } on ShareStartException catch (error) {
      if (emit.isDone) return;
      final kept = _session;
      if (kept != null && server.isRunning) {
        _noticeId += 1;
        emit(
          ShareServing(
            session: kept,
            notice: error.message,
            noticeId: _noticeId,
            log: _log,
          ),
        );
        return;
      }
      _session = null;
      emit(ShareFailure(error.message));
    } catch (_) {
      if (emit.isDone) return;
      _session = null;
      emit(const ShareFailure('无法启动分享。'));
    }
  }

  Future<void> _onCreateLink(
    CreateLinkQrPressed event,
    Emitter<ShareState> emit,
  ) async {
    final url = normalizeShareLink(event.raw);
    if (url == null) {
      if (state is! ShareIdle || emit.isDone) return;
      emit(const ShareIdle(notice: invalidShareLinkMessage));
      return;
    }
    await server.stop();
    _session = null;
    _log = const [];
    if (emit.isDone) return;
    emit(ShareLinkQr(url));
  }

  Future<void> _onStop(
    StopSharingPressed event,
    Emitter<ShareState> emit,
  ) async {
    await server.stop();
    _session = null;
    _log = const [];
    if (emit.isDone) return;
    emit(const ShareIdle());
  }

  Future<void> _onDownload(
    DownloadNoted event,
    Emitter<ShareState> emit,
  ) async {
    if (state is! ShareServing) return;
    final client = await clientLabel(event.address);
    if (emit.isDone || state is! ShareServing) return;
    final serving = state as ShareServing;
    _log = [
      ShareLogEntry(client: client, fileName: event.fileName),
      ..._log,
    ].take(100).toList();
    emit(
      ShareServing(
        session: serving.session,
        notice: serving.notice,
        noticeId: serving.noticeId,
        log: _log,
      ),
    );
  }

  @override
  Future<void> close() async {
    await _downloads.cancel();
    await server.stop();
    return super.close();
  }
}
