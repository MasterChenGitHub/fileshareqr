sealed class ShareEvent {
  const ShareEvent();
}

/// Idle screen. Opens the folder picker and starts the file server.
final class SelectFolderPressed extends ShareEvent {
  const SelectFolderPressed();
}

/// Serving screen. Opens the folder picker and replaces the shared folder.
final class ChangeFolderPressed extends ShareEvent {
  const ChangeFolderPressed();
}

/// Stops the file server and returns to the idle screen.
final class StopSharingPressed extends ShareEvent {
  const StopSharingPressed();
}

/// Idle screen. Turns one http(s) link into a QR code, without a file server.
final class CreateLinkQrPressed extends ShareEvent {
  const CreateLinkQrPressed(this.raw);

  final String raw;
}

/// A phone finished downloading one file. Added by the bloc, not the page.
final class DownloadNoted extends ShareEvent {
  const DownloadNoted({required this.address, required this.fileName});

  final String address;
  final String fileName;
}
