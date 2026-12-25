import '../services/public_room_repository.dart';
import 'room.dart';

class Conversation {
  Conversation.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      room = PublicRoomRepository.fromJson(
        Map<String, dynamic>.from(json['room'] as Map),
      ),
      otherName = json['otherName'] as String,
      isOwner = json['isOwner'] as bool,
      unread = json['unread'] as int,
      lastText = json['lastText'] as String,
      available = json['available'] as bool,
      blockedByMe = json['blockedByMe'] as bool? ?? false,
      canMessage = json['canMessage'] as bool? ?? true;
  final String id, otherName, lastText;
  final Room room;
  final bool isOwner, available;
  final bool blockedByMe, canMessage;
  final int unread;
}

class DirectMessage {
  DirectMessage.fromJson(Map<String, dynamic> json)
    : id = json['id'] as int,
      senderName = json['senderName'] as String,
      text = json['text'] as String,
      image = json['image'] as String,
      isMe = json['isMe'] as bool,
      createdAt = DateTime.parse(json['createdAt'] as String).toLocal();
  final int id;
  final String senderName, text, image;
  final bool isMe;
  final DateTime createdAt;
}

class ViewingAppointment {
  ViewingAppointment.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      room = PublicRoomRepository.fromJson(
        Map<String, dynamic>.from(json['room'] as Map),
      ),
      otherName = json['otherName'] as String,
      phone = json['phone'] as String,
      note = json['note'] as String,
      status = json['status'] as String,
      revision = json['revision'] as int,
      isOwner = json['isOwner'] as bool,
      proposalIsMine = json['proposalIsMine'] as bool,
      startsAt = DateTime.parse(json['startsAt'] as String).toLocal(),
      proposedAt = json['proposedAt'] == null
          ? null
          : DateTime.parse(json['proposedAt'] as String).toLocal();
  final String id, otherName, phone, note, status;
  final Room room;
  final int revision;
  final bool isOwner, proposalIsMine;
  final DateTime startsAt;
  final DateTime? proposedAt;

  bool get active => status == 'pending' || status == 'confirmed';
  String get label => switch (status) {
    'pending' => 'Chờ xác nhận',
    'confirmed' => 'Đã xác nhận',
    'cancelled' => 'Đã hủy',
    'rejected' => 'Bị từ chối',
    'completed' => 'Đã hoàn thành',
    _ => status,
  };
}

String formatMeetingTime(DateTime time) =>
    '${time.day.toString().padLeft(2, '0')}/${time.month.toString().padLeft(2, '0')}/${time.year} ${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
