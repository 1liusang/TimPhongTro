import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/chat_report.dart';
import '../services/auth_repository.dart';

class ChatSafetyStore extends ChangeNotifier {
  ChatSafetyStore(this.api, {this.admin = false}) : _token = api.token;
  final BackendApi api;
  final bool admin;
  final String? _token;
  bool _disposed = false;
  bool loading = false, busy = false;
  String? error;
  List<ChatReport> reports = [];
  ChatReport? detail;
  final Map<String, String> _retryKeys = {};
  bool get active => !_disposed && _token == api.token;
  String get _path => admin ? '/admin/chat-reports' : '/chat-reports';

  Future<void> load({String? id}) async {
    if (!active || loading || busy) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final data = await api.request(
        'GET',
        id == null ? _path : '$_path/${Uri.encodeComponent(id)}',
      );
      if (!active) return;
      if (id == null) {
        reports = (data['reports'] as List)
            .map(
              (e) => ChatReport.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .toList();
      } else {
        detail = ChatReport.fromJson(
          Map<String, dynamic>.from(data['report'] as Map),
        );
      }
    } catch (e) {
      if (active) error = e.toString();
    } finally {
      if (!_disposed) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> submit(
    String conversationId,
    String category,
    String description,
    List<int> ids,
  ) async {
    if (!active || busy) return false;
    final sorted = ids.toList()..sort();
    final signature = jsonEncode([
      conversationId,
      category,
      description.trim(),
      sorted,
    ]);
    final clientId = _retryKeys.putIfAbsent(
      signature,
      () => '${DateTime.now().microsecondsSinceEpoch}-${_retryKeys.length}',
    );
    return _write('/chat-reports', {
      'conversationId': conversationId,
      'clientId': clientId,
      'category': category,
      'description': description.trim(),
      'messageIds': sorted,
    }, onSuccess: () => _retryKeys.remove(signature));
  }

  Future<bool> review(ChatReport report, String action, String feedback) =>
      _write('$_path/${Uri.encodeComponent(report.id)}', {
        'revision': report.revision,
        'action': action,
        'feedback': feedback.trim(),
      });

  Future<bool> _write(
    String path,
    Map<String, dynamic> body, {
    VoidCallback? onSuccess,
  }) async {
    if (!active || busy || loading) return false;
    busy = true;
    error = null;
    notifyListeners();
    try {
      final data = await api.request('POST', path, body);
      if (!active) return false;
      detail = ChatReport.fromJson(
        Map<String, dynamic>.from(data['report'] as Map),
      );
      onSuccess?.call();
      return true;
    } catch (e) {
      if (active) error = e.toString();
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
    _retryKeys.clear();
    super.dispose();
  }
}
