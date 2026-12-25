import '../kit.dart';

import '../../models/listing.dart';
import '../../services/auth_repository.dart';
import '../auth_scope.dart';
import 'post_listing_screen.dart';

class AdminReviewScreen extends StatefulWidget {
  const AdminReviewScreen({
    super.key,
    required this.api,
    required this.onChanged,
  });
  final BackendApi api;
  final Future<void> Function() onChanged;
  @override
  State<AdminReviewScreen> createState() => _AdminReviewScreenState();
}

class _AdminReviewScreenState extends State<AdminReviewScreen> {
  List<Map<String, dynamic>> items = [];
  bool loading = true, busy = false;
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
      final data = await widget.api.request('GET', '/admin/listings');
      if (mounted) {
        setState(
          () =>
              items = List<Map<String, dynamic>>.from(data['listings'] as List),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          items = [];
          error = e.toString();
        });
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> review(Map<String, dynamic> item, String action) async {
    if (busy) return;
    String? reason;
    if (action == 'requestChanges') {
      var input = '';
      final form = GlobalKey<FormState>();
      reason = await showAppDialog<String>(
        context: context,
        builder: (context) => AppDialog(
          title: const Text('Yêu cầu chỉnh sửa'),
          content: Form(
            key: form,
            child: AppFormField(
              onChanged: (value) => input = value,
              maxLength: 500,
              maxLines: 4,
              decoration: const AppInput(labelText: 'Lý do cần sửa'),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Vui lòng ghi rõ lý do.'
                  : null,
            ),
          ),
          actions: [
            AppTextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Hủy'),
            ),
            AppButton(
              onPressed: () {
                if (form.currentState!.validate()) {
                  Navigator.pop(context, input.trim());
                }
              },
              child: const Text('Gửi yêu cầu sửa'),
            ),
          ],
        ),
      );
      if (reason == null || !mounted) return;
    } else {
      final confirmed = await showAppDialog<bool>(
        context: context,
        builder: (context) => AppDialog(
          title: const Text('Duyệt và công khai tin?'),
          content: Text((item['listing'] as Map)['fields']['title'] as String),
          actions: [
            AppTextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Hủy'),
            ),
            AppButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Duyệt tin'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final listing = Listing.fromJson(
      Map<String, dynamic>.from(item['listing'] as Map),
    );
    try {
      await widget.api.request('POST', '/admin/review', {
        'ownerId': item['ownerId'],
        'listingId': listing.id,
        'revision': listing.revision,
        'action': action,
        'reason': reason,
      });
      await widget.onChanged();
      if (mounted) {
        AppMessenger.of(context).showSnackBar(
          AppNotice(
            content: Text(
              action == 'approve'
                  ? 'Tin đã được duyệt và công khai.'
                  : 'Đã gửi lý do cần chỉnh sửa.',
            ),
          ),
        );
        await load();
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (AuthScope.of(context)?.user?.isAdmin != true) {
      return AppPage(
        appBar: AppHeader(title: const Text('Duyệt tin')),
        body: const Center(
          child: Text('Cần đăng nhập bằng tài khoản quản trị.'),
        ),
      );
    }
    return AppPage(
      appBar: AppHeader(
        title: const Text('Duyệt tin đăng'),
        actions: [
          AppIconButton(
            onPressed: loading || busy ? null : load,
            tooltip: 'Tải lại',
            icon: const Icon(AppIcons.refresh),
          ),
        ],
      ),
      body: loading
          ? const Center(child: AppSpinner())
          : AppRefresh(
              onRefresh: busy ? () async {} : load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  if (error != null) ...[
                    Text(
                      error!,
                      style: TextStyle(
                        color: AppTheme.of(context).colorScheme.error,
                      ),
                    ),
                    AppTextButton(
                      onPressed: busy ? null : load,
                      child: const Text('Tải lại danh sách'),
                    ),
                  ],
                  if (items.isEmpty && error == null)
                    const Padding(
                      padding: EdgeInsets.all(40),
                      child: Text(
                        'Không có tin chờ duyệt.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ...items.map((item) {
                    final listing = Listing.fromJson(
                      Map<String, dynamic>.from(item['listing'] as Map),
                    );
                    return AppCard(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              listing.title,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              listing.fromNhaTot
                                  ? 'Nguồn Nhà Tốt, mã ${listing.id}'
                                  : 'Người đăng: ${item['ownerName']}',
                            ),
                            Text(listing.value('address')),
                            Text(
                              '${listing.value('price')} đồng/${listing.priceUnit}',
                            ),
                            AppTextButton.icon(
                              onPressed: busy
                                  ? null
                                  : () => Navigator.push(
                                      context,
                                      CupertinoPageRoute(
                                        builder: (_) => ListingPreviewScreen(
                                          listing: listing,
                                        ),
                                      ),
                                    ),
                              icon: const Icon(AppIcons.visibilityOutlined),
                              label: const Text('Xem ảnh, chi phí và vị trí'),
                            ),
                            Wrap(
                              spacing: 12,
                              runSpacing: 8,
                              children: [
                                AppOutlineButton(
                                  onPressed: busy
                                      ? null
                                      : () => review(item, 'requestChanges'),
                                  child: const Text('Yêu cầu sửa'),
                                ),
                                AppButton(
                                  onPressed: busy
                                      ? null
                                      : () => review(item, 'approve'),
                                  child: const Text('Duyệt tin'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
    );
  }
}
