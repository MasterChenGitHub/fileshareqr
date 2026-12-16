import 'package:equatable/equatable.dart';

import 'share_session.dart';

sealed class ShareState extends Equatable {
  const ShareState();

  @override
  List<Object?> get props => [];
}

final class ShareIdle extends ShareState {
  const ShareIdle({this.notice = ''});

  final String notice;

  @override
  List<Object?> get props => [notice];
}

/// A QR code for one link. Nothing is being served, so there is no log.
final class ShareLinkQr extends ShareState {
  const ShareLinkQr(this.url);

  final String url;

  @override
  List<Object?> get props => [url];
}

final class ShareStarting extends ShareState {
  const ShareStarting(this.diskPath);

  final String diskPath;

  @override
  List<Object?> get props => [diskPath];
}

final class ShareLogEntry extends Equatable {
  const ShareLogEntry({required this.client, required this.fileName});

  final String client;
  final String fileName;

  String get line => '$client 下载 $fileName';

  @override
  List<Object?> get props => [client, fileName];
}

final class ShareServing extends ShareState {
  const ShareServing({
    required this.session,
    this.notice = '',
    this.noticeId = 0,
    this.log = const [],
  });

  final ShareSession session;
  final String notice;
  final int noticeId;
  final List<ShareLogEntry> log;

  @override
  List<Object?> get props => [session, notice, noticeId, log];
}

final class ShareFailure extends ShareState {
  const ShareFailure(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}
