import '../kit.dart';
import '../design_system.dart';

import '../../state/notification_store.dart';
import '../../state/room_store.dart';
import '../auth_scope.dart';
import '../environment_scope.dart';
import '../interaction_scope.dart';
import '../notification_scope.dart';
import 'environment_report_screens.dart';
import 'interaction_screens.dart';
import 'post_listing_screen.dart';
import 'roommate_screens.dart';
import 'account_screens.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, required this.rooms});
  final RoomStore rooms;
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late final session = AuthScope.of(context)?.user?.id;
  bool opening = false;

  Future<void> open(AppNotification item) async {
    if (opening) return;
    final scope = NotificationScope.of(context)!;
    final interactions = InteractionScope.of(context);
    final environment = EnvironmentScope.of(context);
    setState(() => opening = true);
    try {
      await scope.notifier!.markRead(item: item);
      if (!mounted || scope.notifier!.userId != session) return;
      Widget? page;
      switch (item.kind) {
        case 'account':
          final auth = AuthScope.of(context);
          if (auth != null) page = AccountStatusScreen(api: auth.api);
        case 'listing':
          await scope.listings.load();
          if (scope.listings.error != null) {
            throw Exception(scope.listings.error);
          }
          final matches = scope.listings.listings.where(
            (entry) => entry.id == item.targetId,
          );
          if (matches.isNotEmpty) {
            page = AppPage(
              appBar: AppHeader(title: const Text('Tin đăng liên quan')),
              body: ListingList(store: scope.listings, targetId: item.targetId),
            );
          }
        case 'appointment':
        case 'roommate':
          if (interactions == null) break;
          await interactions.refresh();
          if (interactions.error != null) throw Exception(interactions.error);
          if (item.kind == 'appointment') {
            final matches = interactions.appointments.where(
              (entry) => entry.id == item.targetId,
            );
            if (matches.isNotEmpty) {
              page = RemoteAppointmentsScreen(
                store: interactions,
                targetId: item.targetId,
                initialGroup: matches.first.isOwner ? 'received' : 'sent',
              );
            }
          } else {
            final matches = interactions.roommateRequests.where(
              (entry) => entry.id == item.targetId,
            );
            if (matches.isNotEmpty) {
              page = RoommateRequestsScreen(
                store: interactions,
                targetId: item.targetId,
                initialGroup: matches.first.isOwner ? 'received' : 'sent',
              );
            }
          }
        case 'environment':
          if (environment == null) break;
          await environment.loadMine();
          if (environment.error != null) throw Exception(environment.error);
          if (environment.mine.any((entry) => entry.id == item.targetId)) {
            page = MyEnvironmentReportsScreen(
              store: environment,
              rooms: widget.rooms,
              targetId: item.targetId,
            );
          }
      }
      if (!mounted || scope.notifier!.userId != session) return;
      if (page == null) {
        AppMessenger.of(context).showSnackBar(
          const AppNotice(
            content: Text(
              'Nội dung liên quan đã bị gỡ hoặc không còn khả dụng.',
            ),
          ),
        );
      } else {
        await Navigator.push(
          context,
          CupertinoPageRoute(builder: (_) => page!),
        );
      }
    } catch (error) {
      if (mounted && scope.notifier!.userId == session) {
        AppMessenger.of(context)
            .showSnackBar(AppNotice(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = NotificationScope.of(context)!.notifier!;
    if (store.userId == null || store.userId != session) {
      return const AppPage(
        body: Center(child: Text('Phiên đăng nhập đã thay đổi.')),
      );
    }
    return AppPage(
      appBar: AppHeader(
        title: const Text('Thông báo'),
        actions: [
          AppIconButton(
            tooltip: 'Đánh dấu tất cả đã đọc',
            onPressed: store.unread == 0
                ? null
                : () async {
                    try {
                      await store.markRead();
                    } catch (error) {
                      if (context.mounted) {
                        AppMessenger.of(context)
                            .showSnackBar(AppNotice(content: Text('$error')));
                      }
                    }
                  },
            icon: const Icon(AppIcons.doneAll),
          ),
        ],
      ),
      body: AppRefresh(
        onRefresh: store.refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            if (store.loading || opening) const AppLoading(),
            if (store.error != null)
              AppListRow(
                title: Text(store.error!),
                trailing: AppTextButton(
                  onPressed: store.refresh,
                  child: const Text('Thử lại'),
                ),
              ),
            if (store.items.isEmpty && !store.loading && store.error == null)
              const Padding(
                padding: EdgeInsets.all(20),
                child: AppEmptyState(
                  icon: CupertinoIcons.bell,
                  title: 'Bạn chưa có thông báo.',
                  message:
                      'Lịch hẹn, tin nhắn và cập nhật tin đăng sẽ hiện ở đây.',
                ),
              ),
            for (final item in store.items)
              AppListRow(
                enabled: !opening,
                leading: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: item.read
                        ? AppColors.subtle
                        : AppColors.secondarySurface,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    switch (item.kind) {
                      'listing' => CupertinoIcons.house,
                      'appointment' => CupertinoIcons.calendar,
                      'message' => CupertinoIcons.chat_bubble,
                      'roommate' => CupertinoIcons.person_2,
                      'account' => CupertinoIcons.person,
                      'environment' => CupertinoIcons.flag,
                      _ => CupertinoIcons.bell,
                    },
                    color: item.read ? AppColors.muted : AppColors.accentStrong,
                  ),
                ),
                title: Text(
                  item.title,
                  style: TextStyle(
                    fontWeight: item.read ? FontWeight.normal : FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  [
                    if (item.body.isNotEmpty) item.body,
                    AppDateLabels.of(context).formatShortDate(item.created),
                    item.read ? 'Đã đọc' : 'Chưa đọc',
                  ].join(' · '),
                ),
                onTap: () => open(item),
              ),
          ],
        ),
      ),
    );
  }
}
