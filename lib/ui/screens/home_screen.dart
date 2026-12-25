import '../kit.dart';
import '../../models/room.dart';
import '../../state/room_store.dart';
import '../design_system.dart';
import '../auth_scope.dart';
import '../notification_scope.dart';
import '../catalog_scope.dart';
import '../widgets/room_card.dart';
import '../widgets/room_photo.dart';
import '../widgets/save_room_action.dart';
import 'map_screen.dart';
import 'room_detail_screen.dart';
import 'room_filter_sheet.dart';
import 'room_search_screen.dart';
import 'notifications_screen.dart';
import 'search_area_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.store});
  final RoomStore store;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: store,
    builder: (context, _) => AppRefresh(
      onRefresh: () async {
        await Future.wait([
          store.loadPublicRooms(),
          if (CatalogScope.of(context) case final catalog?) catalog.load(),
        ]);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: AppLayout.pageInsets(context, top: 12),
        children: [
          _HomeHeader(store: store),
          const SizedBox(height: 16),
          const Text(
            'Tìm một nơi\nđể gọi là nhà.',
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w600,
              height: 1.18,
              letterSpacing: -1.2,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: AppTap(
                  label: 'Tìm phòng',
                  onTap: () => Navigator.push(
                    context,
                    CupertinoPageRoute(
                      builder: (_) => RoomSearchScreen(store: store),
                    ),
                  ),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 56),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      boxShadow: AppShadows.card,
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Row(
                      children: [
                        const Icon(CupertinoIcons.search, size: 21),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            store.query.isEmpty
                                ? 'Trường, khu vực, tên đường...'
                                : store.query,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              AppIconButton(
                tooltip: 'Bộ lọc',
                onPressed: () => showRoomFilters(context, store),
                style: const AppButtonStyle(
                  backgroundColor: AppColors.softOrange,
                ),
                icon: const Icon(CupertinoIcons.slider_horizontal_3),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final value in catalogSearchTypes(
                  context,
                  selected: store.selectedFilter,
                ))
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: AppChip(
                      label: Text(catalogLabel(context, 'roomTypes', value)),
                      selected: store.selectedFilter == value,
                      onSelected: (_) => store.selectFilter(value),
                    ),
                  ),
              ],
            ),
          ),
          if (store.loading) const AppLoading(),
          if (store.error case final error?)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: AppCard(
                child: AppListRow(
                  title: Text(error),
                  trailing: AppTextButton(
                    onPressed: store.loadPublicRooms,
                    child: const Text('Thử lại'),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 16),
          const _SectionTitle('Nổi bật'),
          const SizedBox(height: 10),
          if (store.rooms.isNotEmpty)
            LayoutBuilder(
              builder: (context, size) => SizedBox(
                height:
                    300 + (MediaQuery.textScalerOf(context).scale(16) - 16) * 5,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: store.rooms.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 14),
                  itemBuilder: (context, index) => SizedBox(
                    width: size.maxWidth > 520 ? 380 : size.maxWidth,
                    child: FeaturedRoomCard(
                      room: store.rooms[index],
                      store: store,
                    ),
                  ),
                ),
              ),
            )
          else if (!store.loading)
            _EmptyRooms(store: store),
          const SizedBox(height: 24),
          AppTap(
            onTap: () => Navigator.push(
              context,
              CupertinoPageRoute(
                builder: (_) => SearchAreaScreen(store: store),
              ),
            ),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.softGreen,
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Row(
                children: [
                  Icon(CupertinoIcons.location_circle_fill, size: 36),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Gần nơi bạn muốn đến',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'Chọn trường hoặc khu vực tìm phòng',
                          style: TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Icon(CupertinoIcons.arrow_up_right, size: 20),
                ],
              ),
            ),
          ),
          const SizedBox(height: 30),
          _SectionTitle(
            'Bản đồ khu vực',
            action: 'Mở rộng',
            onTap: () => Navigator.push(
              context,
              CupertinoPageRoute(builder: (_) => RoomMapScreen(store: store)),
            ),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: RoomMapPreview(
              key: ValueKey(store.mapViewportRevision),
              rooms: store.rooms,
              initialViewport: store.mapViewport,
              store: store,
              onViewportChanged: store.rememberViewport,
              onSearchArea: (area) {
                store.setMapArea(area);
                store.loadPublicRooms();
              },
              onRoomTap: (room) => Navigator.push(
                context,
                CupertinoPageRoute(
                  builder: (_) => RoomDetailScreen(room: room, store: store),
                ),
              ),
            ),
          ),
          const SizedBox(height: 30),
          _SectionTitle(
            'Phòng phù hợp',
            action: 'Bộ lọc',
            onTap: () => showRoomFilters(context, store),
          ),
          const SizedBox(height: 14),
          for (final room in store.rooms) RoomCard(room: room, store: store),
        ],
      ),
    ),
  );
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({required this.store});
  final RoomStore store;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: AppTap(
          onTap: () => Navigator.push(
            context,
            CupertinoPageRoute(builder: (_) => SearchAreaScreen(store: store)),
          ),
          child: Row(
            children: [
              const Icon(
                CupertinoIcons.location_solid,
                color: AppColors.accent,
                size: 20,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      store.searchPlace.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      store.maxDistanceKm == null
                          ? 'Chạm để đổi khu vực'
                          : 'Bán kính ${store.maxDistanceKm} km · Chạm để đổi',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(CupertinoIcons.chevron_down, size: 13),
            ],
          ),
        ),
      ),
      const SizedBox(width: 16),
      AppIconButton(
        tooltip: 'Thông báo',
        onPressed: () => AuthScope.run(context, () {
          NotificationScope.of(context)?.notifier?.refresh();
          Navigator.push(
            context,
            CupertinoPageRoute(
              builder: (_) => NotificationsScreen(rooms: store),
            ),
          );
        }),
        icon: AppBadge(
          isLabelVisible:
              (NotificationScope.of(context)?.notifier?.unread ?? 0) > 0,
          label: Text(
            '${NotificationScope.of(context)?.notifier?.unread ?? 0}',
          ),
          child: const Icon(CupertinoIcons.bell),
        ),
      ),
    ],
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, {this.action, this.onTap});
  final String title;
  final String? action;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w600,
                letterSpacing: -.6,
              ),
            ),
          ],
        ),
      ),
      if (action != null)
        AppTextButton(
          onPressed: onTap,
          child: Text(action!, style: const TextStyle(fontSize: 12)),
        ),
    ],
  );
}

/// Photo with an inset information panel, shared by home and saved rooms.
class FeaturedRoomCard extends StatelessWidget {
  const FeaturedRoomCard({super.key, required this.room, required this.store});
  final Room room;
  final RoomStore store;
  @override
  Widget build(BuildContext context) => AppTap(
    onTap: () => Navigator.push(
      context,
      CupertinoPageRoute(
        builder: (_) => RoomDetailScreen(room: room, store: store),
      ),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: Stack(
        fit: StackFit.expand,
        children: [
          RoomPhoto(roomId: room.id, photos: room.photos),
          Positioned(
            top: 14,
            left: 14,
            right: 70,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface.withValues(alpha: .94),
                  borderRadius: BorderRadius.circular(AppRadii.card),
                ),
                child: Text(
                  room.isSponsored
                      ? 'Được tài trợ'
                      : roomCardLabel(context, room),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 10,
            right: 10,
            child: AppIconButton(
              tooltip: store.isSaved(room) ? 'Bỏ lưu phòng' : 'Lưu phòng',
              style: const AppButtonStyle(backgroundColor: AppColors.softGreen),
              onPressed: () => toggleRoomSaved(context, store, room),
              icon: Icon(
                store.isSaved(room)
                    ? CupertinoIcons.heart_fill
                    : CupertinoIcons.heart,
                size: 20,
              ),
            ),
          ),
          Positioned(
            left: 8,
            right: 8,
            bottom: 8,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                boxShadow: AppShadows.card,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    room.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                      letterSpacing: -.5,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    room.address,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Giá thuê',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.muted,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                room.price,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Diện tích',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.muted,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                room.area,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 36,
                          height: 36,
                          decoration: const BoxDecoration(
                            color: AppColors.softOrange,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            CupertinoIcons.arrow_up_right,
                            size: 17,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _EmptyRooms extends StatelessWidget {
  const _EmptyRooms({required this.store});
  final RoomStore store;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: AppColors.softOrange,
      borderRadius: BorderRadius.circular(28),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(CupertinoIcons.search, size: 30),
        const SizedBox(height: 16),
        const Text(
          'Chưa tìm thấy chỗ ở phù hợp',
          style: TextStyle(fontSize: 21, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        const Text(
          'Thử mở rộng khu vực hoặc thay đổi điều kiện tìm phòng.',
          style: TextStyle(fontSize: 13),
        ),
        const SizedBox(height: 18),
        AppOutlineButton(
          onPressed: () {
            store.setQuery('');
            store.clearFilters();
          },
          child: const Text('Xóa tìm kiếm và bộ lọc'),
        ),
      ],
    ),
  );
}
