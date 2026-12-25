import 'package:flutter/foundation.dart';

import '../services/auth_repository.dart';

class NotificationPreferencesStore extends ChangeNotifier {
  NotificationPreferencesStore(this.api) : _token = api.token;
  final BackendApi api;
  final String? _token;
  Map<String, bool>? values;
  int revision = 0;
  bool busy = false, dirty = false, _disposed = false;
  String? error;
  bool get _active => !_disposed && _token == api.token;

  void toggle(String key, bool value) {
    if (busy || !_active || values == null) return;
    values![key] = value;
    dirty = true;
    notifyListeners();
  }

  Future<void> load() async {
    if (busy || !_active) return;
    busy = true;
    error = null;
    notifyListeners();
    try {
      final data = await api.request('GET', '/notification-preferences');
      if (!_active) return;
      values = Map<String, bool>.from(data['preferences'] as Map);
      revision = data['revision'] as int;
      dirty = false;
    } catch (e) {
      if (_active) error = e.toString();
    } finally {
      if (!_disposed) {
        busy = false;
        notifyListeners();
      }
    }
  }

  Future<bool> save() async {
    if (busy || !_active || values == null) return false;
    busy = true;
    error = null;
    notifyListeners();
    try {
      final data = await api.request('PUT', '/notification-preferences', {
        'revision': revision,
        'preferences': Map.of(values!),
      });
      if (!_active) return false;
      revision = data['revision'] as int;
      dirty = false;
      return true;
    } catch (e) {
      if (_active) error = e.toString();
      return false;
    } finally {
      if (!_disposed) {
        busy = false;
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
