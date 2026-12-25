import '../kit.dart';
import '../../models/room.dart';
import '../../state/room_store.dart';
import '../catalog_scope.dart';
import '../design_system.dart';
import '../screens/room_detail_screen.dart';
import 'room_photo.dart';
import 'room_photo_strip.dart';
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
  Widget build(BuildContext context) {
    void open(int index) => Navigator.push(
      context,
      CupertinoPageRoute(
        builder: (_) =>
            RoomDetailScreen(room: room, store: store, initialPhoto: index),
      ),
    );
    return AppTap(
      onTap: () => open(0),
      borderRadius: BorderRadius.circular(AppRadii.listing),
      child: LayoutBuilder(
        builder: (context, box) {
          final wide =
              large ||
              box.maxWidth < 310 ||
              MediaQuery.textScalerOf(context).scale(14) > 20;
          final photo = Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(
                color: AppColors.subtle,
                child: wide
                    ? RoomPhotoStrip(
                        key: ValueKey(room.id),
                        room: room,
                        onOpen: open,
                        actionLabel: 'Xem phòng ${room.title}',
                      )
                    : RoomPhoto(roomId: room.id, photos: room.photos),
              ),
              Positioned(
                top: wide ? 8 : 0,
                right: wide ? 8 : 0,
                child: ListenableBuilder(
                  listenable: store,
                  builder: (context, _) {
                    final saved = store.isSaved(room);
                    return PhotoButton(
                      label: saved ? 'Bỏ lưu phòng' : 'Lưu phòng',
                      compact: !wide,
                      onTap: () => toggleRoomSaved(context, store, room),
                      icon: Icon(
                        saved
                            ? AppIcons.favoriteRounded
                            : AppIcons.favoriteBorderRounded,
                        color: saved ? AppColors.saved : AppColors.text,
                      ),
                    );
                  },
                ),
              ),
            ],
          );
          final facts = _ListingFacts(room: room, store: store, wide: wide);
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
                      aspectRatio: box.maxWidth > 520 ? 2.3 : 1.52,
                      child: photo,
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 13, 16, 16),
                    child: facts,
                  ),
                ],
              ),
            );
          }
          return RoomSurface(
            compact: true,
            child: Padding(
              padding: const EdgeInsets.all(11),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: (box.maxWidth * .31).clamp(90, 172),
                      height: 128,
                      child: photo,
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(child: facts),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ListingFacts extends StatelessWidget {
  const _ListingFacts({
    required this.room,
    required this.store,
    required this.wide,
  });
  final Room room;
  final RoomStore store;
  final bool wide;
  @override
  Widget build(BuildContext context) {
    final title = Text(
      room.title,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: wide
          ? AppType.listingTitle
          : AppType.listingTitle.copyWith(fontSize: 15.5),
    );
    final price = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: wide ? WrapAlignment.spaceBetween : WrapAlignment.start,
      spacing: 9,
      runSpacing: 4,
      children: [
        RoomPrice(room.price, compact: !wide),
        _Fact(
          icon: AppIcons.squareFootOutlined,
          text: room.area,
          style: AppType.label.copyWith(fontSize: wide ? 14 : 13),
        ),
      ],
    );
    final details = [
      _Fact(
        icon: CupertinoIcons.location_solid,
        text: roomCardLabel(context, room),
        style: AppType.supporting,
      ),
      _Fact(
        icon: CupertinoIcons.location,
        text: store.distanceLabel(room, compact: true),
        spoken: store.distanceLabel(room),
        style: AppType.supporting,
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        wide ? price : title,
        const SizedBox(height: 6),
        wide ? title : price,
        SizedBox(height: wide ? 10 : 7),
        if (wide)
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 5,
            children: details,
          )
        else ...[
          details.first,
          const SizedBox(height: 4),
          details.last,
        ],
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({
    required this.icon,
    required this.text,
    required this.style,
    this.spoken,
  });
  final String text;
  final String? spoken;
  final IconData icon;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 15, color: AppColors.accent),
      const SizedBox(width: 5),
      Flexible(
        child: Text(
          text,
          semanticsLabel: spoken,
          style: style,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ],
  );
}
