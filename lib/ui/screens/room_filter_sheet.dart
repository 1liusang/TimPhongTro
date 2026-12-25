import '../kit.dart';

import '../../state/room_store.dart';
import '../design_system.dart';
import '../catalog_scope.dart';

Future<void> showRoomFilters(BuildContext context, RoomStore store) =>
    showAppSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      shape: const AppShape(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _RoomFilterSheet(store: store),
    );

class _RoomFilterSheet extends StatefulWidget {
  const _RoomFilterSheet({required this.store});

  final RoomStore store;

  @override
  State<_RoomFilterSheet> createState() => _RoomFilterSheetState();
}

class _RoomFilterSheetState extends State<_RoomFilterSheet> {
  late String type = widget.store.selectedFilter;
  late double? price = widget.store.maxPriceMillions;
  late double? distance = widget.store.maxDistanceKm;
  late double? area = widget.store.minArea;
  late DateTime? moveInBy = widget.store.moveInBy;
  late int? slots = widget.store.minAvailableSlots;
  late Set<String> amenities = {...widget.store.selectedAmenities};

  Future<void> _pickMoveIn() async {
    final today = AppDates.dateOnly(DateTime.now());
    final current = moveInBy;
    final date = await showAppDatePicker(
      context: context,
      initialDate: current != null && current.isAfter(today) ? current : today,
      firstDate: today,
      lastDate: today.add(const Duration(days: 730)),
    );
    if (date != null && mounted) setState(() => moveInBy = date);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .83,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Flexible(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 20),
                shrinkWrap: true,
                children: [
                  const Text(
                    'Bộ lọc phòng',
                    style: TextStyle(
                      fontSize: 23,
                      letterSpacing: -.6,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 18),

                  const _Label('Loại chỗ ở'),
                  _Choices<String>(
                    values: catalogSearchTypes(context, selected: type),
                    selected: type,
                    label: (value) => catalogLabel(context, 'roomTypes', value),
                    onSelected: (value) => setState(() {
                      type = value;
                      if (value != 'Ở ghép') slots = null;
                    }),
                  ),
                  const SizedBox(height: 18),
                  const _Label('Giá tối đa mỗi tháng'),
                  const Text(
                    'Giá thuê tính theo phòng, giá ở ghép tính theo người.',
                    style: TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 7),
                  _Choices<double?>(
                    values: const [null, 1.5, 2.5, 3.5, 5],
                    selected: price,
                    label: (value) => value == null
                        ? 'Bất kỳ'
                        : '≤ ${_priceLabel(value)} triệu',
                    onSelected: (value) => setState(() => price = value),
                  ),
                  const SizedBox(height: 18),
                  const _Label('Khoảng cách tới mốc'),
                  Text(
                    'Khoảng cách đường thẳng tới ${widget.store.searchPlace.name}.',
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 7),
                  _Choices<double?>(
                    values: [
                      null,
                      1,
                      3,
                      5,
                      if (distance != null && ![1, 3, 5].contains(distance))
                        distance,
                    ],
                    selected: distance,
                    label: (value) =>
                        value == null ? 'Bất kỳ' : '≤ ${_priceLabel(value)} km',
                    onSelected: (value) => setState(() => distance = value),
                  ),
                  const SizedBox(height: 18),
                  const _Label('Diện tích tối thiểu'),
                  _Choices<double?>(
                    values: const [null, 15, 20, 25, 30],
                    selected: area,
                    label: (value) =>
                        value == null ? 'Bất kỳ' : '≥ ${value.toInt()} m²',
                    onSelected: (value) => setState(() => area = value),
                  ),
                  const SizedBox(height: 18),
                  const _Label('Có thể chuyển vào chậm nhất'),
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      AppOutlineButton.icon(
                        onPressed: _pickMoveIn,
                        icon: const Icon(AppIcons.calendarMonthOutlined),
                        label: Text(
                          moveInBy == null
                              ? 'Chọn ngày'
                              : AppDateLabels.of(context)
                                    .formatCompactDate(moveInBy!),
                        ),
                      ),
                      if (moveInBy != null)
                        AppTextButton(
                          onPressed: () => setState(() => moveInBy = null),
                          child: const Text('Bỏ ngày'),
                        ),
                    ],
                  ),
                  if (type == 'Ở ghép') ...[
                    const SizedBox(height: 18),
                    const _Label('Số chỗ trống tối thiểu'),
                    _Choices<int?>(
                      values: const [null, 1, 2, 3],
                      selected: slots,
                      label: (value) =>
                          value == null ? 'Bất kỳ' : '≥ $value chỗ',
                      onSelected: (value) => setState(() => slots = value),
                    ),
                  ],
                  const SizedBox(height: 18),
                  const _Label('Tiện nghi'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final amenity in {
                        ...catalogEntries(
                          context,
                          'amenities',
                          include: amenities,
                        ).map((e) => e.value),
                        ...amenities,
                      })
                        AppChip(
                          label: Text(
                            catalogLabel(context, 'amenities', amenity),
                          ),
                          selected: amenities.contains(amenity),
                          onSelected: (selected) => setState(() {
                            if (selected) {
                              amenities.add(amenity);
                            } else {
                              amenities.remove(amenity);
                            }
                          }),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 12,
                          ),
                          selectedColor: AppColors.accent,
                          avatar: amenities.contains(amenity)
                              ? const Icon(
                                  CupertinoIcons.check_mark,
                                  size: 16,
                                  color: AppColors.surface,
                                )
                              : null,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const AppDivider(height: 1),
            if (MediaQuery.sizeOf(context).height > 470)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: ListenableBuilder(
                  listenable: widget.store,
                  builder: (context, _) {
                    final matches = widget.store
                        .matchingRooms(
                          type: type,
                          maxPrice: price,
                          maxDistance: distance,
                          minimumArea: area,
                          latestMoveIn: moveInBy,
                          minimumSlots: slots,
                          amenities: amenities,
                        )
                        .length;
                    return Semantics(
                      liveRegion: true,
                      child: Text(
                        widget.store.loading
                            ? 'Đang cập nhật số phòng…'
                            : widget.store.error != null
                            ? 'Chưa tải được số phòng.'
                            : matches == 0
                            ? 'Chưa có kết quả. Thử nới rộng bộ lọc.'
                            : '$matches phòng phù hợp với lựa chọn này',
                        style: AppType.supporting.copyWith(
                          color: matches == 0
                              ? AppColors.danger
                              : AppColors.accentStrong,
                        ),
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: 5),
            Row(
              children: [
                AppTextButton(
                  onPressed: () => setState(() {
                    type = 'Tất cả';
                    price = null;
                    distance = null;
                    area = null;
                    moveInBy = null;
                    slots = null;
                    amenities.clear();
                  }),
                  child: const Text('Đặt lại'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppButton(
                    onPressed: () {
                      widget.store.applyFilters(
                        type: type,
                        maxPrice: price,
                        maxDistance: distance,
                        amenities: amenities,
                        minimumArea: area,
                        latestMoveIn: moveInBy,
                        minimumSlots: slots,
                      );
                      Navigator.pop(context);
                    },
                    style: AppButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text('Áp dụng'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  static String _priceLabel(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString().replaceAll('.', ',');
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: AppType.itemTitle),
  );
}

class _Choices<T> extends StatelessWidget {
  const _Choices({
    required this.values,
    required this.selected,
    required this.label,
    required this.onSelected,
  });

  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final value in values)
        AppChip(
          label: Text(label(value)),
          selected: selected == value,
          onSelected: (_) => onSelected(value),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          selectedColor: AppColors.accent,
        ),
    ],
  );
}
