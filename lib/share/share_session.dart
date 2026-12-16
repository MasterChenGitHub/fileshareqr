import 'package:equatable/equatable.dart';

class ShareSession extends Equatable {
  const ShareSession({
    required this.folderName,
    required this.diskPath,
    required this.url,
  });

  final String folderName;
  final String diskPath;
  final String url;

  @override
  List<Object?> get props => [folderName, diskPath, url];
}
