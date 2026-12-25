import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/interactions.dart';
import '../models/roommate_request.dart';
import '../services/auth_repository.dart';

class InteractionStore extends ChangeNotifier {
  InteractionStore(this.api, {this.pollInterval = const Duration(seconds: 5)});
  final BackendApi api;
  final Duration pollInterval;
  String? userId;
  List<Conversation> conversations = [];
  List<ViewingAppointment> appointments = [];
  List<RoommateRequest> roommateRequests = [];
  int get pendingRoommates => roommateRequests
      .where((item) => item.isOwner && item.status == 'pending')
      .length;
  final Map<String, List<DirectMessage>> messages = {};
  final Map<String, String> _retryKeys = {};
  final Set<String> _sending = {};
  String? error;
  bool loading = false;
  bool _disposed = false, _paused = false;
  bool _polling = false, _refreshAgain = false;
  int _epoch = 0;
  int _contactRevision = 0;
  Timer? _timer;
  String? activeConversation;

  int get unreadCount =>
      conversations.fold(0, (total, item) => total + item.unread);
  int get pendingReceived => appointments
      .where((item) => item.isOwner && item.status == 'pending')
      .length;
  bool get signedIn => userId != null;
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  bool _current(int epoch) => !_disposed && _epoch == epoch && signedIn;

  void setSession(String? id) {
    _epoch++;
    _timer?.cancel();
    userId = id;
    conversations = [];
    appointments = [];
    roommateRequests = [];
    messages.clear();
    _retryKeys.clear();
    _sending.clear();
    activeConversation = null;
    loading = false;
    _polling = false;
    _refreshAgain = false;
    error = null;
    _notify();
    if (id != null) {
      refresh();
      _startPolling();
    }
  }

  void _startPolling() {
    _timer?.cancel();
    if (!signedIn || _paused || pollInterval == Duration.zero) return;
    _timer = Timer.periodic(pollInterval, (_) async {
      if (_polling || _disposed) return;
      final epoch = _epoch;
      _polling = true;
      try {
        await refresh(silent: true);
        final active = activeConversation;
        if (active != null && _current(epoch)) {
          try {
            await loadMessages(active, markRead: true);
          } catch (_) {
            /* A manual refresh is also available. */
          }
        }
      } finally {
        if (_current(epoch)) _polling = false;
      }
    });
  }

  void pause(bool value) {
    _paused = value;
    _startPolling();
    if (!value && signedIn) refresh(silent: true);
  }

  Future<void> refresh({bool silent = false}) async {
    if (!signedIn) return;
    if (loading) {
      _refreshAgain = true;
      return;
    }
    final epoch = _epoch;
    final contactRevision = _contactRevision;
    loading = true;
    if (!silent) _notify();
    try {
      final result = await Future.wait([
        api.request('GET', '/conversations'),
        api.request('GET', '/appointments'),
        api.request('GET', '/roommate-requests'),
      ]);
      if (!_current(epoch)) return;
      if (contactRevision != _contactRevision) {
        _refreshAgain = true;
        return;
      }
      conversations = (result[0]['conversations'] as List)
          .map(
            (item) =>
                Conversation.fromJson(Map<String, dynamic>.from(item as Map)),
          )
          .toList();
      appointments = (result[1]['appointments'] as List)
          .map(
            (item) => ViewingAppointment.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList();
      roommateRequests = (result[2]['requests'] as List? ?? const [])
          .map(
            (item) => RoommateRequest.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList();
      error = null;
    } catch (e) {
      if (_current(epoch)) error = e.toString();
    } finally {
      if (_current(epoch)) {
        loading = false;
        _notify();
        if (_refreshAgain) {
          _refreshAgain = false;
          await refresh(silent: true);
        }
      }
    }
  }

  Future<Conversation> openConversation(String roomId) async {
    final epoch = _epoch;
    final data = await api.request('POST', '/conversations', {
      'roomId': roomId,
    });
    if (!_current(epoch)) {
      throw const ApiException('Phiên đăng nhập đã thay đổi.');
    }
    final conversation = Conversation.fromJson(
      Map<String, dynamic>.from(data['conversation'] as Map),
    );
    conversations = [
      conversation,
      ...conversations.where((item) => item.id != conversation.id),
    ];
    _notify();
    return conversation;
  }

  Future<Conversation> appointmentConversation(
    ViewingAppointment appointment,
  ) async {
    final epoch = _epoch;
    final data = await api.request(
      'POST',
      '/appointments/${appointment.id}/conversation',
    );
    if (!_current(epoch)) {
      throw const ApiException('Phiên đăng nhập đã thay đổi.');
    }
    return Conversation.fromJson(
      Map<String, dynamic>.from(data['conversation'] as Map),
    );
  }

  Future<void> loadMessages(String id, {bool markRead = false}) async {
    final epoch = _epoch;
    final contactRevision = _contactRevision;
    final data = await api.request('GET', '/conversations/$id/messages');
    if (!_current(epoch)) return;
    final loaded = (data['messages'] as List)
        .map(
          (item) =>
              DirectMessage.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
    // Concurrent refreshes must never replace newer messages with an older reply.
    final merged = {
      for (final item in messages[id] ?? <DirectMessage>[]) item.id: item,
      for (final item in loaded) item.id: item,
    };
    messages[id] = merged.values.toList()..sort((a, b) => a.id.compareTo(b.id));
    final conversation = Conversation.fromJson(
      Map<String, dynamic>.from(data['conversation'] as Map),
    );
    if (contactRevision == _contactRevision) {
      conversations = [
        conversation,
        ...conversations.where((item) => item.id != id),
      ];
    }
    _notify();
    if (markRead && loaded.isNotEmpty && activeConversation == id) {
      await api.request('POST', '/conversations/$id/read', {
        'lastId': loaded.last.id,
      });
      if (_current(epoch)) await refresh(silent: true);
    }
  }

  Future<void> send(String id, String text, {String image = ''}) async {
    if (_sending.contains(id)) {
      throw const ApiException('Tin nhắn đang được gửi. Vui lòng chờ.');
    }
    final epoch = _epoch;
    final signature = jsonEncode([id, text.trim(), image]);
    final clientId = _retryKeys.putIfAbsent(
      signature,
      () => '${DateTime.now().microsecondsSinceEpoch}-${_retryKeys.length}',
    );
    _sending.add(id);
    try {
      final data = await api.request('POST', '/conversations/$id/messages', {
        'clientId': clientId,
        'text': text.trim(),
        'image': image,
      });
      if (!_current(epoch)) {
        throw const ApiException('Phiên đăng nhập đã thay đổi.');
      }
      final message = DirectMessage.fromJson(
        Map<String, dynamic>.from(data['message'] as Map),
      );
      final current = messages[id] ?? [];
      messages[id] = [
        ...current.where((item) => item.id != message.id),
        message,
      ]..sort((a, b) => a.id.compareTo(b.id));
      _retryKeys.remove(signature);
      _notify();
      await refresh(silent: true);
    } finally {
      if (_current(epoch)) _sending.remove(id);
    }
  }

  Future<void> setBlocked(String id, bool blocked) async {
    final epoch = _epoch;
    final data = await api.request('POST', '/conversations/$id/block', {
      'blocked': blocked,
    });
    if (!_current(epoch)) {
      throw const ApiException('Phiên đăng nhập đã thay đổi.');
    }
    _contactRevision++;
    final item = Conversation.fromJson(
      Map<String, dynamic>.from(data['conversation'] as Map),
    );
    conversations = [item, ...conversations.where((c) => c.id != id)];
    _notify();
    await refresh(silent: true);
  }

  Future<void> book(
    String roomId,
    DateTime starts,
    String phone,
    String note, {
    String? slotId,
    int? slotRevision,
  }) async {
    final epoch = _epoch;
    final signature = jsonEncode([
      'appointment',
      roomId,
      starts.toUtc().toIso8601String(),
      phone,
      note,
      slotId,
      slotRevision,
    ]);
    final clientId = _retryKeys.putIfAbsent(
      signature,
      () => 'a${DateTime.now().microsecondsSinceEpoch}',
    );
    await api.request('POST', '/appointments', {
      'clientId': clientId,
      'roomId': roomId,
      'startsAt': starts.toUtc().toIso8601String(),
      'phone': phone,
      'note': note,
      'slotId': ?slotId,
      'slotRevision': ?slotRevision,
    });
    if (!_current(epoch)) {
      throw const ApiException('Phiên đăng nhập đã thay đổi.');
    }
    _retryKeys.remove(signature);
    await refresh();
  }

  Future<void> act(
    ViewingAppointment appointment,
    String action, {
    DateTime? starts,
  }) async {
    final epoch = _epoch;
    await api.request('POST', '/appointments/${appointment.id}', {
      'action': action,
      'revision': appointment.revision,
      if (starts != null) 'startsAt': starts.toUtc().toIso8601String(),
    });
    if (!_current(epoch)) {
      throw const ApiException('Phiên đăng nhập đã thay đổi.');
    }
    await refresh();
  }

  Future<void> applyRoommate(
    String roomId,
    String introduction,
    DateTime moveDate,
  ) async {
    final epoch = _epoch;
    final day = moveDate.toIso8601String().split('T').first;
    final signature = jsonEncode([
      'roommate',
      roomId,
      introduction.trim(),
      day,
    ]);
    final clientId = _retryKeys.putIfAbsent(
      signature,
      () => 'r${DateTime.now().microsecondsSinceEpoch}',
    );
    await api.request('POST', '/roommate-requests', {
      'roomId': roomId,
      'clientId': clientId,
      'introduction': introduction.trim(),
      'moveDate': day,
    });
    if (!_current(epoch)) {
      throw const ApiException('Phiên đăng nhập đã thay đổi.');
    }
    _retryKeys.remove(signature);
    await refresh();
  }

  Future<Conversation?> actRoommate(
    RoommateRequest request,
    String action,
  ) async {
    final epoch = _epoch;
    final data = await api.request('POST', '/roommate-requests/${request.id}', {
      'action': action,
      'revision': request.revision,
    });
    if (!_current(epoch)) {
      throw const ApiException('Phiên đăng nhập đã thay đổi.');
    }
    await refresh();
    if (!_current(epoch)) {
      throw const ApiException('Phiên đăng nhập đã thay đổi.');
    }
    return data['conversation'] == null
        ? null
        : Conversation.fromJson(
            Map<String, dynamic>.from(data['conversation'] as Map),
          );
  }

  Future<Conversation> roommateConversation(RoommateRequest request) async {
    final epoch = _epoch;
    final data = await api.request(
      'POST',
      '/roommate-requests/${request.id}/conversation',
    );
    if (!_current(epoch)) {
      throw const ApiException('Phiên đăng nhập đã thay đổi.');
    }
    return Conversation.fromJson(
      Map<String, dynamic>.from(data['conversation'] as Map),
    );
  }

  Future<PublicProfile> readProfile({String? requestId}) async {
    final epoch = _epoch;
    final data = await api.request(
      'GET',
      requestId == null ? '/profile' : '/roommate-requests/$requestId/profile',
    );
    if (!_current(epoch)) {
      throw const ApiException('Phiên đăng nhập đã thay đổi.');
    }
    return PublicProfile.fromJson(
      Map<String, dynamic>.from(data['profile'] as Map),
    );
  }

  Future<void> saveProfile(
    String name,
    String school,
    String introduction, {
    required int revision,
    required String avatar,
  }) async {
    final epoch = _epoch;
    await api.request('PUT', '/profile', {
      'name': name.trim(),
      'school': school.trim(),
      'introduction': introduction.trim(),
      'avatar': avatar,
      'revision': revision,
    });
    if (!_current(epoch)) {
      throw const ApiException('Phiên đăng nhập đã thay đổi.');
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
