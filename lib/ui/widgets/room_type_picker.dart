import '../kit.dart';

import '../design_system.dart';
import '../catalog_scope.dart';

const _roomTypes = [
  (
    title: 'Phòng trọ',
    description: 'Không gian riêng, chi phí vừa túi tiền',
    icon: AppIcons.homeOutlined,
  ),
  (
    title: 'Căn hộ mini',
    description: 'Tiện nghi gọn gàng cho cuộc sống tự lập',
    icon: AppIcons.apartmentRounded,
  ),
  (
    title: 'Ký túc xá tư nhân',
    description: 'Không gian chung, kết nối bạn bè',
    icon: AppIcons.bedOutlined,
  ),
];

class RoomTypePicker extends StatelessWidget {
  const RoomTypePicker({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final String value;
  final ValueChanged<String>? onChanged;

  List<({String title, String description, IconData icon})> _types(
    BuildContext context,
  ) {
    final entries = catalogEntries(context, 'roomTypes', include: [value]);
    final result = entries.map((entry) {
      final original = _roomTypes
          .where((t) => t.title == entry.value)
          .firstOrNull;
      return (
        title: entry.value,
        description: !entry.active
            ? 'Ngừng dùng cho tin mới'
            : entry.description.isNotEmpty
            ? entry.description
            : original?.description ?? 'Loại chỗ ở trong danh mục',
        icon: original?.icon ?? AppIcons.homeWorkOutlined,
      );
    }).toList();
    if (!result.any((t) => t.title == value)) {
      result.add((
        title: value,
        description: 'Giá trị đang lưu trong tin',
        icon: AppIcons.homeOutlined,
      ));
    }
    return result;
  }

  Future<void> _open(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final selected = await showAppSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 640),
      shape: const AppShape(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Chọn loại phòng',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  AppIconButton(
                    tooltip: 'Đóng',
                    onPressed: () => Navigator.pop(context),
                    style: AppIconButton.styleFrom(
                      backgroundColor: AppColors.background,
                      foregroundColor: AppColors.muted,
                    ),
                    icon: const Icon(AppIcons.closeRounded, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Chọn không gian phù hợp với tin của bạn.',
                style: TextStyle(color: AppColors.muted, fontSize: 13),
              ),
              const SizedBox(height: 22),
              for (final type in _types(context))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _RoomTypeOption(
                    title: catalogLabel(context, 'roomTypes', type.title),
                    description: type.description,
                    icon: type.icon,
                    selected: value == type.title,
                    onTap: () => Navigator.pop(context, type.title),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (selected != null && selected != value) onChanged?.call(selected);
  }

  @override
  Widget build(BuildContext context) {
    final types = _types(context);
    final type = types.firstWhere(
      (type) => type.title == value,
      orElse: () => types.first,
    );
    return Semantics(
      button: true,
      enabled: onChanged != null,
      label: 'Loại phòng: $value',
      onTap: onChanged == null ? null : () => _open(context),
      excludeSemantics: true,
      child: AppPanel(
        color: AppColors.surface,
        shape: AppShape(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: AppTap(
          onTap: onChanged == null ? null : () => _open(context),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                _TypeIcon(type.icon),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Loại phòng',
                        style: TextStyle(color: AppColors.muted, fontSize: 12),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        catalogLabel(context, 'roomTypes', value),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  AppIcons.keyboardArrowDownRounded,
                  color: AppColors.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RoomTypeOption extends StatelessWidget {
  const _RoomTypeOption({
    required this.title,
    required this.description,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title, description;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: AppPanel(
      color: selected ? AppColors.selectedSurface : AppColors.surface,
      shape: AppShape(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: selected ? AppColors.accent : AppColors.border,
          width: selected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: AppTap(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              _TypeIcon(icon, selected: selected),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      description,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Icon(
                selected
                    ? AppIcons.checkCircleRounded
                    : AppIcons.radioButtonUncheckedRounded,
                color: selected ? AppColors.accent : AppColors.border,
                size: 23,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _TypeIcon extends StatelessWidget {
  const _TypeIcon(this.icon, {this.selected = true});
  final IconData icon;
  final bool selected;

  @override
  Widget build(BuildContext context) => Container(
    width: 46,
    height: 46,
    decoration: BoxDecoration(
      color: selected ? AppColors.selectedSurface : AppColors.background,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Icon(
      icon,
      size: 24,
      color: selected ? AppColors.accent : AppColors.muted,
    ),
  );
}
