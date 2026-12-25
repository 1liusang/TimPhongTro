import 'dart:convert';

import '../kit.dart';

import '../catalog_scope.dart';

import 'package:image_picker/image_picker.dart';

import '../../models/environment_report.dart';
import '../../models/room.dart';
import '../../state/environment_store.dart';
import 'report_evidence.dart';

class EnvironmentReportForm extends StatefulWidget {
  const EnvironmentReportForm({
    super.key,
    required this.store,
    required this.room,
    this.initial,
  });
  final EnvironmentStore store;
  final Room room;
  final EnvironmentReport? initial;
  @override
  State<EnvironmentReportForm> createState() => _EnvironmentReportFormState();
}

class _EnvironmentReportFormState extends State<EnvironmentReportForm> {
  final form = GlobalKey<FormState>();
  late final session = widget.store.userId;
  late final description = TextEditingController(
    text: widget.initial?.description ?? '',
  );
  late final observed = TextEditingController(
    text: widget.initial?.observedAt ?? '',
  );
  late final categories = {...?widget.initial?.categories};
  late String? severity = widget.initial?.severity;
  late bool anonymous = widget.initial?.anonymous ?? false;
  late final attachments = [...?widget.initial?.evidence];
  bool busy = false, dirty = false, allowPop = false;
  String? error;
  @override
  void dispose() {
    description.dispose();
    observed.dispose();
    super.dispose();
  }

  Future<void> leave() async {
    if (busy) return;
    final discard =
        !dirty ||
        await showAppDialog<bool>(
              context: context,
              builder: (context) => AppDialog(
                title: const Text('Bỏ phản ánh đang nhập?'),
                actions: [
                  AppTextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Tiếp tục nhập'),
                  ),
                  AppButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Bỏ thay đổi'),
                  ),
                ],
              ),
            ) ==
            true;
    if (discard && mounted) {
      setState(() => allowPop = true);
      Navigator.pop(context);
    }
  }

  Future<void> pick(bool video) async {
    if (busy || attachments.length >= 5) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final picker = ImagePicker();
      final file = video
          ? await picker.pickVideo(source: ImageSource.gallery)
          : await picker.pickImage(
              source: ImageSource.gallery,
              maxWidth: 1200,
              maxHeight: 1200,
              imageQuality: 65,
            );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.length +
              attachments.fold<int>(0, (sum, item) => sum + item.size) >
          3 * 1024 * 1024) {
        throw StateError('oversize');
      }
      if (mounted) {
        setState(() {
          attachments.add(
            ReportAttachment(
              kind: video ? 'video' : 'image',
              size: bytes.length,
              data: base64Encode(bytes),
              localPath: video ? file.path : null,
            ),
          );
          dirty = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Không thêm được tệp. Chọn JPEG/PNG hoặc MP4, tối đa 5 tệp và tổng 3 MB.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    if (categories.isEmpty || severity == null) {
      setState(
        () => error = 'Chọn ít nhất một nhóm vấn đề và một mức độ ảnh hưởng.',
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final confirm = await showAppDialog<bool>(
      context: context,
      builder: (context) => AppDialog(
        title: const Text('Gửi phản ánh để kiểm duyệt?'),
        content: SingleChildScrollView(
          child: Text(
            '${widget.room.title}\n${environmentSeverities[severity]}\n${categories.map((key) => catalogLabel(context, 'environment', key)).join(', ')}\n\n${description.text.trim()}\n\n${anonymous ? 'Ẩn tên với cộng đồng' : 'Công khai tên tài khoản sau khi duyệt'}. Minh chứng chỉ bạn và quản trị viên xem.',
          ),
        ),
        actions: [
          AppTextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Quay lại'),
          ),
          AppButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xác nhận gửi'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (confirm != true) {
      setState(() => busy = false);
      return;
    }
    try {
      await widget.store.save(widget.room.id, {
        'categories': categories.toList()..sort(),
        'severity': severity,
        'description': description.text.trim(),
        'observedAt': observed.text.trim(),
        'anonymous': anonymous,
        'evidence': attachments.map((item) => item.toJson()).toList(),
      }, initial: widget.initial);
      if (!mounted || widget.store.userId != session) return;
      setState(() => allowPop = true);
      AppMessenger.of(context).showSnackBar(
        const AppNotice(
          content: Text('Đã tiếp nhận phản ánh. Trạng thái: Chờ duyệt.'),
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(
          () => error = '${e.toString()} Nội dung đang nhập vẫn được giữ.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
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
      return PopScope(
        canPop: allowPop || (!busy && !dirty),
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) leave();
        },
        child: AppPage(
          appBar: AppHeader(
            title: Text(
              widget.initial == null
                  ? 'Phản ánh môi trường sống'
                  : 'Bổ sung phản ánh',
            ),
            leading: AppIconButton(
              onPressed: busy ? null : leave,
              icon: const Icon(AppIcons.arrowBack),
            ),
            actions: [
              AppIconButton(
                tooltip: 'Quy định phản ánh',
                icon: const Icon(AppIcons.infoOutline),
                onPressed: () => showAppDialog<void>(
                  context: context,
                  builder: (context) => const AppDialog(
                    title: Text('Quy định phản ánh'),
                    content: Text(
                      'Chỉ phản ánh điều bạn đã trải nghiệm hoặc khảo sát thực tế. Mô tả cụ thể, tôn trọng người khác và không đăng thông tin cá nhân của người khác. Nội dung công khai sau khi kiểm duyệt; minh chứng chỉ quản trị viên và bạn được xem.',
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: Form(
            key: form,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  widget.room.title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(widget.room.address),
                Text(
                  'Vị trí: ${widget.room.latitude.toStringAsFixed(5)}, ${widget.room.longitude.toStringAsFixed(5)}',
                ),
                if (widget.initial?.feedback.isNotEmpty == true)
                  Text(
                    'Phản hồi quản trị: ${widget.initial!.feedback}',
                    style: TextStyle(
                      color: AppTheme.of(context).colorScheme.error,
                    ),
                  ),
                const SizedBox(height: 16),
                const Text(
                  'Nhóm vấn đề • chọn ít nhất một',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const CatalogRefreshAction(),
                ...catalogEnvironment(context, include: categories).entries.map(
                  (item) => AppCheckRow(
                    contentPadding: EdgeInsets.zero,
                    title: Text(item.value),
                    value: categories.contains(item.key),
                    onChanged: busy
                        ? null
                        : (value) => setState(() {
                            value == true
                                ? categories.add(item.key)
                                : categories.remove(item.key);
                            dirty = true;
                          }),
                  ),
                ),
                const Text(
                  'Mức độ ảnh hưởng',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Wrap(
                  spacing: 8,
                  children: environmentSeverities.entries
                      .map(
                        (item) => AppChip(
                          label: Text(item.value),
                          selected: severity == item.key,
                          onSelected: busy
                              ? null
                              : (_) => setState(() {
                                  severity = item.key;
                                  dirty = true;
                                }),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 16),
                AppFormField(
                  controller: observed,
                  enabled: !busy,
                  maxLength: 100,
                  decoration: const AppInput(
                    labelText: 'Thời gian ghi nhận',
                    hintText: 'Ví dụ: sau 23h, khi mưa lớn…',
                  ),
                  onChanged: (_) => setState(() => dirty = true),
                ),
                AppFormField(
                  controller: description,
                  enabled: !busy,
                  minLines: 4,
                  maxLines: 8,
                  maxLength: 500,
                  decoration: const AppInput(labelText: 'Mô tả thực tế'),
                  validator: (value) => (value?.trim().length ?? 0) < 20
                      ? 'Mô tả cần từ 20 đến 500 ký tự.'
                      : null,
                  onChanged: (_) => setState(() => dirty = true),
                ),
                const Text('Minh chứng riêng tư • tối đa 5 tệp, tổng 3 MB'),
                ReportEvidenceTiles(
                  store: widget.store,
                  reportId: widget.initial?.id,
                  attachments: attachments,
                  onRemove: busy
                      ? null
                      : (index) => setState(() {
                          attachments.removeAt(index);
                          dirty = true;
                        }),
                ),
                Wrap(
                  spacing: 12,
                  children: [
                    AppOutlineButton.icon(
                      onPressed: busy || attachments.length >= 5
                          ? null
                          : () => pick(false),
                      icon: const Icon(AppIcons.photoOutlined),
                      label: const Text('Thêm ảnh'),
                    ),
                    AppOutlineButton.icon(
                      onPressed: busy || attachments.length >= 5
                          ? null
                          : () => pick(true),
                      icon: const Icon(AppIcons.videocamOutlined),
                      label: const Text('Thêm video MP4'),
                    ),
                  ],
                ),
                AppToggleRow(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Ẩn danh với cộng đồng'),
                  subtitle: Text(
                    anonymous
                        ? 'Công khai dưới tên Người gửi ẩn danh; quản trị viên vẫn biết tài khoản gửi.'
                        : 'Tên tài khoản đi cùng nội dung sau khi được duyệt.',
                  ),
                  value: anonymous,
                  onChanged: busy
                      ? null
                      : (value) => setState(() {
                          anonymous = value;
                          dirty = true;
                        }),
                ),
                if (error != null)
                  Text(
                    error!,
                    style: TextStyle(
                      color: AppTheme.of(context).colorScheme.error,
                    ),
                  ),
                const SizedBox(height: 12),
              ],
            ),
          ),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: AppButton(
                onPressed: busy ? null : submit,
                child: Text(busy ? 'Đang xử lý…' : 'Gửi phản ánh'),
              ),
            ),
          ),
        ),
      );
    },
  );
}
