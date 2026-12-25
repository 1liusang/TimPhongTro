class AdminStatistics {
  AdminStatistics.fromJson(Map<String, dynamic> json)
    : generated = DateTime.parse(json['generatedAt'] as String).toLocal(),
      days = json['days'] as int,
      totals = Map<String, int>.from(json['totals'] as Map),
      activity = Map<String, int>.from(json['activity'] as Map),
      listingStatuses = Map<String, int>.from(json['listingStatuses'] as Map),
      appointmentStatuses = Map<String, int>.from(
        json['appointmentStatuses'] as Map,
      ),
      environmentStatuses = Map<String, int>.from(
        json['environmentStatuses'] as Map,
      ),
      usersWithoutJoinDate = json['usersWithoutJoinDate'] as int,
      daily = (json['daily'] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
  final DateTime generated;
  final int days, usersWithoutJoinDate;
  final Map<String, int> totals,
      activity,
      listingStatuses,
      appointmentStatuses,
      environmentStatuses;
  final List<Map<String, dynamic>> daily;
}
