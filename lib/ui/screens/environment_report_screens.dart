import '../kit.dart';
import '../design_system.dart';

import '../catalog_scope.dart';

import '../../models/environment_report.dart';
import '../../models/room.dart';
import '../../state/environment_store.dart';
import '../../state/room_store.dart';
import '../auth_scope.dart';
import 'environment_report_form.dart';
import 'report_evidence.dart';

Future<void> openEnvironmentReport(
  BuildContext context,
  EnvironmentStore store,
  Room room,
) => AuthScope.run(
  context,
  () => Navigator.push(
    context,
    CupertinoPageRoute(
      builder: (_) => EnvironmentReportForm(store: store, room: room),
    ),
  ),
);

class PublicEnvironmentSection extends StatefulWidget {
  const PublicEnvironmentSection({
    super.key,
    required this.store,
    required this.room,
  });
  final EnvironmentStore store;
  final Room room;
  @override
  State<PublicEnvironmentSection> createState() =>
      _PublicEnvironmentSectionState();
}

class _PublicEnvironmentSectionState extends State<PublicEnvironmentSection> {
  bool loading = true;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      await widget.store.loadPublic(widget.room.id);
    } catch (_) {
      if (mounted) setState(() => error = 'Không tải được phản ánh.');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.store,
    builder: (context, _) {
      final reports = widget.store.publicReports[widget.room.id] ?? [];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Môi trường sống',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 14),
          AppOutlineButton.icon(
            onPressed: () =>
                openEnvironmentReport(context, widget.store, widget.room),
            icon: const Icon(AppIcons.reportOutlined),
            label: const Text('Phản ánh môi trường sống'),
          ),
          if (loading) const AppLoading(),
          if (error != null) ...[
            Text(error!),
            AppTextButton(onPressed: load, child: const Text('Thử lại')),
          ],
          if (!loading && error == null && reports.isEmpty)
            const Text('Chưa có phản ánh đã duyệt.'),
          ...reports.map(
            (report) => AppCard(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          CupertinoIcons.exclamationmark_triangle,
                          color: AppColors.danger,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${environmentSeverities[report.severity]} · Phản ánh đã duyệt',
                            style: AppType.label,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      report.categories
                          .map(
                            (key) => catalogLabel(context, 'environment', key),
                          )
                          .join(', '),
                    ),
                    const SizedBox(height: 6),
                    Text(report.description),
                    if (report.observedAt.isNotEmpty)
                      Text('Ghi nhận: ${report.observedAt}'),
                    Text(
                      report.authorName,
                      style: const TextStyle(fontStyle: FontStyle.italic),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

class ChooseReportRoomScreen extends StatelessWidget {
  const ChooseReportRoomScreen({
    super.key,
    required this.environment,
    required this.rooms,
  });
  final EnvironmentStore environment;
  final RoomStore rooms;
  @override
  Widget build(BuildContext context) => AppPage(
    appBar: AppHeader(title: const Text('Chọn phòng để phản ánh')),
    body: AnimatedBuilder(
      animation: rooms,
      builder: (context, _) => AppRefresh(
        onRefresh: rooms.loadPublicRooms,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            if (rooms.loading) const AppLoading(),
            if (rooms.error != null) Text(rooms.error!),
            if (rooms.allRooms.isEmpty && !rooms.loading)
              const Text(
                'Chưa có phòng đã duyệt để chọn. Kéo xuống để tải lại.',
              ),
            ...rooms.allRooms.map(
              (room) => AppCard(
                child: AppListRow(
                  title: Text(room.title),
                  subtitle: Text(room.address),
                  trailing: const Icon(AppIcons.chevronRight),
                  onTap: () => Navigator.push(
                    context,
                    CupertinoPageRoute(
                      builder: (_) =>
                          EnvironmentReportForm(store: environment, room: room),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class MyEnvironmentReportsScreen extends StatefulWidget {
  const MyEnvironmentReportsScreen({
    super.key,
    required this.store,
    required this.rooms,
    this.targetId,
  });
  final EnvironmentStore store;
  final RoomStore rooms;
  final String? targetId;
  @override
  State<MyEnvironmentReportsScreen> createState() =>
      _MyEnvironmentReportsScreenState();
}

class _MyEnvironmentReportsScreenState
    extends State<MyEnvironmentReportsScreen> {
  late final session = widget.store.userId;
  @override
  void initState() {
    super.initState();
    widget.store.loadMine();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.store,
    builder: (context, _) {
      final store = widget.store;
      if (session == null || store.userId != session) {
        return const AppPage(
          body: Center(child: Text('Phiên đăng nhập đã thay đổi.')),
        );
      }
      return AppPage(
        appBar: AppHeader(
          title: const Text('Phản ánh của tôi'),
          actions: [
            AppIconButton(
              onPressed: store.loadMine,
              tooltip: 'Tải lại phản ánh',
              icon: const Icon(AppIcons.refresh),
            ),
          ],
        ),
        floatingActionButton: AppFloatingButton.extended(
          onPressed: () => Navigator.push(
            context,
            CupertinoPageRoute(
              builder: (_) => ChooseReportRoomScreen(
                environment: store,
                rooms: widget.rooms,
              ),
            ),
          ),
          icon: const Icon(AppIcons.add),
          label: const Text('Gửi phản ánh mới'),
        ),
        body: AppRefresh(
          onRefresh: store.loadMine,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            children: [
              if (store.loading) const AppLoading(),
              if (store.error != null) ...[
                Text(store.error!),
                AppTextButton(
                  onPressed: store.loadMine,
                  child: const Text('Thử lại'),
                ),
              ],
              if (store.mine.isEmpty && !store.loading)
                const Text('Bạn chưa gửi phản ánh nào.'),
              ...store.mine
                  .where(
                    (report) =>
                        widget.targetId == null || report.id == widget.targetId,
                  )
                  .map(
                    (report) => AppCard(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              report.room.title,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              environmentStatuses[report.status] ??
                                  report.status,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              '${environmentSeverities[report.severity]} • ${report.categories.map((key) => catalogLabel(context, 'environment', key)).join(', ')}',
                            ),
                            Text(report.description),
                            Text(
                              report.anonymous
                                  ? 'Ẩn tên với cộng đồng'
                                  : 'Công khai tên sau khi duyệt',
                            ),
                            if (report.feedback.isNotEmpty)
                              Text(
                                'Phản hồi quản trị: ${report.feedback}',
                                style: TextStyle(
                                  color: AppTheme.of(context).colorScheme.error,
                                ),
                              ),
                            ReportEvidenceTiles(
                              store: store,
                              attachments: report.evidence,
                              reportId: report.id,
                            ),
                            if (report.editable)
                              AppButton(
                                onPressed: () => Navigator.push(
                                  context,
                                  CupertinoPageRoute(
                                    builder: (_) => EnvironmentReportForm(
                                      store: store,
                                      room: report.room,
                                      initial: report,
                                    ),
                                  ),
                                ),
                                child: const Text('Bổ sung và gửi lại'),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      );
    },
  );
}
