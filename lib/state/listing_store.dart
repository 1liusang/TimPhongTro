import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/listing.dart';

abstract class ListingRepository {
  Future<List<Listing>> load();
  Future<void> save(List<Listing> listings);
}

abstract class SingleListingRepository {
  Future<void> saveOne(Listing listing);
}

class LocalListingRepository implements ListingRepository {
  static const key = 'trotot.private_listings.v1';

  @override
  Future<List<Listing>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null) return [];
    return (jsonDecode(raw) as List)
        .map((item) => Listing.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  @override
  Future<void> save(List<Listing> listings) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(
      key,
      jsonEncode(listings.map((e) => e.toJson()).toList()),
    );
    if (!saved) throw StateError('Không thể lưu tin trên thiết bị.');
  }
}

class ListingStore extends ChangeNotifier {
  ListingStore({ListingRepository? repository})
    : _repository = repository ?? LocalListingRepository();
  final ListingRepository _repository;
  List<Listing> _listings = [];
  bool loading = true, saving = false;
  String? error;
  bool _disposed = false;
  int _generation = 0;

  void clearSession() {
    _generation++;
    _listings = [];
    loading = false;
    saving = false;
    error = null;
    _notify();
  }

  List<Listing> get listings => _listings.map((e) => e.copy()).toList();
  Future<void> Function(Listing listing, String action)? changeState;
  Future<void> Function()? onChanged;

  Future<void> updateState(Listing listing, String action) async {
    if (saving || loading || changeState == null) return;
    final generation = _generation;
    saving = true;
    _notify();
    try {
      await changeState!(listing, action);
    } finally {
      if (generation == _generation) {
        saving = false;
        _notify();
      }
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    final generation = _generation;
    loading = true;
    error = null;
    _notify();
    try {
      final loaded = await _repository.load();
      if (generation == _generation) _listings = loaded;
    } catch (_) {
      if (generation == _generation) {
        error = 'Không đọc được tin đã lưu. Vui lòng thử lại.';
      }
    } finally {
      if (generation == _generation) {
        loading = false;
        _notify();
      }
    }
  }

  Future<void> save(Listing listing, {bool submit = false}) async {
    final generation = _generation;
    if (saving || loading || error != null) {
      throw StateError('Chưa thể lưu tin. Vui lòng thử lại.');
    }
    if (submit && listing.validate() != null) {
      throw StateError(listing.validate()!);
    }
    saving = true;
    _notify();
    try {
      final next = listing.copy()
        ..status = submit ? ListingStatus.pending : ListingStatus.draft;
      final updated = [next, ..._listings.where((e) => e.id != next.id)];
      final repository = _repository;
      if (repository is SingleListingRepository) {
        await (repository as SingleListingRepository).saveOne(next);
      } else {
        await repository.save(updated);
      }
      if (generation != _generation) {
        throw StateError('Phiên đăng nhập đã thay đổi.');
      }
      _listings = updated;
      await onChanged?.call();
    } finally {
      if (generation == _generation) {
        saving = false;
        _notify();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
