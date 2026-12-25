import 'dart:convert';

import '../kit.dart';
import '../design_system.dart';

import 'package:image_picker/image_picker.dart';

import '../../models/interactions.dart';
import '../../models/room.dart';
import '../../state/interaction_store.dart';
import '../auth_scope.dart';
import '../interaction_scope.dart';
import 'chat_report_screens.dart';
import '../../models/viewing_slot.dart';
import '../../state/viewing_slot_store.dart';

Widget _sessionEnded() => const AppPage(
  body: Center(
    child: Text(
      'Phiên đăng nhập đã thay đổi. Hãy quay lại và mở lại nội dung.',
    ),
  ),
);

Future<DateTime?> pickMeetingTime(
  BuildContext context, {
  DateTime? initial,
}) async {
  final now = DateTime.now();
  final seed = initial != null && initial.isAfter(now)
      ? initial
      : now.add(const Duration(days: 1));
  final date = await showAppDatePicker(
    context: context,
    initialDate: seed,
    firstDate: AppDates.dateOnly(now),
    lastDate: now.add(const Duration(days: 365)),
  );
  if (date == null || !context.mounted) return null;
  final time = await showAppTimePicker(
    context: context,
    initialTime: AppTime.fromDateTime(seed),
  );
  if (time == null) return null;
  return DateTime(date.year, date.month, date.day, time.hour, time.minute);
}

class ConversationsView extends StatefulWidget {
  const ConversationsView({
    super.key,
    required this.store,
    this.roomId,
    this.fullPage = false,
  });
  final InteractionStore store;
  final String? roomId;
  final bool fullPage;
  @override
  State<ConversationsView> createState() => _ConversationsViewState();
}

class _ConversationsViewState extends State<ConversationsView> {
  late final String? session = widget.store.userId;
  @override
  void initState() {
    super.initState();
    widget.store.refresh();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.store,
    builder: (context, _) {
      final store = widget.store;
      if (!store.signedIn || store.userId != session) return _sessionEnded();
      final items = store.conversations
          .where(
            (item) => widget.roomId == null || item.room.id == widget.roomId,
          )
          .toList();
      final body = AppRefresh(
        onRefresh: store.refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: AppLayout.pageInsets(context),
          children: [
            AppScreenTitle(
              'Tin nhắn',
              description: store.unreadCount > 0
                  ? '${store.unreadCount} tin chưa đọc'
                  : 'Trao đổi trực tiếp với người đăng',
            ),
            const SizedBox(height: AppLayout.sectionGap),
            if (store.loading) const AppLoading(),
            if (store.error != null) ...[
              Text(store.error!),
              AppTextButton(
                onPressed: store.refresh,
                child: const Text('Thử lại'),
              ),
            ],
            if (items.isEmpty && !store.loading && store.error == null)
              const AppEmptyState(
                icon: CupertinoIcons.chat_bubble_2,
                title: 'Chưa có cuộc trò chuyện',
                message: 'Mở một tin phòng để nhắn cho người đăng.',
              ),
            ...items.map(
              (item) => AppCard(
                child: AppListRow(
                  leading: AppAvatar(
                    radius: 24,
                    child: Text(
                      item.otherName.isEmpty
                          ? '?'
                          : item.otherName[0].toUpperCase(),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  title: Text(
                    item.otherName,
                    style: AppType.itemTitle.copyWith(
                      fontWeight: item.unread > 0
                          ? FontWeight.w700
                          : FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    '${item.room.title}\n${item.lastText.isEmpty ? 'Chưa có tin nhắn' : item.lastText}',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  isThreeLine: true,
                  trailing: item.unread > 0
                      ? AppBadge(label: Text('${item.unread}'))
                      : const Icon(AppIcons.chevronRight),
                  onTap: () => Navigator.push(
                    context,
                    CupertinoPageRoute(
                      builder: (_) =>
                          DirectChatScreen(store: store, conversation: item),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
      return widget.fullPage
          ? AppPage(
              appBar: AppHeader(title: const Text('Trò chuyện về phòng')),
              body: body,
            )
          : body;
    },
  );
}

class OpenChatScreen extends StatefulWidget {
  const OpenChatScreen({super.key, required this.room, required this.store});
  final Room room;
  final InteractionStore store;
  @override
  State<OpenChatScreen> createState() => _OpenChatScreenState();
}

class _OpenChatScreenState extends State<OpenChatScreen> {
  Conversation? conversation;
  String? error;
  bool loading = false;
  late final String? session = widget.store.userId;
  @override
  void initState() {
    super.initState();
    open();
  }

  Future<void> open() async {
    if (loading) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await widget.store.openConversation(widget.room.id);
      if (mounted) setState(() => conversation = result);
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
        return _sessionEnded();
      }
      if (conversation != null) {
        return DirectChatScreen(
          store: widget.store,
          conversation: conversation!,
        );
      }
      return AppPage(
        appBar: AppHeader(title: const Text('Nhắn tin')),
        body: Center(
          child: loading
              ? const AppSpinner()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(error ?? ''),
                    AppTextButton(
                      onPressed: open,
                      child: const Text('Thử lại'),
                    ),
                  ],
                ),
        ),
      );
    },
  );
}

class DirectChatScreen extends StatefulWidget {
  const DirectChatScreen({
    super.key,
    required this.store,
    required this.conversation,
  });
  final InteractionStore store;
  final Conversation conversation;
  @override
  State<DirectChatScreen> createState() => _DirectChatScreenState();
}

class _DirectChatScreenState extends State<DirectChatScreen> {
  final text = TextEditingController();
  final scroll = ScrollController();
  late final String? session = widget.store.userId;
  bool loading = true, sending = false;
  bool changingBlock = false;
  String? error;
  String pendingImage = '';

  @override
  void initState() {
    super.initState();
    widget.store.activeConversation = widget.conversation.id;
    load();
  }

  @override
  void dispose() {
    if (widget.store.activeConversation == widget.conversation.id) {
      widget.store.activeConversation = null;
    }
    text.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      await widget.store.loadMessages(widget.conversation.id, markRead: true);
      if (mounted) {
        setState(() => error = null);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> chooseImage() async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 70,
      );
      if (file == null) return;
      final encoded = base64Encode(await file.readAsBytes());
      if (encoded.length > 2 * 1024 * 1024) {
        throw StateError('Ảnh quá lớn. Hãy chọn ảnh dưới 1,5 MB.');
      }
      if (mounted) setState(() => pendingImage = encoded);
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              error = 'Không chọn được ảnh. Hãy dùng ảnh JPEG/PNG dưới 1,5 MB.',
        );
      }
    }
  }

  Future<void> send() async {
    if (sending || (text.text.trim().isEmpty && pendingImage.isEmpty)) return;
    setState(() {
      sending = true;
      error = null;
    });
    try {
      await widget.store.send(
        widget.conversation.id,
        text.text,
        image: pendingImage,
      );
      if (!mounted) return;
      text.clear();
      setState(() => pendingImage = '');
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients) {
          scroll.animateTo(
            scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
          );
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() => error = '${e.toString()} Nội dung được giữ để gửi lại.');
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> changeBlock(Conversation conversation) async {
    final block = !conversation.blockedByMe;
    final confirm = await showAppDialog<bool>(
      context: context,
      builder: (c) => AppDialog(
        title: Text(
          block
              ? 'Chặn ${conversation.otherName}?'
              : 'Bỏ chặn ${conversation.otherName}?',
        ),
        content: Text(
          block
              ? 'Hai tài khoản sẽ không thể gửi tin nhắn, yêu cầu ở ghép hoặc tạo lịch hẹn mới cho nhau. Lịch sử và lịch hẹn hiện có vẫn được giữ.'
              : 'Bạn có thể liên hệ lại nếu người này cũng không chặn bạn.',
        ),
        actions: [
          AppTextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Quay lại'),
          ),
          AppButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(block ? 'Chặn người dùng' : 'Bỏ chặn'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted || widget.store.userId != session) return;
    setState(() {
      changingBlock = true;
      error = null;
    });
    try {
      await widget.store.setBlocked(conversation.id, block);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => changingBlock = false);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.store,
    builder: (context, _) {
      final store = widget.store;
      if (!store.signedIn || store.userId != session) return _sessionEnded();
      final conversation =
          store.conversations
              .where((item) => item.id == widget.conversation.id)
              .firstOrNull ??
          widget.conversation;
      final messages = store.messages[conversation.id] ?? [];
      final canSend = conversation.canMessage && !changingBlock;
      final roomContext = Column(
        children: [
          AppPanel(
            color: AppColors.secondarySurface,
            child: AppListRow(
              title: Text(
                conversation.room.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                conversation.room.price,
                style: AppType.label.copyWith(color: AppColors.accentStrong),
              ),
              trailing:
                  !conversation.isOwner && conversation.available && canSend
                  ? AppTextButton(
                      onPressed: () => Navigator.push(
                        context,
                        CupertinoPageRoute(
                          builder: (_) => RemoteBookingScreen(
                            store: store,
                            room: conversation.room,
                          ),
                        ),
                      ),
                      child: const Text('Hẹn xem'),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 12),
          if (!conversation.available)
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text(
                'Tin đã ngừng nhận yêu cầu mới. Lịch sử trò chuyện vẫn được giữ.',
              ),
            ),
          if (!conversation.canMessage)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                conversation.blockedByMe
                    ? 'Bạn đã chặn người này. Bỏ chặn trong menu để liên hệ lại. Lịch sử vẫn được giữ.'
                    : 'Liên hệ đang bị chặn. Bạn vẫn có thể xem lịch sử và báo cáo hội thoại.',
              ),
            ),
          if (changingBlock) const AppLoading(),
          if (loading) const AppLoading(),
          if (error != null || store.error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                error ?? store.error!,
                style: TextStyle(color: AppTheme.of(context).colorScheme.error),
              ),
            ),
        ],
      );
      return AppPage(
        appBar: AppHeader(
          title: Text(conversation.otherName),
          actions: [
            AppMenu<String>(
              tooltip: 'Tùy chọn hội thoại',
              enabled: !changingBlock && !sending,
              onSelected: (value) {
                if (value == 'block') {
                  changeBlock(conversation);
                } else {
                  Navigator.push(
                    context,
                    CupertinoPageRoute(
                      builder: (_) => ChatReportFormScreen(
                        api: store.api,
                        conversation: conversation,
                        messages: List.of(messages),
                      ),
                    ),
                  );
                }
              },
              itemBuilder: (_) => [
                AppMenuItem(
                  value: 'block',
                  child: Text(
                    conversation.blockedByMe
                        ? 'Bỏ chặn người dùng'
                        : 'Chặn người dùng',
                  ),
                ),
                const AppMenuItem(
                  value: 'report',
                  child: Text('Báo cáo hội thoại'),
                ),
              ],
            ),
            AppIconButton(
              onPressed: load,
              tooltip: 'Tải lại tin nhắn',
              icon: const Icon(AppIcons.refresh),
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: AppRefresh(
                onRefresh: load,
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  controller: scroll,
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) return roomContext;
                    final message = messages[index - 1];
                    return Align(
                      alignment: message.isMe
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width * .78,
                        ),
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: message.isMe
                              ? AppColors.secondarySurface
                              : AppPalette.white,
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(16),
                            topRight: const Radius.circular(16),
                            bottomLeft: Radius.circular(message.isMe ? 16 : 4),
                            bottomRight: Radius.circular(message.isMe ? 4 : 16),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (message.image.isNotEmpty)
                              Image.memory(
                                base64Decode(message.image),
                                height: 180,
                                fit: BoxFit.contain,
                                errorBuilder: (_, _, _) =>
                                    const Icon(AppIcons.brokenImageOutlined),
                              ),
                            if (message.text.isNotEmpty) Text(message.text),
                            const SizedBox(height: 5),
                            Text(
                              '${message.senderName} • ${formatMeetingTime(message.createdAt)}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppPalette.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children:
                    [
                          'Phòng còn không ạ?',
                          'Chi phí mỗi tháng bao nhiêu?',
                          'Mình muốn xem phòng',
                        ]
                        .map(
                          (prompt) => Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: AppChip(
                              label: Text(prompt),
                              onPressed: sending || !canSend
                                  ? null
                                  : () {
                                      text.text = prompt;
                                    },
                            ),
                          ),
                        )
                        .toList(),
              ),
            ),
            if (pendingImage.isNotEmpty)
              Row(
                children: [
                  const SizedBox(width: 16),
                  Image.memory(
                    base64Decode(pendingImage),
                    height: 72,
                    width: 96,
                    fit: BoxFit.cover,
                  ),
                  const Text('Ảnh chờ gửi'),
                  AppIconButton(
                    onPressed: sending
                        ? null
                        : () => setState(() => pendingImage = ''),
                    tooltip: 'Bỏ ảnh',
                    icon: const Icon(AppIcons.close),
                  ),
                ],
              ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    AppIconButton(
                      onPressed: sending || !canSend ? null : chooseImage,
                      tooltip: 'Chọn ảnh để xem trước',
                      icon: const Icon(AppIcons.photoOutlined),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: AppField(
                        controller: text,
                        enabled: !sending && canSend,
                        maxLength: 2000,
                        minLines: 1,
                        maxLines: 4,
                        decoration: const AppInput(
                          hintText: 'Nhập tin nhắn',
                          counterText: '',
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    AppIconButton(
                      onPressed: sending || !canSend ? null : send,
                      tooltip: 'Gửi tin nhắn',
                      style: const AppButtonStyle(
                        backgroundColor: AppColors.accentStrong,
                        foregroundColor: AppColors.surface,
                      ),
                      icon: sending
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: AppSpinner(strokeWidth: 2),
                            )
                          : const Icon(AppIcons.send),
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

class RemoteBookingScreen extends StatefulWidget {
  const RemoteBookingScreen({
    super.key,
    required this.store,
    required this.room,
  });
  final InteractionStore store;
  final Room room;
  @override
  State<RemoteBookingScreen> createState() => _RemoteBookingScreenState();
}

class _RemoteBookingScreenState extends State<RemoteBookingScreen> {
  final phone = TextEditingController();
  final note = TextEditingController();
  final form = GlobalKey<FormState>();
  DateTime? starts;
  ViewingSlot? selectedSlot;
  late final ViewingSlotStore slots;
  String? error;
  bool busy = false;
  late final String? session = widget.store.userId;
  @override
  void initState() {
    super.initState();
    slots = ViewingSlotStore(widget.store.api, widget.room.id);
    slots.load();
  }

  Future<void> reloadSlots() async {
    await slots.load();
    if (!mounted) return;
    final selected = selectedSlot;
    if (selected != null &&
        slots.error == null &&
        !slots.slots.any(
          (s) =>
              s.id == selected.id &&
              s.revision == selected.revision &&
              s.available,
        )) {
      setState(() {
        selectedSlot = null;
        starts = null;
        error = 'Khung giờ đã thay đổi. Hãy chọn lại.';
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (phone.text.isEmpty) {
      phone.text = AuthScope.of(context)?.user?.phone ?? '';
    }
  }

  @override
  void dispose() {
    slots.dispose();
    phone.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate() || busy) return;
    if (starts == null || !starts!.isAfter(DateTime.now())) {
      setState(() => error = 'Hãy chọn ngày giờ trong tương lai.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.store.book(
        widget.room.id,
        starts!,
        phone.text.trim(),
        note.text.trim(),
        slotId: selectedSlot?.id,
        slotRevision: selectedSlot?.revision,
      );
      if (mounted) {
        AppMessenger.of(context).showSnackBar(
          const AppNotice(
            content: Text(
              'Đã gửi yêu cầu xem phòng. Đang chờ chủ tin xác nhận.',
            ),
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([widget.store, slots]),
    builder: (context, _) {
      if (!widget.store.signedIn || widget.store.userId != session) {
        return _sessionEnded();
      }
      return PopScope(
        canPop: !busy,
        child: AppPage(
          appBar: AppHeader(title: const Text('Hẹn xem phòng')),
          body: Form(
            key: form,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(widget.room.title, style: AppType.sectionTitle),
                const SizedBox(height: 6),
                Text(
                  'Địa điểm gặp: ${widget.room.address}',
                  style: AppType.body,
                ),
                const SizedBox(height: 6),
                Text(
                  widget.room.price,
                  style: AppType.itemTitle.copyWith(color: AppColors.accent),
                ),
                const SizedBox(height: 24),
                const Text('Thời gian xem phòng', style: AppType.itemTitle),
                const SizedBox(height: 5),
                const Text(
                  'Mỗi lượt 1 giờ, theo giờ trên thiết bị. Lịch được xác nhận khi chủ tin đồng ý.',
                  style: AppType.supporting,
                ),
                const SizedBox(height: 12),
                if (slots.loading) const AppLoading(),
                if (slots.error != null)
                  Text('Không tải được giờ công bố: ${slots.error}'),
                if (!slots.loading &&
                    slots.error == null &&
                    !slots.slots.any((s) => s.available))
                  const Text(
                    'Chưa có giờ trống. Bạn có thể đề xuất thời gian khác.',
                    style: AppType.supporting,
                  ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final slot in slots.slots.where((s) => s.available))
                      AppChip(
                        label: Text(slot.label),
                        selected: selectedSlot?.id == slot.id,
                        onSelected: busy || slots.loading
                            ? null
                            : (value) {
                                setState(() {
                                  selectedSlot = value ? slot : null;
                                  starts = value ? slot.starts : null;
                                  error = null;
                                });
                              },
                      ),
                  ],
                ),
                AppTextButton.icon(
                  onPressed: busy || slots.loading ? null : reloadSlots,
                  icon: const Icon(AppIcons.refresh),
                  label: const Text('Tải lại khung giờ'),
                ),
                AppOutlineButton.icon(
                  onPressed: busy
                      ? null
                      : () async {
                          final value = await pickMeetingTime(
                            context,
                            initial: starts,
                          );
                          if (value != null && mounted) {
                            setState(() {
                              starts = value;
                              selectedSlot = null;
                              error = null;
                            });
                          }
                        },
                  icon: const Icon(AppIcons.calendarMonth),
                  label: Text(
                    starts == null
                        ? 'Chọn ngày giờ'
                        : selectedSlot != null
                        ? 'Đề xuất thời gian khác'
                        : formatMeetingTime(starts!),
                  ),
                ),
                const SizedBox(height: 22),
                AppFormField(
                  controller: phone,
                  enabled: !busy,
                  keyboardType: TextInputType.phone,
                  decoration: const AppInput(
                    labelText: 'Số điện thoại liên hệ',
                  ),
                  validator: (value) =>
                      RegExp(r'^0\d{9}$').hasMatch(value?.trim() ?? '')
                      ? null
                      : 'Nhập 10 chữ số, bắt đầu bằng 0.',
                ),
                const SizedBox(height: 16),
                AppFormField(
                  controller: note,
                  enabled: !busy,
                  maxLength: 500,
                  maxLines: 3,
                  decoration: const AppInput(
                    labelText: 'Ghi chú',
                    hintText: 'Bạn có thể để trống',
                  ),
                ),
                const SizedBox(height: 18),
                if (error != null)
                  Text(
                    error!,
                    style: TextStyle(
                      color: AppTheme.of(context).colorScheme.error,
                    ),
                  ),
                AppButton(
                  onPressed: busy ? null : submit,
                  child: Text(busy ? 'Đang gửi…' : 'Gửi yêu cầu hẹn xem'),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class RemoteAppointmentsScreen extends StatefulWidget {
  const RemoteAppointmentsScreen({
    super.key,
    required this.store,
    this.initialGroup = 'sent',
    this.targetId,
  });
  final InteractionStore store;
  final String initialGroup;
  final String? targetId;
  @override
  State<RemoteAppointmentsScreen> createState() =>
      _RemoteAppointmentsScreenState();
}

class _RemoteAppointmentsScreenState extends State<RemoteAppointmentsScreen> {
  late final String? session = widget.store.userId;
  late String group = widget.initialGroup;
  String filter = 'all';
  bool busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    widget.store.refresh();
  }

  Future<void> act(ViewingAppointment appointment, String action) async {
    if (busy) return;
    DateTime? time;
    if (action == 'propose') {
      time = await pickMeetingTime(context, initial: appointment.startsAt);
      if (time == null || !mounted) return;
    }
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (context) => AppDialog(
        title: Text(switch (action) {
          'cancel' => 'Hủy lịch hẹn?',
          'reject' => 'Từ chối yêu cầu?',
          'confirm' => 'Xác nhận lịch hẹn?',
          'complete' => 'Đánh dấu đã hoàn thành?',
          'acceptProposal' => 'Đồng ý giờ được đề xuất?',
          'rejectProposal' => 'Từ chối giờ được đề xuất?',
          _ => 'Gửi đề xuất giờ mới?',
        }),
        content: Text(
          '${appointment.room.title}\n${formatMeetingTime(time ?? appointment.proposedAt ?? appointment.startsAt)}',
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
    if (confirmed != true || !mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.store.act(appointment, action, starts: time);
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
      if (!store.signedIn || store.userId != session) return _sessionEnded();
      final items = store.appointments
          .where(
            (item) =>
                item.isOwner == (group == 'received') &&
                (filter == 'all' || item.status == filter) &&
                (widget.targetId == null || item.id == widget.targetId),
          )
          .toList();
      return AppPage(
        appBar: AppHeader(
          title: const Text('Lịch hẹn xem phòng'),
          actions: [
            AppIconButton(
              onPressed: store.refresh,
              tooltip: 'Tải lại lịch hẹn',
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
                          'pending': 'Chờ xác nhận',
                          'confirmed': 'Đã xác nhận',
                          'completed': 'Đã hoàn thành',
                          'rejected': 'Bị từ chối',
                          'cancelled': 'Đã hủy',
                        }.entries
                        .map(
                          (item) => Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: AppChip(
                              label: Text(item.value),
                              selected: filter == item.key,
                              onSelected: (_) =>
                                  setState(() => filter = item.key),
                            ),
                          ),
                        )
                        .toList(),
              ),
            ),
            if (store.loading || busy) const AppLoading(),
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
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('Chưa có lịch hẹn trong nhóm này.'),
                      ),
                    ...items.map(
                      (item) => AppCard(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.room.title, style: AppType.itemTitle),
                              const SizedBox(height: 6),
                              Text(
                                item.label,
                                style: AppType.label.copyWith(
                                  color: switch (item.status) {
                                    'pending' => AppColors.warning,
                                    'confirmed' ||
                                    'completed' => AppColors.success,
                                    'rejected' => AppColors.danger,
                                    _ => AppColors.muted,
                                  },
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Lịch hiện tại: ${formatMeetingTime(item.startsAt)}',
                              ),
                              Text('Địa điểm: ${item.room.address}'),
                              Text(
                                '${item.isOwner ? 'Người hẹn' : 'Người đăng'}: ${item.otherName}',
                              ),
                              if (item.isOwner)
                                Text('Liên hệ người hẹn: ${item.phone}'),
                              if (item.note.isNotEmpty)
                                Text('Ghi chú: ${item.note}'),
                              if (item.proposedAt != null)
                                Text(
                                  'Đề xuất đang chờ: ${formatMeetingTime(item.proposedAt!)} • ${item.proposalIsMine ? 'Bạn đề xuất' : 'Bên còn lại đề xuất'}',
                                ),
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  AppTextButton(
                                    onPressed: busy
                                        ? null
                                        : () async {
                                            setState(() {
                                              busy = true;
                                              error = null;
                                            });
                                            try {
                                              final conversation = await store
                                                  .appointmentConversation(
                                                    item,
                                                  );
                                              if (context.mounted) {
                                                await Navigator.push(
                                                  context,
                                                  CupertinoPageRoute(
                                                    builder: (_) =>
                                                        DirectChatScreen(
                                                          store: store,
                                                          conversation:
                                                              conversation,
                                                        ),
                                                  ),
                                                );
                                              }
                                            } catch (e) {
                                              if (mounted) {
                                                setState(
                                                  () => error = e.toString(),
                                                );
                                              }
                                            } finally {
                                              if (mounted) {
                                                setState(() => busy = false);
                                              }
                                            }
                                          },
                                    child: const Text('Nhắn tin'),
                                  ),
                                  if (item.active &&
                                      item.proposedAt == null) ...[
                                    if (item.isOwner &&
                                        item.status == 'pending') ...[
                                      AppButton(
                                        onPressed: busy
                                            ? null
                                            : () => act(item, 'confirm'),
                                        child: const Text('Đồng ý'),
                                      ),
                                      AppTextButton(
                                        onPressed: busy
                                            ? null
                                            : () => act(item, 'reject'),
                                        child: const Text('Từ chối'),
                                      ),
                                    ],
                                    AppOutlineButton(
                                      onPressed: busy
                                          ? null
                                          : () => act(item, 'propose'),
                                      child: const Text('Đề xuất giờ khác'),
                                    ),
                                    if (item.isOwner &&
                                        item.status == 'confirmed' &&
                                        !item.startsAt.isAfter(DateTime.now()))
                                      AppTextButton(
                                        onPressed: busy
                                            ? null
                                            : () => act(item, 'complete'),
                                        child: const Text('Đã hoàn thành'),
                                      ),
                                  ],
                                  if (item.proposedAt != null &&
                                      !item.proposalIsMine &&
                                      item.active) ...[
                                    AppButton(
                                      onPressed: busy
                                          ? null
                                          : () => act(item, 'acceptProposal'),
                                      child: const Text('Đồng ý giờ mới'),
                                    ),
                                    AppTextButton(
                                      onPressed: busy
                                          ? null
                                          : () => act(item, 'rejectProposal'),
                                      child: const Text('Từ chối giờ mới'),
                                    ),
                                  ],
                                  if (item.active)
                                    AppTextButton(
                                      onPressed: busy
                                          ? null
                                          : () => act(item, 'cancel'),
                                      child: const Text('Hủy lịch'),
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

Future<void> openRemoteChat(BuildContext context, Room room) async {
  final store = InteractionScope.of(context);
  if (store == null) return;
  final owner = room.id.split(':').first == store.userId;
  await Navigator.push(
    context,
    CupertinoPageRoute(
      builder: (_) => owner
          ? ConversationsView(store: store, roomId: room.id, fullPage: true)
          : OpenChatScreen(room: room, store: store),
    ),
  );
}
