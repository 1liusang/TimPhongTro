class AccountEvent {
  AccountEvent.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      action = json['action'] as String,
      reason = json['reason'] as String,
      adminName = json['adminName'] as String,
      created = DateTime.parse(json['createdAt'] as String).toLocal();
  final String id, action, reason, adminName;
  final DateTime created;
  String get label => switch (action) {
    'warn' => 'Cảnh báo',
    'lock' => 'Khóa tài khoản',
    'unlock' => 'Mở khóa tài khoản',
    _ => action,
  };
}

class ManagedAccount {
  ManagedAccount.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      name = json['name'] as String,
      phone = json['phone'] as String,
      role = json['role'] as String,
      status = json['status'] as String,
      lockReason = json['lockReason'] as String,
      revision = json['revision'] as int,
      canManage = json['canManage'] as bool,
      totalListings = json['totalListings'] as int,
      publicListings = json['publicListings'] as int,
      joined = DateTime.tryParse(json['joinedAt'] as String? ?? '')?.toLocal(),
      events = (json['events'] as List? ?? const [])
          .map(
            (e) => AccountEvent.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList();
  final String id, name, phone, role, status, lockReason;
  final int revision, totalListings, publicListings;
  final bool canManage;
  final DateTime? joined;
  final List<AccountEvent> events;
  bool get locked => status == 'locked';
  String get label => locked ? 'Đang bị khóa' : 'Đang hoạt động';
}
