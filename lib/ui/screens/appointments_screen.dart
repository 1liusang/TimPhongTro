import '../kit.dart';

import '../../data/mock_rooms.dart';
import '../../models/appointment.dart';
import '../../state/room_store.dart';
import '../design_system.dart';
import 'chat_screen.dart';
import 'room_detail_screen.dart';

class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({super.key, required this.store});

  final RoomStore store;

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  String _activeTab = 'Tất cả';

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) {
        final all = widget.store.appointments;
        final filtered = all.where((a) {
          if (_activeTab == 'Chờ xác nhận') {
            return a.status == AppointmentStatus.pending;
          }
          if (_activeTab == 'Đã xác nhận') {
            return a.status == AppointmentStatus.confirmed;
          }
          if (_activeTab == 'Đã hủy') {
            return a.status == AppointmentStatus.cancelled;
          }
          return true;
        }).toList();

        return AppPage(
          backgroundColor: AppColors.background,
          appBar: AppHeader(
            elevation: 0,
            scrolledUnderElevation: 0,
            title: const Text(
              'Lịch hẹn xem phòng',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.text,
              ),
            ),
            leading: AppIconButton(
              icon: const Icon(
                AppIcons.arrowBackRounded,
                color: AppColors.text,
              ),
              onPressed: () => Navigator.pop(context),
            ),
          ),
          body: Column(
            children: [
              Container(
                color: AppColors.surface,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children:
                        ['Tất cả', 'Chờ xác nhận', 'Đã xác nhận', 'Đã hủy'].map(
                          (tab) {
                            final selected = _activeTab == tab;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: AppChip(
                                label: Text(tab),
                                selected: selected,
                                onSelected: (_) =>
                                    setState(() => _activeTab = tab),
                                selectedColor: AppColors.softOrange,
                                backgroundColor: AppColors.background,
                                labelStyle: TextStyle(
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: selected
                                      ? AppColors.accent
                                      : AppColors.muted,
                                ),
                                shape: AppShape(
                                  borderRadius: BorderRadius.circular(16),
                                  side: BorderSide(
                                    color: selected
                                        ? AppColors.accent
                                        : AppPalette.transparent,
                                  ),
                                ),
                              ),
                            );
                          },
                        ).toList(),
                  ),
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              AppIcons.eventBusyOutlined,
                              size: 56,
                              color: AppColors.muted.withAlpha(128),
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Chưa có lịch hẹn nào',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 14),
                        itemBuilder: (context, i) {
                          final apt = filtered[i];
                          final dateStr =
                              '${apt.dateTime.day.toString().padLeft(2, '0')}/${apt.dateTime.month.toString().padLeft(2, '0')}/${apt.dateTime.year}';

                          final statusColor = switch (apt.status) {
                            AppointmentStatus.pending => AppColors.accent,
                            AppointmentStatus.confirmed => const Color(
                              0xFF2E7D32,
                            ),
                            AppointmentStatus.cancelled => AppColors.muted,
                          };

                          final statusBg = switch (apt.status) {
                            AppointmentStatus.pending => AppColors.softOrange,
                            AppointmentStatus.confirmed => AppColors.softGreen,
                            AppointmentStatus.cancelled => const Color(
                              0xFFEEEEEE,
                            ),
                          };

                          return Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(
                                AppRadii.card,
                              ),
                              boxShadow: AppShadows.card,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        apt.roomTitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    Flexible(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: statusBg,
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        child: Text(
                                          apt.status.label,
                                          style: TextStyle(
                                            color: statusColor,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    const Icon(
                                      AppIcons.calendarMonthOutlined,
                                      size: 16,
                                      color: AppColors.accent,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        '$dateStr · ${apt.timeSlot}',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Icon(
                                      AppIcons.locationOnOutlined,
                                      size: 16,
                                      color: AppColors.muted,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        apt.roomAddress,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: AppColors.muted,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (apt.note.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    'Ghi chú: ${apt.note}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontStyle: FontStyle.italic,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 14),
                                const AppDivider(
                                  height: 1,
                                  color: AppColors.border,
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  alignment: WrapAlignment.end,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 6,
                                  children: [
                                    if (apt.status ==
                                        AppointmentStatus.pending) ...[
                                      AppTextButton(
                                        onPressed: () => _confirmCancel(apt),
                                        child: const Text(
                                          'Hủy lịch',
                                          style: TextStyle(
                                            color: AppPalette.redAccent,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                    AppOutlineButton(
                                      onPressed: () {
                                        final r = mockRooms.firstWhere(
                                          (x) => x.id == apt.roomId,
                                          orElse: () => mockRooms.first,
                                        );
                                        Navigator.push(
                                          context,
                                          CupertinoPageRoute(
                                            builder: (_) => ChatScreen(
                                              room: r,
                                              store: widget.store,
                                            ),
                                          ),
                                        );
                                      },
                                      style: AppOutlineButton.styleFrom(
                                        side: const BorderSide(
                                          color: AppColors.border,
                                        ),
                                        shape: AppShape(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                      ),
                                      child: const Text(
                                        'Nhắn tin',
                                        style: TextStyle(
                                          color: AppColors.text,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    AppButton(
                                      onPressed: () {
                                        final r = mockRooms.firstWhere(
                                          (x) => x.id == apt.roomId,
                                          orElse: () => mockRooms.first,
                                        );
                                        Navigator.push(
                                          context,
                                          CupertinoPageRoute(
                                            builder: (_) => RoomDetailScreen(
                                              room: r,
                                              store: widget.store,
                                            ),
                                          ),
                                        );
                                      },
                                      style: AppButton.styleFrom(
                                        backgroundColor: AppColors.softOrange,
                                        foregroundColor: AppColors.accent,
                                        elevation: 0,
                                        shape: AppShape(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                      ),
                                      child: const Text(
                                        'Chi tiết phòng',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _confirmCancel(Appointment apt) {
    showAppDialog(
      context: context,
      builder: (ctx) => AppDialog(
        title: const Text('Xác nhận hủy lịch'),
        content: Text(
          'Bạn có chắc muốn hủy lịch xem phòng "${apt.roomTitle}"?',
        ),
        actions: [
          AppTextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Giữ lại'),
          ),
          AppTextButton(
            onPressed: () {
              widget.store.cancelAppointment(apt.id);
              Navigator.pop(ctx);
              AppMessenger.of(context).showSnackBar(
                const AppNotice(content: Text('Đã hủy lịch hẹn xem phòng')),
              );
            },
            child: const Text(
              'Hủy lịch',
              style: TextStyle(color: AppPalette.redAccent),
            ),
          ),
        ],
      ),
    );
  }
}
