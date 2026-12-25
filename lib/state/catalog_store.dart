import 'package:flutter/foundation.dart';

import '../models/catalog.dart';
import '../services/auth_repository.dart';

class CatalogStore extends ChangeNotifier {
  CatalogStore(this.api);
  final BackendApi api;
  bool _disposed = false, loading = false, loaded = false;
  String? error;
  Map<String, List<CatalogEntry>> groups = {};
  bool get active => !_disposed;
  List<CatalogEntry> entries(
    String kind, {
    Iterable<String> include = const [],
  }) {
    final data =
        groups[kind] ??
        [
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
    return data.where((e) => e.active || include.contains(e.value)).toList();
  }

  String label(String kind, String value) {
    final canonical = kind == 'amenities'
        ? const {
                'WC riêng': 'Nhà vệ sinh riêng',
                'Bãi xe': 'Chỗ để xe',
                'Giờ tự do': 'Giờ giấc tự do',
              }[value] ??
              value
        : value;
    return groups[kind]
            ?.where((e) => e.value == canonical)
            .firstOrNull
            ?.label ??
        defaultCatalogLabels[kind]?[canonical] ??
        value;
  }

  Future<void> load() async {
    if (!active || loading) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final data = await api.request('GET', '/catalog');
      if (!active) return;
      final source = Map<String, dynamic>.from(data['groups'] as Map);
      groups = {
        for (final kind in catalogKinds.keys)
          kind: (source[kind] as List)
              .map(
                (e) =>
                    CatalogEntry.fromJson(Map<String, dynamic>.from(e as Map)),
              )
              .toList(),
      };
      loaded = true;
    } catch (e) {
      if (active) {
        error = e is ApiException
            ? e.message
            : 'Không tải được danh mục. Hãy thử lại.';
      }
    } finally {
      if (!_disposed) {
        loading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
