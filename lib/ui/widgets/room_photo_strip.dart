import '../../models/room.dart';
import '../design_system.dart';
import '../kit.dart';
import 'room_photo.dart';

/// The image can be browsed without leaving a listing. A tap opens that image.
class RoomPhotoStrip extends StatefulWidget {
  const RoomPhotoStrip({
    super.key,
    required this.room,
    required this.onOpen,
    required this.actionLabel,
    this.initialIndex = 0,
    this.showCounter = false,
  });

  final Room room;
  final ValueChanged<int> onOpen;
  final String actionLabel;
  final int initialIndex;
  final bool showCounter;

  @override
  State<RoomPhotoStrip> createState() => _RoomPhotoStripState();
}

class _RoomPhotoStripState extends State<RoomPhotoStrip> {
  int get count => widget.room.photos.isEmpty
      ? RoomPhoto.photoCount
      : widget.room.photos.length;
  late int current = widget.initialIndex.clamp(0, count - 1);
  late final PageController controller = PageController(
    initialPage: current,
    keepPage: false,
  );

  @override
  void didUpdateWidget(RoomPhotoStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    // PageView clamps its position during layout when its list shrinks.
    current = current.clamp(0, count - 1);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Widget photo(int index) => RoomPhoto(
    roomId: widget.room.id,
    photos: widget.room.photos,
    photoIndex: index,
  );

  @override
  Widget build(BuildContext context) {
    void open() => widget.onOpen(current);
    return Stack(
      fit: StackFit.expand,
      children: [
        Semantics(
          button: true,
          label: widget.actionLabel,
          value: 'Ảnh ${current + 1} trên $count',
          onTap: open,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: open,
            child: count == 1
                ? photo(0)
                : PageView.builder(
                    controller: controller,
                    itemCount: count,
                    onPageChanged: (i) => setState(() => current = i),
                    itemBuilder: (context, index) => photo(index),
                  ),
          ),
        ),
        if (widget.showCounter || count > 5)
          Positioned(
            right: 12,
            bottom: 12,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.onPhoto,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        AppIcons.photoLibraryOutlined,
                        size: 15,
                        color: AppColors.surface,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        count == 1 ? '1 ảnh' : '${current + 1}/$count',
                        style: AppType.label.copyWith(
                          color: AppColors.surface,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          )
        else if (count > 1)
          Positioned(
            bottom: 12,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var index = 0; index < count; index++)
                    AnimatedContainer(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      height: 6,
                      width: current == index ? 18 : 6,
                      margin: const EdgeInsets.symmetric(horizontal: 2.5),
                      decoration: BoxDecoration(
                        color: current == index
                            ? AppColors.surface
                            : AppPalette.white70,
                        borderRadius: BorderRadius.circular(4),
                        boxShadow: const [
                          BoxShadow(
                            color: AppPalette.black54,
                            blurRadius: 3,
                            offset: Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class PhotoButton extends StatelessWidget {
  const PhotoButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.compact = false,
  });
  final String label;
  final Widget icon;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) => AppHint(
    message: label,
    child: AppTap(
      label: label,
      onTap: onTap,
      child: SizedBox.square(
        dimension: 48,
        child: Center(
          child: Container(
            width: compact ? 32 : 38,
            height: compact ? 32 : 38,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.clearSurface,
              boxShadow: AppShadows.control,
            ),
            child: IconTheme(
              data: IconThemeData(
                size: compact ? 18 : 21,
                color: AppColors.text,
              ),
              child: icon,
            ),
          ),
        ),
      ),
    ),
  );
}
