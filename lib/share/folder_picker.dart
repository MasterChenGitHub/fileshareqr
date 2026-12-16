import 'package:file_selector/file_selector.dart';

abstract class FolderPicker {
  Future<String?> pickDirectory();
}

class SystemFolderPicker implements FolderPicker {
  const SystemFolderPicker();

  @override
  Future<String?> pickDirectory() => getDirectoryPath();
}
