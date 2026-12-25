import '../kit.dart';
import '../../models/room.dart';
import '../../state/room_store.dart';
import '../design_system.dart';
import '../auth_scope.dart';
import '../notification_scope.dart';
import '../catalog_scope.dart';
import '../widgets/brand_mark.dart';
import '../widgets/room_card.dart';
import 'map_screen.dart';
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
    builder: (context, _) {
      final rooms = store.rooms;
      final catalog = CatalogScope.of(context);
      final media = MediaQuery.of(context);
      final columns = media.textScaler.scale(15) > 20
          ? 1
          : (media.size.width / 345).floor().clamp(1, 3);
      return AppRefresh(
        onRefresh: () async {
          await Future.wait([
            store.loadPublicRooms(),
            if (catalog != null) catalog.load(),
          ]);
        },
        child: ListView.builder(
          key: const PageStorageKey('explore'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: AppLayout.pageInsets(
            context,
            top: 0,
            horizontal: 0,
            bottom: 22,
          ),
          itemCount: 1 + (rooms.length / columns).ceil(),
          itemBuilder: (context, index) {
            if (index == 0) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _HomeTools(store: store, count: rooms.length),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 7, 20, 4),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            'Phòng phù hợp',
                            style: AppType.sectionTitle,
                          ),
                        ),
                        RoomSortControl(store: store),
                      ],
                    ),
                  ),
                  if (store.loading && rooms.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 28),
                      child: AppLoading(),
                    ),
                  if (store.error case final message?)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 6, 20, 18),
                      child: AppListRow(
                        title: Text(message),
                        trailing: AppTextButton(
                          onPressed: store.loadPublicRooms,
                          child: const Text('Thử lại'),
                        ),
                      ),
                    ),
                  if (!store.loading && rooms.isEmpty && store.error == null)
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: AppEmptyState(
                        icon: CupertinoIcons.search,
                        title: 'Chưa tìm thấy chỗ ở phù hợp',
                        message: 'Thử mở rộng khu vực hoặc thay đổi điều kiện tìm phòng.',
                        action: AppOutlineButton(
                          onPressed: () {
                            store.setQuery('');
                            store.clearFilters();
                          },
                          child: const Text('Xóa tìm kiếm và bộ lọc'),
                        ),
                      ),
                    ),
                ],
              );
            }
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (int col = 0; col < columns; col++) ...[
                    if (col > 0) const SizedBox(width: 18),
                    Expanded(
                      child: (index - 1) * columns + col < rooms.length
                          ? FeaturedRoomCard(
                              room: rooms[(index - 1) * columns + col],
                              store: store,
                            )
                          : const SizedBox(),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      );
    },
  );
}

class _HomeTools extends StatelessWidget {
  const _HomeTools({required this.store, required this.count});
  final int count;
  final RoomStore store;

  @override
  Widget build(BuildContext context) {
    final notifications = NotificationScope.of(context)?.notifier;
    final unread = notifications?.unread ?? 0;
    final radius = store.maxDistanceKm;
    final hasDetails =
        store.maxPriceMillions != null ||
        store.selectedAmenities.isNotEmpty ||
        store.minArea != null ||
        store.moveInBy != null ||
        store.minAvailableSlots != null;
    final area = store.hasMapArea
        ? 'Vùng đã chọn trên bản đồ'
        : radius == null
        ? 'Mọi khoảng cách'
        : 'Trong bán kính ${radius.toStringAsFixed(radius == radius.roundToDouble() ? 0 : 1).replaceAll('.', ',')} km';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ColoredBox(
          color: AppColors.masthead,
          child: Padding(
            padding: const EdgeInsets.only(top: 9, bottom: 17),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      const BrandMark(
                        size: 37,
                        color: AppColors.brandMark,
                        checkColor: AppColors.masthead,
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: AppTap(
                          label: 'Đổi khu vực tìm phòng',
                          onTap: () => Navigator.push(
                            context,
                            CupertinoPageRoute(
                              builder: (_) => SearchAreaScreen(store: store),
                            ),
                          ),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 50),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        store.searchPlace.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppType.sectionTitle.copyWith(
                                          color: AppColors.surface,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    const Icon(
                                      CupertinoIcons.chevron_down,
                                      size: 15,
                                      color: AppColors.brandMark,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  area,
                                  style: AppType.supporting.copyWith(
                                    color: AppColors.mastheadMuted,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      AppIconButton(
                        tooltip: 'Thông báo',
                        style: const AppButtonStyle(
                          backgroundColor: AppPalette.transparent,
                          foregroundColor: AppColors.surface,
                        ),
                        onPressed: () => AuthScope.run(context, () {
                          notifications?.refresh();
                          Navigator.push(
                            context,
                            CupertinoPageRoute(
                              builder: (_) => NotificationsScreen(rooms: store),
                            ),
                          );
                        }),
                        icon: AppBadge(
                          isLabelVisible: unread > 0,
                          label: Text(unread > 99 ? '99+' : '$unread'),
                          child: const Icon(CupertinoIcons.bell, size: 25),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Row(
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
                            height: 48,
                            padding: const EdgeInsets.symmetric(horizontal: 15),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  CupertinoIcons.search,
                                  size: 21,
                                  color: AppColors.accentStrong,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    store.query.isEmpty
                                        ? 'Tên đường, khu vực, tiện nghi'
                                        : store.query,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: store.query.isEmpty
                                          ? AppColors.muted
                                          : AppColors.text,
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
                          backgroundColor: AppColors.brandMark,
                          foregroundColor: AppColors.masthead,
                        ),
                        icon: AppBadge(
                          isLabelVisible: hasDetails,
                          child: const Icon(CupertinoIcons.slider_horizontal_3),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(20, 5, 20, 0),
          child: Row(
            children: [
              for (final type in catalogSearchTypes(
                context,
                selected: store.selectedFilter,
              ))
                _Category(
                  value: type,
                  selected: store.selectedFilter == type,
                  onTap: () => store.selectFilter(type),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 5, 20, 0),
          child: AppTap(
            label: 'Xem phòng trên bản đồ',
            onTap: () => Navigator.push(
              context,
              CupertinoPageRoute(builder: (_) => RoomMapScreen(store: store)),
            ),
            child: Container(
              constraints: const BoxConstraints(minHeight: 50),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
              decoration: BoxDecoration(
                color: AppColors.selectedSurface,
                borderRadius: BorderRadius.circular(AppRadii.field),
              ),
              child: Row(
                children: [
                  const Icon(
                    CupertinoIcons.map,
                    color: AppColors.accentStrong,
                    size: 21,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      'Bản đồ khu vực',
                      style: AppType.label.copyWith(
                        color: AppColors.accentStrong,
                      ),
                    ),
                  ),
                  if (!store.loading && store.error == null) ...[
                    Flexible(
                      fit: FlexFit.tight,
                      child: Text(
                        '$count phòng',
                        style: AppType.label.copyWith(
                          color: AppColors.accentStrong,
                        ),
                        textAlign: TextAlign.end,
                      ),
                    ),
                    const SizedBox(width: 9),
                  ],
                  const Icon(
                    CupertinoIcons.arrow_up_right,
                    color: AppColors.accentStrong,
                    size: 17,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Category extends StatelessWidget {
  const _Category({
    required this.value,
    required this.selected,
    required this.onTap,
  });
  final String value;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: AppTap(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(right: 21),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 42),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 9),
              Text(
                catalogLabel(context, 'roomTypes', value),
                style: TextStyle(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected ? AppColors.accentStrong : AppColors.muted,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 6),
              AnimatedContainer(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 190),
                height: 3,
                width: selected ? 32 : 0,
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Large photo-led result, also used for the user's saved rooms.
class FeaturedRoomCard extends StatelessWidget {
  const FeaturedRoomCard({super.key, required this.room, required this.store});
  final Room room;
  final RoomStore store;
  @override
  Widget build(BuildContext context) =>
      RoomCard(room: room, store: store, large: true);
}
