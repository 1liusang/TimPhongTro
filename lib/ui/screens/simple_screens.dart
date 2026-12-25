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
import 'admin_review_screen.dart';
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
import 'account_screens.dart';
import 'catalog_admin_screens.dart';
import 'statistics_screen.dart';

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
                    child: SizedBox(
                      height:
                          350 +
                          (MediaQuery.textScalerOf(context).scale(16) - 16) * 5,
                      child: FeaturedRoomCard(room: room, store: store),
                    ),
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
          const AppScreenTitle(
            'Cá nhân',
            description: 'Tài khoản và hoạt động tìm phòng của bạn',
          ),
          const SizedBox(height: AppLayout.sectionGap),
          AppEmptyState(
            icon: AppIcons.personOutlineRounded,
            title: 'Đăng nhập để quản lý tin và lịch hẹn',
            message: 'Lưu những phòng bạn thích, theo dõi lịch xem và tiếp tục trò chuyện ở cùng một nơi.',
            action: AppButton(
              onPressed: () => AuthScope.require(context),
              child: const Text('Đăng nhập / Đăng ký'),
            ),
          ),
          if (auth.error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                auth.error!,
                style: const TextStyle(color: AppPalette.redAccent),
              ),
            ),
          const SizedBox(height: 12),
          AppTextButton(
            onPressed: onExplore,
            child: const Text('Tiếp tục khám phá phòng'),
          ),
          const SizedBox(height: AppLayout.sectionGap),
          const Text('Hoạt động của bạn', style: AppType.sectionTitle),
          const SizedBox(height: 14),
          const AppCard(
            child: Column(
              children: [
                AppListRow(
                  leading: Icon(CupertinoIcons.heart),
                  title: Text('Phòng đã lưu'),
                  subtitle: Text('Xem lại và so sánh những nơi bạn quan tâm'),
                  trailing: Icon(CupertinoIcons.lock, size: 18),
                ),
                AppDivider(height: 1),
                AppListRow(
                  leading: Icon(CupertinoIcons.calendar),
                  title: Text('Lịch hẹn xem phòng'),
                  subtitle: Text('Theo dõi thời gian hẹn với người đăng'),
                  trailing: Icon(CupertinoIcons.lock, size: 18),
                ),
                AppDivider(height: 1),
                AppListRow(
                  leading: Icon(CupertinoIcons.chat_bubble),
                  title: Text('Tin nhắn của bạn'),
                  subtitle: Text('Giữ các trao đổi về phòng trong một chỗ'),
                  trailing: Icon(CupertinoIcons.lock, size: 18),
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

        return ListView(
          padding: AppLayout.pageInsets(context, bottom: 36),
          children: [
            const _PageTitle('Cá nhân', 'Quản lý tài khoản của bạn'),
            const SizedBox(height: 22),
            Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(24),
                boxShadow: AppShadows.card,
              ),
              child: Row(
                children: [
                  ProfileAvatar(data: user?.avatar ?? '', radius: 28),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name ?? 'Tài khoản',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.text,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          user?.phone ?? '',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (user?.isAdmin == true)
              AppListRow(
                leading: const Icon(AppIcons.factCheckOutlined),
                title: const Text('Quản trị • Duyệt tin đăng'),
                trailing: const Icon(AppIcons.chevronRight),
                onTap: () => Navigator.push(
                  context,
                  CupertinoPageRoute(
                    builder: (_) => AdminReviewScreen(
                      api: auth!.api,
                      onChanged: () async {
                        await listingStore.load();
                        await s.loadPublicRooms();
                      },
                    ),
                  ),
                ),
              ),
            if (auth != null) ...[
              const Text(
                'Tài khoản thử nghiệm • xác minh bằng mã mô phỏng',
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
              AppTextButton.icon(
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
                icon: const Icon(AppIcons.logout),
                label: const Text('Đăng xuất'),
              ),
            ],
            ...[
              if (auth != null && user?.isAdmin == true)
                (
                  AppIcons.categoryOutlined,
                  'Quản trị • Danh mục',
                  null,
                  () => Navigator.push(
                    context,
                    CupertinoPageRoute(
                      builder: (_) => AdminCatalogScreen(api: auth.api),
                    ),
                  ),
                ),
              if (auth != null && user?.isAdmin == true)
                (
                  AppIcons.barChartOutlined,
                  'Quản trị • Thống kê',
                  null,
                  () => Navigator.push(
                    context,
                    CupertinoPageRoute(
                      builder: (_) => AdminStatisticsScreen(api: auth.api),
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
              if (auth != null && user?.isAdmin == true)
                (
                  AppIcons.manageAccountsOutlined,
                  'Quản trị • Tài khoản',
                  null,
                  () => Navigator.push(
                    context,
                    CupertinoPageRoute(
                      builder: (_) =>
                          AdminAccountsScreen(api: auth.api, rooms: s),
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
                      builder: (_) =>
                          ProfilePrivacyScreen(api: auth.api, rooms: s),
                    ),
                  ),
                ),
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
              if (auth != null && user?.isAdmin == true)
                (
                  AppIcons.adminPanelSettingsOutlined,
                  'Quản trị • Báo cáo hội thoại',
                  null,
                  () => Navigator.push(
                    context,
                    CupertinoPageRoute(
                      builder: (_) =>
                          ChatReportsScreen(api: auth.api, admin: true),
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
                      builder: (_) => MyEnvironmentReportsScreen(
                        store: environment,
                        rooms: s,
                      ),
                    ),
                  ),
                ),
              if (environment != null && user?.isAdmin == true)
                (
                  AppIcons.factCheckOutlined,
                  'Quản trị • Phản ánh môi trường',
                  null,
                  () => Navigator.push(
                    context,
                    CupertinoPageRoute(
                      builder: (_) =>
                          AdminEnvironmentReportsScreen(store: environment),
                    ),
                  ),
                ),
              (
                AppIcons.manageAccountsOutlined,
                'Sửa hồ sơ công khai',
                null,
                remote == null
                    ? null
                    : () => Navigator.push(
                        context,
                        CupertinoPageRoute(
                          builder: (_) =>
                              EditPublicProfileScreen(store: remote),
                        ),
                      ),
              ),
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
            ].map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  margin: EdgeInsets.zero,
                  child: AppListRow(
                    title: Text(
                      item.$2,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    trailing: item.$3 != null ? Text(item.$3!) : null,
                    leading: Icon(item.$1, color: AppColors.accent),
                    onTap: item.$4,
                  ),
                ),
              ),
            ),
          ],
        );
      },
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
              backgroundColor: AppColors.softOrange,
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
