import '../services/public_room_repository.dart';
import 'room.dart';

const environmentCategories = {
  'security': 'An ninh - trật tự',
  'flooding': 'Ngập úng - triều cường',
  'sanitation': 'Vệ sinh - môi trường',
  'noise': 'Tiếng ồn - cư dân',
  'infrastructure': 'Hạ tầng - tiện ích',
  'costs': 'Minh bạch chi phí - chủ trọ',
};
const environmentSeverities = {
  'minor': 'Cảnh báo nhẹ',
  'noticeable': 'Đáng lưu ý',
  'serious': 'Nghiêm trọng',
};
const environmentStatuses = {
  'pending': 'Chờ duyệt',
  'approved': 'Đã duyệt và ghi nhận',
  'needsEvidence': 'Cần bổ sung minh chứng',
  'rejected': 'Từ chối',
};

class ReportAttachment {
  const ReportAttachment({
    required this.kind,
    required this.size,
    this.index,
    this.data,
    this.localPath,
  });
  factory ReportAttachment.fromJson(Map<String, dynamic> json) =>
      ReportAttachment(
        kind: json['kind'] as String,
        size: json['size'] as int,
        index: json['index'] as int,
      );
  final String kind;
  final int size;
  final int? index;
  final String? data, localPath;
  Map<String, dynamic> toJson() =>
      data == null ? {'existingIndex': index} : {'kind': kind, 'data': data};
}

class EnvironmentReport {
  EnvironmentReport.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      room = PublicRoomRepository.fromJson(
        Map<String, dynamic>.from(json['room'] as Map),
      ),
      categories = List<String>.from(json['categories'] as List),
      severity = json['severity'] as String,
      description = json['description'] as String,
      observedAt = json['observedAt'] as String,
      anonymous = json['anonymous'] as bool,
      status = json['status'] as String,
      feedback = json['feedback'] as String,
      revision = json['revision'] as int,
      evidence = (json['evidence'] as List)
          .map(
            (item) => ReportAttachment.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList(),
      reporterName = json['reporterName'] as String?,
      reporterId = json['reporterId'] as String?;
  final String id, severity, description, observedAt, status, feedback;
  final String? reporterName, reporterId;
  final Room room;
  final List<String> categories;
  final List<ReportAttachment> evidence;
  final bool anonymous;
  final int revision;
  bool get editable => status == 'needsEvidence' || status == 'rejected';
}

class PublicEnvironmentReport {
  PublicEnvironmentReport.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      categories = List<String>.from(json['categories'] as List),
      severity = json['severity'] as String,
      description = json['description'] as String,
      observedAt = json['observedAt'] as String,
      authorName = json['authorName'] as String;
  final String id, severity, description, observedAt, authorName;
  final List<String> categories;
}
