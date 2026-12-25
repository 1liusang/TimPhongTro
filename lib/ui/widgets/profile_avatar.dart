import 'dart:convert';
import 'dart:typed_data';

import '../kit.dart';

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.data, this.radius = 32});
  final String data;
  final double radius;
  @override
  Widget build(BuildContext context) {
    Uint8List? bytes;
    try {
      if (data.isNotEmpty) bytes = base64Decode(data);
    } catch (_) {
      /* Show the default icon. */
    }
    final fallback = ColoredBox(
      color: AppTheme.of(context).colorScheme.primaryContainer,
      child: Center(
        child: Icon(
          AppIcons.personOutline,
          size: radius,
          color: AppTheme.of(context).colorScheme.onPrimaryContainer,
        ),
      ),
    );
    return ClipOval(
      child: SizedBox(
        width: radius * 2,
        height: radius * 2,
        child: bytes == null
            ? fallback
            : Image.memory(
                bytes,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}
