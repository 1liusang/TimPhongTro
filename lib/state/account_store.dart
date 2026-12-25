import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/account.dart';
import '../services/auth_repository.dart';

class AccountStore extends ChangeNotifier {
  AccountStore(this.api) : _token = api.token;
  final BackendApi api;
  final String? _token;
  bool _disposed = false, loading = false, busy = false;
  bool get active => !_disposed && api.token == _token;
  String? error;
  List<ManagedAccount> accounts = [];
  ManagedAccount? detail;
  List<AccountEvent> myEvents = [];
  String myStatus = 'active';
  int total = 0;
  int? nextOffset;
  String _query = '', _status = 'all';
  final Map<String, String> _retryKeys = {};

  Future<void> list({
    String query = '',
    String status = 'all',
    bool more = false,
  }) async {
    if (!active || loading || busy) return;
    if (more && nextOffset == null) return;
    if (!more) {
      if (query != _query || status != _status) {
        accounts = [];
        total = 0;
        nextOffset = null;
      }
      _query = query;
      _status = status;
    }
    final uri = Uri(
      path: '/admin/accounts',
      queryParameters: {
        'q': _query,
        'status': _status,
        'offset': '${more ? nextOffset : 0}',
      },
    );
    await _load(uri.toString(), (data) {
      final loaded = (data['accounts'] as List)
          .map(
            (e) => ManagedAccount.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList();
      accounts = more
          ? {
              for (final a in [...accounts, ...loaded]) a.id: a,
            }.values.toList()
          : loaded;
      total = data['total'] as int;
      nextOffset = data['nextOffset'] as int?;
    });
  }

  Future<void> loadDetail(String id) =>
      _load('/admin/accounts/${Uri.encodeComponent(id)}', (data) {
        detail = ManagedAccount.fromJson(
          Map<String, dynamic>.from(data['account'] as Map),
        );
      });

  Future<void> loadMine() => _load('/account-status', (data) {
    myStatus = data['status'] as String;
    myEvents = (data['events'] as List)
        .map((e) => AccountEvent.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  });

  Future<void> _load(
    String path,
    void Function(Map<String, dynamic>) accept,
  ) async {
    if (!active || loading || busy) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final data = await api.request('GET', path);
      if (active) accept(data);
    } catch (e) {
      if (active) {
        if (e is ApiException &&
            (e.status == 401 || e.status == 403 || e.status == 404)) {
          accounts = [];
          detail = null;
          myEvents = [];
          total = 0;
          nextOffset = null;
        }
        error = e is ApiException
            ? e.message
            : 'Không tải được thông tin tài khoản. Hãy thử lại.';
      }
    } finally {
      if (!_disposed) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> act(ManagedAccount account, String action, String reason) async {
    if (!active || loading || busy) return false;
    final signature = jsonEncode([
      account.id,
      action,
      reason.trim(),
      account.revision,
    ]);
    final client = _retryKeys.putIfAbsent(
      signature,
      () =>
          'account-${DateTime.now().microsecondsSinceEpoch}-${_retryKeys.length}',
    );
    busy = true;
    error = null;
    notifyListeners();
    try {
      final data = await api.request(
        'POST',
        '/admin/accounts/${Uri.encodeComponent(account.id)}',
        {
          'clientId': client,
          'action': action,
          'reason': reason.trim(),
          'revision': account.revision,
        },
      );
      if (!active) return false;
      detail = ManagedAccount.fromJson(
        Map<String, dynamic>.from(data['account'] as Map),
      );
      _retryKeys.remove(signature);
      return true;
    } catch (e) {
      if (active) {
        if (e is ApiException && (e.status == 401 || e.status == 403)) {
          accounts = [];
          detail = null;
          myEvents = [];
        }
        error = e is ApiException
            ? e.message
            : 'Không lưu được quyết định. Hãy thử lại.';
      }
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
    accounts = [];
    detail = null;
    myEvents = [];
    super.dispose();
  }
}
