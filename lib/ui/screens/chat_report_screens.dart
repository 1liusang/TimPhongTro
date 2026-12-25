import 'dart:convert';

import '../kit.dart';

import '../../models/interactions.dart';
import '../../models/chat_report.dart';
import '../../services/auth_repository.dart';
import '../../state/chat_safety_store.dart';
import '../auth_scope.dart';
import 'account_screens.dart';

const chatReportCategories = {
  'spam': 'Tin rác / quảng cáo',
  'harassment': 'Quấy rối / xúc phạm',
  'scam': 'Nghi ngờ lừa đảo',
  'other': 'Vấn đề khác',
};
const chatReportStatuses = {
  'pending': 'Chờ xử lý',
  'resolved': 'Đã ghi nhận và xử lý',
  'dismissed': 'Không đủ cơ sở / bác bỏ',
};

Widget _ended() => const AppPage(
  body: Center(child: Text('Phiên đăng nhập đã thay đổi. Hãy quay lại.')),
);

Widget _evidence(
  String text,
  String image,
  String name,
  DateTime time,
) => AppCard(
  child: Padding(
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$name • ${time.day}/${time.month}/${time.year} ${AppTime.fromDateTime(time).format24()}',
        ),
        if (text.isNotEmpty) Text(text),
        if (image.isNotEmpty)
          Image.memory(
            base64Decode(image),
            height: 140,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Text('Không hiển thị được ảnh.'),
          ),
      ],
    ),
  ),
);

extension on AppTime {
  String format24() =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
}

class ChatReportFormScreen extends StatefulWidget {
  const ChatReportFormScreen({
    super.key,
    required this.api,
    required this.conversation,
    required this.messages,
  });
  final BackendApi api;
  final Conversation conversation;
  final List<DirectMessage> messages;
  @override
  State<ChatReportFormScreen> createState() => _ChatReportFormScreenState();
}

class _ChatReportFormScreenState extends State<ChatReportFormScreen> {
  late final ChatSafetyStore store = ChatSafetyStore(widget.api);
  final description = TextEditingController();
  final form = GlobalKey<FormState>();
  final selected = <int>{};
  String category = 'spam';
  bool allowPop = false;
  bool get dirty => description.text.isNotEmpty || selected.isNotEmpty;
  @override
  void dispose() {
    store.dispose();
    description.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    if (selected.isEmpty) {
      AppMessenger.of(context).showSnackBar(
        const AppNotice(
          content: Text('Chọn ít nhất một tin nhắn làm bằng chứng.'),
        ),
      );
      return;
    }
    final confirm = await showAppDialog<bool>(
      context: context,
      builder: (c) => AppDialog(
        title: const Text('Gửi báo cáo hội thoại?'),
        content: Text(
          'Quản trị viên sẽ xem mô tả và ${selected.length} tin nhắn bạn chọn, gồm ảnh nếu có. Người được báo cáo không được xem báo cáo này. Báo cáo không tự chặn người dùng.',
        ),
        actions: [
          AppTextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Kiểm tra lại'),
          ),
          AppButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Xác nhận gửi'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted || !store.active) return;
    final saved = await store.submit(
      widget.conversation.id,
      category,
      description.text,
      selected.toList(),
    );
    if (!mounted || !saved) return;
    setState(() => allowPop = true);
    AppMessenger.of(context).showSnackBar(
      const AppNotice(
        content: Text(
          'Đã tiếp nhận báo cáo. Theo dõi tại Cá nhân → Báo cáo hội thoại của tôi.',
        ),
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context, true);
    });
  }

  @override
  Widget build(BuildContext context) {
    AuthScope.of(context);
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        if (!store.active) return _ended();
        final candidates = widget.messages.where((m) => !m.isMe).toList();
        return PopScope(
          canPop: allowPop || (!dirty && !store.busy),
          onPopInvokedWithResult: (didPop, result) async {
            if (didPop || store.busy) return;
            final discard = await showAppDialog<bool>(
              context: context,
              builder: (c) => AppDialog(
                title: const Text('Bỏ báo cáo chưa gửi?'),
                actions: [
                  AppTextButton(
                    onPressed: () => Navigator.pop(c, false),
                    child: const Text('Tiếp tục nhập'),
                  ),
                  AppTextButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: const Text('Bỏ thay đổi'),
                  ),
                ],
              ),
            );
            if (discard == true && mounted) {
              setState(() => allowPop = true);
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) Navigator.pop(context);
              });
            }
          },
          child: AppPage(
            appBar: AppHeader(title: const Text('Báo cáo hội thoại')),
            body: Form(
              key: form,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    'Báo cáo ${widget.conversation.otherName}',
                    style: AppTheme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Chỉ các tin nhắn bạn chọn và mô tả bên dưới được gửi cho quản trị viên. Không chia sẻ thông tin cá nhân không liên quan.',
                  ),
                  const SizedBox(height: 16),
                  AppSelectField<String>(
                    initialValue: category,
                    decoration: const AppInput(labelText: 'Lý do báo cáo'),
                    items: chatReportCategories.entries
                        .map(
                          (e) =>
                              AppSelectItem(value: e.key, child: Text(e.value)),
                        )
                        .toList(),
                    onChanged: store.busy
                        ? null
                        : (v) => setState(() => category = v!),
                  ),
                  const SizedBox(height: 16),
                  AppFormField(
                    controller: description,
                    enabled: !store.busy,
                    maxLength: 1000,
                    minLines: 3,
                    maxLines: 6,
                    onChanged: (_) => setState(() {}),
                    decoration: const AppInput(
                      labelText: 'Mô tả sự việc (20–1000 ký tự)',
                    ),
                    validator: (v) => (v ?? '').trim().length < 20
                        ? 'Nhập mô tả ít nhất 20 ký tự.'
                        : null,
                  ),
                  Text('Bằng chứng đã chọn: ${selected.length}/5'),
                  if (candidates.isEmpty)
                    const Text('Chưa có tin nhắn từ người này để báo cáo.'),
                  for (final message in candidates)
                    Column(
                      children: [
                        AppCheckRow(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            message.text.isEmpty
                                ? 'Tin nhắn hình ảnh'
                                : message.text,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${message.createdAt.day}/${message.createdAt.month} ${AppTime.fromDateTime(message.createdAt).format24()}',
                          ),
                          value: selected.contains(message.id),
                          onChanged: store.busy
                              ? null
                              : (value) {
                                  if (value == true && selected.length >= 5) {
                                    AppMessenger.of(context).showSnackBar(
                                      const AppNotice(
                                        content: Text(
                                          'Chọn tối đa 5 tin nhắn.',
                                        ),
                                      ),
                                    );
                                    return;
                                  }
                                  setState(() {
                                    value == true
                                        ? selected.add(message.id)
                                        : selected.remove(message.id);
                                  });
                                },
                        ),
                        if (selected.contains(message.id) &&
                            message.image.isNotEmpty)
                          Image.memory(
                            base64Decode(message.image),
                            height: 140,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) =>
                                const Text('Không hiển thị được ảnh.'),
                          ),
                      ],
                    ),
                  if (store.error != null)
                    Text(
                      store.error!,
                      style: TextStyle(
                        color: AppTheme.of(context).colorScheme.error,
                      ),
                    ),
                  const SizedBox(height: 16),
                  AppButton(
                    onPressed: store.busy || candidates.isEmpty ? null : submit,
                    child: Text(
                      store.busy ? 'Đang gửi…' : 'Kiểm tra và gửi báo cáo',
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class ChatReportsScreen extends StatefulWidget {
  const ChatReportsScreen({super.key, required this.api, this.admin = false});
  final BackendApi api;
  final bool admin;
  @override
  State<ChatReportsScreen> createState() => _ChatReportsScreenState();
}

class _ChatReportsScreenState extends State<ChatReportsScreen> {
  late final ChatSafetyStore store;
  String status = 'all';
  @override
  void initState() {
    super.initState();
    store = ChatSafetyStore(widget.api, admin: widget.admin);
    store.load();
  }

  @override
  void dispose() {
    store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    AuthScope.of(context);
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        if (!store.active) return _ended();
        final items = store.reports
            .where((r) => status == 'all' || r.status == status)
            .toList();
        return AppPage(
          appBar: AppHeader(
            title: Text(
              widget.admin
                  ? 'Quản trị • Báo cáo hội thoại'
                  : 'Báo cáo hội thoại của tôi',
            ),
          ),
          body: AppRefresh(
            onRefresh: store.load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              children: [
                if (widget.admin)
                  const Text(
                    'Chỉ xem các tin nhắn đã được người gửi chủ động chọn làm bằng chứng. Quyền quản trị không mở toàn bộ hội thoại.',
                  ),
                AppSelect<String>(
                  value: status,
                  isExpanded: true,
                  items: {'all': 'Tất cả trạng thái', ...chatReportStatuses}
                      .entries
                      .map(
                        (e) =>
                            AppSelectItem(value: e.key, child: Text(e.value)),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => status = v!),
                ),
                if (store.loading) const AppLoading(),
                if (store.error != null) ...[
                  Text(store.error!),
                  AppTextButton(
                    onPressed: store.load,
                    child: const Text('Thử lại'),
                  ),
                ],
                if (items.isEmpty && !store.loading && store.error == null)
                  const Text('Chưa có báo cáo trong nhóm này.'),
                for (final report in items)
                  AppCard(
                    child: AppListRow(
                      title: Text(
                        '${chatReportCategories[report.category]} • ${report.targetName}',
                      ),
                      subtitle: Text(
                        '${report.roomTitle}\n${chatReportStatuses[report.status]}',
                      ),
                      isThreeLine: true,
                      trailing: const Icon(AppIcons.chevronRight),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          CupertinoPageRoute(
                            builder: (_) => ChatReportDetailScreen(
                              api: widget.api,
                              id: report.id,
                              admin: widget.admin,
                            ),
                          ),
                        );
                        if (mounted) store.load();
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class ChatReportDetailScreen extends StatefulWidget {
  const ChatReportDetailScreen({
    super.key,
    required this.api,
    required this.id,
    this.admin = false,
  });
  final BackendApi api;
  final String id;
  final bool admin;
  @override
  State<ChatReportDetailScreen> createState() => _ChatReportDetailScreenState();
}

class _ChatReportDetailScreenState extends State<ChatReportDetailScreen> {
  late final ChatSafetyStore store;
  final feedback = TextEditingController();
  final form = GlobalKey<FormState>();
  @override
  void initState() {
    super.initState();
    store = ChatSafetyStore(widget.api, admin: widget.admin);
    load();
  }

  Future<void> load() => store.load(id: widget.id);
  @override
  void dispose() {
    store.dispose();
    feedback.dispose();
    super.dispose();
  }

  Future<void> review(ChatReport report, String action) async {
    if (!form.currentState!.validate()) return;
    final confirm = await showAppDialog<bool>(
      context: context,
      builder: (c) => AppDialog(
        title: Text(
          action == 'resolved'
              ? 'Ghi nhận đã xử lý báo cáo?'
              : 'Bác bỏ báo cáo?',
        ),
        content: Text(
          '${feedback.text.trim()}\n\nKết quả sẽ hiển thị cho người gửi. Thao tác này ghi nhận kết quả, không tự khóa tài khoản.',
        ),
        actions: [
          AppTextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Quay lại'),
          ),
          AppButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
    if (confirm == true &&
        mounted &&
        await store.review(report, action, feedback.text) &&
        mounted) {
      feedback.clear();
      AppMessenger.of(
        context,
      ).showSnackBar(const AppNotice(content: Text('Đã lưu kết quả xử lý.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    AuthScope.of(context);
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        if (!store.active) return _ended();
        final report = store.detail;
        return PopScope(
          canPop: !store.busy,
          child: AppPage(
            appBar: AppHeader(title: const Text('Chi tiết báo cáo')),
            body: Form(
              key: form,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (store.loading || store.busy) const AppLoading(),
                  if (store.error != null) ...[
                    Text(store.error!),
                    AppTextButton(
                      onPressed: store.busy ? null : load,
                      child: const Text('Tải lại'),
                    ),
                  ],
                  if (report != null) ...[
                    Text(
                      chatReportStatuses[report.status]!,
                      style: AppTheme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      'Người gửi: ${report.reporterName}\nNgười được báo cáo: ${report.targetName}\nTin phòng: ${report.roomTitle}',
                    ),
                    const SizedBox(height: 16),
                    Text(chatReportCategories[report.category]!),
                    Text(report.description),
                    if (widget.admin && report.targetId.isNotEmpty)
                      AppTextButton.icon(
                        onPressed: store.busy
                            ? null
                            : () => Navigator.push(
                                context,
                                CupertinoPageRoute(
                                  builder: (_) => AdminAccountDetailScreen(
                                    api: widget.api,
                                    id: report.targetId,
                                  ),
                                ),
                              ),
                        icon: const Icon(AppIcons.manageAccountsOutlined),
                        label: const Text('Quản lý tài khoản được báo cáo'),
                      ),
                    if (report.feedback.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      const Text('Phản hồi quản trị'),
                      Text(report.feedback),
                    ],
                    const SizedBox(height: 16),
                    const Text('Tin nhắn được gửi làm bằng chứng'),
                    for (final e in report.evidence)
                      _evidence(e.text, e.image, e.senderName, e.created),
                    if (widget.admin && report.status == 'pending') ...[
                      const SizedBox(height: 20),
                      AppFormField(
                        controller: feedback,
                        enabled: !store.busy && !store.loading,
                        minLines: 2,
                        maxLines: 5,
                        maxLength: 1000,
                        decoration: const AppInput(
                          labelText: 'Kết quả xử lý / lý do (bắt buộc)',
                        ),
                        validator: (v) => (v ?? '').trim().isEmpty
                            ? 'Nhập kết quả hoặc lý do xử lý.'
                            : null,
                      ),
                      AppButton(
                        onPressed: store.busy || store.loading
                            ? null
                            : () => review(report, 'resolved'),
                        child: const Text('Ghi nhận đã xử lý'),
                      ),
                      AppOutlineButton(
                        onPressed: store.busy || store.loading
                            ? null
                            : () => review(report, 'dismissed'),
                        child: const Text('Bác bỏ báo cáo'),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
