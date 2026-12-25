import '../kit.dart';
import '../design_system.dart';

import 'dart:convert';

import 'package:image_picker/image_picker.dart';

import '../../models/room.dart';
import '../../models/roommate_request.dart';
import '../../state/interaction_store.dart';
import '../auth_scope.dart';
import 'interaction_screens.dart';
import '../widgets/profile_avatar.dart';

Widget _ended() => const AppPage(
  body: Center(
    child: Text(
      'Phiên đăng nhập đã thay đổi. Hãy quay lại để mở lại nội dung.',
    ),
  ),
);

Future<bool> _discard(BuildContext context) async =>
    await showAppDialog<bool>(
      context: context,
      builder: (context) => AppDialog(
        title: const Text('Bỏ thay đổi chưa lưu?'),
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
    ) ??
    false;

class RoommateApplyScreen extends StatefulWidget {
  const RoommateApplyScreen({
    super.key,
    required this.store,
    required this.room,
  });
  final InteractionStore store;
  final Room room;
  @override
  State<RoommateApplyScreen> createState() => _RoommateApplyScreenState();
}

class _RoommateApplyScreenState extends State<RoommateApplyScreen> {
  final form = GlobalKey<FormState>();
  final introduction = TextEditingController();
  late final session = widget.store.userId;
  DateTime? moveDate;
  bool busy = false, allowPop = false;
  String? error;
  bool get dirty => introduction.text.isNotEmpty || moveDate != null;
  DateTime get earliest {
    final now = AppDates.dateOnly(DateTime.now());
    final available = DateTime.tryParse(widget.room.availableDate);
    return available != null && available.isAfter(now) ? available : now;
  }

  @override
  void dispose() {
    introduction.dispose();
    super.dispose();
  }

  Future<void> leave() async {
    if (busy) return;
    if (dirty && !await _discard(context)) return;
    if (mounted) {
      setState(() => allowPop = true);
      Navigator.pop(context);
    }
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    if (moveDate == null || moveDate!.isBefore(earliest)) {
      setState(
        () =>
            error = 'Hãy chọn ngày chuyển vào từ ${formatMoveDate(earliest)}.',
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (context) => AppDialog(
        title: const Text('Kiểm tra yêu cầu ở ghép'),
        content: SingleChildScrollView(
          child: Text(
            '${widget.room.title}\nNgày chuyển vào: ${formatMoveDate(moveDate!)}\n\n${introduction.text.trim()}',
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
    if (confirmed != true) {
      setState(() => busy = false);
      return;
    }
    try {
      await widget.store.applyRoommate(
        widget.room.id,
        introduction.text,
        moveDate!,
      );
      if (!mounted || widget.store.userId != session) return;
      setState(() => allowPop = true);
      AppMessenger.of(context).showSnackBar(
        const AppNotice(
          content: Text('Đã gửi yêu cầu ở ghép. Đang chờ người đăng phản hồi.'),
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
      if (!widget.store.signedIn || widget.store.userId != session) {
        return _ended();
      }
      return PopScope(
        canPop: allowPop || (!dirty && !busy),
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) leave();
        },
        child: AppPage(
          appBar: AppHeader(
            title: const Text('Gửi yêu cầu ở ghép'),
            leading: AppIconButton(
              onPressed: busy ? null : leave,
              icon: const Icon(AppIcons.arrowBack),
            ),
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
                Text(widget.room.price),
                const SizedBox(height: 16),
                const Text(
                  'Giới thiệu về bạn và ngày dự định chuyển vào. Người đăng sẽ xem yêu cầu trước khi đồng ý trao đổi.',
                ),
                const SizedBox(height: 12),
                AppFormField(
                  controller: introduction,
                  enabled: !busy,
                  minLines: 4,
                  maxLines: 7,
                  maxLength: 500,
                  onChanged: (_) => setState(() {}),
                  decoration: const AppInput(labelText: 'Lời giới thiệu'),
                  validator: (value) => (value?.trim().length ?? 0) < 20
                      ? 'Giới thiệu cần ít nhất 20 ký tự.'
                      : null,
                ),
                AppOutlineButton.icon(
                  onPressed: busy
                      ? null
                      : () async {
                          final value = await showAppDatePicker(
                            context: context,
                            initialDate: moveDate ?? earliest,
                            firstDate: earliest,
                            lastDate: DateTime(
                              earliest.year + 1,
                              earliest.month,
                              earliest.day,
                            ),
                          );
                          if (value != null && mounted) {
                            setState(() {
                              moveDate = value;
                              error = null;
                            });
                          }
                        },
                  icon: const Icon(AppIcons.calendarMonth),
                  label: Text(
                    moveDate == null
                        ? 'Chọn ngày chuyển vào'
                        : 'Ngày chuyển vào: ${formatMoveDate(moveDate!)}',
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Người đăng có thể xem tên, trường và giới thiệu trong hồ sơ công khai của bạn.',
                ),
                AppTextButton(
                  onPressed: busy
                      ? null
                      : () => Navigator.push(
                          context,
                          CupertinoPageRoute(
                            builder: (_) =>
                                EditPublicProfileScreen(store: widget.store),
                          ),
                        ),
                  child: const Text('Xem và sửa hồ sơ công khai'),
                ),
                if (error != null)
                  Text(
                    error!,
                    style: TextStyle(
                      color: AppTheme.of(context).colorScheme.error,
                    ),
                  ),
                AppButton(
                  onPressed: busy ? null : submit,
                  child: Text(busy ? 'Đang xử lý…' : 'Kiểm tra và gửi yêu cầu'),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class RoommateRequestsScreen extends StatefulWidget {
  const RoommateRequestsScreen({
    super.key,
    required this.store,
    this.initialGroup = 'sent',
    this.roomId,
    this.targetId,
  });
  final InteractionStore store;
  final String initialGroup;
  final String? roomId;
  final String? targetId;
  @override
  State<RoommateRequestsScreen> createState() => _RoommateRequestsScreenState();
}

class _RoommateRequestsScreenState extends State<RoommateRequestsScreen> {
  late final session = widget.store.userId;
  late String group = widget.initialGroup;
  String filter = 'all';
  bool busy = false, confirming = false;
  String? error;
  @override
  void initState() {
    super.initState();
    widget.store.refresh();
  }

  Future<void> act(RoommateRequest request, String action) async {
    if (busy) return;
    setState(() {
      busy = true;
      confirming = true;
      error = null;
    });
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (context) => AppDialog(
        title: Text(switch (action) {
          'accept' => 'Đồng ý trao đổi và mở chat?',
          'reject' => 'Từ chối yêu cầu ở ghép?',
          _ => 'Rút yêu cầu ở ghép?',
        }),
        content: Text(
          '${request.room.title}\nNgày chuyển vào: ${formatMoveDate(request.moveDate)}${action == 'accept' ? '\nĐồng ý trao đổi chưa xác nhận thuê hay giữ chỗ.' : ''}',
        ),
        actions: [
          AppTextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Quay lại'),
          ),
          AppButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (confirmed != true) {
      setState(() {
        busy = false;
        confirming = false;
      });
      return;
    }
    setState(() => confirming = false);
    try {
      final conversation = await widget.store.actRoommate(request, action);
      if (!mounted || widget.store.userId != session) return;
      setState(() => busy = false);
      if (conversation != null) {
        await Navigator.push(
          context,
          CupertinoPageRoute(
            builder: (_) => DirectChatScreen(
              store: widget.store,
              conversation: conversation,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> chat(RoommateRequest request) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final conversation = await widget.store.roommateConversation(request);
      if (mounted && widget.store.userId == session) {
        await Navigator.push(
          context,
          CupertinoPageRoute(
            builder: (_) => DirectChatScreen(
              store: widget.store,
              conversation: conversation,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.store,
    builder: (context, _) {
      final store = widget.store;
      if (!store.signedIn || store.userId != session) return _ended();
      final items = store.roommateRequests
          .where(
            (item) =>
                item.isOwner == (group == 'received') &&
                (filter == 'all' || item.status == filter) &&
                (widget.roomId == null || item.room.id == widget.roomId) &&
                (widget.targetId == null || item.id == widget.targetId),
          )
          .toList();
      return AppPage(
        appBar: AppHeader(
          title: const Text('Yêu cầu ở ghép'),
          actions: [
            AppIconButton(
              onPressed: store.refresh,
              tooltip: 'Tải lại yêu cầu',
              icon: const Icon(AppIcons.refresh),
            ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: AppSegments<String>(
                segments: const [
                  AppSegment(value: 'sent', label: Text('Tôi đã gửi')),
                  AppSegment(value: 'received', label: Text('Tôi nhận được')),
                ],
                selected: {group},
                onSelectionChanged: (value) =>
                    setState(() => group = value.first),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children:
                    {
                          'all': 'Tất cả',
                          'pending': 'Đang chờ',
                          'accepted': 'Đồng ý trao đổi',
                          'rejected': 'Bị từ chối',
                          'withdrawn': 'Đã rút',
                        }.entries
                        .map(
                          (item) => Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: AppChip(
                              label: Text(item.value),
                              selected: item.key == filter,
                              onSelected: (_) =>
                                  setState(() => filter = item.key),
                            ),
                          ),
                        )
                        .toList(),
              ),
            ),
            if (store.loading || (busy && !confirming)) const AppLoading(),
            if (error ?? store.error case final String message)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  message,
                  style: TextStyle(
                    color: AppTheme.of(context).colorScheme.error,
                  ),
                ),
              ),
            Expanded(
              child: AppRefresh(
                onRefresh: store.refresh,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (items.isEmpty && !store.loading)
                      const AppEmptyState(
                        icon: CupertinoIcons.person_2,
                        title: 'Chưa có yêu cầu trong nhóm này.',
                      ),
                    ...items.map(
                      (item) => AppCard(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.room.title, style: AppType.itemTitle),
                              const SizedBox(height: 5),
                              Text(
                                item.label,
                                style: AppType.label.copyWith(
                                  color: switch (item.status) {
                                    'accepted' => AppColors.success,
                                    'pending' => AppColors.warning,
                                    'rejected' => AppColors.danger,
                                    _ => AppColors.muted,
                                  },
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                '${item.isOwner ? 'Người gửi' : 'Người đăng'}: ${item.otherName}',
                              ),
                              Text(
                                'Dự kiến chuyển vào: ${formatMoveDate(item.moveDate)}',
                              ),
                              const SizedBox(height: 8),
                              Text(item.introduction),
                              if (item.status == 'accepted')
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 8),
                                  child: Text(
                                    'Hai bên đã đồng ý trao đổi tiếp; chưa xác nhận thuê hay giữ chỗ.',
                                  ),
                                ),
                              if (item.status == 'pending' && !item.available)
                                const Text(
                                  'Tin hiện không nhận người mới. Yêu cầu được giữ để hai bên theo dõi.',
                                ),
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  if (item.isOwner)
                                    AppTextButton(
                                      onPressed: busy
                                          ? null
                                          : () => Navigator.push(
                                              context,
                                              CupertinoPageRoute(
                                                builder: (_) =>
                                                    ApplicantProfileScreen(
                                                      store: store,
                                                      request: item,
                                                    ),
                                              ),
                                            ),
                                      child: const Text('Xem hồ sơ'),
                                    ),
                                  if (item.isOwner &&
                                      item.status == 'pending') ...[
                                    if (item.available)
                                      AppButton(
                                        onPressed: busy
                                            ? null
                                            : () => act(item, 'accept'),
                                        child: const Text('Đồng ý trao đổi'),
                                      ),
                                    AppTextButton(
                                      onPressed: busy
                                          ? null
                                          : () => act(item, 'reject'),
                                      child: const Text('Từ chối'),
                                    ),
                                  ],
                                  if (!item.isOwner &&
                                      [
                                        'pending',
                                        'accepted',
                                      ].contains(item.status))
                                    AppTextButton(
                                      onPressed: busy
                                          ? null
                                          : () => act(item, 'withdraw'),
                                      child: const Text('Rút yêu cầu'),
                                    ),
                                  if (item.status == 'accepted')
                                    AppOutlineButton(
                                      onPressed: busy ? null : () => chat(item),
                                      child: const Text('Nhắn tin'),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class ApplicantProfileScreen extends StatefulWidget {
  const ApplicantProfileScreen({
    super.key,
    required this.store,
    required this.request,
  });
  final InteractionStore store;
  final RoommateRequest request;
  @override
  State<ApplicantProfileScreen> createState() => _ApplicantProfileScreenState();
}

class _ApplicantProfileScreenState extends State<ApplicantProfileScreen> {
  late final session = widget.store.userId;
  PublicProfile? profile;
  bool loading = true;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final value = await widget.store.readProfile(
        requestId: widget.request.id,
      );
      if (mounted) setState(() => profile = value);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.store,
    builder: (context, _) {
      if (!widget.store.signedIn || widget.store.userId != session) {
        return _ended();
      }
      return AppPage(
        appBar: AppHeader(title: const Text('Hồ sơ công khai')),
        body: loading
            ? const Center(child: AppSpinner())
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (error != null) ...[
                    Text(error!),
                    AppTextButton(
                      onPressed: load,
                      child: const Text('Thử lại'),
                    ),
                  ],
                  if (profile case final PublicProfile value) ...[
                    ProfileAvatar(data: value.avatar),
                    Text(
                      value.name,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Trường: ${value.school.isEmpty ? 'Chưa công khai hoặc chưa cung cấp' : value.school}',
                    ),
                    const SizedBox(height: 16),
                    Text(
                      value.introduction.isEmpty
                          ? 'Chưa có giới thiệu trong hồ sơ.'
                          : value.introduction,
                    ),
                    const AppDivider(height: 32),
                    const Text(
                      'Lời giới thiệu trong yêu cầu',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text(widget.request.introduction),
                    Text(
                      'Ngày chuyển vào: ${formatMoveDate(widget.request.moveDate)}',
                    ),
                  ],
                ],
              ),
      );
    },
  );
}

class EditPublicProfileScreen extends StatefulWidget {
  const EditPublicProfileScreen({super.key, required this.store});
  final InteractionStore store;
  @override
  State<EditPublicProfileScreen> createState() =>
      _EditPublicProfileScreenState();
}

class _EditPublicProfileScreenState extends State<EditPublicProfileScreen> {
  final name = TextEditingController(),
      school = TextEditingController(),
      introduction = TextEditingController();
  final form = GlobalKey<FormState>();
  late final session = widget.store.userId;
  bool loading = true, busy = false, dirty = false, allowPop = false;
  String avatar = '';
  int revision = 0;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    name.dispose();
    school.dispose();
    introduction.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final value = await widget.store.readProfile();
      if (mounted) {
        name.text = value.name;
        school.text = value.school;
        introduction.text = value.introduction;
        avatar = value.avatar;
        revision = value.revision;
        dirty = false;
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> leave() async {
    if (busy) return;
    if (dirty && !await _discard(context)) return;
    if (mounted) {
      setState(() => allowPop = true);
      Navigator.pop(context);
    }
  }

  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    final auth = AuthScope.of(context);
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.store.saveProfile(
        name.text,
        school.text,
        introduction.text,
        avatar: avatar,
        revision: revision,
      );
      if (!mounted || widget.store.userId != session) return;
      await auth?.reloadUser();
      if (!mounted || widget.store.userId != session) return;
      setState(() {
        dirty = false;
        allowPop = true;
      });
      AppMessenger.of(
        context,
      ).showSnackBar(const AppNotice(content: Text('Đã lưu hồ sơ công khai.')));
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> chooseAvatar() async {
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 75,
      );
      if (image == null) return;
      final encoded = base64Encode(await image.readAsBytes());
      if (!mounted || widget.store.userId != session) return;
      if (encoded.length > 350000) {
        setState(() => error = 'Ảnh quá lớn. Chọn ảnh JPEG/PNG dưới 250 KB.');
        return;
      }
      setState(() {
        avatar = encoded;
        dirty = true;
        error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Không chọn được ảnh. Hãy thử lại với ảnh JPEG/PNG.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.store,
    builder: (context, _) {
      if (!widget.store.signedIn || widget.store.userId != session) {
        return _ended();
      }
      return PopScope(
        canPop: allowPop || (!dirty && !busy),
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) leave();
        },
        child: AppPage(
          appBar: AppHeader(
            title: const Text('Sửa hồ sơ công khai'),
            leading: AppIconButton(
              onPressed: busy ? null : leave,
              icon: const Icon(AppIcons.arrowBack),
            ),
          ),
          body: loading
              ? const Center(child: AppSpinner())
              : error != null && name.text.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(error!),
                      AppTextButton(
                        onPressed: load,
                        child: const Text('Thử lại'),
                      ),
                    ],
                  ),
                )
              : Form(
                  key: form,
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      const Text(
                        'Tên hiển thị luôn công khai. Bạn có thể ẩn ảnh, trường và giới thiệu tại Cá nhân → Quyền riêng tư.',
                      ),
                      const SizedBox(height: 16),
                      Center(child: ProfileAvatar(data: avatar, radius: 44)),
                      AppTextButton.icon(
                        onPressed: busy ? null : chooseAvatar,
                        icon: const Icon(AppIcons.photoCameraOutlined),
                        label: const Text('Đổi ảnh đại diện'),
                      ),
                      if (avatar.isNotEmpty)
                        AppTextButton(
                          onPressed: busy
                              ? null
                              : () => setState(() {
                                  avatar = '';
                                  dirty = true;
                                }),
                          child: const Text('Xóa ảnh đại diện'),
                        ),
                      AppFormField(
                        controller: name,
                        enabled: !busy,
                        maxLength: 100,
                        decoration: const AppInput(labelText: 'Tên hiển thị'),
                        onChanged: (_) => setState(() => dirty = true),
                        validator: (value) => (value?.trim().length ?? 0) < 2
                            ? 'Tên cần ít nhất 2 ký tự.'
                            : null,
                      ),
                      AppFormField(
                        controller: school,
                        enabled: !busy,
                        maxLength: 120,
                        decoration: const AppInput(labelText: 'Trường'),
                        onChanged: (_) => setState(() => dirty = true),
                      ),
                      AppFormField(
                        controller: introduction,
                        enabled: !busy,
                        maxLength: 500,
                        minLines: 3,
                        maxLines: 6,
                        decoration: const AppInput(
                          labelText: 'Giới thiệu công khai',
                        ),
                        onChanged: (_) => setState(() => dirty = true),
                      ),
                      if (error != null)
                        Text(
                          error!,
                          style: TextStyle(
                            color: AppTheme.of(context).colorScheme.error,
                          ),
                        ),
                      AppButton(
                        onPressed: busy ? null : save,
                        child: Text(busy ? 'Đang lưu…' : 'Lưu hồ sơ'),
                      ),
                      if (error != null)
                        AppTextButton(
                          onPressed: busy
                              ? null
                              : () async {
                                  if (dirty && !await _discard(context)) return;
                                  if (mounted) await load();
                                },
                          child: const Text('Tải lại hồ sơ đã lưu'),
                        ),
                    ],
                  ),
                ),
        ),
      );
    },
  );
}
