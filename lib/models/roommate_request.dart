import '../services/public_room_repository.dart';
import 'room.dart';

class RoommateRequest {
  RoommateRequest.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      room = PublicRoomRepository.fromJson(
        Map<String, dynamic>.from(json['room'] as Map),
      ),
      otherName = json['otherName'] as String,
      applicantId = json['applicantId'] as String,
      isOwner = json['isOwner'] as bool,
      introduction = json['introduction'] as String,
      moveDate = DateTime.parse(json['moveDate'] as String),
      status = json['status'] as String,
      revision = json['revision'] as int,
      available = json['available'] as bool;

  final String id, otherName, applicantId, introduction, status;
  final Room room;
  final bool isOwner, available;
  final DateTime moveDate;
  final int revision;
  String get label => switch (status) {
    'pending' => 'Đang chờ',
    'accepted' => 'Đồng ý trao đổi',
    'rejected' => 'Bị từ chối',
    'withdrawn' => 'Đã rút',
    _ => status,
  };
}

class PublicProfile {
  PublicProfile.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      name = json['name'] as String,
      school = json['school'] as String? ?? '',
      introduction = json['introduction'] as String? ?? '',
      avatar = json['avatar'] as String? ?? '',
      revision = json['revision'] as int? ?? 0,
      joinedAt = DateTime.tryParse(json['joinedAt'] as String? ?? '')
          ?.toLocal();
  final String id, name, school, introduction;
  final String avatar;
  final int revision;
  final DateTime? joinedAt;
}

String formatMoveDate(DateTime value) =>
    '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';
