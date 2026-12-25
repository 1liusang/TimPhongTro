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
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
              child: Row(
                children: [
                  Expanded(
                    child: AppField(
                      controller: _controller,
                      autofocus: true,
                      onChanged: _changeQuery,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => FocusScope.of(context).unfocus(),
                      decoration: AppInput(
                        hintText: 'Tên đường, khu vực, tiện nghi',
                        prefixIcon: const Icon(CupertinoIcons.search),
                        suffixIcon: _controller.text.isEmpty
                            ? null
                            : AppIconButton(
                                tooltip: 'Xóa từ khóa',
                                onPressed: () {
                                  _controller.clear();
                                  _changeQuery('');
                                },
                                icon: const Icon(
                                  CupertinoIcons.xmark_circle_fill,
                                  size: 18,
                                  color: AppColors.muted,
                                ),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  AppIconButton(
                    tooltip: 'Bộ lọc',
                    onPressed: () {
                      FocusScope.of(context).unfocus();
                      showRoomFilters(context, widget.store);
                    },
                    style: const AppButtonStyle(
                      backgroundColor: AppColors.accent,
                      foregroundColor: AppColors.surface,
                    ),
                    icon: const Icon(CupertinoIcons.slider_horizontal_3),
                  ),
                ],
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
