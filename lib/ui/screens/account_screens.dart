import '../kit.dart';
import '../design_system.dart';

import '../../models/account.dart';
import '../../models/interactions.dart' show formatMeetingTime;
import '../../services/auth_repository.dart';
import '../../state/account_store.dart';
import '../auth_scope.dart';

Widget _ended() => const AppPage(
  body: Center(child: Text('Phiên đăng nhập đã thay đổi. Hãy quay lại.')),
);
Widget _history(List<AccountEvent> events) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    const Text(
      'Lịch sử xử lý',
      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
    ),
    if (events.isEmpty)
      const Padding(
        padding: EdgeInsets.all(12),
        child: Text('Chưa có cảnh báo hoặc quyết định xử lý.'),
      ),
    for (final e in events)
      AppCard(
        child: AppListRow(
          title: Text(e.label),
          subtitle: Text('${formatMeetingTime(e.created)}\n${e.reason}'),
          isThreeLine: true,
        ),
      ),
  ],
);

class AccountStatusScreen extends StatefulWidget {
  const AccountStatusScreen({super.key, required this.api});
  final BackendApi api;
  @override
  State<AccountStatusScreen> createState() => _AccountStatusScreenState();
}

class _AccountStatusScreenState extends State<AccountStatusScreen> {
  late final AccountStore store;
  @override
  void initState() {
    super.initState();
    store = AccountStore(widget.api);
    store.loadMine();
  }

  @override
  void dispose() {
    store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    AuthScope.of(context);
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        if (!store.active) return _ended();
        return AppPage(
          appBar: AppHeader(title: const Text('Tình trạng tài khoản')),
          body: AppRefresh(
            onRefresh: store.loadMine,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              children: [
                if (store.loading) const AppLoading(),
                if (store.error != null) ...[
                  Text(store.error!),
                  AppTextButton(
                    onPressed: store.loadMine,
                    child: const Text('Thử lại'),
                  ),
                ],
                if (!store.loading && store.error == null)
                  AppPanel(
                    color: store.myStatus == 'active'
                        ? AppColors.successSurface
                        : AppColors.dangerSurface,
                    child: AppListRow(
                      leading: Icon(
                        store.myStatus == 'active'
                            ? CupertinoIcons.check_mark_circled
                            : CupertinoIcons.lock,
                      ),
                      title: Text(
                        store.myStatus == 'active'
                            ? 'Tài khoản đang hoạt động'
                            : 'Tài khoản đang bị khóa',
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                _history(store.myEvents),
              ],
            ),
          ),
        );
      },
    );
  }
}
