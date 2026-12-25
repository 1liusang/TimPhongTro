import '../kit.dart';
import '../../models/room.dart';
import '../../state/room_store.dart';
import '../catalog_scope.dart';
import '../design_system.dart';
import '../screens/room_detail_screen.dart';
import 'room_photo.dart';
import 'room_surface.dart';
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
                const Icon(
                  CupertinoIcons.check_mark,
                  color: AppColors.accentStrong,
                ),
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
        final photo = _ListingImage(
          room: room,
          store: store,
          caption: wide ? label : null,
        );
        final facts = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (wide) _PriceAndArea(room: room),
            if (wide) const SizedBox(height: 8),
            Text(
              room.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppType.listingTitle.copyWith(fontSize: wide ? 18 : 15.5),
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
                  color: AppColors.accentStrong,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 5),
            ],
            Row(
              children: [
                const Icon(
                  CupertinoIcons.location,
                  size: 16,
                  color: AppColors.accent,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    store.distanceLabel(room, compact: !wide),
                    semanticsLabel: wide ? null : store.distanceLabel(room),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.supporting.copyWith(
                      fontSize: wide ? 14 : 13,
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
        if (wide) {
          return RoomSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (box.hasBoundedHeight)
                  Expanded(child: photo)
                else
                  AspectRatio(
                    aspectRatio: box.maxWidth > 520 ? 2.3 : 1.72,
                    child: photo,
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: facts,
                ),
              ],
            ),
          );
        }
        return RoomSurface(
          compact: true,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: box.maxWidth * .30,
                    height: 126,
                    child: photo,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: facts),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _ListingImage extends StatelessWidget {
  const _ListingImage({required this.room, required this.store, this.caption});
  final Room room;
  final RoomStore store;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final large = caption != null;
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(
          color: AppColors.subtle,
          child: RoomPhoto(roomId: room.id, photos: room.photos),
        ),
        if (caption case final value?)
          Positioned(
            left: 12,
            bottom: 12,
            right: 58,
            child: Align(
              alignment: Alignment.bottomLeft,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(9),
                  color: AppColors.clearSurface,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.label.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.accentStrong,
                  ),
                ),
              ),
            ),
          ),
        Positioned(
          top: large ? 8 : 0,
          right: large ? 8 : 0,
          child: ListenableBuilder(
            listenable: store,
            builder: (context, _) {
              final saved = store.isSaved(room);
              final action = saved ? 'Bỏ lưu phòng' : 'Lưu phòng';
              return AppHint(
                message: action,
                child: AppTap(
                  label: action,
                  onTap: () => toggleRoomSaved(context, store, room),
                  child: SizedBox.square(
                    dimension: 48,
                    child: Center(
                      child: Container(
                        width: large ? 39 : 33,
                        height: large ? 39 : 33,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.surface,
                          boxShadow: AppShadows.control,
                        ),
                        child: Icon(
                          saved
                              ? AppIcons.favoriteRounded
                              : AppIcons.favoriteBorderRounded,
                          size: large ? 21 : 18,
                          color: saved ? AppColors.saved : AppColors.text,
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
    );
  }
}

class _PriceAndArea extends StatelessWidget {
  const _PriceAndArea({required this.room, this.compact = false});
  final Room room;
  final bool compact;

  @override
  Widget build(BuildContext context) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    alignment: compact ? WrapAlignment.start : WrapAlignment.spaceBetween,
    spacing: compact ? 7 : 10,
    runSpacing: 5,
    children: [
      Text(
        room.price,
        style: compact ? AppType.price.copyWith(fontSize: 16.5) : AppType.price,
      ),
      Container(
        padding: compact
            ? EdgeInsets.zero
            : const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: compact
            ? null
            : BoxDecoration(
                color: AppColors.selectedSurface,
                borderRadius: BorderRadius.circular(8),
              ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              AppIcons.squareFootOutlined,
              size: compact ? 13 : 15,
              color: AppColors.accentStrong,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                room.area,
                style: AppType.label.copyWith(
                  color: AppColors.accentStrong,
                  fontSize: compact ? 13 : 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
