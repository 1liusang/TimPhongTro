import 'dart:math' as math;
import 'dart:convert';

import '../kit.dart';

/// Displays one quadrant of the bundled four-room sample image.
class RoomPhoto extends StatelessWidget {
  const RoomPhoto({
    super.key,
    required this.roomId,
    this.photoIndex = 0,
    this.photos = const [],
    this.fit = BoxFit.cover,
  });
  final BoxFit fit;
  final String roomId;
  final int photoIndex;
  final List<String> photos;

  static const photoCount = 2;

  @override
  Widget build(BuildContext context) {
    if (photos.isNotEmpty) {
      try {
        return Image.memory(
          base64Decode(photos[photoIndex.clamp(0, photos.length - 1)]),
          fit: fit,
          errorBuilder: (_, _, _) =>
              const Center(child: Icon(AppIcons.brokenImageOutlined)),
        );
      } catch (_) {
        return const Center(child: Icon(AppIcons.brokenImageOutlined));
      }
    }
    return ClipRect(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final height = constraints.maxHeight;
          final side = math.max(width, height);
          final right = ['p2', 'p3', 'p6', 'p7'].contains(roomId);
          final bottom = ['p2', 'p4', 'p6', 'p8'].contains(roomId);
          return Stack(
            children: [
              Positioned(
                left: -(side - width) / 2 - (right ? side : 0),
                top: -(side - height) / 2 - (bottom ? side : 0),
                width: side * 2,
                height: side * 2,
                child: Image.asset(
                  photoIndex == 0
                      ? 'assets/images/room-interiors.png'
                      : 'assets/images/room-interiors-alt.png',
                  fit: BoxFit.fill,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
