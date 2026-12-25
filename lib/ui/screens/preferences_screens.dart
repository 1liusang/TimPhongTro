import '../kit.dart';
import '../design_system.dart';

import 'package:latlong2/latlong.dart';

import '../../models/search_place.dart';
import '../../services/auth_repository.dart';
import '../../state/preferences_store.dart';
import '../../state/notification_preferences_store.dart';
import '../../state/room_store.dart';
import 'search_area_screen.dart';

class SearchPreferencesScreen extends StatefulWidget {
  const SearchPreferencesScreen({
    super.key,
    required this.store,
    this.firstTime = false,
  });
  final PreferencesStore store;
  final bool firstTime;
  @override
  State<SearchPreferencesScreen> createState() =>
      _SearchPreferencesScreenState();
}

class _SearchPreferencesScreenState extends State<SearchPreferencesScreen> {
  final form = GlobalKey<FormState>();
  final budget = TextEditingController();
  late final RoomStore draft;
  String need = 'rent';
  DateTime? moveDate;
  bool initialized = false, dirty = false, allowPop = false;
  late int sessionVersion;

  @override
  void initState() {
    super.initState();
    draft = RoomStore(initialRooms: const []);
    sessionVersion = widget.store.sessionVersion;
    widget.store.addListener(changed);
    if (!widget.store.loaded) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.store.load();
      });
    }
    initialize();
  }

  void initialize() {
    if (initialized || !widget.store.loaded) return;
    initialized = true;
    final value = widget.store.search;
    if (value != null && value['skipped'] != true) {
      // Use a separate store so cancelling never changes the live search.
      draft.setSearchPlace(
        SearchPlace(
          value['name'] as String,
          value['address'] as String,
          LatLng(
            (value['latitude'] as num).toDouble(),
            (value['longitude'] as num).toDouble(),
          ),
        ),
        (value['radiusKm'] as num).toDouble(),
      );
      budget.text = value['maxPriceMillions'].toString();
      need = value['need'] as String;
      moveDate = DateTime.tryParse(value['moveDate'] as String);
    } else {
      draft.setSearchPlace(
        widget.store.rooms.searchPlace,
        widget.store.rooms.maxDistanceKm ?? 3,
      );
      budget.text = '3';
    }
  }

  void changed() {
    if (!mounted) return;
    if (sessionVersion != widget.store.sessionVersion) {
      sessionVersion = widget.store.sessionVersion;
      initialized = false;
      dirty = false;
      budget.clear();
      moveDate = null;
      need = 'rent';
    }
    setState(initialize);
  }

  @override
  void dispose() {
    widget.store.removeListener(changed);
    budget.dispose();
    draft.dispose();
    super.dispose();
  }

  Future<void> submit({bool skip = false}) async {
    if (!skip && !form.currentState!.validate()) return;
    if (!skip && moveDate == null) {
      AppMessenger.of(context).showSnackBar(
        const AppNotice(content: Text('Chọn ngày dự kiến chuyển vào.')),
      );
      return;
    }
    final place = draft.searchPlace;
    final value = skip
        ? <String, dynamic>{'skipped': true}
        : <String, dynamic>{
            'name': place.name,
            'address': place.address,
            'latitude': place.point.latitude,
            'longitude': place.point.longitude,
            'radiusKm': draft.maxDistanceKm ?? 3,
            'maxPriceMillions': double.parse(budget.text.replaceAll(',', '.')),
            'need': need,
            'moveDate': moveDate!.toIso8601String().substring(0, 10),
            'skipped': false,
          };
    final saved = await widget.store.save(value);
    if (!mounted || !saved) return;
    setState(() {
      dirty = false;
      allowPop = true;
    });
    if (!widget.firstTime) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.pop(context, true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return PopScope(
      canPop: allowPop || (!dirty && !store.busy),
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop || store.busy) return;
        final discard = await showAppDialog<bool>(
          context: context,
          builder: (c) => AppDialog(
            title: const Text('Bỏ thay đổi nhu cầu?'),
            content: const Text('Các thay đổi chưa lưu sẽ bị bỏ.'),
            actions: [
              AppTextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Tiếp tục nhập'),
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
          title: Text(
            widget.firstTime
                ? 'Bạn muốn tìm phòng thế nào?'
                : 'Nhu cầu tìm phòng',
          ),
          automaticallyImplyLeading: !widget.firstTime,
        ),
        body: !store.loaded
            ? Center(
                child: store.loading
                    ? const AppSpinner()
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(store.error ?? 'Không tải được nhu cầu.'),
                          AppTextButton(
                            onPressed: store.load,
                            child: const Text('Thử lại'),
                          ),
                        ],
                      ),
              )
            : Form(
                key: form,
                onChanged: () => dirty = true,
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    const Text(
                      'Chọn nơi bạn muốn ở, mức giá và ngày chuyển vào. Bạn có thể đổi các mục này trong Cá nhân.',
                      style: AppType.body,
                    ),
                    const SizedBox(height: 16),
                    AppPanel(
                      color: AppColors.secondarySurface,
                      child: AppListRow(
                        leading: const Icon(CupertinoIcons.location),
                        title: Text(draft.searchPlace.name),
                        subtitle: Text(
                          '${draft.searchPlace.address}\nBán kính ${draft.maxDistanceKm ?? 3} km',
                        ),
                        trailing: const Icon(AppIcons.editLocationAltOutlined),
                        onTap: store.busy
                            ? null
                            : () async {
                                await Navigator.push(
                                  context,
                                  CupertinoPageRoute(
                                    builder: (_) =>
                                        SearchAreaScreen(store: draft),
                                  ),
                                );
                                if (mounted) setState(() => dirty = true);
                              },
                      ),
                    ),
                    const SizedBox(height: 16),
                    AppSegments<String>(
                      segments: const [
                        AppSegment(value: 'rent', label: Text('Thuê phòng')),
                        AppSegment(value: 'shared', label: Text('Ở ghép')),
                      ],
                      selected: {need},
                      onSelectionChanged: store.busy
                          ? null
                          : (v) => setState(() {
                              need = v.single;
                              dirty = true;
                            }),
                    ),
                    const SizedBox(height: 20),
                    AppFormField(
                      controller: budget,
                      enabled: !store.busy,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: AppInput(
                        labelText: 'Ngân sách tối đa (triệu đồng)',
                        helperText: need == 'shared'
                            ? 'Mỗi người / tháng'
                            : 'Mỗi phòng / tháng',
                      ),
                      validator: (v) {
                        final number = double.tryParse(
                          (v ?? '').replaceAll(',', '.'),
                        );
                        return number == null ||
                                !number.isFinite ||
                                number < 0.1 ||
                                number > 1000
                            ? 'Nhập ngân sách từ 0,1 đến 1.000 triệu.'
                            : null;
                      },
                    ),
                    const SizedBox(height: 16),
                    AppListRow(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Ngày dự kiến chuyển vào'),
                      subtitle: Text(
                        moveDate == null
                            ? 'Chọn ngày'
                            : '${moveDate!.day}/${moveDate!.month}/${moveDate!.year}',
                      ),
                      trailing: const Icon(AppIcons.calendarMonthOutlined),
                      onTap: store.busy
                          ? null
                          : () async {
                              final now = AppDates.dateOnly(DateTime.now());
                              final chosen = await showAppDatePicker(
                                context: context,
                                initialDate:
                                    moveDate != null && !moveDate!.isBefore(now)
                                    ? moveDate
                                    : now,
                                firstDate: now,
                                lastDate: DateTime(
                                  now.year + 5,
                                  now.month,
                                  now.day,
                                ),
                              );
                              if (chosen != null && mounted) {
                                setState(() {
                                  moveDate = chosen;
                                  dirty = true;
                                });
                              }
                            },
                    ),
                    const Text(
                      'Kết quả gồm phòng có thể chuyển vào chậm nhất ngày đã chọn. Khoảng cách tính theo đường thẳng.',
                    ),
                    if (store.error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        store.error!,
                        style: TextStyle(
                          color: AppTheme.of(context).colorScheme.error,
                        ),
                      ),
                      AppTextButton(
                        onPressed: store.busy
                            ? null
                            : () {
                                initialized = false;
                                store.load();
                              },
                        child: const Text('Tải lại cài đặt đã lưu'),
                      ),
                    ],
                    const SizedBox(height: 24),
                    AppButton(
                      onPressed: store.busy ? null : () => submit(),
                      child: Text(
                        store.busy ? 'Đang lưu…' : 'Lưu và xem phòng phù hợp',
                      ),
                    ),
                    if (widget.firstTime)
                      AppTextButton(
                        onPressed: store.busy ? null : () => submit(skip: true),
                        child: const Text(
                          'Bỏ qua • tìm quanh $defaultSearchAreaName',
                        ),
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}

class NotificationPreferencesScreen extends StatefulWidget {
  const NotificationPreferencesScreen({super.key, required this.api});
  final BackendApi api;
  @override
  State<NotificationPreferencesScreen> createState() =>
      _NotificationPreferencesScreenState();
}

class _NotificationPreferencesScreenState
    extends State<NotificationPreferencesScreen> {
  static const labels = {
    'listing': 'Kết quả duyệt tin đăng',
    'appointment': 'Yêu cầu và thay đổi lịch hẹn',
    'reminder': 'Nhắc lịch xem phòng',
    'roommate': 'Yêu cầu và phản hồi ở ghép',
    'environment': 'Kết quả xử lý phản ánh môi trường',
  };
  late final NotificationPreferencesStore settings;
  Map<String, bool>? get values => settings.values;
  bool get busy => settings.busy;
  bool get dirty => settings.dirty;
  String? get error => settings.error;
  bool allowPop = false;

  @override
  void initState() {
    super.initState();
    settings = NotificationPreferencesStore(widget.api);
    settings.addListener(changed);
    load();
  }

  void changed() {
    if (mounted) setState(() {});
  }

  Future<void> load() => settings.load();

  @override
  void dispose() {
    settings.removeListener(changed);
    settings.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (await settings.save() && mounted) {
      AppMessenger.of(context).showSnackBar(
        const AppNotice(content: Text('Đã lưu cài đặt thông báo.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: allowPop || (!dirty && !busy),
    onPopInvokedWithResult: (didPop, result) async {
      if (didPop || busy) return;
      final discard = await showAppDialog<bool>(
        context: context,
        builder: (c) => AppDialog(
          title: const Text('Bỏ thay đổi thông báo?'),
          actions: [
            AppTextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Tiếp tục sửa'),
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
      appBar: AppHeader(title: const Text('Cài đặt thông báo')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Chọn các thông báo mới bạn muốn nhận trong ứng dụng. Thông báo cũ vẫn được giữ. Nhắc lịch hoạt động khi mở ứng dụng. Thông báo xử lý tài khoản luôn được lưu trong Tình trạng tài khoản.',
          ),
          if (busy) const AppLoading(),
          if (values != null) ...[
            for (final entry in labels.entries)
              AppToggleRow(
                contentPadding: EdgeInsets.zero,
                title: Text(entry.value),
                value: values![entry.key]!,
                onChanged: busy ? null : (v) => settings.toggle(entry.key, v),
              ),
            AppButton(
              onPressed: busy || !dirty ? null : save,
              child: Text(busy ? 'Đang lưu…' : 'Lưu cài đặt'),
            ),
          ],
          if (error != null) ...[
            Text(
              error!,
              style: TextStyle(color: AppTheme.of(context).colorScheme.error),
            ),
            AppTextButton(
              onPressed: busy ? null : load,
              child: const Text('Tải lại cài đặt đã lưu'),
            ),
          ],
        ],
      ),
    ),
  );
}
