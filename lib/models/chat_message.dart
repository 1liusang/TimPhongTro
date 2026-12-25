class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.roomId,
    required this.senderName,
    required this.text,
    required this.time,
    this.isMe = true,
  });

  final String id;
  final String roomId;
  final String senderName;
  final String text;
  final String time;
  final bool isMe;
}
