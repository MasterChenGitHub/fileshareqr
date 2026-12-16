import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'share/folder_picker.dart';
import 'share/share_bloc.dart';
import 'share/share_http_server.dart';
import 'share/share_page.dart';

class FileShareApp extends StatelessWidget {
  const FileShareApp({required this.picker, required this.server, super.key});

  final FolderPicker picker;
  final ShareServer server;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ShareBloc(picker: picker, server: server),
      child: MaterialApp(
        title: 'File Share QR',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF065F46),
          ).copyWith(primary: const Color(0xFF065F46), onPrimary: Colors.white),
          useMaterial3: true,
          scaffoldBackgroundColor: const Color(0xFFF5F5F4),
          snackBarTheme: const SnackBarThemeData(
            behavior: SnackBarBehavior.floating,
            backgroundColor: Color(0xFF1C1917),
            contentTextStyle: TextStyle(color: Colors.white),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(10)),
            ),
          ),
        ),
        home: const SharePage(),
      ),
    );
  }
}
