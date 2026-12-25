import 'package:flutter/foundation.dart';

import '../models/admin_statistics.dart';
import '../services/auth_repository.dart';

class StatisticsStore extends ChangeNotifier {
  StatisticsStore(this.api) : _token = api.token;
  final BackendApi api;
  final String? _token;
  bool _disposed = false, loading = false;
  bool get active => !_disposed && api.token == _token;
  String? error;
  AdminStatistics? statistics;
  int days = 30;
  Future<void> load({int? period}) async {
    if (!active || loading) return;
    days = period ?? days;
    if (statistics?.days != days) statistics = null;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final data = await api.request('GET', '/admin/statistics?days=$days');
      if (active) statistics = AdminStatistics.fromJson(data);
    } catch (e) {
      if (active) {
        if (e is ApiException && (e.status == 401 || e.status == 403)) {
          statistics = null;
        }
        error = e is ApiException
            ? e.message
            : 'Không tải được thống kê. Hãy thử lại.';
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
    statistics = null;
    super.dispose();
  }
}
