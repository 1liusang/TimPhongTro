import 'dart:convert';
import 'dart:typed_data';

import '../design_system.dart';
import '../kit.dart';

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.data,
    this.radius = 32,
    this.name = '',
  });
  final String data;
  final String name;
  final double radius;

  static String initials(String name) {
    final words = name.trim().split(RegExp(r'\s+'));
    if (words.first.isEmpty) return '';
    final first = words.first.characters.first;
    final last = words.length > 1 ? words.last.characters.first : '';
    return '$first$last'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    Uint8List? bytes;
    try {
      if (data.isNotEmpty) bytes = base64Decode(data);
    } catch (_) {
      // A damaged photo still gets the user's initials.
    }
    final letters = initials(name);
    final fallback = letters.isEmpty
        ? ColoredBox(
            color: AppTheme.of(context).colorScheme.primaryContainer,
            child: Center(
              child: Icon(
                AppIcons.personOutline,
                size: radius,
                color: AppTheme.of(context).colorScheme.onPrimaryContainer,
              ),
            ),
          )
        : ColoredBox(
            color: AppColors.accent,
            child: Padding(
              padding: EdgeInsets.all(radius * .26),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    letters,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.surface,
                      fontSize: radius * .73,
                      height: 1.1,
                    ),
                  ),
                ),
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
