import 'dart:convert';
import 'dart:io';

import '../kit.dart';
import '../design_system.dart';

import 'package:video_player/video_player.dart';

import '../../models/environment_report.dart';
import '../../state/environment_store.dart';

class ReportEvidenceTiles extends StatelessWidget {
  const ReportEvidenceTiles({
    super.key,
    required this.store,
    required this.attachments,
    this.reportId,
    this.onRemove,
  });
  final EnvironmentStore store;
  final List<ReportAttachment> attachments;
  final String? reportId;
  final void Function(int)? onRemove;
  @override
  Widget build(BuildContext context) => Column(
    children: List.generate(attachments.length, (index) {
      final item = attachments[index];
      return AppListRow(
        contentPadding: EdgeInsets.zero,
        leading: Icon(
          item.kind == 'image'
              ? AppIcons.imageOutlined
              : AppIcons.videocamOutlined,
        ),
        title: Text(
          '${item.kind == 'image' ? 'Ảnh' : 'Video'} ${index + 1} • ${(item.size / 1024).ceil()} KB',
        ),
        onTap: () => Navigator.push(
          context,
          CupertinoPageRoute(
            builder: (_) => ReportEvidenceViewer(
              store: store,
              attachment: item,
              reportId: reportId,
            ),
          ),
        ),
        trailing: onRemove == null
            ? const Icon(AppIcons.openInFull)
            : AppIconButton(
                onPressed: () => onRemove!(index),
                tooltip: 'Bỏ tệp ${index + 1}',
                icon: const Icon(AppIcons.close),
              ),
      );
    }),
  );
}

class ReportEvidenceViewer extends StatefulWidget {
  const ReportEvidenceViewer({
    super.key,
    required this.store,
    required this.attachment,
    this.reportId,
  });
  final EnvironmentStore store;
  final ReportAttachment attachment;
  final String? reportId;
  @override
  State<ReportEvidenceViewer> createState() => _ReportEvidenceViewerState();
}

class _ReportEvidenceViewerState extends State<ReportEvidenceViewer>
    with WidgetsBindingObserver {
  late final session = widget.store.userId;
  VideoPlayerController? controller;
  bool initialized = false;
  String? error;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.store.addListener(sessionChanged);
    if (widget.attachment.kind == 'video') initialize();
  }

  void sessionChanged() {
    if (session != widget.store.userId && initialized) controller?.pause();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && initialized) controller?.pause();
  }

  Future<void> initialize() async {
    try {
      controller = widget.attachment.localPath != null
          ? VideoPlayerController.file(File(widget.attachment.localPath!))
          : VideoPlayerController.networkUrl(
              widget.store.evidenceUrl(
                widget.reportId!,
                widget.attachment.index!,
              ),
              httpHeaders: widget.store.evidenceHeaders,
            );
      await controller!.initialize();
      if (mounted && widget.store.userId == session) {
        setState(() => initialized = true);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Không mở được video. Vui lòng thử lại với tệp MP4 hợp lệ.',
        );
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.store.removeListener(sessionChanged);
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.store,
    builder: (context, _) {
      if (session == null || widget.store.userId != session) {
        return const AppPage(
          body: Center(child: Text('Phiên đăng nhập đã thay đổi.')),
        );
      }
      final attachment = widget.attachment;
      return AppPage(
        appBar: AppHeader(title: const Text('Minh chứng riêng tư')),
        body: Center(
          child: attachment.kind == 'image'
              ? InteractiveViewer(
                  child: attachment.data != null
                      ? Image.memory(
                          base64Decode(attachment.data!),
                          errorBuilder: (_, _, _) =>
                              const Text('Không đọc được ảnh.'),
                        )
                      : Image.network(
                          widget.store
                              .evidenceUrl(widget.reportId!, attachment.index!)
                              .toString(),
                          headers: widget.store.evidenceHeaders,
                          errorBuilder: (_, _, _) => const Text(
                            'Không tải được ảnh. Hãy mở lại để thử lại.',
                          ),
                        ),
                )
              : error != null
              ? Text(error!)
              : !initialized
              ? const AppSpinner()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AspectRatio(
                      aspectRatio: controller!.value.aspectRatio > 0
                          ? controller!.value.aspectRatio
                          : 16 / 9,
                      child: VideoPlayer(controller!),
                    ),
                    ValueListenableBuilder<VideoPlayerValue>(
                      valueListenable: controller!,
                      builder: (context, value, _) => Semantics(
                        label: 'Vị trí phát video',
                        child: CupertinoSlider(
                          value: value.duration.inMilliseconds <= 0
                              ? 0
                              : (value.position.inMilliseconds /
                                        value.duration.inMilliseconds)
                                    .clamp(0, 1),
                          activeColor: AppColors.accent,
                          onChanged: value.duration.inMilliseconds <= 0
                              ? null
                              : (position) => controller!.seekTo(
                                  Duration(
                                    milliseconds:
                                        (position *
                                                value.duration.inMilliseconds)
                                            .round(),
                                  ),
                                ),
                        ),
                      ),
                    ),
                    ValueListenableBuilder<VideoPlayerValue>(
                      valueListenable: controller!,
                      builder: (context, value, _) => AppIconButton(
                        onPressed: () => value.isPlaying
                            ? controller!.pause()
                            : controller!.play(),
                        tooltip: value.isPlaying ? 'Tạm dừng' : 'Phát video',
                        icon: Icon(
                          value.isPlaying ? AppIcons.pause : AppIcons.playArrow,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      );
    },
  );
}
