import 'package:flutter/foundation.dart';

import '../models/viewing_slot.dart';
import '../services/auth_repository.dart';

class ViewingSlotStore extends ChangeNotifier {
  ViewingSlotStore(this.api, this.roomOrListingId, {this.owner = false})
    : _token = api.token;
  final BackendApi api;
  final String roomOrListingId;
  final bool owner;
  final String? _token;
  bool _disposed = false;
  bool loading = false, busy = false;
  String? error;
  List<ViewingSlot> slots = [];
  final Map<String, String> _retryKeys = {};
  bool get active => !_disposed && api.token == _token;
  String get _path =>
      '${owner ? '/listing-slots/' : '/viewing-slots/'}${Uri.encodeComponent(roomOrListingId)}';

  Future<void> load() async {
    if (!active || loading || busy) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final data = await api.request('GET', _path);
      if (!active) return;
      slots = (data['slots'] as List)
          .map((e) => ViewingSlot.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (e) {
      if (active) {
        error = e is ApiException
            ? e.message
            : 'Không tải được khung giờ. Vui lòng thử lại.';
      }
    } finally {
      if (!_disposed) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> add(DateTime start) async {
    final signature = start.toUtc().toIso8601String();
    final client = _retryKeys.putIfAbsent(
      signature,
      () =>
          'slot-${DateTime.now().microsecondsSinceEpoch}-${_retryKeys.length}',
    );
    final saved = await _write(_path, {
      'clientId': client,
      'startsAt': signature,
    });
    if (saved) _retryKeys.remove(signature);
    return saved;
  }

  Future<bool> withdraw(ViewingSlot slot) => _write(
    '$_path/${Uri.encodeComponent(slot.id)}',
    {'action': 'withdraw', 'revision': slot.revision},
  );

  Future<bool> _write(String path, Map<String, dynamic> body) async {
    if (!owner || !active || busy || loading) return false;
    busy = true;
    error = null;
    notifyListeners();
    try {
      final data = await api.request('POST', path, body);
      if (!active) return false;
      final slot = ViewingSlot.fromJson(
        Map<String, dynamic>.from(data['slot'] as Map),
      );
      slots = [slot, ...slots.where((s) => s.id != slot.id)]
        ..sort((a, b) => b.starts.compareTo(a.starts));
      return true;
    } catch (e) {
      if (active) {
        error = e is ApiException
            ? e.message
            : 'Không lưu được khung giờ. Vui lòng thử lại.';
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
    super.dispose();
  }
}
