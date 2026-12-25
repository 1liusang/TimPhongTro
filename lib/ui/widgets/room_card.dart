import '../kit.dart';
import '../../models/room.dart';
import '../../state/room_store.dart';
import '../catalog_scope.dart';
import '../design_system.dart';
import '../screens/room_detail_screen.dart';
import 'room_photo.dart';
import 'save_room_action.dart';

final _localArea = RegExp(
  r'^(phường|xã|thị trấn|quận|huyện|thành phố)\s+',
  caseSensitive: false,
);

String roomCardLabel(BuildContext context, Room room) {
  final type = catalogLabel(context, 'roomTypes', room.type);
  if (!room.fromNhaTot) return type;
  final area = room.address
      .split(',')
      .map((part) => part.trim())
      .where(_localArea.hasMatch)
      .firstOrNull
      ?.split(' (')
      .first;
  return area == null ? type : '$type · $area';
}

class RoomSortControl extends StatelessWidget {
  const RoomSortControl({super.key, required this.store});
  final RoomStore store;
  static const labels = {
    RoomSort.newest: 'Mới nhất',
    RoomSort.nearest: 'Gần nhất',
    RoomSort.priceLow: 'Giá tăng dần',
    RoomSort.priceHigh: 'Giá giảm dần',
  };
  @override
  Widget build(BuildContext context) => AppMenu<RoomSort>(
    tooltip: 'Sắp xếp',
    onSelected: store.setSort,
    itemBuilder: (_) => [
      for (final entry in labels.entries)
        AppMenuItem(
          value: entry.key,
          child: Row(
            children: [
              Expanded(child: Text(entry.value)),
              if (entry.key == store.sort)
                const Icon(CupertinoIcons.check_mark, color: AppColors.pine),
            ],
          ),
        ),
    ],
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            CupertinoIcons.arrow_up_arrow_down,
            size: 15,
            color: AppColors.muted,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              labels[store.sort]!,
              style: AppType.label.copyWith(color: AppColors.muted),
            ),
          ),
        ],
      ),
    ),
  );
}

class RoomCard extends StatelessWidget {
  const RoomCard({
    super.key,
    required this.room,
    required this.store,
    this.large = false,
  });
  final Room room;
  final RoomStore store;
  final bool large;

  @override
  Widget build(BuildContext context) => AppTap(
    onTap: () => Navigator.push(
      context,
      CupertinoPageRoute(
        builder: (_) => RoomDetailScreen(room: room, store: store),
      ),
    ),
    child: LayoutBuilder(
      builder: (context, box) {
        final wide =
            large ||
            box.maxWidth < 290 ||
            MediaQuery.textScalerOf(context).scale(14) > 20;
        final label = roomCardLabel(context, room);
        final photo = ClipRRect(
          borderRadius: BorderRadius.circular(wide ? 18 : 13),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(
                color: AppColors.subtle,
                child: RoomPhoto(roomId: room.id, photos: room.photos),
              ),
              if (wide)
                Positioned(
                  left: 12,
                  bottom: 12,
                  right: 12,
                  child: Align(
                    alignment: Alignment.bottomLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xE817302B),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.32,
                          fontWeight: FontWeight.w600,
                          color: AppColors.surface,
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                top: wide ? 8 : 0,
                right: wide ? 8 : 0,
                child: ListenableBuilder(
                  listenable: store,
                  builder: (context, _) {
                    final saved = store.isSaved(room);
                    return AppHint(
                      message: saved ? 'Bỏ lưu phòng' : 'Lưu phòng',
                      child: AppTap(
                        label: saved ? 'Bỏ lưu phòng' : 'Lưu phòng',
                        onTap: () => toggleRoomSaved(context, store, room),
                        child: SizedBox.square(
                          dimension: 48,
                          child: Center(
                            child: Container(
                              width: wide ? 39 : 33,
                              height: wide ? 39 : 33,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.surface,
                              ),
                              child: Icon(
                                saved
                                    ? AppIcons.favoriteRounded
                                    : AppIcons.favoriteBorderRounded,
                                color: saved
                                    ? AppColors.accent
                                    : AppColors.text,
                                size: wide ? 21 : 18,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
        final facts = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (wide) _PriceAndArea(room: room),
            if (wide) const SizedBox(height: 5),
            Text(
              room.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppType.itemTitle.copyWith(fontSize: wide ? 16 : 14.5),
            ),
            const SizedBox(height: 6),
            if (!wide) _PriceAndArea(room: room, compact: true),
            if (!wide) const SizedBox(height: 6),
            if (!wide) ...[
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.label.copyWith(
                  color: AppColors.pine,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 5),
            ],
            Row(
              children: [
                const Icon(
                  CupertinoIcons.location,
                  size: 15,
                  color: AppColors.muted,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    store.distanceLabel(room),
                    maxLines: wide ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.supporting,
                  ),
                ),
              ],
            ),
          ],
        );
        if (wide) {
          final resized = box.hasBoundedHeight;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (resized)
                Expanded(child: photo)
              else
                AspectRatio(
                  aspectRatio: box.maxWidth > 520 ? 2.3 : 1.61,
                  child: photo,
                ),
              const SizedBox(height: 12),
              facts,
              if (!large) const SizedBox(height: 20),
            ],
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: box.maxWidth * .33, height: 142, child: photo),
              const SizedBox(width: 13),
              Expanded(child: facts),
            ],
          ),
        );
      },
    ),
  );
}

class _PriceAndArea extends StatelessWidget {
  const _PriceAndArea({required this.room, this.compact = false});
  final Room room;
  final bool compact;
  @override
  Widget build(BuildContext context) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    alignment: compact ? WrapAlignment.start : WrapAlignment.spaceBetween,
    spacing: 12,
    runSpacing: 4,
    children: [
      Text(
        room.price,
        style: AppType.price.copyWith(fontSize: compact ? 15 : 19),
      ),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            AppIcons.squareFootOutlined,
            size: compact ? 12 : 14,
            color: AppColors.muted,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              room.area,
              style: AppType.label.copyWith(color: AppColors.muted),
            ),
          ),
        ],
      ),
    ],
  );
}
