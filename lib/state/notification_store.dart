import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/auth_repository.dart';

class AppNotification {
  AppNotification.fromJson(Map<String, dynamic> data)
    : id = data['id'] as int,
      kind = data['kind'] as String,
      targetId = data['targetId'] as String,
      title = data['title'] as String,
      body = data['body'] as String,
      read = data['read'] as bool,
      created = DateTime.fromMillisecondsSinceEpoch(
        ((data['created'] as num) * 1000).round(),
      ).toLocal();
  final int id;
  final String kind, targetId, title, body;
  final DateTime created;
  bool read;
}

class NotificationStore extends ChangeNotifier {
  NotificationStore(this.api);
  final BackendApi api;
  List<AppNotification> items = [];
  String? userId, error;
  bool loading = false;
  int _readRevision = 0;
  bool _refreshAgain = false;
  int _epoch = 0;
  bool _disposed = false;
  Timer? _timer;
  int get unread => items.where((item) => !item.read).length;

  void setSession(String? id) {
    _epoch++;
    _timer?.cancel();
    userId = id;
    items = [];
    error = null;
    loading = false;
    _refreshAgain = false;
    notifyListeners();
    if (id != null) {
      refresh();
      pause(false);
    }
  }

  void pause(bool paused) {
    _timer?.cancel();
    if (!paused && userId != null) {
      _timer = Timer.periodic(const Duration(seconds: 10), (_) => refresh());
    }
  }

  Future<void> refresh() async {
    if (userId == null) return;
    if (loading) {
      _refreshAgain = true;
      return;
    }
    final epoch = _epoch;
    final readRevision = _readRevision;
    loading = true;
    notifyListeners();
    try {
      final data = await api.request('GET', '/notifications');
      if (_disposed || epoch != _epoch) return;
      if (readRevision != _readRevision) {
        _refreshAgain = true;
        return;
      }
      items = (data['notifications'] as List)
          .map(
            (item) => AppNotification.fromJson(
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
        notifyListeners();
        if (_refreshAgain) {
          _refreshAgain = false;
          await refresh();
        }
      }
    }
  }

  Future<void> markRead({AppNotification? item}) async {
    final epoch = _epoch;
    final through = items.isEmpty ? 0 : items.first.id;
    await api.request(
      'POST',
      '/notifications',
      item == null ? {'all': true, 'throughId': through} : {'id': item.id},
    );
    if (_disposed || epoch != _epoch) return;
    _readRevision++;
    for (final entry in items) {
      if (item == null ? entry.id <= through : entry.id == item.id) {
        entry.read = true;
      }
    }
    notifyListeners();
    await refresh();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
