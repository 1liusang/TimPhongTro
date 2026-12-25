import '../kit.dart';

import 'package:latlong2/latlong.dart';

import '../../models/catalog.dart';
import '../../services/auth_repository.dart';
import '../../state/catalog_store.dart';
import '../auth_scope.dart';
import '../catalog_scope.dart';
import 'location_picker_screen.dart';

Widget _ended() => const AppPage(
  body: Center(child: Text('Phiên đăng nhập đã thay đổi. Hãy quay lại.')),
);

class AdminCatalogScreen extends StatefulWidget {
  const AdminCatalogScreen({super.key, required this.api});
  final BackendApi api;
  @override
  State<AdminCatalogScreen> createState() => _AdminCatalogScreenState();
}

class _AdminCatalogScreenState extends State<AdminCatalogScreen> {
  late final CatalogStore store;
  String kind = 'roomTypes';
  @override
  void initState() {
    super.initState();
    store = CatalogStore(widget.api, admin: true);
    store.load();
  }

  @override
  void dispose() {
    store.dispose();
    super.dispose();
  }

  void edit([CatalogEntry? initial]) {
    Navigator.push(
      context,
      CupertinoPageRoute(
        builder: (_) =>
            CatalogEntryFormScreen(store: store, kind: kind, initial: initial),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AuthScope.of(context);
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        if (!store.active) return _ended();
        final entries = store.groups[kind] ?? [];
        return AppPage(
          appBar: AppHeader(
            title: const Text('Quản trị • Danh mục'),
            actions: [
              AppIconButton(
                onPressed: store.loading || store.saving ? null : store.load,
                icon: const Icon(AppIcons.refresh),
                tooltip: 'Tải lại danh mục',
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'Đổi tên hoặc ngừng dùng danh mục sẽ giữ nguyên tin và phản ánh đã có. Trường học cần địa chỉ và vị trí trên bản đồ.',
              ),
              AppSelect<String>(
                value: kind,
                isExpanded: true,
                items: catalogKinds.entries
                    .map(
                      (e) => AppSelectItem(value: e.key, child: Text(e.value)),
                    )
                    .toList(),
                onChanged: store.saving
                    ? null
                    : (v) => setState(() => kind = v!),
              ),
              if (store.loading) const AppLoading(),
              if (store.error != null) ...[
                Text(store.error!),
                AppTextButton(
                  onPressed: store.loading ? null : store.load,
                  child: const Text('Thử lại'),
                ),
              ],
              AppButton.icon(
                onPressed: store.loading || store.saving || !store.loaded
                    ? null
                    : () => edit(),
                icon: const Icon(AppIcons.add),
                label: Text('Thêm ${catalogKinds[kind]!.toLowerCase()}'),
              ),
              if (entries.isEmpty && !store.loading)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('Chưa có mục nào trong nhóm này.'),
                ),
              for (final entry in entries)
                AppCard(
                  child: AppListRow(
                    title: Text(entry.label),
                    subtitle: Text(
                      '${entry.active ? 'Đang dùng' : 'Ngừng dùng'} • Thứ tự ${entry.position}${entry.address.isEmpty ? '' : '\n${entry.address}'}',
                    ),
                    trailing: const Icon(AppIcons.editOutlined),
                    onTap: store.saving ? null : () => edit(entry),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class CatalogEntryFormScreen extends StatefulWidget {
  const CatalogEntryFormScreen({
    super.key,
    required this.store,
    required this.kind,
    this.initial,
  });
  final CatalogStore store;
  final String kind;
  final CatalogEntry? initial;
  @override
  State<CatalogEntryFormScreen> createState() => _CatalogEntryFormScreenState();
}

class _CatalogEntryFormScreenState extends State<CatalogEntryFormScreen> {
  final form = GlobalKey<FormState>();
  final label = TextEditingController(),
      description = TextEditingController(),
      address = TextEditingController(),
      latitude = TextEditingController(),
      longitude = TextEditingController(),
      position = TextEditingController();
  bool active = true, dirty = false, allowPop = false;
  CatalogEntry? current;
  @override
  void initState() {
    super.initState();
    final entry = widget.initial;
    current = entry;
    label.text = entry?.label ?? '';
    description.text = entry?.description ?? '';
    address.text = entry?.address ?? '';
    latitude.text = entry?.latitude?.toString() ?? '';
    longitude.text = entry?.longitude?.toString() ?? '';
    position.text =
        '${entry?.position ?? widget.store.groups[widget.kind]?.length ?? 0}';
    active = entry?.active ?? true;
  }

  @override
  void dispose() {
    for (final c in [
      label,
      description,
      address,
      latitude,
      longitude,
      position,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  double? number(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));
  Future<void> reload() async {
    final confirm = await showAppDialog<bool>(
      context: context,
      builder: (c) => AppDialog(
        title: const Text('Tải lại và bỏ thay đổi chưa lưu?'),
        actions: [
          AppTextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Tiếp tục sửa'),
          ),
          AppButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Tải lại'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await widget.store.load();
    if (!mounted || widget.store.error != null) return;
    final latest = widget.store.groups[widget.kind]
        ?.where((e) => e.id == current?.id)
        .firstOrNull;
    if (latest == null) return;
    setState(() {
      current = latest;
      label.text = latest.label;
      description.text = latest.description;
      address.text = latest.address;
      latitude.text = latest.latitude?.toString() ?? '';
      longitude.text = latest.longitude?.toString() ?? '';
      position.text = '${latest.position}';
      active = latest.active;
      dirty = false;
    });
  }

  Future<void> chooseLocation() async {
    final lat = number(latitude.text), lon = number(longitude.text);
    final initial =
        lat != null && lon != null && lat.abs() <= 90 && lon.abs() <= 180
        ? LatLng(lat, lon)
        : null;
    final point = await Navigator.push<LatLng>(
      context,
      CupertinoPageRoute(
        builder: (_) => LocationPickerScreen(
          initialPoint: initial,
          title: 'Vị trí trường học',
          instruction: 'Chạm trên bản đồ để đặt vị trí trường học.',
        ),
      ),
    );
    if (point != null && mounted) {
      setState(() {
        latitude.text = point.latitude.toString();
        longitude.text = point.longitude.toString();
        dirty = true;
      });
    }
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    final publicCatalog = CatalogScope.of(context);
    final confirm = await showAppDialog<bool>(
      context: context,
      builder: (c) => AppDialog(
        title: const Text('Lưu thay đổi danh mục?'),
        content: Text(
          '${catalogKinds[widget.kind]}: ${label.text.trim()}\n${active ? 'Đang dùng' : 'Ngừng dùng'}${widget.kind == 'schools' ? '\n${address.text.trim()}\n${latitude.text}, ${longitude.text}' : ''}\n\nMục ngừng dùng không xuất hiện khi nhập mới; tin và phản ánh đã có vẫn giữ nguyên.',
        ),
        actions: [
          AppTextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Kiểm tra lại'),
          ),
          AppButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Xác nhận lưu'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted || !widget.store.active) return;
    final saved = await widget.store.save({
      'kind': widget.kind,
      'label': label.text.trim(),
      'description': description.text,
      'active': active,
      'position': int.parse(position.text),
      if (widget.kind == 'schools') ...{
        'address': address.text.trim(),
        'latitude': number(latitude.text),
        'longitude': number(longitude.text),
      },
    }, initial: current);
    if (!mounted || !saved) return;
    publicCatalog?.load();
    setState(() {
      dirty = false;
      allowPop = true;
    });
    AppMessenger.of(context)
        .showSnackBar(const AppNotice(content: Text('Đã lưu danh mục.')));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context, true);
    });
  }

  @override
  Widget build(BuildContext context) {
    AuthScope.of(context);
    return AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) {
        final store = widget.store;
        if (!store.active) return _ended();
        return PopScope(
          canPop: allowPop || (!dirty && !store.saving),
          onPopInvokedWithResult: (didPop, result) async {
            if (didPop || store.saving) return;
            final discard = await showAppDialog<bool>(
              context: context,
              builder: (c) => AppDialog(
                title: const Text('Bỏ thay đổi danh mục?'),
                actions: [
                  AppTextButton(
                    onPressed: () => Navigator.pop(c, false),
                    child: const Text('Tiếp tục sửa'),
                  ),
                  AppButton(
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
                '${widget.initial == null ? 'Thêm' : 'Sửa'} ${catalogKinds[widget.kind]!.toLowerCase()}',
              ),
            ),
            body: Form(
              key: form,
              onChanged: () => setState(() => dirty = true),
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  AppFormField(
                    controller: label,
                    enabled: !store.saving,
                    maxLength: 100,
                    decoration: const AppInput(labelText: 'Tên hiển thị'),
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? 'Nhập tên danh mục.' : null,
                  ),
                  AppFormField(
                    controller: description,
                    enabled: !store.saving,
                    maxLength: 500,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const AppInput(labelText: 'Mô tả (tùy chọn)'),
                  ),
                  AppFormField(
                    controller: position,
                    enabled: !store.saving,
                    keyboardType: TextInputType.number,
                    decoration: const AppInput(labelText: 'Thứ tự hiển thị'),
                    validator: (v) {
                      final n = int.tryParse(v ?? '');
                      return n == null || n < 0 || n > 9999
                          ? 'Nhập số từ 0 đến 9999.'
                          : null;
                    },
                  ),
                  AppToggleRow(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Đang dùng'),
                    value: active,
                    onChanged: store.saving
                        ? null
                        : (v) => setState(() {
                            active = v;
                            dirty = true;
                          }),
                  ),
                  if (widget.kind == 'schools') ...[
                    AppFormField(
                      controller: address,
                      enabled: !store.saving,
                      maxLength: 500,
                      decoration: const AppInput(labelText: 'Địa chỉ trường'),
                      validator: (v) => (v ?? '').trim().isEmpty
                          ? 'Nhập địa chỉ trường.'
                          : null,
                    ),
                    for (final field in [
                      (latitude, 'Vĩ độ', 90.0),
                      (longitude, 'Kinh độ', 180.0),
                    ])
                      AppFormField(
                        controller: field.$1,
                        enabled: !store.saving,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: AppInput(labelText: field.$2),
                        validator: (v) {
                          final n = number(v ?? '');
                          return n == null || !n.isFinite || n.abs() > field.$3
                              ? 'Nhập tọa độ hợp lệ.'
                              : null;
                        },
                      ),
                    AppOutlineButton.icon(
                      onPressed: store.saving ? null : chooseLocation,
                      icon: const Icon(AppIcons.placeOutlined),
                      label: const Text('Chọn vị trí trường trên bản đồ'),
                    ),
                  ],
                  if (store.error != null)
                    Text(
                      store.error!,
                      style: TextStyle(
                        color: AppTheme.of(context).colorScheme.error,
                      ),
                    ),
                  AppButton(
                    onPressed: store.saving ? null : save,
                    child: Text(store.saving ? 'Đang lưu…' : 'Lưu danh mục'),
                  ),
                  if (store.error != null && current != null)
                    AppTextButton(
                      onPressed: store.saving || store.loading ? null : reload,
                      child: const Text('Tải lại mục đã lưu'),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
