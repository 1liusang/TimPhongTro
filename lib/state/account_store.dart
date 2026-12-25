import 'package:flutter/foundation.dart';

import '../models/account.dart';
import '../services/auth_repository.dart';

/// Only the signed-in member's own account status and notices.
class AccountStore extends ChangeNotifier {
  AccountStore(this.api) : _token = api.token;
  final BackendApi api;
  final String? _token;
  bool _disposed = false;
  bool loading = false;
  bool get active => !_disposed && api.token == _token;
  String? error;
  List<AccountEvent> myEvents = [];
  String myStatus = 'active';

  Future<void> loadMine() async {
    if (!active || loading) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final data = await api.request('GET', '/account-status');
      if (!active) return;
      myStatus = data['status'] as String;
      myEvents = (data['events'] as List)
          .map(
            (e) => AccountEvent.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList();
    } catch (e) {
      if (!active) return;
      myEvents = [];
      error = e is ApiException
          ? e.message
          : 'Không tải được tình trạng tài khoản. Hãy thử lại.';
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
    myEvents = [];
    super.dispose();
  }
}
