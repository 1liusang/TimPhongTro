import '../kit.dart';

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
                    Text(
                      '⚠ ${environmentSeverities[report.severity]} • Phản ánh đã duyệt',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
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

class AdminEnvironmentReportsScreen extends StatefulWidget {
  const AdminEnvironmentReportsScreen({super.key, required this.store});
  final EnvironmentStore store;
  @override
  State<AdminEnvironmentReportsScreen> createState() =>
      _AdminEnvironmentReportsScreenState();
}

class _AdminEnvironmentReportsScreenState
    extends State<AdminEnvironmentReportsScreen> {
  late final session = widget.store.userId;
  List<EnvironmentReport> reports = [];
  String filter = 'pending';
  String? error;
  bool loading = true, busy = false, deciding = false;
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
      final result = await widget.store.loadAdmin();
      if (mounted) setState(() => reports = result);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> review(EnvironmentReport report, String action) async {
    if (busy || deciding) return;
    setState(() => deciding = true);
    var feedback = '';
    final form = GlobalKey<FormState>();
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (context) => AppDialog(
        title: Text(
          action == 'approve'
              ? 'Duyệt phản ánh và gắn cảnh báo?'
              : action == 'needsEvidence'
              ? 'Yêu cầu bổ sung minh chứng'
              : 'Từ chối / Gỡ phản ánh công khai',
        ),
        content: action == 'approve'
            ? SingleChildScrollView(
                child: Text(
                  '${report.room.title}\n${report.description}\n${report.anonymous ? 'Ẩn tên với cộng đồng' : 'Công khai tên người gửi'}',
                ),
              )
            : Form(
                key: form,
                child: AppFormField(
                  maxLength: 500,
                  maxLines: 4,
                  decoration: const AppInput(
                    labelText: 'Lý do / Nội dung cần bổ sung',
                  ),
                  onChanged: (value) => feedback = value.trim(),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Vui lòng ghi rõ lý do.'
                      : null,
                ),
              ),
        actions: [
          AppTextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Quay lại'),
          ),
          AppButton(
            onPressed: () {
              if (action == 'approve' || form.currentState!.validate()) {
                Navigator.pop(context, true);
              }
            },
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (confirmed != true) {
      setState(() => deciding = false);
      return;
    }
    setState(() {
      deciding = false;
      busy = true;
      error = null;
    });
    try {
      await widget.store.review(report, action, feedback);
      if (!mounted || widget.store.userId != session) return;
      AppMessenger.of(context).showSnackBar(
        const AppNotice(content: Text('Đã cập nhật kết quả kiểm duyệt.')),
      );
      await load();
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.store,
    builder: (context, _) {
      if (session == null ||
          widget.store.userId != session ||
          AuthScope.of(context)?.user?.isAdmin != true) {
        return const AppPage(
          body: Center(child: Text('Cần đăng nhập bằng tài khoản quản trị.')),
        );
      }
      final filtered = reports
          .where((report) => report.status == filter)
          .toList();
      return AppPage(
        appBar: AppHeader(
          title: const Text('Kiểm duyệt môi trường sống'),
          actions: [
            AppIconButton(
              onPressed: busy || deciding ? null : load,
              tooltip: 'Tải lại danh sách',
              icon: const Icon(AppIcons.refresh),
            ),
          ],
        ),
        body: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: environmentStatuses.entries
                    .map(
                      (item) => Padding(
                        padding: const EdgeInsets.all(6),
                        child: AppChip(
                          label: Text(item.value),
                          selected: filter == item.key,
                          onSelected: (_) => setState(() => filter = item.key),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
            if (loading || busy) const AppLoading(),
            if (error != null)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  error!,
                  style: TextStyle(
                    color: AppTheme.of(context).colorScheme.error,
                  ),
                ),
              ),
            Expanded(
              child: AppRefresh(
                onRefresh: load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (filtered.isEmpty && !loading)
                      const Text('Không có phản ánh trong nhóm này.'),
                    ...filtered.map(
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
                              Text(report.room.address),
                              Text(
                                'Người gửi (chỉ quản trị xem): ${report.reporterName}',
                              ),
                              Text(
                                'Công khai: ${report.anonymous ? 'Người gửi ẩn danh' : report.reporterName}',
                              ),
                              Text(
                                '${environmentSeverities[report.severity]} • ${report.categories.map((key) => catalogLabel(context, 'environment', key)).join(', ')}',
                              ),
                              Text(report.description),
                              if (report.observedAt.isNotEmpty)
                                Text('Ghi nhận: ${report.observedAt}'),
                              if (report.feedback.isNotEmpty)
                                Text('Phản hồi: ${report.feedback}'),
                              ReportEvidenceTiles(
                                store: widget.store,
                                attachments: report.evidence,
                                reportId: report.id,
                              ),
                              Wrap(
                                spacing: 8,
                                children: [
                                  if (report.status == 'pending')
                                    AppButton(
                                      onPressed: busy || deciding
                                          ? null
                                          : () => review(report, 'approve'),
                                      child: const Text('Duyệt phản ánh'),
                                    ),
                                  if ([
                                    'pending',
                                    'approved',
                                  ].contains(report.status))
                                    AppOutlineButton(
                                      onPressed: busy || deciding
                                          ? null
                                          : () =>
                                                review(report, 'needsEvidence'),
                                      child: const Text('Yêu cầu bổ sung'),
                                    ),
                                  if ([
                                    'pending',
                                    'approved',
                                    'needsEvidence',
                                  ].contains(report.status))
                                    AppTextButton(
                                      onPressed: busy || deciding
                                          ? null
                                          : () => review(report, 'reject'),
                                      child: Text(
                                        report.status == 'approved'
                                            ? 'Gỡ công khai'
                                            : 'Từ chối',
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}
