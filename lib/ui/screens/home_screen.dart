import '../kit.dart';
import '../../models/room.dart';
import '../../state/room_store.dart';
import '../design_system.dart';
import '../auth_scope.dart';
import '../notification_scope.dart';
import '../catalog_scope.dart';
import '../widgets/brand_mark.dart';
import '../widgets/room_card.dart';
import '../widgets/room_type_icon.dart';
import 'map_screen.dart';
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
                  _HomeTools(store: store),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 6, 18, 6),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          children: [
                            Semantics(
                              header: true,
                              child: const Text(
                                'Phòng phù hợp',
                                style: AppType.sectionTitle,
                              ),
                            ),
                            if (!store.loading && store.error == null)
                              Text(
                                '(${rooms.length})',
                                semanticsLabel: '${rooms.length} phòng',
                                style: AppType.label.copyWith(
                                  fontSize: 15,
                                  color: AppColors.muted,
                                ),
                              ),
                          ],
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
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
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
  const _HomeTools({required this.store});
  final RoomStore store;

  @override
  Widget build(BuildContext context) {
    final notifications = NotificationScope.of(context)?.notifier;
    final unread = notifications?.unread ?? 0;
    final radius = store.maxDistanceKm;
    final area = store.hasMapArea
        ? 'Vùng chọn trên bản đồ'
        : radius == null
        ? 'Mọi khoảng cách'
        : 'Bán kính ${radius.toStringAsFixed(radius == radius.roundToDouble() ? 0 : 1).replaceAll('.', ',')} km';
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: AppColors.headerWash),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 16, 10),
            child: Row(
              children: [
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
                      child: Row(
                        children: [
                          const BrandMark(size: 31),
                          const SizedBox(width: 10),
                          Expanded(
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
                                        style: AppType.sectionTitle,
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    const Icon(
                                      CupertinoIcons.chevron_down,
                                      size: 14,
                                      color: AppColors.accentStrong,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  area,
                                  style: AppType.supporting,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                _MapLink(store: store),
                const SizedBox(width: 6),
                AppIconButton(
                  tooltip: 'Thông báo',
                  style: const AppButtonStyle(
                    backgroundColor: AppPalette.transparent,
                    foregroundColor: AppColors.text,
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
                    child: const Icon(CupertinoIcons.bell, size: 24),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: RoomSearchBar(store: store),
          ),
          LayoutBuilder(
            builder: (context, bounds) => SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: bounds.maxWidth - 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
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
            ),
          ),
        ],
      ),
    );
  }
}

class _MapLink extends StatelessWidget {
  const _MapLink({required this.store});
  final RoomStore store;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final available = width / (MediaQuery.textScalerOf(context).scale(13) / 13);
    return AppTap(
      label: 'Xem phòng trên bản đồ',
      onTap: () => Navigator.push(
        context,
        CupertinoPageRoute(builder: (_) => RoomMapScreen(store: store)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
        child: Center(
          widthFactor: 1,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  CupertinoIcons.map,
                  size: 19,
                  color: AppColors.accentStrong,
                ),
                if (available > 325) ...[
                  const SizedBox(width: 6),
                  Text(
                    available >= 410 ? 'Bản đồ khu vực' : 'Bản đồ',
                    style: AppType.label.copyWith(
                      color: AppColors.accentStrong,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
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
  Widget build(BuildContext context) {
    final name = catalogLabel(context, 'roomTypes', value);
    return Semantics(
      selected: selected,
      child: AppTap(
        onTap: () {
          onTap();
          Scrollable.of(context).position.ensureVisible(
            context.findRenderObject()!,
            alignment: .5,
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
          );
        },
        child: Container(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 68),
          padding: const EdgeInsets.fromLTRB(5, 4, 5, 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              RoomTypeIcon(value, selected: selected),
              const SizedBox(height: 5),
              Text(
                name == 'Ký túc xá tư nhân' ? 'Ký túc xá' : name,
                semanticsLabel: name,
                style: AppType.label.copyWith(
                  fontSize: 11.5,
                  letterSpacing: -.2,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected ? AppColors.accentStrong : AppColors.muted,
                ),
              ),
              const SizedBox(height: 6),
              AnimatedContainer(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                height: 3,
                width: selected ? 25 : 0,
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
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
