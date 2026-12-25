import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/catalog.dart';
import '../services/auth_repository.dart';

class CatalogStore extends ChangeNotifier {
  CatalogStore(this.api, {this.admin = false}) : _token = api.token;
  final BackendApi api;
  final bool admin;
  final String? _token;
  bool _disposed = false, loading = false, saving = false, loaded = false;
  String? error;
  Map<String, List<CatalogEntry>> groups = {};
  final Map<String, String> _keys = {};
  bool get active => !_disposed && (!admin || api.token == _token);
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
    if (!active || loading || saving) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final data = await api.request(
        'GET',
        admin ? '/admin/catalog' : '/catalog',
      );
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

  Future<bool> save(
    Map<String, dynamic> fields, {
    CatalogEntry? initial,
  }) async {
    if (!admin || !active || saving || loading) return false;
    final body = {...fields, 'revision': initial?.revision ?? 0};
    final signature = jsonEncode([initial?.id, body]);
    final client = _keys.putIfAbsent(
      signature,
      () => 'catalog-${DateTime.now().microsecondsSinceEpoch}-${_keys.length}',
    );
    saving = true;
    error = null;
    notifyListeners();
    try {
      final data = await api.request(
        initial == null ? 'POST' : 'PUT',
        initial == null
            ? '/admin/catalog'
            : '/admin/catalog/${Uri.encodeComponent(initial.id)}',
        {...body, 'clientId': client},
      );
      if (!active) return false;
      final entry = CatalogEntry.fromJson(
        Map<String, dynamic>.from(data['entry'] as Map),
      );
      groups[entry.kind] =
          [entry, ...?groups[entry.kind]?.where((e) => e.id != entry.id)]
            ..sort((a, b) {
              final order = a.position.compareTo(b.position);
              return order == 0 ? a.label.compareTo(b.label) : order;
            });
      _keys.remove(signature);
      return true;
    } catch (e) {
      if (active) {
        error = e is ApiException
            ? e.message
            : 'Không lưu được danh mục. Hãy thử lại.';
      }
      return false;
    } finally {
      if (!_disposed) {
        saving = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _keys.clear();
    super.dispose();
  }
}
