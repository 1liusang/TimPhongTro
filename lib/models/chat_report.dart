class ChatReport {
  ChatReport.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      category = json['category'] as String,
      targetId = json['targetId'] as String? ?? '',
      description = json['description'] as String,
      status = json['status'] as String,
      feedback = json['feedback'] as String,
      revision = json['revision'] as int,
      reporterName = json['reporterName'] as String,
      targetName = json['targetName'] as String,
      roomTitle = json['roomTitle'] as String,
      created = DateTime.parse(json['createdAt'] as String).toLocal(),
      evidence = (json['evidence'] as List? ?? const [])
          .map(
            (e) => ChatEvidence.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList();
  final String id, category, description, status, feedback;
  final String targetId;
  final String reporterName, targetName, roomTitle;
  final int revision;
  final DateTime created;
  final List<ChatEvidence> evidence;
}

class ChatEvidence {
  ChatEvidence.fromJson(Map<String, dynamic> json)
    : text = json['text'] as String,
      image = json['image'] as String,
      senderName = json['senderName'] as String,
      created = DateTime.parse(json['createdAt'] as String).toLocal();
  final String text, image, senderName;
  final DateTime created;
}
