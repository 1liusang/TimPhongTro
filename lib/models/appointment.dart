enum AppointmentStatus {
  pending('Chờ xác nhận'),
  confirmed('Đã xác nhận'),
  cancelled('Đã hủy');

  const AppointmentStatus(this.label);
  final String label;
}

class Appointment {
  Appointment({
    required this.id,
    required this.roomId,
    required this.roomTitle,
    required this.roomAddress,
    required this.roomPrice,
    required this.dateTime,
    required this.timeSlot,
    required this.phone,
    this.note = '',
    this.status = AppointmentStatus.pending,
  });

  final String id;
  final String roomId;
  final String roomTitle;
  final String roomAddress;
  final String roomPrice;
  final DateTime dateTime;
  final String timeSlot;
  final String phone;
  final String note;
  AppointmentStatus status;
}
