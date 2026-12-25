import '../kit.dart';

import '../../models/room.dart';
import '../../state/room_store.dart';
import '../design_system.dart';
import 'appointment_booking_screen.dart';
import '../interaction_scope.dart';
import 'interaction_screens.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.room, required this.store});

  final Room room;
  final RoomStore store;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _textController = TextEditingController();
  final _scrollController = ScrollController();

  static const _quickPrompts = [
    'Phòng còn không ạ?',
    'Chi phí điện nước thế nào chị?',
    'Mình muốn hẹn xem phòng được không?',
  ];

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _send([String? customText]) {
    final text = (customText ?? _textController.text).trim();
    if (text.isEmpty) return;

    widget.store.sendMessage(widget.room.id, text, isMe: true);
    if (customText == null) {
      _textController.clear();
    }

    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 80,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final remote = InteractionScope.of(context);
    if (remote != null) {
      if (widget.room.id.split(':').first == remote.userId) {
        return ConversationsView(
          store: remote,
          roomId: widget.room.id,
          fullPage: true,
        );
      }
      return OpenChatScreen(room: widget.room, store: remote);
    }
    return AppPage(
      backgroundColor: AppColors.background,
      appBar: AppHeader(
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Chị Hương · Chủ trọ',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.text,
              ),
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: AppColors.accentStrong,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                const Expanded(
                  child: Text(
                    'Đang hoạt động',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        leading: AppIconButton(
          icon: const Icon(AppIcons.arrowBackRounded, color: AppColors.text),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          AppIconButton(
            icon: const Icon(
              AppIcons.calendarMonthOutlined,
              color: AppColors.accent,
            ),
            tooltip: 'Hẹn xem phòng',
            onPressed: () => Navigator.push(
              context,
              CupertinoPageRoute(
                builder: (_) => AppointmentBookingScreen(
                  room: widget.room,
                  store: widget.store,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Thẻ tin phòng liên quan (Section 13 spec)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              boxShadow: AppShadows.card,
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.selectedSurface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    AppIcons.homeWorkOutlined,
                    color: AppColors.accent,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.room.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${widget.room.price} · ${widget.room.address}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                AppTextButton(
                  onPressed: () => Navigator.push(
                    context,
                    CupertinoPageRoute(
                      builder: (_) => AppointmentBookingScreen(
                        room: widget.room,
                        store: widget.store,
                      ),
                    ),
                  ),
                  style: AppTextButton.styleFrom(
                    backgroundColor: AppColors.selectedSurface,
                    foregroundColor: AppColors.accent,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    shape: AppShape(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text(
                    'Hẹn xem',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          // Danh sách tin nhắn
          Expanded(
            child: AnimatedBuilder(
              animation: widget.store,
              builder: (context, _) {
                final messages = widget.store.getMessages(widget.room.id);
                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (context, i) {
                    final msg = messages[i];
                    return Align(
                      alignment: msg.isMe
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.76,
                        ),
                        decoration: BoxDecoration(
                          color: msg.isMe
                              ? AppColors.accent
                              : AppColors.surface,
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(16),
                            topRight: const Radius.circular(16),
                            bottomLeft: Radius.circular(msg.isMe ? 16 : 4),
                            bottomRight: Radius.circular(msg.isMe ? 4 : 16),
                          ),
                          boxShadow: AppShadows.card,
                        ),
                        child: Column(
                          crossAxisAlignment: msg.isMe
                              ? CrossAxisAlignment.end
                              : CrossAxisAlignment.start,
                          children: [
                            Text(
                              msg.text,
                              style: TextStyle(
                                fontSize: 14,
                                color: msg.isMe
                                    ? AppPalette.white
                                    : AppColors.text,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              msg.time,
                              style: TextStyle(
                                fontSize: 12,
                                color: msg.isMe
                                    ? AppPalette.white70
                                    : AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          // Câu hỏi nhanh (Quick Prompts)
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _quickPrompts.map((prompt) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: AppChip(
                      label: Text(
                        prompt,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      backgroundColor: AppColors.selectedSurface,
                      side: BorderSide.none,
                      shape: AppShape(borderRadius: BorderRadius.circular(14)),
                      onPressed: () => _send(prompt),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          // Ô nhập tin nhắn
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                boxShadow: AppShadows.card,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: AppField(
                      controller: _textController,
                      decoration: AppInput(
                        hintText: 'Nhập tin nhắn...',
                        filled: true,
                        fillColor: AppColors.background,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        border: AppInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  AppIconButton(
                    style: AppIconButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      foregroundColor: AppPalette.white,
                    ),
                    icon: const Icon(AppIcons.sendRounded, size: 20),
                    onPressed: () => _send(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
