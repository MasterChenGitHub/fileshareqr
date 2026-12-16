import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path/path.dart' as p;
import 'package:qr_flutter/qr_flutter.dart';

import 'qr_png.dart';
import 'share_bloc.dart';
import 'share_event.dart';
import 'share_link.dart';
import 'share_session.dart';
import 'share_state.dart';

const _ink = Color(0xFF1C1917);
const _muted = Color(0xFF78716C);
const _line = Color(0xFFE7E5E4);
const _green = Color(0xFF065F46);
const _greenWash = Color(0xFFECFDF5);

class SharePage extends StatelessWidget {
  const SharePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ShareBloc, ShareState>(
      listenWhen: (previous, next) {
        return next is ShareServing &&
            next.notice.isNotEmpty &&
            (previous is! ShareServing || previous.noticeId != next.noticeId);
      },
      listener: (context, state) {
        final serving = state as ShareServing;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(serving.notice)));
      },
      builder: (context, state) {
        return Scaffold(
          body: SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: SizedBox(
                  width: double.infinity,
                  height: double.infinity,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
                    child: switch (state) {
                      ShareIdle(:final notice) => _Idle(notice: notice),
                      ShareStarting(:final diskPath) => _Starting(diskPath),
                      ShareServing(:final session, :final log) => _Serving(
                        session: session,
                        log: log,
                      ),
                      ShareLinkQr(:final url) => _LinkQr(url: url),
                      ShareFailure(:final message) => _Failure(message),
                    },
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({this.size = 56});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _LogoMark(size: size),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'File Share QR',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: _ink,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '文件夹或链接',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: _muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Idle extends StatefulWidget {
  const _Idle({this.notice = ''});

  final String notice;

  @override
  State<_Idle> createState() => _IdleState();
}

class _IdleState extends State<_Idle> {
  final _link = TextEditingController();

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  void _createLink() {
    context.read<ShareBloc>().add(CreateLinkQrPressed(_link.text));
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        const _Brand(),
        const SizedBox(height: 22),
        Text(
          '两种方式，选一种。',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: _ink,
          ),
        ),
        const SizedBox(height: 12),
        _ModeCard(
          title: '文件夹分享',
          body: '在局域网里分享一个文件夹。手机扫码后可以浏览目录，点文件即可下载。',
          child: _PrimaryButton(
            label: '选择文件夹',
            onPressed: () =>
                context.read<ShareBloc>().add(const SelectFolderPressed()),
          ),
        ),
        const SizedBox(height: 12),
        _ModeCard(
          title: '链接二维码',
          body: '填入一个文件链接，比如 CDN 地址，只生成二维码。',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _link,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _createLink(),
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: _ink),
                decoration: InputDecoration(
                  hintText: 'https://cdn.example.com/file.zip',
                  hintStyle: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: _muted),
                  filled: true,
                  fillColor: const Color(0xFFFAFAF9),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 14,
                  ),
                  border: _linkBorder(_line),
                  enabledBorder: _linkBorder(_line),
                  focusedBorder: _linkBorder(_green),
                ),
              ),
              if (widget.notice.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  widget.notice,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF9F1239),
                    height: 1.4,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              _PrimaryButton(label: '生成二维码', onPressed: _createLink),
            ],
          ),
        ),
      ],
    );
  }
}

OutlineInputBorder _linkBorder(Color color) {
  return OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: color),
  );
}

class _LinkQr extends StatelessWidget {
  const _LinkQr({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        const Row(
          children: [
            _LogoMark(size: 40),
            SizedBox(width: 12),
            _StatusChip(label: '二维码'),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          linkQrTitle(url),
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: _ink,
            height: 1.25,
          ),
        ),
        const SizedBox(height: 16),
        _QrShare(
          url: url,
          onSave: () => saveQrPngFile(context, url, linkQrFileName(url)),
        ),
        const SizedBox(height: 16),
        _PrimaryButton(
          label: '复制链接',
          onPressed: () => copyShareText(context, url),
        ),
        const SizedBox(height: 8),
        _SecondaryButton(
          label: '返回',
          onPressed: () =>
              context.read<ShareBloc>().add(const StopSharingPressed()),
        ),
        const SizedBox(height: 16),
        Text(
          '扫这个二维码就会打开这条链接。',
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(height: 1.5, color: _muted),
        ),
      ],
    );
  }
}

class _Starting extends StatelessWidget {
  const _Starting(this.diskPath);

  final String diskPath;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Brand(size: 44),
        const SizedBox(height: 36),
        const ClipRRect(
          borderRadius: BorderRadius.all(Radius.circular(99)),
          child: LinearProgressIndicator(
            minHeight: 4,
            color: _green,
            backgroundColor: _line,
          ),
        ),
        const SizedBox(height: 18),
        Text(
          '正在启动分享…',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: _ink,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          p.basename(diskPath),
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: _muted),
        ),
      ],
    );
  }
}

enum _ShareMethod { qr, url }

class _Serving extends StatefulWidget {
  const _Serving({required this.session, required this.log});

  final ShareSession session;
  final List<ShareLogEntry> log;

  @override
  State<_Serving> createState() => _ServingState();
}

class _ServingState extends State<_Serving> {
  var _method = _ShareMethod.qr;

  Future<void> _copyUrl() => copyShareText(context, widget.session.url);

  Future<void> _savePng() => saveQrPngFile(
    context,
    widget.session.url,
    qrPngFileName(widget.session.folderName),
  );

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final log = widget.log;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        Row(
          children: [
            const _LogoMark(size: 40),
            const SizedBox(width: 12),
            const _StatusChip(label: '正在分享'),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          session.folderName,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: _ink,
            height: 1.25,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          session.diskPath,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: _muted),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _MethodButton(
                label: '二维码',
                selected: _method == _ShareMethod.qr,
                onPressed: () => setState(() => _method = _ShareMethod.qr),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _MethodButton(
                label: '链接',
                selected: _method == _ShareMethod.url,
                onPressed: () => setState(() => _method = _ShareMethod.url),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _FolderMethodCard(
          qr: _method == _ShareMethod.qr,
          url: session.url,
          onSave: _savePng,
        ),
        const SizedBox(height: 16),
        _PrimaryButton(label: '复制链接', onPressed: _copyUrl),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _SecondaryButton(
                label: '更换文件夹',
                onPressed: () =>
                    context.read<ShareBloc>().add(const ChangeFolderPressed()),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SecondaryButton(
                label: '停止分享',
                onPressed: () =>
                    context.read<ShareBloc>().add(const StopSharingPressed()),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          '连接日志',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: _ink,
          ),
        ),
        const SizedBox(height: 8),
        DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _line),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: log.isEmpty
                ? Text(
                    '还没有下载',
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: _muted),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final entry in log)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text(
                            entry.line,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: _ink, height: 1.4),
                          ),
                        ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          '手机和电脑连同一个 Wi-Fi。扫二维码，或把链接发到手机浏览器打开。页面列出当前目录，点文件名就会下载。',
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(height: 1.5, color: _muted),
        ),
      ],
    );
  }
}

class _QrShare extends StatelessWidget {
  const _QrShare({required this.url, required this.onSave});

  final String url;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _line),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: QrImageView(
                data: url,
                size: 208,
                backgroundColor: Colors.white,
                eyeStyle: const QrEyeStyle(
                  eyeShape: QrEyeShape.square,
                  color: _ink,
                ),
                dataModuleStyle: const QrDataModuleStyle(
                  dataModuleShape: QrDataModuleShape.square,
                  color: _ink,
                ),
                errorCorrectionLevel: QrErrorCorrectLevel.M,
                semanticsLabel: '分享链接二维码',
              ),
            ),
            const SizedBox(height: 12),
            SelectableText(
              url,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: const Color(0xFF44403C),
                height: 1.45,
              ),
            ),
            const SizedBox(height: 12),
            _SecondaryButton(label: '保存图片', onPressed: onSave),
          ],
        ),
      ),
    );
  }
}

class _FolderMethodCard extends StatelessWidget {
  const _FolderMethodCard({
    required this.qr,
    required this.url,
    required this.onSave,
  });

  final bool qr;
  final String url;
  final VoidCallback onSave;

  static const _codeSize = 208.0;
  static const _footerHeight = 48.0;

  @override
  Widget build(BuildContext context) {
    final urlStyle =
        Theme.of(context).textTheme.bodySmall?.copyWith(
          color: const Color(0xFF44403C),
          height: 1.45,
        ) ??
        const TextStyle(fontSize: 12, height: 1.45, color: Color(0xFF44403C));
    return DecoratedBox(
      key: const Key('folder-share-card'),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _line),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final urlHeight = _textHeight(
              context,
              url,
              urlStyle,
              constraints.maxWidth,
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: _codeSize + 12 + urlHeight,
                  child: qr
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SizedBox(
                              height: _codeSize,
                              child: Center(
                                child: QrImageView(
                                  data: url,
                                  size: _codeSize,
                                  backgroundColor: Colors.white,
                                  eyeStyle: const QrEyeStyle(
                                    eyeShape: QrEyeShape.square,
                                    color: _ink,
                                  ),
                                  dataModuleStyle: const QrDataModuleStyle(
                                    dataModuleShape: QrDataModuleShape.square,
                                    color: _ink,
                                  ),
                                  errorCorrectionLevel: QrErrorCorrectLevel.M,
                                  semanticsLabel: '分享链接二维码',
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            SelectableText(url, style: urlStyle),
                          ],
                        )
                      : _LinkFocus(url: url),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: _footerHeight,
                  child: qr
                      ? _SecondaryButton(label: '保存图片', onPressed: onSave)
                      : const _LinkFootnote(),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _LinkFocus extends StatelessWidget {
  const _LinkFocus({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFFAFAF9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _line),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '链接分享',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: _ink,
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Align(
                alignment: Alignment.topLeft,
                child: SingleChildScrollView(
                  child: SelectableText(
                    url,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: _ink,
                      height: 1.45,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LinkFootnote extends StatelessWidget {
  const _LinkFootnote();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        '复制后发给同一 Wi-Fi 下的手机，用浏览器打开就能下载。',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(color: _muted, height: 1.4),
      ),
    );
  }
}

double _textHeight(
  BuildContext context,
  String text,
  TextStyle style,
  double maxWidth,
) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout(maxWidth: maxWidth);
  return painter.size.height;
}

class _MethodButton extends StatelessWidget {
  const _MethodButton({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return selected
        ? FilledButton(
            onPressed: onPressed,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(40),
              backgroundColor: _green,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              textStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: Text(label),
          )
        : OutlinedButton(
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(40),
              foregroundColor: _ink,
              side: const BorderSide(color: _line),
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              textStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: Text(label),
          );
  }
}

class _Failure extends StatelessWidget {
  const _Failure(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Brand(),
        const SizedBox(height: 24),
        DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _line),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              message,
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(color: _ink, height: 1.5),
            ),
          ),
        ),
        const Spacer(),
        _PrimaryButton(
          label: '选择文件夹',
          onPressed: () =>
              context.read<ShareBloc>().add(const SelectFolderPressed()),
        ),
      ],
    );
  }
}

class _LogoMark extends StatelessWidget {
  const _LogoMark({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/logo.png',
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      semanticLabel: 'File Share QR',
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.title,
    required this.body,
    required this.child,
  });

  final String title;
  final String body;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _line),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: _ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              body,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: _muted, height: 1.45),
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

Future<void> copyShareText(BuildContext context, String text) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (!context.mounted) return;
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(const SnackBar(content: Text('已复制')));
}

Future<void> saveQrPngFile(
  BuildContext context,
  String url,
  String suggestedName,
) async {
  try {
    final location = await getSaveLocation(
      suggestedName: suggestedName,
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'PNG',
          extensions: ['png'],
          uniformTypeIdentifiers: ['public.png'],
        ),
      ],
    );
    if (location == null || !context.mounted) return;
    var path = location.path;
    if (!path.toLowerCase().endsWith('.png')) path = '$path.png';
    await File(path).writeAsBytes(qrPngBytes(url), flush: true);
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('已保存图片')));
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('无法保存图片。')));
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _greenWash,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: _green,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        backgroundColor: _green,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
      child: Text(label),
    );
  }
}

class _SecondaryButton extends StatelessWidget {
  const _SecondaryButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        foregroundColor: _ink,
        side: const BorderSide(color: _line),
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
      child: Text(label),
    );
  }
}
