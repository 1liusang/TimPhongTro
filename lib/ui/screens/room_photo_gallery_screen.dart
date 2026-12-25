import '../kit.dart';

import '../../models/room.dart';
import '../widgets/room_photo.dart';
import '../widgets/glass_panel.dart';
import '../design_system.dart';

class RoomPhotoGalleryScreen extends StatefulWidget {
  const RoomPhotoGalleryScreen({
    super.key,
    required this.room,
    this.initialPhoto = 0,
  });

  final Room room;
  final int initialPhoto;

  @override
  State<RoomPhotoGalleryScreen> createState() => _RoomPhotoGalleryScreenState();
}

class _RoomPhotoGalleryScreenState extends State<RoomPhotoGalleryScreen> {
  late int _currentIndex = widget.initialPhoto.clamp(0, count - 1);
  late final PageController _controller = PageController(
    initialPage: _currentIndex,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int get count => widget.room.photos.isEmpty
      ? RoomPhoto.photoCount
      : widget.room.photos.length;

  @override
  Widget build(BuildContext context) => AppPage(
    backgroundColor: AppPalette.black,
    body: SafeArea(
      child: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: count,
            onPageChanged: (index) => setState(() => _currentIndex = index),
            itemBuilder: (context, index) => Center(
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 4,
                child: RoomPhoto(
                  roomId: widget.room.id,
                  photos: widget.room.photos,
                  photoIndex: index,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
          Positioned(
            top: 12,
            left: 12,
            right: 20,
            child: GlassPanel(
              tint: AppColors.text,
              opacity: .78,
              shadows: const [],
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  AppIconButton.filled(
                    tooltip: 'Đóng ảnh',
                    onPressed: () => Navigator.pop(context),
                    style: AppIconButton.styleFrom(
                      backgroundColor: AppPalette.white24,
                      foregroundColor: AppPalette.white,
                    ),
                    icon: const Icon(AppIcons.closeRounded),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.room.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppPalette.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '${_currentIndex + 1}/$count',
                    style: const TextStyle(
                      color: AppPalette.white,
                      fontWeight: FontWeight.w700,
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
