import '../kit.dart';

import '../../models/viewing_slot.dart';
import '../../services/auth_repository.dart';
import '../../state/viewing_slot_store.dart';
import '../auth_scope.dart';
import 'interaction_screens.dart' show pickMeetingTime;
import '../../models/interactions.dart' show formatMeetingTime;

class ViewingSlotsScreen extends StatefulWidget {
  const ViewingSlotsScreen({
    super.key,
    required this.api,
    required this.listingId,
    required this.title,
  });
  final BackendApi api;
  final String listingId, title;
  @override
  State<ViewingSlotsScreen> createState() => _ViewingSlotsScreenState();
}

class _ViewingSlotsScreenState extends State<ViewingSlotsScreen> {
  late final ViewingSlotStore store;
  DateTime? selected;
  bool allowPop = false;
  @override
  void initState() {
    super.initState();
    store = ViewingSlotStore(widget.api, widget.listingId, owner: true);
    store.load();
  }

  @override
  void dispose() {
    store.dispose();
    super.dispose();
  }

  Future<void> publish() async {
    final value = selected;
    if (value == null || store.busy || store.loading) return;
    final confirm = await showAppDialog<bool>(
      context: context,
      builder: (c) => AppDialog(
        title: const Text('Công bố giờ xem phòng?'),
        content: Text(
          '${widget.title}\n${formatMeetingTime(value)} • 1 giờ\nKhách có thể chọn để gửi yêu cầu; bạn vẫn cần xác nhận lịch hẹn.',
        ),
        actions: [
          AppTextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Kiểm tra lại'),
          ),
          AppButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Công bố'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted || !store.active) return;
    if (await store.add(value) && mounted) {
      setState(() => selected = null);
      AppMessenger.of(context).showSnackBar(
        const AppNotice(content: Text('Đã công bố khung giờ xem phòng.')),
      );
    }
  }

  Future<void> withdraw(ViewingSlot slot) async {
    final confirm = await showAppDialog<bool>(
      context: context,
      builder: (c) => AppDialog(
        title: const Text('Ngừng công bố khung giờ?'),
        content: Text(
          '${slot.label}\nKhông nhận yêu cầu mới từ khung giờ này. Yêu cầu đã gửi và lịch đã xác nhận vẫn được giữ; xử lý tại Lịch hẹn của tôi.',
        ),
        actions: [
          AppTextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Giữ lại'),
          ),
          AppButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Ngừng công bố'),
          ),
        ],
      ),
    );
    if (confirm == true && mounted && store.active) await store.withdraw(slot);
  }

  @override
  Widget build(BuildContext context) {
    AuthScope.of(context);
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        if (!store.active) {
          return const AppPage(
            body: Center(
              child: Text('Phiên đăng nhập đã thay đổi. Hãy quay lại.'),
            ),
          );
        }
        return PopScope(
          canPop: allowPop || (!store.busy && selected == null),
          onPopInvokedWithResult: (didPop, result) async {
            if (didPop || store.busy) return;
            final discard = await showAppDialog<bool>(
              context: context,
              builder: (c) => AppDialog(
                title: const Text('Bỏ khung giờ chưa công bố?'),
                actions: [
                  AppTextButton(
                    onPressed: () => Navigator.pop(c, false),
                    child: const Text('Tiếp tục'),
                  ),
                  AppTextButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: const Text('Bỏ thay đổi'),
                  ),
                ],
              ),
            );
            if (discard == true && mounted) {
              setState(() => allowPop = true);
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) Navigator.pop(context);
              });
            }
          },
          child: AppPage(
            appBar: AppHeader(
              title: const Text('Khung giờ xem phòng'),
              actions: [
                AppIconButton(
                  onPressed: store.busy || store.loading ? null : store.load,
                  icon: const Icon(AppIcons.refresh),
                  tooltip: 'Tải lại khung giờ',
                ),
              ],
            ),
            body: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  widget.title,
                  style: AppTheme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Mỗi khung giờ kéo dài 1 giờ, hiển thị theo giờ trên thiết bị. Chỉ tin đã duyệt và đang hiển thị mới cho khách chọn giờ. Các khung giờ của bạn cách nhau ít nhất 1 giờ, kể cả ở tin khác.',
                ),
                if (store.loading || store.busy) const AppLoading(),
                const SizedBox(height: 16),
                AppOutlineButton.icon(
                  onPressed: store.busy || store.loading
                      ? null
                      : () async {
                          final time = await pickMeetingTime(
                            context,
                            initial: selected,
                          );
                          if (time != null && mounted) {
                            setState(() => selected = time);
                          }
                        },
                  icon: const Icon(AppIcons.addAlarm),
                  label: Text(
                    selected == null
                        ? 'Thêm ngày giờ trống'
                        : formatMeetingTime(selected!),
                  ),
                ),
                if (selected != null)
                  AppButton(
                    onPressed: store.busy || store.loading ? null : publish,
                    child: const Text('Kiểm tra và công bố'),
                  ),
                if (store.error != null) ...[
                  Text(
                    store.error!,
                    style: TextStyle(
                      color: AppTheme.of(context).colorScheme.error,
                    ),
                  ),
                  AppTextButton(
                    onPressed: store.busy || store.loading ? null : store.load,
                    child: const Text('Tải lại / Thử lại'),
                  ),
                ],
                const SizedBox(height: 20),
                if (store.slots.isEmpty &&
                    !store.loading &&
                    store.error == null)
                  const Text(
                    'Chưa công bố khung giờ nào. Khách vẫn có thể đề xuất giờ khác.',
                  ),
                for (final slot in store.slots)
                  AppCard(
                    child: AppListRow(
                      title: Text(slot.label),
                      subtitle: Text(slot.stateLabel),
                      trailing:
                          slot.status == 'active' &&
                              slot.starts.isAfter(DateTime.now())
                          ? AppIconButton(
                              onPressed: store.busy || store.loading
                                  ? null
                                  : () => withdraw(slot),
                              tooltip: 'Ngừng công bố khung giờ',
                              icon: const Icon(AppIcons.eventBusy),
                            )
                          : null,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
