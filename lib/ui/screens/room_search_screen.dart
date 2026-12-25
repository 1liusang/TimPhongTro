import '../kit.dart';

import '../../state/room_store.dart';
import '../design_system.dart';
import '../widgets/room_card.dart';
import 'map_screen.dart';
import 'room_filter_sheet.dart';

class RoomSearchScreen extends StatefulWidget {
  const RoomSearchScreen({super.key, required this.store});
  final RoomStore store;

  @override
  State<RoomSearchScreen> createState() => _RoomSearchScreenState();
}

class _RoomSearchScreenState extends State<RoomSearchScreen> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.store.query,
  );

  final _results = ScrollController();

  void _changeQuery(String value) {
    if (_results.hasClients) _results.jumpTo(0);
    widget.store.setQuery(value);
  }

  @override
  void dispose() {
    _results.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppPage(
    backgroundColor: AppColors.background,
    appBar: AppHeader(title: const Text('Tìm phòng')),
    body: AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) {
        final rooms = widget.store.rooms;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: RoomSearchBar(
                store: widget.store,
                controller: _controller,
                onChanged: _changeQuery,
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: _results,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                itemCount: rooms.length + 1,
                itemBuilder: (context, index) {
                  if (index > 0) {
                    return Padding(
                      padding: const EdgeInsets.only(top: 6, bottom: 9),
                      child: RoomCard(
                        room: rooms[index - 1],
                        store: widget.store,
                      ),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '${rooms.length} kết quả',
                            style: AppType.itemTitle,
                          ),
                          RoomSortControl(store: widget.store),
                          AppIconButton(
                            tooltip: 'Xem trên bản đồ',
                            icon: const Icon(
                              CupertinoIcons.map,
                              color: AppColors.accentStrong,
                            ),
                            onPressed: () {
                              FocusScope.of(context).unfocus();
                              Navigator.push(
                                context,
                                CupertinoPageRoute(
                                  builder: (_) =>
                                      RoomMapScreen(store: widget.store),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                      if (widget.store.sort == RoomSort.priceLow ||
                          widget.store.sort == RoomSort.priceHigh)
                        const Text(
                          'Giá thuê tính theo phòng, giá ở ghép tính theo người.',
                          style: AppType.supporting,
                        ),
                      if (widget.store.hasFilters)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: AppTextButton.icon(
                            onPressed: widget.store.clearFilters,
                            style: AppTextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                            ),
                            icon: const Icon(
                              CupertinoIcons.xmark_circle,
                              size: 17,
                            ),
                            label: const Text('Xóa bộ lọc'),
                          ),
                        ),
                      if (widget.store.loading)
                        const AppLoading()
                      else if (widget.store.error case final message?)
                        AppListRow(
                          title: Text(message),
                          trailing: AppTextButton(
                            onPressed: widget.store.loadPublicRooms,
                            child: const Text('Thử lại'),
                          ),
                        )
                      else if (rooms.isEmpty)
                        AppEmptyState(
                          icon: CupertinoIcons.search,
                          title: 'Chưa tìm thấy phòng phù hợp',
                          message: 'Thử từ khóa khác hoặc mở rộng bộ lọc.',
                          action: AppOutlineButton(
                            onPressed: () {
                              _controller.clear();
                              _changeQuery('');
                              widget.store.clearFilters();
                            },
                            child: const Text('Xóa tìm kiếm và bộ lọc'),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// The same search affordance on the feed and the editable results page.
class RoomSearchBar extends StatelessWidget {
  const RoomSearchBar({
    super.key,
    required this.store,
    this.controller,
    this.onChanged,
  });
  final RoomStore store;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    const hint = 'Tên đường, khu vực, tiện nghi';
    final filtered =
        store.maxPriceMillions != null ||
        store.selectedAmenities.isNotEmpty ||
        store.minArea != null ||
        store.moveInBy != null ||
        store.minAvailableSlots != null;
    final editing = controller != null;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 3, 4, 3),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(28),
        boxShadow: AppShadows.control,
      ),
      child: Row(
        children: [
          Expanded(
            child: editing
                ? CupertinoTextField(
                    controller: controller,
                    autofocus: true,
                    decoration: null,
                    placeholder: hint,
                    cursorColor: AppColors.accent,
                    onChanged: onChanged,
                    style: AppType.body.copyWith(fontFamily: 'BeVietnam'),
                    placeholderStyle: AppType.supporting.copyWith(
                      fontFamily: 'BeVietnam',
                      fontSize: 14,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 13,
                    ),
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => FocusScope.of(context).unfocus(),
                    prefix: const Icon(
                      CupertinoIcons.search,
                      size: 22,
                      color: AppColors.accentStrong,
                    ),
                    suffix: controller!.text.isEmpty
                        ? null
                        : AppIconButton(
                            tooltip: 'Xóa từ khóa',
                            onPressed: () {
                              controller!.clear();
                              onChanged?.call('');
                            },
                            icon: const Icon(
                              CupertinoIcons.xmark_circle_fill,
                              size: 18,
                              color: AppColors.muted,
                            ),
                          ),
                  )
                : AppTap(
                    label: 'Tìm phòng',
                    onTap: () => Navigator.push(
                      context,
                      CupertinoPageRoute(
                        builder: (_) => RoomSearchScreen(store: store),
                      ),
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Row(
                        children: [
                          const Icon(
                            CupertinoIcons.search,
                            size: 22,
                            color: AppColors.accentStrong,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              store.query.isEmpty ? hint : store.query,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.body.copyWith(
                                fontSize: 14,
                                color: store.query.isEmpty
                                    ? AppColors.muted
                                    : AppColors.text,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
          const SizedBox(width: 4),
          AppHint(
            message: 'Bộ lọc',
            child: AppTap(
              label: 'Bộ lọc',
              onTap: () {
                FocusScope.of(context).unfocus();
                showRoomFilters(context, store);
              },
              child: SizedBox.square(
                dimension: 48,
                child: Center(
                  child: Container(
                    width: 42,
                    height: 42,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: AppColors.accent,
                      shape: BoxShape.circle,
                    ),
                    child: AppBadge(
                      isLabelVisible: filtered,
                      child: const Icon(
                        CupertinoIcons.slider_horizontal_3,
                        size: 21,
                        color: AppColors.surface,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
