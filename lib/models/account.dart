class AccountEvent {
  AccountEvent.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      action = json['action'] as String,
      reason = json['reason'] as String,
      created = DateTime.parse(json['createdAt'] as String).toLocal();
  final String id, action, reason;
  final DateTime created;
  String get label => switch (action) {
    'warn' => 'Cảnh báo',
    'lock' => 'Khóa tài khoản',
    'unlock' => 'Mở khóa tài khoản',
    _ => action,
  };
}
