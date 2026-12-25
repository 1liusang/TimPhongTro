import '../models/room.dart';
import 'auth_repository.dart';
import 'public_room_repository.dart';

class SavedRoom {
  const SavedRoom({
    required this.id,
    required this.title,
    required this.shared,
    required this.status,
    this.room,
  });

  final String id, title, status;
  final bool shared;
  final Room? room;

  factory SavedRoom.fromJson(Map<String, dynamic> json) {
    final room = json['room'] as Map<String, dynamic>?;
    return SavedRoom(
      id: json['id'] as String,
      title: json['title'] as String,
      shared: json['shared'] as bool,
      status: json['status'] as String,
      room: room == null ? null : PublicRoomRepository.fromJson(room),
    );
  }
}

class SavedRoomRepository {
  SavedRoomRepository(this.api);
  final BackendApi api;

  Future<List<SavedRoom>> load() async {
    final data = await api.request('GET', '/saved-rooms');
    return (data['savedRooms'] as List)
        .cast<Map<String, dynamic>>()
        .map(SavedRoom.fromJson)
        .toList();
  }

  Future<SavedRoom?> setSaved(String roomId, bool saved) async {
    final data = await api.request('PUT', '/saved-rooms', {
      'roomId': roomId,
      'saved': saved,
    });
    final entry = data['savedRoom'] as Map<String, dynamic>?;
    return entry == null ? null : SavedRoom.fromJson(entry);
  }
}
