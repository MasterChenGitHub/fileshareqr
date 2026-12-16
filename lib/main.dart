import 'package:flutter/widgets.dart';

import 'app.dart';
import 'share/folder_picker.dart';
import 'share/share_http_server.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    FileShareApp(picker: const SystemFolderPicker(), server: ShareHttpServer()),
  );
}
