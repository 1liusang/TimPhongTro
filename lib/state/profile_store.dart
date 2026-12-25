import 'package:flutter/foundation.dart';

import '../models/room.dart';
import '../models/roommate_request.dart';
import '../services/auth_repository.dart';
import '../services/public_room_repository.dart';

class ProfilePrivacyStore extends ChangeNotifier {
  ProfilePrivacyStore(this.api) : _token = api.token;
  final BackendApi api;
  final String? _token;
  bool _disposed = false;
  bool loading = false, busy = false, dirty = false;
  String? error;
  Map<String, bool>? values;
  int revision = 0;
  bool get active => !_disposed && api.token == _token;
  Future<void> load() async {
    if (!active || loading || busy) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final data = await api.request('GET', '/profile-privacy');
      if (!active) return;
      values = Map<String, bool>.from(data['preferences'] as Map);
      revision = data['revision'] as int;
      dirty = false;
    } catch (e) {
      if (active) {
        error = e is ApiException
            ? e.message
            : 'Không tải được quyền riêng tư. Hãy thử lại.';
      }
    } finally {
      if (!_disposed) {
        loading = false;
        notifyListeners();
      }
    }
  }

  void toggle(String key, bool value) {
    if (!active || busy || loading || values == null) return;
    values![key] = value;
    dirty = true;
    notifyListeners();
  }

  Future<bool> save() async {
    if (!active || busy || loading || values == null) return false;
    busy = true;
    error = null;
    notifyListeners();
    try {
      final data = await api.request('PUT', '/profile-privacy', {
        'preferences': Map.of(values!),
        'revision': revision,
      });
      if (!active) return false;
      revision = data['revision'] as int;
      dirty = false;
      return true;
    } catch (e) {
      if (active) {
        error = e is ApiException
            ? e.message
            : 'Không lưu được quyền riêng tư. Hãy thử lại.';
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
    values = null;
    super.dispose();
  }
}

class PublicProfileStore extends ChangeNotifier {
  PublicProfileStore(this.api, this.ownerId);
  final BackendApi api;
  final String ownerId;
  bool _disposed = false, loading = false;
  String? error;
  PublicProfile? profile;
  List<Room> rooms = [];
  Future<void> load() async {
    if (_disposed || loading) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final data = await api.request(
        'GET',
        '/public-profiles/${Uri.encodeComponent(ownerId)}',
      );
      if (_disposed) return;
      profile = PublicProfile.fromJson(
        Map<String, dynamic>.from(data['profile'] as Map),
      );
      rooms = (data['rooms'] as List)
          .map(
            (e) => PublicRoomRepository.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          )
          .toList();
    } catch (e) {
      if (!_disposed) {
        if (e is ApiException && e.status == 404) {
          profile = null;
          rooms = [];
        }
        error = e is ApiException
            ? e.message
            : 'Không tải được hồ sơ. Hãy thử lại.';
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
