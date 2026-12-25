import '../kit.dart';

import '../../models/appointment.dart';
import '../../models/room.dart';
import '../../state/room_store.dart';
import '../design_system.dart';
import '../interaction_scope.dart';
import 'interaction_screens.dart';

class AppointmentBookingScreen extends StatefulWidget {
  const AppointmentBookingScreen({
    super.key,
    required this.room,
    required this.store,
  });

  final Room room;
  final RoomStore store;

  @override
  State<AppointmentBookingScreen> createState() =>
      _AppointmentBookingScreenState();
}

class _AppointmentBookingScreenState extends State<AppointmentBookingScreen> {
  late DateTime _selectedDate;
  int _selectedSlotIndex = 0;
  final _phoneController = TextEditingController(text: '0912 345 678');
  final _noteController = TextEditingController();

  static const _slots = [
    'Sáng (08:30 - 10:30)',
    'Chiều (14:30 - 16:30)',
    'Tối (18:00 - 19:30)',
  ];

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime.now().add(const Duration(days: 1));
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!widget.store.isAvailable(widget.room)) {
      AppMessenger.of(context).showSnackBar(
        const AppNotice(content: Text('Tin không còn nhận lịch hẹn mới.')),
      );
      return;
    }
    final phone = _phoneController.text.trim();
    if (phone.isEmpty) {
      AppMessenger.of(context).showSnackBar(
        const AppNotice(content: Text('Vui lòng nhập số điện thoại liên hệ')),
      );
      return;
    }

    final appointment = Appointment(
      id: 'apt_${DateTime.now().millisecondsSinceEpoch}',
      roomId: widget.room.id,
      roomTitle: widget.room.title,
      roomAddress: widget.room.address,
      roomPrice: widget.room.price,
      dateTime: _selectedDate,
      timeSlot: _slots[_selectedSlotIndex],
      phone: phone,
      note: _noteController.text.trim(),
      status: AppointmentStatus.pending,
    );

    widget.store.bookAppointment(appointment);

    AppMessenger.of(context).showSnackBar(
      const AppNotice(
        backgroundColor: AppColors.accentStrong,
        content: Text('Đã gửi yêu cầu xem phòng! Trạng thái: Chờ xác nhận'),
      ),
    );

    Navigator.pop(context, true);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: now,
      lastDate: now.add(const Duration(days: 30)),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final remote = InteractionScope.of(context);
    if (remote != null) {
      if (widget.room.id.split(':').first == remote.userId) {
        return RemoteAppointmentsScreen(
          store: remote,
          initialGroup: 'received',
        );
      }
      return RemoteBookingScreen(store: remote, room: widget.room);
    }
    final dateStr =
        '${_selectedDate.day.toString().padLeft(2, '0')}/${_selectedDate.month.toString().padLeft(2, '0')}/${_selectedDate.year}';

    return AppPage(
      backgroundColor: AppColors.background,
      appBar: AppHeader(
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Đặt lịch xem phòng',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.text,
          ),
        ),
        leading: AppIconButton(
          icon: const Icon(AppIcons.arrowBackRounded, color: AppColors.text),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 36),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadii.card),
              boxShadow: AppShadows.card,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.selectedSurface,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    AppIcons.homeWorkRounded,
                    color: AppColors.accent,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.room.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.room.address,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.muted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${widget.room.price} · ${widget.room.area}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.accent,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Chọn ngày hẹn',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          AppTap(
            onTap: _pickDate,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                boxShadow: AppShadows.card,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(
                    AppIcons.calendarTodayOutlined,
                    color: AppColors.accent,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Ngày: $dateStr',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Flexible(
                    child: Text(
                      'Đổi ngày',
                      style: TextStyle(
                        color: AppColors.accent,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          const Text(
            'Khung giờ có thể đến xem',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          ...List.generate(_slots.length, (i) {
            final selected = _selectedSlotIndex == i;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppTap(
                onTap: () => setState(() => _selectedSlotIndex = i),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.selectedSurface
                        : AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: selected ? AppColors.accent : AppColors.border,
                      width: selected ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        selected
                            ? AppIcons.radioButtonCheckedRounded
                            : AppIcons.radioButtonOffRounded,
                        color: selected ? AppColors.accent : AppColors.muted,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _slots[i],
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: selected ? AppColors.text : AppColors.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 18),
          const Text(
            'Số điện thoại của bạn',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          AppField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            decoration: const AppInput(
              hintText: 'Nhập số điện thoại để chủ trọ liên hệ',
              prefixIcon: Icon(AppIcons.phoneOutlined, color: AppColors.accent),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Ghi chú cho chủ trọ (tùy chọn)',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          AppField(
            controller: _noteController,
            maxLines: 3,
            decoration: const AppInput(
              hintText: 'Ví dụ: Em qua tầm chiều muộn, đến nơi em gọi chị...',
            ),
          ),
          const SizedBox(height: 28),
          SizedBox(
            height: 52,
            width: double.infinity,
            child: AppButton(
              onPressed: _submit,
              style: AppButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: AppPalette.white,
                elevation: 0,
                shape: AppShape(borderRadius: BorderRadius.circular(16)),
              ),
              child: const Text(
                'Gửi yêu cầu hẹn xem',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
