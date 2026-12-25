import 'dart:math' as math;

import '../kit.dart';

import '../../models/interactions.dart' show formatMeetingTime;
import '../../services/auth_repository.dart';
import '../../state/statistics_store.dart';
import '../auth_scope.dart';

class AdminStatisticsScreen extends StatefulWidget {
  const AdminStatisticsScreen({super.key, required this.api});
  final BackendApi api;
  @override
  State<AdminStatisticsScreen> createState() => _AdminStatisticsScreenState();
}

class _AdminStatisticsScreenState extends State<AdminStatisticsScreen> {
  late final StatisticsStore store;
  String metric = 'messages';
  static const totals = {
    'users': 'Tài khoản',
    'listings': 'Tổng tin đăng',
    'publicListings': 'Tin đang công khai',
    'conversations': 'Cuộc trò chuyện',
    'messages': 'Tin nhắn',
    'appointments': 'Lịch hẹn',
    'roommateRequests': 'Yêu cầu ở ghép',
    'environmentReports': 'Phản ánh môi trường',
    'chatReports': 'Báo cáo hội thoại',
    'savedRooms': 'Lượt lưu hiện tại',
  };
  static const metrics = {
    'users': 'Đăng ký',
    'messages': 'Tin nhắn',
    'appointments': 'Lịch hẹn',
    'environmentReports': 'Phản ánh',
  };
  static const listingLabels = {
    'draft': 'Bản nháp',
    'pending': 'Chờ duyệt',
    'approved': 'Đã duyệt',
    'changesRequested': 'Cần sửa',
    'hidden': 'Tạm ẩn',
    'closed': 'Đã đóng',
  };
  static const appointmentLabels = {
    'pending': 'Chờ xác nhận',
    'confirmed': 'Đã xác nhận',
    'completed': 'Đã hoàn thành',
    'cancelled': 'Đã hủy',
    'rejected': 'Từ chối',
  };
  static const reportLabels = {
    'pending': 'Chờ duyệt',
    'approved': 'Đã duyệt',
    'needsEvidence': 'Cần minh chứng',
    'rejected': 'Từ chối',
  };
  @override
  void initState() {
    super.initState();
    store = StatisticsStore(widget.api);
    store.load();
  }

  @override
  void dispose() {
    store.dispose();
    super.dispose();
  }

  Widget breakdown(
    String title,
    Map<String, int> data,
    Map<String, String> labels,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 20),
      Text(title, style: AppTheme.of(context).textTheme.titleMedium),
      if (data.isEmpty) const Text('Chưa có dữ liệu.'),
      for (final e in data.entries)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              Expanded(child: Text(labels[e.key] ?? e.key)),
              Text('${e.value}'),
            ],
          ),
        ),
    ],
  );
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
        final data = store.statistics;
        return AppPage(
          appBar: AppHeader(
            title: const Text('Quản trị • Thống kê'),
            actions: [
              AppIconButton(
                onPressed: store.loading ? null : store.load,
                icon: const Icon(AppIcons.refresh),
                tooltip: 'Tải lại thống kê',
              ),
            ],
          ),
          body: AppRefresh(
            onRefresh: store.load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              children: [
                if (store.loading) const AppLoading(),
                if (store.error != null) ...[
                  Text(store.error!),
                  AppTextButton(
                    onPressed: store.loading ? null : store.load,
                    child: const Text('Thử lại'),
                  ),
                ],
                if (data != null) ...[
                  Text('Cập nhật: ${formatMeetingTime(data.generated)}'),
                  const SizedBox(height: 16),
                  Text(
                    'Số liệu hiện tại',
                    style: AppTheme.of(context).textTheme.titleLarge,
                  ),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    childAspectRatio:
                        ((MediaQuery.sizeOf(context).width - 40) / 2) /
                        (140 * MediaQuery.textScalerOf(context).scale(1)),
                    children: [
                      for (final e in totals.entries)
                        AppCard(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${data.totals[e.key] ?? 0}',
                                  style: AppTheme.of(context)
                                      .textTheme
                                      .headlineMedium,
                                ),
                                Flexible(child: Text(e.value)),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  Text(
                    '${data.totals['activeUsers']} tài khoản hoạt động • ${data.totals['lockedUsers']} bị khóa • ${data.totals['administrators']} quản trị viên',
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Liên hệ qua chat được tính bằng số cuộc trò chuyện đã mở theo từng tin và cặp tài khoản. Chưa có số liệu cuộc gọi điện thoại. Lượt lưu là số tin đang được lưu, không phải lịch sử mọi lần bấm lưu.',
                  ),
                  breakdown(
                    'Trạng thái tin đăng',
                    data.listingStatuses,
                    listingLabels,
                  ),
                  breakdown(
                    'Trạng thái lịch hẹn',
                    data.appointmentStatuses,
                    appointmentLabels,
                  ),
                  breakdown(
                    'Trạng thái phản ánh môi trường',
                    data.environmentStatuses,
                    reportLabels,
                  ),
                ],
                const SizedBox(height: 24),
                Text(
                  'Hoạt động theo thời gian',
                  style: AppTheme.of(context).textTheme.titleLarge,
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final days in [7, 30, 90])
                      AppChip(
                        label: Text('$days ngày'),
                        selected: store.days == days,
                        onSelected: store.loading
                            ? null
                            : (_) => store.load(period: days),
                      ),
                  ],
                ),
                if (data != null) ...[
                  const Text(
                    'Ngày được tính theo UTC, gồm ngày hiện tại. Các số bên dưới tính theo thời điểm tạo, không theo thời điểm đổi trạng thái.',
                  ),
                  const SizedBox(height: 12),
                  for (final e in {
                    ...metrics,
                    'roommateRequests': 'Yêu cầu ở ghép',
                  }.entries)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(child: Text(e.value)),
                          Text('${data.activity[e.key] ?? 0}'),
                        ],
                      ),
                    ),
                  if (data.usersWithoutJoinDate > 0)
                    Text(
                      '${data.usersWithoutJoinDate} tài khoản chưa được ghi ngày tham gia; được tính vào tổng tài khoản, không tính vào lượt đăng ký theo ngày.',
                    ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final e in metrics.entries)
                        AppChip(
                          label: Text(e.value),
                          selected: metric == e.key,
                          onSelected: (_) => setState(() => metric = e.key),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _DailyChart(points: data.daily, metric: metric),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DailyChart extends StatelessWidget {
  const _DailyChart({required this.points, required this.metric});
  final List<Map<String, dynamic>> points;
  final String metric;
  @override
  Widget build(BuildContext context) {
    final maximum = points.fold<int>(
      0,
      (n, p) => math.max(n, p[metric] as int),
    );
    if (maximum == 0) {
      return const SizedBox(
        height: 100,
        child: Center(
          child: Text('Chưa có hoạt động trong khoảng thời gian này.'),
        ),
      );
    }
    return Column(
      children: [
        Text('Cao nhất: $maximum / ngày'),
        SizedBox(
          height: 150,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final point in points)
                Expanded(
                  child: Semantics(
                    label: '${point['date']}: ${point[metric]}',
                    child: AppHint(
                      message: '${point['date']}: ${point[metric]}',
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1),
                        child: Container(
                          height: 140 * (point[metric] as int) / maximum,
                          color: AppTheme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                points.first['date'] as String,
                style: const TextStyle(fontSize: 12),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                points.last['date'] as String,
                textAlign: TextAlign.end,
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
