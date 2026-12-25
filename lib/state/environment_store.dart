import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/environment_report.dart';
import '../services/auth_repository.dart';

class EnvironmentStore extends ChangeNotifier {
  EnvironmentStore(this.api, {this.onChanged});
  final BackendApi api;
  final Future<void> Function()? onChanged;
  String? userId, error;
  List<EnvironmentReport> mine = [];
  final publicReports = <String, List<PublicEnvironmentReport>>{};
  final _keys = <String, String>{};
  final _publicVersions = <String, int>{};
  int _epoch = 0;
  bool loading = false, _disposed = false;
  bool _loadAgain = false;
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _ensure(int epoch) {
    if (_disposed || _epoch != epoch || userId == null) {
      throw const ApiException('Phiên đăng nhập đã thay đổi.');
    }
  }

  void setSession(String? id) {
    _epoch++;
    userId = id;
    mine = [];
    error = null;
    loading = false;
    _loadAgain = false;
    _keys.clear();
    _notify();
    if (id != null) loadMine();
  }

  Future<void> loadMine() async {
    if (userId == null) return;
    if (loading) {
      _loadAgain = true;
      return;
    }
    final epoch = _epoch;
    loading = true;
    _notify();
    try {
      final data = await api.request('GET', '/environment-reports');
      _ensure(epoch);
      mine = (data['reports'] as List)
          .map(
            (item) => EnvironmentReport.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList();
      error = null;
    } catch (e) {
      if (!_disposed && epoch == _epoch) error = e.toString();
    } finally {
      if (!_disposed && epoch == _epoch) {
        loading = false;
        _notify();
        if (_loadAgain) {
          _loadAgain = false;
          await loadMine();
        }
      }
    }
  }

  Future<void> loadPublic(String roomId) async {
    final version = (_publicVersions[roomId] ?? 0) + 1;
    _publicVersions[roomId] = version;
    final data = await api.request(
      'GET',
      '/environment/public/${Uri.encodeComponent(roomId)}',
    );
    if (_disposed || _publicVersions[roomId] != version) return;
    publicReports[roomId] = (data['reports'] as List)
        .map(
          (item) => PublicEnvironmentReport.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
        )
        .toList();
    _notify();
  }

  Future<void> save(
    String roomId,
    Map<String, dynamic> body, {
    EnvironmentReport? initial,
  }) async {
    final epoch = _epoch;
    final signature = jsonEncode([
      roomId,
      initial?.id,
      initial?.revision,
      body,
    ]);
    final key = _keys.putIfAbsent(
      signature,
      () => 'e${DateTime.now().microsecondsSinceEpoch}',
    );
    await api.request(
      initial == null ? 'POST' : 'PUT',
      initial == null
          ? '/environment-reports'
          : '/environment-reports/${initial.id}',
      {
        ...body,
        'clientId': key,
        if (initial == null) 'roomId': roomId,
        if (initial != null) 'revision': initial.revision,
      },
    );
    _ensure(epoch);
    _keys.remove(signature);
    await loadMine();
  }

  Future<List<EnvironmentReport>> loadAdmin() async {
    final epoch = _epoch;
    final data = await api.request('GET', '/admin/environment-reports');
    _ensure(epoch);
    return (data['reports'] as List)
        .map(
          (item) => EnvironmentReport.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
        )
        .toList();
  }

  Future<void> review(
    EnvironmentReport report,
    String action,
    String feedback,
  ) async {
    final epoch = _epoch;
    await api.request('POST', '/admin/environment-review', {
      'reportId': report.id,
      'revision': report.revision,
      'action': action,
      'feedback': feedback,
    });
    _ensure(epoch);
    publicReports.remove(report.room.id);
    _notify();
    try {
      await loadPublic(report.room.id);
    } catch (_) {
      /* The moderation decision was already acknowledged. */
    }
    await onChanged?.call();
    await loadMine();
  }

  Uri evidenceUrl(String id, int index) =>
      Uri.parse('${api.baseUrl}/environment-reports/$id/evidence/$index');
  Map<String, String> get evidenceHeaders => {
    'Authorization': 'Bearer ${api.token ?? ''}',
  };
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
