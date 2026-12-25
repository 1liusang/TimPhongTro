class ViewingSlot {
  ViewingSlot.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      starts = DateTime.parse(json['startsAt'] as String).toLocal(),
      ends = DateTime.parse(json['endsAt'] as String).toLocal(),
      status = json['status'] as String,
      revision = json['revision'] as int,
      available = json['available'] as bool,
      listingVisible = json['listingVisible'] as bool? ?? true;
  final String id, status;
  final DateTime starts, ends;
  final int revision;
  final bool available;
  final bool listingVisible;
  String get label => '${_day(starts)} ${_time(starts)}–${_time(ends)}';
  String get stateLabel => status == 'withdrawn'
      ? 'Đã ngừng công bố'
      : starts.isBefore(DateTime.now())
      ? 'Đã qua giờ'
      : !listingVisible
      ? 'Chờ tin được hiển thị'
      : available
      ? 'Đang công bố'
      : 'Đã có lịch xác nhận';
  static String _day(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  static String _time(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}
