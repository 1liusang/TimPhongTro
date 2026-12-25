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

  @override
  void dispose() {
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
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 30),
          children: [
            AppField(
              controller: _controller,
              autofocus: true,
              onChanged: widget.store.setQuery,
              textInputAction: TextInputAction.search,
              decoration: AppInput(
                hintText: 'Tìm trường, khu vực, tên đường, tiện nghi...',
                hintStyle: const TextStyle(fontSize: 13),
                prefixIcon: const Icon(AppIcons.searchRounded),
                suffixIcon: _controller.text.isEmpty
                    ? null
                    : AppIconButton(
                        tooltip: 'Xóa từ khóa',
                        onPressed: () {
                          _controller.clear();
                          widget.store.setQuery('');
                        },
                        icon: const Icon(AppIcons.closeRounded),
                      ),
                filled: true,
                fillColor: AppColors.surface,
                border: AppInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
            ),
            const SizedBox(height: 15),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                AppOutlineButton.icon(
                  onPressed: () => showRoomFilters(context, widget.store),
                  icon: const Icon(AppIcons.tuneRounded, size: 18),
                  label: Text(widget.store.hasFilters ? 'Bộ lọc •' : 'Bộ lọc'),
                ),
                AppMenu<RoomSort>(
                  onSelected: widget.store.setSort,
                  itemBuilder: (_) => const [
                    AppMenuItem(
                      value: RoomSort.newest,
                      child: Text('Mới nhất'),
                    ),
                    AppMenuItem(
                      value: RoomSort.priceLow,
                      child: Text('Giá tăng dần'),
                    ),
                    AppMenuItem(
                      value: RoomSort.priceHigh,
                      child: Text('Giá giảm dần'),
                    ),
                    AppMenuItem(
                      value: RoomSort.nearest,
                      child: Text('Gần nhất'),
                    ),
                  ],
                  child: const AppChip(
                    avatar: Icon(AppIcons.sortRounded, size: 18),
                    label: Text('Sắp xếp'),
                  ),
                ),
                AppIconButton.filledTonal(
                  tooltip: 'Xem trên bản đồ',
                  onPressed: () => Navigator.push(
                    context,
                    CupertinoPageRoute(
                      builder: (_) => RoomMapScreen(store: widget.store),
                    ),
                  ),
                  icon: const Icon(AppIcons.mapOutlined),
                ),
              ],
            ),
            if (widget.store.hasFilters) ...[
              const SizedBox(height: 5),
              Align(
                alignment: Alignment.centerLeft,
                child: AppTextButton(
                  onPressed: widget.store.clearFilters,
                  child: const Text('Xóa bộ lọc'),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Text(
              '${rooms.length} kết quả',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            if (widget.store.sort == RoomSort.priceLow ||
                widget.store.sort == RoomSort.priceHigh)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                  'Giá phòng và giá ở ghép có đơn vị khác nhau.',
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ),
            const SizedBox(height: 12),
            if (rooms.isEmpty)
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  boxShadow: AppShadows.card,
                  borderRadius: BorderRadius.circular(AppRadii.card),
                ),
                child: Column(
                  children: [
                    const Icon(
                      AppIcons.searchOffRounded,
                      size: 38,
                      color: AppColors.muted,
                    ),
                    const SizedBox(height: 8),
                    const Text('Chưa tìm thấy phòng phù hợp'),
                    const SizedBox(height: 6),
                    const Text('Thử từ khóa khác hoặc mở rộng bộ lọc.'),
                    AppTextButton(
                      onPressed: () {
                        _controller.clear();
                        widget.store.setQuery('');
                        widget.store.clearFilters();
                      },
                      child: const Text('Xóa tìm kiếm và bộ lọc'),
                    ),
                  ],
                ),
              )
            else
              ...rooms.map((room) => RoomCard(room: room, store: widget.store)),
          ],
        );
      },
    ),
  );
}
