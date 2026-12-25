import '../kit.dart';

import '../../models/account.dart';
import '../../models/interactions.dart' show formatMeetingTime;
import '../../models/roommate_request.dart' show formatMoveDate;
import '../../services/auth_repository.dart';
import '../../state/account_store.dart';
import '../../state/room_store.dart';
import '../auth_scope.dart';

Widget _ended() => const AppPage(
  body: Center(child: Text('Phiên đăng nhập đã thay đổi. Hãy quay lại.')),
);
Widget _history(List<AccountEvent> events) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    const Text(
      'Lịch sử xử lý',
      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
    ),
    if (events.isEmpty)
      const Padding(
        padding: EdgeInsets.all(12),
        child: Text('Chưa có cảnh báo hoặc quyết định xử lý.'),
      ),
    for (final e in events)
      AppCard(
        child: AppListRow(
          title: Text(e.label),
          subtitle: Text(
            '${formatMeetingTime(e.created)} • ${e.adminName}\n${e.reason}',
          ),
          isThreeLine: true,
        ),
      ),
  ],
);

class AdminAccountsScreen extends StatefulWidget {
  const AdminAccountsScreen({super.key, required this.api, this.rooms});
  final BackendApi api;
  final RoomStore? rooms;
  @override
  State<AdminAccountsScreen> createState() => _AdminAccountsScreenState();
}

class _AdminAccountsScreenState extends State<AdminAccountsScreen> {
  late final AccountStore store;
  final query = TextEditingController();
  String status = 'all';
  @override
  void initState() {
    super.initState();
    store = AccountStore(widget.api);
    reload();
  }

  Future<void> reload() => store.list(query: query.text.trim(), status: status);
  @override
  void dispose() {
    store.dispose();
    query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    AuthScope.of(context);
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        if (!store.active) return _ended();
        return AppPage(
          appBar: AppHeader(title: const Text('Quản trị • Tài khoản')),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    AppField(
                      controller: query,
                      enabled: !store.loading,
                      maxLength: 100,
                      onSubmitted: (_) => reload(),
                      decoration: AppInput(
                        labelText: 'Tìm theo tên hoặc số điện thoại',
                        counterText: '',
                        suffixIcon: AppIconButton(
                          onPressed: store.loading ? null : reload,
                          icon: const Icon(AppIcons.search),
                          tooltip: 'Tìm tài khoản',
                        ),
                      ),
                    ),
                    AppSelect<String>(
                      value: status,
                      isExpanded: true,
                      items: const [
                        AppSelectItem(
                          value: 'all',
                          child: Text('Tất cả tài khoản'),
                        ),
                        AppSelectItem(
                          value: 'active',
                          child: Text('Đang hoạt động'),
                        ),
                        AppSelectItem(
                          value: 'locked',
                          child: Text('Đang bị khóa'),
                        ),
                      ],
                      onChanged: store.loading
                          ? null
                          : (v) {
                              setState(() => status = v!);
                              reload();
                            },
                    ),
                  ],
                ),
              ),
              if (store.loading) const AppLoading(),
              Expanded(
                child: AppRefresh(
                  onRefresh: reload,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    children: [
                      Text('${store.total} tài khoản'),
                      if (store.error != null) ...[
                        Text(store.error!),
                        AppTextButton(
                          onPressed: store.loading ? null : reload,
                          child: const Text('Thử lại'),
                        ),
                      ],
                      if (store.accounts.isEmpty &&
                          !store.loading &&
                          store.error == null)
                        const Text('Không tìm thấy tài khoản phù hợp.'),
                      for (final account in store.accounts)
                        AppCard(
                          child: AppListRow(
                            title: Text(account.name),
                            subtitle: Text(
                              '${account.phone} • ${account.role == 'admin' ? 'Quản trị viên' : 'Người dùng'}\n${account.label}',
                            ),
                            isThreeLine: true,
                            trailing: Icon(
                              account.locked
                                  ? AppIcons.lockOutline
                                  : AppIcons.chevronRight,
                            ),
                            onTap: () async {
                              await Navigator.push(
                                context,
                                CupertinoPageRoute(
                                  builder: (_) => AdminAccountDetailScreen(
                                    api: widget.api,
                                    id: account.id,
                                    rooms: widget.rooms,
                                  ),
                                ),
                              );
                              if (mounted) reload();
                            },
                          ),
                        ),
                      if (store.nextOffset != null)
                        AppTextButton(
                          onPressed: store.loading
                              ? null
                              : () => store.list(more: true),
                          child: const Text('Tải thêm tài khoản'),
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
}

class AdminAccountDetailScreen extends StatefulWidget {
  const AdminAccountDetailScreen({
    super.key,
    required this.api,
    required this.id,
    this.rooms,
  });
  final BackendApi api;
  final String id;
  final RoomStore? rooms;
  @override
  State<AdminAccountDetailScreen> createState() =>
      _AdminAccountDetailScreenState();
}

class _AdminAccountDetailScreenState extends State<AdminAccountDetailScreen> {
  late final AccountStore store;
  final reason = TextEditingController();
  final form = GlobalKey<FormState>();
  bool allowPop = false;
  @override
  void initState() {
    super.initState();
    store = AccountStore(widget.api);
    load();
  }

  Future<void> load() => store.loadDetail(widget.id);
  @override
  void dispose() {
    store.dispose();
    reason.dispose();
    super.dispose();
  }

  Future<void> act(ManagedAccount account, String action) async {
    if (!form.currentState!.validate() || store.loading || store.busy) return;
    final title = switch (action) {
      'warn' => 'Gửi cảnh báo tài khoản?',
      'lock' => 'Khóa tài khoản?',
      _ => 'Mở khóa tài khoản?',
    };
    final effect = switch (action) {
      'warn' => 'Cảnh báo được gửi riêng cho người dùng và lưu trong lịch sử.',
      'lock' => 'Kết thúc tất cả phiên đăng nhập, tạm ngừng công khai tin và ngăn liên hệ mới. Giữ nguyên lịch sử chat và lịch hẹn.',
      _ => 'Cho phép đăng nhập lại. Tin đã duyệt đang hiển thị được công khai trở lại; tin nháp, ẩn hoặc đã đóng giữ nguyên trạng thái.',
    };
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (c) => AppDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Text(
            '${account.name} • ${account.phone}\n\n${reason.text.trim()}\n\n$effect',
          ),
        ),
        actions: [
          AppTextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Kiểm tra lại'),
          ),
          AppButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || !store.active) return;
    if (await store.act(account, action, reason.text) && mounted) {
      reason.clear();
      setState(() {});
      widget.rooms?.loadPublicRooms();
      widget.rooms?.loadSavedRooms();
      AppMessenger.of(context).showSnackBar(
        const AppNotice(content: Text('Đã lưu quyết định quản trị tài khoản.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    AuthScope.of(context);
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        if (!store.active) return _ended();
        final account = store.detail;
        return PopScope(
          canPop: allowPop || (!store.busy && reason.text.isEmpty),
          onPopInvokedWithResult: (didPop, result) async {
            if (didPop || store.busy) return;
            final discard = await showAppDialog<bool>(
              context: context,
              builder: (c) => AppDialog(
                title: const Text('Bỏ lý do chưa gửi?'),
                actions: [
                  AppTextButton(
                    onPressed: () => Navigator.pop(c, false),
                    child: const Text('Tiếp tục nhập'),
                  ),
                  AppButton(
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
            appBar: AppHeader(title: const Text('Quản lý tài khoản')),
            body: Form(
              key: form,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (store.loading || store.busy) const AppLoading(),
                  if (store.error != null) ...[
                    Text(
                      store.error!,
                      style: TextStyle(
                        color: AppTheme.of(context).colorScheme.error,
                      ),
                    ),
                    AppTextButton(
                      onPressed: store.loading || store.busy ? null : load,
                      child: const Text('Tải lại thông tin'),
                    ),
                  ],
                  if (account != null) ...[
                    Text(
                      account.name,
                      style: AppTheme.of(context).textTheme.headlineSmall,
                    ),
                    Text(account.phone),
                    Text(
                      '${account.role == 'admin' ? 'Quản trị viên' : 'Người dùng'} • ${account.label}',
                    ),
                    Text(
                      account.joined == null
                          ? 'Ngày tham gia chưa được ghi nhận'
                          : 'Tham gia từ ${formatMoveDate(account.joined!)}',
                    ),
                    Text(
                      '${account.totalListings} tin đăng • ${account.publicListings} đang công khai',
                    ),
                    if (account.lockReason.isNotEmpty)
                      Text('Lý do khóa hiện tại: ${account.lockReason}'),
                    const SizedBox(height: 20),
                    if (!account.canManage)
                      const Text(
                        'Tài khoản quản trị viên và tài khoản của chính bạn được bảo vệ khỏi các thao tác xử lý tại đây.',
                      ),
                    if (account.canManage) ...[
                      AppFormField(
                        controller: reason,
                        enabled: !store.busy && !store.loading,
                        maxLength: 1000,
                        minLines: 2,
                        maxLines: 5,
                        decoration: const AppInput(
                          labelText: 'Lý do xử lý (bắt buộc)',
                        ),
                        onChanged: (_) => setState(() {}),
                        validator: (v) => (v ?? '').trim().isEmpty
                            ? 'Nhập lý do xử lý tài khoản.'
                            : null,
                      ),
                      AppOutlineButton(
                        onPressed: store.busy || store.loading
                            ? null
                            : () => act(account, 'warn'),
                        child: const Text('Gửi cảnh báo'),
                      ),
                      AppButton(
                        onPressed: store.busy || store.loading
                            ? null
                            : () => act(
                                account,
                                account.locked ? 'unlock' : 'lock',
                              ),
                        child: Text(
                          account.locked
                              ? 'Mở khóa tài khoản'
                              : 'Khóa tài khoản',
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    _history(account.events),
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

class AccountStatusScreen extends StatefulWidget {
  const AccountStatusScreen({super.key, required this.api});
  final BackendApi api;
  @override
  State<AccountStatusScreen> createState() => _AccountStatusScreenState();
}

class _AccountStatusScreenState extends State<AccountStatusScreen> {
  late final AccountStore store;
  @override
  void initState() {
    super.initState();
    store = AccountStore(widget.api);
    store.loadMine();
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
        return AppPage(
          appBar: AppHeader(title: const Text('Tình trạng tài khoản')),
          body: AppRefresh(
            onRefresh: store.loadMine,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              children: [
                if (store.loading) const AppLoading(),
                if (store.error != null) ...[
                  Text(store.error!),
                  AppTextButton(
                    onPressed: store.loadMine,
                    child: const Text('Thử lại'),
                  ),
                ],
                if (!store.loading && store.error == null)
                  Text(
                    store.myStatus == 'active'
                        ? 'Tài khoản đang hoạt động'
                        : 'Tài khoản đang bị khóa',
                    style: AppTheme.of(context).textTheme.titleLarge,
                  ),
                const SizedBox(height: 16),
                _history(store.myEvents),
              ],
            ),
          ),
        );
      },
    );
  }
}
