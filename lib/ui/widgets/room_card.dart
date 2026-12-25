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

class RoomCard extends StatelessWidget {
  const RoomCard({super.key, required this.room, required this.store});
  final Room room;
  final RoomStore store;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 13),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadii.card),
      boxShadow: AppShadows.card,
    ),
    child: AppTap(
      onTap: () => Navigator.push(
        context,
        CupertinoPageRoute(
          builder: (_) => RoomDetailScreen(room: room, store: store),
        ),
      ),
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: Padding(
        padding: const EdgeInsets.all(11),
        child: LayoutBuilder(
          builder: (context, available) {
            final stacked =
                available.maxWidth < 320 ||
                MediaQuery.textScalerOf(context).scale(14) > 21;
            final photo = ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RoomPhoto(roomId: room.id, photos: room.photos),
                  Positioned(
                    left: 7,
                    bottom: 7,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xE61D2C26),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        room.area,
                        style: const TextStyle(
                          color: AppPalette.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: AppIconButton(
                      tooltip: store.isSaved(room)
                          ? 'Bỏ lưu phòng'
                          : 'Lưu phòng',
                      style: const AppButtonStyle(
                        backgroundColor: AppColors.surface,
                      ),
                      onPressed: () => toggleRoomSaved(context, store, room),
                      icon: Icon(
                        store.isSaved(room)
                            ? AppIcons.favoriteRounded
                            : AppIcons.favoriteBorderRounded,
                        size: 18,
                        color: store.isSaved(room)
                            ? AppColors.accent
                            : AppColors.text,
                      ),
                    ),
                  ),
                ],
              ),
            );
            final facts = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  roomCardLabel(context, room).toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .5,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  room.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  room.price,
                  style: const TextStyle(
                    color: AppColors.accent,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    const Icon(
                      AppIcons.locationOnOutlined,
                      color: AppColors.muted,
                      size: 14,
                    ),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Text(
                        store.distanceLabel(room),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
            if (stacked) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: 170, child: photo),
                  const SizedBox(height: 13),
                  facts,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 106, height: 145, child: photo),
                const SizedBox(width: 13),
                Expanded(child: facts),
              ],
            );
          },
        ),
      ),
    ),
  );
}
