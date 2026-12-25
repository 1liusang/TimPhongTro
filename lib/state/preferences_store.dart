import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../models/search_place.dart';
import '../services/auth_repository.dart';
import 'room_store.dart';

class PreferencesStore extends ChangeNotifier {
  PreferencesStore(this.api, this.rooms);
  final BackendApi api;
  final RoomStore rooms;
  Map<String, dynamic>? search;
  bool loaded = false, loading = false, busy = false;
  String? error;
  int revision = 0, _epoch = 0;
  bool _disposed = false;
  bool get needsSetup => loaded && search == null;
  int get sessionVersion => _epoch;

  void setSession(String? id) {
    _epoch++;
    search = null;
    loaded = false;
    loading = false;
    busy = false;
    error = null;
    revision = 0;
    notifyListeners();
    if (id != null) load();
  }

  Future<void> load() async {
    if (loading || busy) return;
    final epoch = _epoch;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final data = await api.request('GET', '/search-preferences');
      if (_disposed || epoch != _epoch) return;
      _accept(data);
      _apply();
    } catch (e) {
      if (!_disposed && epoch == _epoch) error = e.toString();
    } finally {
      if (!_disposed && epoch == _epoch) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> save(Map<String, dynamic> value) async {
    if (busy || !loaded) return false;
    final epoch = _epoch;
    busy = true;
    error = null;
    notifyListeners();
    try {
      final data = await api.request('PUT', '/search-preferences', {
        'revision': revision,
        'preferences': value,
      });
      if (_disposed || epoch != _epoch) return false;
      _accept(data);
      _apply();
      return true;
    } catch (e) {
      if (!_disposed && epoch == _epoch) error = e.toString();
      return false;
    } finally {
      if (!_disposed && epoch == _epoch) {
        busy = false;
        notifyListeners();
      }
    }
  }

  void _accept(Map<String, dynamic> data) {
    search = data['preferences'] == null
        ? null
        : Map<String, dynamic>.from(data['preferences'] as Map);
    revision = data['revision'] as int;
    loaded = true;
  }

  void _apply() {
    final value = search;
    if (value == null) return;
    if (value['skipped'] == true) {
      rooms.resetSearchSession();
      return;
    }
    rooms.clearFilters();
    rooms.setQuery('');
    rooms.maxPriceMillions = (value['maxPriceMillions'] as num).toDouble();
    final move = DateTime.parse(value['moveDate'] as String);
    final today = DateTime.now();
    rooms.moveInBy = move.isBefore(DateTime(today.year, today.month, today.day))
        ? null
        : move;
    rooms.selectedFilter = value['need'] == 'shared' ? 'Ở ghép' : 'Cho thuê';
    rooms.setSearchPlace(
      SearchPlace(
        value['name'] as String,
        value['address'] as String,
        LatLng(
          (value['latitude'] as num).toDouble(),
          (value['longitude'] as num).toDouble(),
        ),
      ),
      (value['radiusKm'] as num).toDouble(),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _epoch++;
    super.dispose();
  }
}
