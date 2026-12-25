import 'kit.dart';

import '../state/catalog_store.dart';
import '../models/catalog.dart';

class CatalogScope extends InheritedNotifier<CatalogStore> {
  const CatalogScope({
    super.key,
    required CatalogStore store,
    required super.child,
  }) : super(notifier: store);
  static CatalogStore? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CatalogScope>()?.notifier;
}

class CatalogRefreshAction extends StatelessWidget {
  const CatalogRefreshAction({super.key});
  @override
  Widget build(BuildContext context) {
    final store = CatalogScope.of(context);
    if (store == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (store.error != null)
          const Text(
            'Chưa cập nhật được danh mục. Hãy thử tải lại để có các lựa chọn mới nhất.',
          ),
        AppTextButton.icon(
          onPressed: store.loading ? null : store.load,
          icon: const Icon(AppIcons.refresh, size: 18),
          label: Text(
            store.loading ? 'Đang tải danh mục…' : 'Tải lại danh mục',
          ),
        ),
      ],
    );
  }
}

List<CatalogEntry> catalogEntries(
  BuildContext context,
  String kind, {
  Iterable<String> include = const [],
}) {
  final store = CatalogScope.of(context);
  if (store != null) return store.entries(kind, include: include);
  return [
    for (final e in (defaultCatalogLabels[kind] ?? {}).entries)
      CatalogEntry.fromJson({
        'id': 'default-${e.key}',
        'kind': kind,
        'value': e.key,
        'label': e.value,
        'active': true,
        'position': 0,
        'revision': 0,
      }),
  ];
}

String catalogLabel(BuildContext context, String kind, String value) =>
    CatalogScope.of(context)?.label(kind, value) ??
    defaultCatalogLabels[kind]?[value] ??
    value;
List<String> catalogSearchTypes(BuildContext context, {String? selected}) => {
  'Tất cả',
  'Cho thuê',
  ...catalogEntries(
    context,
    'roomTypes',
    include: [?selected],
  ).map((e) => e.value),
  'Ở ghép',
  ?selected,
}.toList();
Map<String, String> catalogEnvironment(
  BuildContext context, {
  Iterable<String> include = const [],
}) => {
  for (final e in catalogEntries(context, 'environment', include: include))
    e.value: e.label,
};
