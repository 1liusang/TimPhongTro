import '../kit.dart';

import '../../state/room_store.dart';
import '../design_system.dart';
import 'home_screen.dart';
import 'post_listing_screen.dart';
import '../../state/listing_store.dart';
import '../../data/mock_rooms.dart';
import '../../models/appointment.dart';
import 'appointments_screen.dart';
import 'chat_screen.dart';
import '../auth_scope.dart';
import '../interaction_scope.dart';
import 'interaction_screens.dart';
import 'roommate_screens.dart';
import '../environment_scope.dart';
import 'environment_report_screens.dart';
import '../widgets/save_room_action.dart';
import '../preferences_scope.dart';
import 'preferences_screens.dart';
import 'chat_report_screens.dart';
import 'profile_screens.dart';
import '../widgets/profile_avatar.dart';
import '../widgets/brand_mark.dart';
import 'search_area_screen.dart';
import 'map_screen.dart';
import 'account_screens.dart';

class SavedScreen extends StatefulWidget {
  const SavedScreen({super.key, required this.store, required this.onExplore});
  final RoomStore store;
  final VoidCallback onExplore;

  @override
  State<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends State<SavedScreen> {
  bool shared = false;

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final entries = store.savedEntries.where(
          (entry) => entry.shared == shared,
        );
        return AppRefresh(
          onRefresh: store.loadSavedRooms,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: AppLayout.pageInsets(context, bottom: 36),
            children: [
              const _PageTitle('Đã lưu', 'Những chỗ ở bạn muốn xem lại'),
              const SizedBox(height: 22),
              AppSegments<bool>(
                segments: const [
                  AppSegment(value: false, label: Text('Phòng cho thuê')),
                  AppSegment(value: true, label: Text('Ở ghép')),
                ],
                selected: {shared},
                onSelectionChanged: (selection) =>
                    setState(() => shared = selection.single),
              ),
              const SizedBox(height: 16),
              if (store.savedLoading) const AppLoading(),
              if (store.savedError case final error?)
                AppListRow(
                  title: Text(error),
                  trailing: AppTextButton(
                    onPressed: store.loadSavedRooms,
                    child: const Text('Thử lại'),
                  ),
                ),
              if (entries.isEmpty &&
                  !store.savedLoading &&
                  store.savedError == null) ...[
                const _Empty(
                  icon: AppIcons.favoriteBorderRounded,
                  text: 'Chưa có nơi ở nào được lưu',
                ),
                AppTextButton(
                  onPressed: widget.onExplore,
                  child: const Text('Tìm phòng ngay'),
                ),
              ],
              for (final entry in entries)
                if (entry.room case final room?)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: FeaturedRoomCard(room: room, store: store),
                  )
                else
                  AppCard(
                    child: AppListRow(
                      title: Text(entry.title),
                      subtitle: Text(
                        entry.status == 'closed'
                            ? (entry.shared ? 'Đã đủ người' : 'Đã hết phòng')
                            : 'Tin không còn khả dụng',
                      ),
                      trailing: AppIconButton(
                        tooltip: 'Bỏ lưu',
                        icon: const Icon(AppIcons.favoriteRounded),
                        onPressed: () async {
                          final error = await store.removeSaved(entry.id);
                          if (context.mounted) showSaveError(context, error);
                        },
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

class MessagesScreen extends StatelessWidget {
  const MessagesScreen({super.key, this.store});
  final RoomStore? store;

  @override
  Widget build(BuildContext context) {
    final remote = InteractionScope.of(context);
    if (remote != null) return ConversationsView(store: remote);
    final s = store ?? RoomStore();
    final defaultRoom = mockRooms.first;
    return ListView(
      padding: AppLayout.pageInsets(context, bottom: 36),
      children: [
        const _PageTitle('Tin nhắn', 'Trao đổi trực tiếp với người đăng'),
        const SizedBox(height: 18),
        _Chat(
          name: 'Chị Hương · Chủ trọ',
          message: 'Phòng vẫn còn em nhé!',
          time: '10:32',
          unread: true,
          onTap: () => Navigator.push(
            context,
            CupertinoPageRoute(
              builder: (_) => ChatScreen(room: defaultRoom, store: s),
            ),
          ),
        ),
        _Chat(
          name: 'Minh Anh',
          message: 'Mình muốn tìm bạn ở ghép cùng',
          time: 'Hôm qua',
          unread: false,
          onTap: () => Navigator.push(
            context,
            CupertinoPageRoute(
              builder: (_) => ChatScreen(
                room: mockRooms.length > 2 ? mockRooms[2] : defaultRoom,
                store: s,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    this.store,
    required this.listingStore,
    this.onExplore,
  });
  final VoidCallback? onExplore;
  final ListingStore listingStore;
  final RoomStore? store;

  @override
  Widget build(BuildContext context) {
    final s = store ?? RoomStore();
    final remote = InteractionScope.of(context);
    final auth = AuthScope.of(context);
    final environment = EnvironmentScope.of(context);
    final preferences = PreferencesScope.of(context);
    final user = auth?.user;
    if (auth != null && user == null) {
      return ListView(
        padding: AppLayout.pageInsets(context),
        children: [
          const AppScreenTitle('Cá nhân'),
          const SizedBox(height: 24),
          AppPanel(
            color: AppColors.masthead,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      BrandMark(
                        size: 32,
                        color: AppColors.brandMark,
                        checkColor: AppColors.masthead,
                      ),
                      SizedBox(width: 9),
                      Flexible(
                        child: Text(
                          'Trọ Tốt',
                          style: TextStyle(
                            color: AppColors.surface,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'Lưu lại phòng bạn thích',
                    style: AppType.sectionTitle.copyWith(
                      color: AppColors.surface,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    'Đăng nhập để xem lại phòng, nhắn tin hoặc hẹn xem với người đăng.',
                    style: AppType.body.copyWith(
                      color: AppColors.mastheadMuted,
                    ),
                  ),
                  const SizedBox(height: 20),
                  AppButton(
                    onPressed: () => AuthScope.require(context),
                    style: const AppButtonStyle(
                      backgroundColor: AppColors.brandMark,
                      foregroundColor: AppColors.masthead,
                    ),
                    child: const Text('Đăng nhập / Đăng ký'),
                  ),
                ],
              ),
            ),
          ),
          if (auth.error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                auth.error!,
                style: const TextStyle(color: AppColors.danger),
              ),
            ),
          AppTextButton(
            onPressed: onExplore,
            child: const Text('Tiếp tục khám phá phòng'),
          ),
          const SizedBox(height: 25),
          const Text('Tìm phòng', style: AppType.sectionTitle),
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              children: [
                AppListRow(
                  leading: const Icon(CupertinoIcons.location),
                  title: const Text('Khu vực tìm kiếm'),
                  subtitle: Text(s.searchPlace.name),
                  trailing: const Icon(CupertinoIcons.chevron_right, size: 16),
                  onTap: () => Navigator.push(
                    context,
                    CupertinoPageRoute(
                      builder: (_) => SearchAreaScreen(store: s),
                    ),
                  ),
                ),
                const AppDivider(height: 1),
                AppListRow(
                  leading: const Icon(AppIcons.mapOutlined),
                  title: const Text('Bản đồ phòng trọ'),
                  trailing: const Icon(CupertinoIcons.chevron_right, size: 16),
                  onTap: () => Navigator.push(
                    context,
                    CupertinoPageRoute(builder: (_) => RoomMapScreen(store: s)),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }
    return AnimatedBuilder(
      animation: s,
      builder: (context, _) {
        final pendingApts =
            remote?.pendingReceived ??
            s.appointments
                .where((a) => a.status == AppointmentStatus.pending)
                .length;

        final activity = <(IconData, String, String?, VoidCallback?)>[
          (
            AppIcons.homeWorkOutlined,
            'Tin đã đăng',
            null,
            () => Navigator.push(
              context,
              CupertinoPageRoute(
                builder: (_) => MyListingsScreen(store: listingStore),
              ),
            ),
          ),
          (
            AppIcons.calendarTodayOutlined,
            'Lịch hẹn của tôi',
            pendingApts > 0 ? '$pendingApts chờ' : null,
            () => Navigator.push(
              context,
              CupertinoPageRoute(
                builder: (_) => remote == null
                    ? AppointmentsScreen(store: s)
                    : RemoteAppointmentsScreen(store: remote),
              ),
            ),
          ),
          (
            AppIcons.peopleOutline,
            'Yêu cầu ở ghép',
            remote != null && remote.pendingRoommates > 0
                ? '${remote.pendingRoommates} chờ'
                : null,
            remote == null
                ? null
                : () => Navigator.push(
                    context,
                    CupertinoPageRoute(
                      builder: (_) => RoommateRequestsScreen(store: remote),
                    ),
                  ),
          ),
        ];
        final settings = <(IconData, String, String?, VoidCallback?)>[
          (
            AppIcons.manageAccountsOutlined,
            'Sửa hồ sơ công khai',
            null,
            remote == null
                ? null
                : () => Navigator.push(
                    context,
                    CupertinoPageRoute(
                      builder: (_) => EditPublicProfileScreen(store: remote),
                    ),
                  ),
          ),
          (
            AppIcons.searchOutlined,
            'Nhu cầu tìm phòng',
            null,
            preferences == null
                ? null
                : () async {
                    final saved = await Navigator.push<bool>(
                      context,
                      CupertinoPageRoute(
                        builder: (_) =>
                            SearchPreferencesScreen(store: preferences),
                      ),
                    );
                    if (saved == true && context.mounted) onExplore?.call();
                  },
          ),
          (
            AppIcons.notificationsNoneOutlined,
            'Cài đặt thông báo',
            null,
            auth == null
                ? null
                : () => Navigator.push(
                    context,
                    CupertinoPageRoute(
                      builder: (_) =>
                          NotificationPreferencesScreen(api: auth.api),
                    ),
                  ),
          ),
          if (auth != null)
            (
              AppIcons.factCheckOutlined,
              'Tình trạng tài khoản',
              null,
              () => Navigator.push(
                context,
                CupertinoPageRoute(
                  builder: (_) => AccountStatusScreen(api: auth.api),
                ),
              ),
            ),
          if (auth != null)
            (
              AppIcons.privacyTipOutlined,
              'Quyền riêng tư',
              null,
              () => Navigator.push(
                context,
                CupertinoPageRoute(
                  builder: (_) => ProfilePrivacyScreen(api: auth.api, rooms: s),
                ),
              ),
            ),
        ];
        final reports = <(IconData, String, String?, VoidCallback?)>[
          if (auth != null)
            (
              AppIcons.flagOutlined,
              'Báo cáo hội thoại của tôi',
              null,
              () => Navigator.push(
                context,
                CupertinoPageRoute(
                  builder: (_) => ChatReportsScreen(api: auth.api),
                ),
              ),
            ),
          if (environment != null)
            (
              AppIcons.reportOutlined,
              'Phản ánh của tôi',
              null,
              () => Navigator.push(
                context,
                CupertinoPageRoute(
                  builder: (_) =>
                      MyEnvironmentReportsScreen(store: environment, rooms: s),
                ),
              ),
            ),
        ];
        return ListView(
          key: const PageStorageKey('profile'),
          padding: AppLayout.pageInsets(context),
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text('Cá nhân', style: AppType.pageTitle),
                if (auth != null)
                  AppTextButton(
                    onPressed: auth.busy
                        ? null
                        : () async {
                            final ok = await auth.logout();
                            if (!ok && context.mounted) {
                              AppMessenger.of(context).showSnackBar(
                                AppNotice(
                                  content: Text(
                                    auth.error ?? 'Không đăng xuất được.',
                                  ),
                                ),
                              );
                            }
                          },
                    child: const Text(
                      'Đăng xuất',
                      style: TextStyle(color: AppColors.danger),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 15),
            Row(
              children: [
                ProfileAvatar(data: user?.avatar ?? '', radius: 32),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.name ?? 'Tài khoản',
                        style: AppType.sectionTitle,
                      ),
                      const SizedBox(height: 5),
                      Text(
                        user?.phone ?? '',
                        style: AppType.body.copyWith(color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            _ProfileGroup(title: 'Hoạt động', links: activity),
            _ProfileGroup(title: 'Tài khoản và cài đặt', links: settings),
            _ProfileGroup(title: 'Phản ánh và hỗ trợ', links: reports),
          ],
        );
      },
    );
  }
}

class _ProfileGroup extends StatelessWidget {
  const _ProfileGroup({required this.title, required this.links});
  final String title;
  final List<(IconData, String, String?, VoidCallback?)> links;
  @override
  Widget build(BuildContext context) {
    final available = links.where((link) => link.$4 != null).toList();
    if (available.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 25),
        Text(title, style: AppType.itemTitle),
        const SizedBox(height: 10),
        AppPanel(
          child: Column(
            children: [
              for (final (i, link) in available.indexed) ...[
                if (i > 0)
                  const Padding(
                    padding: EdgeInsets.only(left: 53, right: 15),
                    child: AppDivider(height: 1),
                  ),
                AppListRow(
                  dense: true,
                  leading: Icon(link.$1),
                  title: Text(link.$2),
                  onTap: link.$4,
                  subtitle: link.$3 == null
                      ? null
                      : Text(
                          link.$3!,
                          style: const TextStyle(color: AppColors.warning),
                        ),
                  trailing: const Icon(
                    CupertinoIcons.chevron_right,
                    size: 16,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _PageTitle extends StatelessWidget {
  const _PageTitle(this.title, this.sub);
  final String title, sub;
  @override
  Widget build(BuildContext context) => AppScreenTitle(title, description: sub);
}

class _Empty extends StatelessWidget {
  const _Empty({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => AppEmptyState(icon: icon, title: text);
}

class _Chat extends StatelessWidget {
  const _Chat({
    required this.name,
    required this.message,
    required this.time,
    required this.unread,
    this.onTap,
  });
  final String name, message, time;
  final bool unread;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 11),
    child: AppTap(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadii.card),
          boxShadow: AppShadows.card,
        ),
        child: Row(
          children: [
            AppAvatar(
              radius: 25,
              backgroundColor: AppColors.selectedSurface,
              child: Text(
                name[0],
                style: const TextStyle(
                  color: AppColors.accent,
                  fontWeight: FontWeight.w900,
                  fontSize: 19,
                ),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    message,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 9),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  time,
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
                if (unread)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: AppAvatar(
                      radius: 4,
                      backgroundColor: AppColors.accent,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
