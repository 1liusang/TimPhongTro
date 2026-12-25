import '../kit.dart';

import '../../services/auth_repository.dart';
import '../../state/profile_store.dart';
import '../../state/room_store.dart';
import '../../models/room.dart';
import '../../models/roommate_request.dart' show formatMoveDate;
import '../auth_scope.dart';
import '../widgets/profile_avatar.dart';
import '../widgets/room_card.dart';
import 'chat_screen.dart';

class ProfilePrivacyScreen extends StatefulWidget {
  const ProfilePrivacyScreen({
    super.key,
    required this.api,
    required this.rooms,
  });
  final BackendApi api;
  final RoomStore rooms;
  @override
  State<ProfilePrivacyScreen> createState() => _ProfilePrivacyScreenState();
}

class _ProfilePrivacyScreenState extends State<ProfilePrivacyScreen> {
  late final ProfilePrivacyStore store;
  bool allowPop = false;
  static const labels = {
    'showAvatar': 'Công khai ảnh đại diện',
    'showSchool': 'Công khai trường học',
    'showIntroduction': 'Công khai lời giới thiệu',
    'allowListingPhone': 'Cho phép công khai điện thoại trên tin đăng',
  };
  @override
  void initState() {
    super.initState();
    store = ProfilePrivacyStore(widget.api);
    store.load();
  }

  @override
  void dispose() {
    store.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (await store.save() && mounted) {
      widget.rooms.loadPublicRooms();
      widget.rooms.loadSavedRooms();
      AppMessenger.of(
        context,
      ).showSnackBar(const AppNotice(content: Text('Đã lưu quyền riêng tư.')));
    }
  }

  Future<void> reload() async {
    if (store.dirty) {
      final confirmed = await showAppDialog<bool>(
        context: context,
        builder: (c) => AppDialog(
          title: const Text('Tải lại và bỏ lựa chọn chưa lưu?'),
          actions: [
            AppTextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Tiếp tục sửa'),
            ),
            AppButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Tải lại'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    await store.load();
  }

  @override
  Widget build(BuildContext context) {
    AuthScope.of(context);
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        if (!store.active) {
          return const AppPage(
            body: Center(
              child: Text('Phiên đăng nhập đã thay đổi. Hãy quay lại.'),
            ),
          );
        }
        return PopScope(
          canPop: allowPop || (!store.dirty && !store.busy),
          onPopInvokedWithResult: (didPop, result) async {
            if (didPop || store.busy) return;
            final discard = await showAppDialog<bool>(
              context: context,
              builder: (c) => AppDialog(
                title: const Text('Bỏ thay đổi quyền riêng tư?'),
                actions: [
                  AppTextButton(
                    onPressed: () => Navigator.pop(c, false),
                    child: const Text('Tiếp tục sửa'),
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
            appBar: AppHeader(title: const Text('Quyền riêng tư')),
            body: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                  'Tên hiển thị luôn công khai. Các lựa chọn bên dưới áp dụng cho hồ sơ người đăng và hồ sơ được xem từ yêu cầu ở ghép.',
                ),
                const SizedBox(height: 12),
                const Text(
                  'Số điện thoại đăng nhập không xuất hiện trong hồ sơ công khai. Số liên hệ trên tin chỉ hiển thị khi bạn cho phép ở cả đây và từng tin. Số bạn chủ động gửi trong lịch hẹn vẫn được chia sẻ riêng với người nhận lịch.',
                ),
                if (store.loading || store.busy) const AppLoading(),
                if (store.values != null) ...[
                  for (final e in labels.entries)
                    AppToggleRow(
                      contentPadding: EdgeInsets.zero,
                      title: Text(e.value),
                      value: store.values![e.key] ?? true,
                      onChanged: store.busy || store.loading
                          ? null
                          : (v) => store.toggle(e.key, v),
                    ),
                  AppButton(
                    onPressed: store.busy || store.loading || !store.dirty
                        ? null
                        : save,
                    child: Text(
                      store.busy ? 'Đang lưu…' : 'Lưu quyền riêng tư',
                    ),
                  ),
                ],
                if (store.error != null) ...[
                  Text(
                    store.error!,
                    style: TextStyle(
                      color: AppTheme.of(context).colorScheme.error,
                    ),
                  ),
                  AppTextButton(
                    onPressed: store.busy || store.loading ? null : reload,
                    child: const Text('Tải lại / Thử lại'),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class PublicPosterProfileScreen extends StatefulWidget {
  const PublicPosterProfileScreen({
    super.key,
    required this.api,
    required this.ownerId,
    required this.rooms,
  });
  final BackendApi api;
  final String ownerId;
  final RoomStore rooms;
  @override
  State<PublicPosterProfileScreen> createState() =>
      _PublicPosterProfileScreenState();
}

class _PublicPosterProfileScreenState extends State<PublicPosterProfileScreen> {
  late final PublicProfileStore store;
  @override
  void initState() {
    super.initState();
    store = PublicProfileStore(widget.api, widget.ownerId);
    store.load();
  }

  @override
  void dispose() {
    store.dispose();
    super.dispose();
  }

  Future<void> message() async {
    Room? room;
    if (store.rooms.length == 1) {
      room = store.rooms.single;
    } else {
      room = await showAppSheet<Room>(
        context: context,
        builder: (c) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const AppListRow(title: Text('Chọn tin phòng để nhắn tin')),
              for (final r in store.rooms)
                AppListRow(
                  title: Text(r.title),
                  subtitle: Text(r.price),
                  onTap: () => Navigator.pop(c, r),
                ),
            ],
          ),
        ),
      );
    }
    if (room == null || !mounted) return;
    final selected = room;
    await AuthScope.run(
      context,
      () => Navigator.push(
        context,
        CupertinoPageRoute(
          builder: (_) => ChatScreen(room: selected, store: widget.rooms),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final profile = store.profile;
        return AppPage(
          appBar: AppHeader(title: const Text('Hồ sơ người đăng')),
          body: AppRefresh(
            onRefresh: store.load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              children: [
                if (store.loading) const AppLoading(),
                if (store.error != null) ...[
                  Text(store.error!),
                  AppTextButton(
                    onPressed: store.load,
                    child: const Text('Thử lại'),
                  ),
                ],
                if (profile != null) ...[
                  Center(
                    child: ProfileAvatar(data: profile.avatar, radius: 44),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    profile.name,
                    style: AppTheme.of(context).textTheme.headlineSmall,
                  ),
                  Text(
                    profile.joinedAt == null
                        ? 'Ngày tham gia chưa được ghi nhận'
                        : 'Tham gia từ ${formatMoveDate(profile.joinedAt!)}',
                  ),
                  if (profile.school.isNotEmpty)
                    Text('Trường: ${profile.school}'),
                  if (profile.introduction.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(profile.introduction),
                  ],
                  const SizedBox(height: 16),
                  if (store.rooms.isNotEmpty &&
                      auth?.user?.id != widget.ownerId)
                    AppButton.icon(
                      onPressed: message,
                      icon: const Icon(AppIcons.chatBubbleOutline),
                      label: const Text('Nhắn tin'),
                    ),
                  const SizedBox(height: 20),
                  Text(
                    'Tin đang hiển thị (${store.rooms.length})',
                    style: AppTheme.of(context).textTheme.titleLarge,
                  ),
                  for (final room in store.rooms)
                    RoomCard(room: room, store: widget.rooms),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
