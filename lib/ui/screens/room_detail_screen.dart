import '../kit.dart';

import 'package:flutter_map/flutter_map.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/room.dart';
import '../../state/room_store.dart';
import '../design_system.dart';
import 'room_directions_screen.dart';
import 'room_photo_gallery_screen.dart';
import '../widgets/room_photo.dart';
import '../widgets/osm_map.dart';
import 'map_screen.dart';
import 'appointment_booking_screen.dart';
import 'chat_screen.dart';
import '../interaction_scope.dart';
import 'roommate_screens.dart';
import '../environment_scope.dart';
import 'environment_report_screens.dart';
import '../widgets/save_room_action.dart';
import '../auth_scope.dart';
import 'profile_screens.dart';
import '../catalog_scope.dart';

class RoomDetailScreen extends StatelessWidget {
  const RoomDetailScreen({super.key, required this.room, required this.store});
  final Room room;
  final RoomStore store;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: store,
    builder: (context, _) {
      final room =
          store.allRooms.where((r) => r.id == this.room.id).firstOrNull ??
          this.room;
      return AppPage(
        backgroundColor: AppColors.background,
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            Stack(
              children: [
                Container(
                  height: 310,
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadii.card),
                  ),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Semantics(
                          button: true,
                          label: 'Xem ảnh phòng toàn màn hình',
                          child: GestureDetector(
                            onTap: () => Navigator.push(
                              context,
                              CupertinoPageRoute(
                                builder: (_) =>
                                    RoomPhotoGalleryScreen(room: room),
                              ),
                            ),
                            child: RoomPhoto(
                              roomId: room.id,
                              photos: room.photos,
                            ),
                          ),
                        ),
                      ),
                      const Positioned.fill(
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Color(0x00000000), Color(0x99000000)],
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 16,
                        child: Builder(
                          builder: (context) {
                            final type = Text(
                              catalogLabel(context, 'roomTypes', room.type),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppPalette.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            );
                            final gallery = AppTextButton.icon(
                              onPressed: () => Navigator.push(
                                context,
                                CupertinoPageRoute(
                                  builder: (_) =>
                                      RoomPhotoGalleryScreen(room: room),
                                ),
                              ),
                              style: AppTextButton.styleFrom(
                                backgroundColor: AppPalette.black54,
                                foregroundColor: AppPalette.white,
                              ),
                              icon: const Icon(
                                AppIcons.photoLibraryOutlined,
                                size: 18,
                              ),
                              label: Text(
                                'Xem ${room.photos.isEmpty ? RoomPhoto.photoCount : room.photos.length} ảnh',
                              ),
                            );
                            if (MediaQuery.textScalerOf(context).scale(14) >
                                21) {
                              return Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  type,
                                  const SizedBox(height: 8),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: gallery,
                                  ),
                                ],
                              );
                            }
                            return Row(
                              children: [
                                Expanded(child: type),
                                const SizedBox(width: 12),
                                gallery,
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  top: 28,
                  left: 34,
                  child: AppIconButton(
                    tooltip: 'Quay lại',
                    style: AppIconButton.styleFrom(
                      backgroundColor: AppPalette.white,
                    ),
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(AppIcons.arrowBackRounded),
                  ),
                ),
                Positioned(
                  top: 28,
                  right: 34,
                  child: AppIconButton(
                    style: AppIconButton.styleFrom(
                      backgroundColor: AppPalette.white,
                    ),
                    onPressed: () => toggleRoomSaved(context, store, room),
                    icon: Icon(
                      store.isSaved(room)
                          ? AppIcons.favoriteRounded
                          : AppIcons.favoriteBorderRounded,
                      color: AppColors.accent,
                    ),
                  ),
                ),
              ],
            ),
            Container(
              margin: const EdgeInsets.fromLTRB(20, 16, 20, 110),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadii.card),
                      boxShadow: AppShadows.card,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          room.title,
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            height: 1.08,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          room.price,
                          style: const TextStyle(
                            fontSize: 22,
                            color: AppColors.accent,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 20),
                        _Info(
                          AppIcons.locationOnOutlined,
                          '${room.address}\n${store.distanceLabel(room)}',
                        ),
                        _Info(
                          AppIcons.squareFootRounded,
                          room.fromNhaTot
                              ? '${room.area} · Nguồn Nhà Tốt'
                              : '${room.area} · Ngày vào ở: ${room.availableDate}',
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: AppOutlineButton.icon(
                            onPressed: () => openRoomDirections(context, room),
                            icon: const Icon(AppIcons.directionsRounded),
                            label: const Text('Chỉ đường đến phòng'),
                            style: AppOutlineButton.styleFrom(
                              foregroundColor: AppColors.accent,
                              side: const BorderSide(color: AppColors.accent),
                              shape: AppShape(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (room.contactName.isNotEmpty) ...[
                    Text(
                      'Người đăng: ${room.contactName}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    if (room.ownerId.isNotEmpty &&
                        AuthScope.of(context) != null)
                      AppTextButton.icon(
                        onPressed: () => Navigator.push(
                          context,
                          CupertinoPageRoute(
                            builder: (_) => PublicPosterProfileScreen(
                              api: AuthScope.of(context)!.api,
                              ownerId: room.ownerId,
                              rooms: store,
                            ),
                          ),
                        ),
                        icon: const Icon(AppIcons.accountCircleOutlined),
                        label: const Text('Xem hồ sơ người đăng'),
                      ),
                    if (room.phone != null)
                      Text('Điện thoại công khai: ${room.phone}'),
                    Text('Ngày có thể chuyển vào: ${room.availableDate}'),
                    if (room.rules.isNotEmpty) Text('Nội quy: ${room.rules}'),
                    if (room.isShared) ...[
                      if (room.availableSlots != null)
                        Text('Số chỗ cần tìm: ${room.availableSlots}'),
                      Text('Người đang ở: ${room.roommates}'),
                      Text('Mong muốn: ${room.preferences}'),
                      Text('Chia chi phí: ${room.sharingCosts}'),
                      if (InteractionScope.of(context) != null)
                        AppButton.icon(
                          onPressed:
                              !store.isAvailable(room) &&
                                  room.id.split(':').first !=
                                      InteractionScope.of(context)?.userId
                              ? null
                              : () => AuthScope.run(context, () {
                                  final remote = InteractionScope.of(context)!;
                                  final owner =
                                      room.id.split(':').first == remote.userId;
                                  Navigator.push(
                                    context,
                                    CupertinoPageRoute(
                                      builder: (_) => owner
                                          ? RoommateRequestsScreen(
                                              store: remote,
                                              initialGroup: 'received',
                                              roomId: room.id,
                                            )
                                          : RoommateApplyScreen(
                                              store: remote,
                                              room: room,
                                            ),
                                    ),
                                  );
                                }),
                          icon: const Icon(AppIcons.peopleOutline),
                          label: Text(
                            room.id.split(':').first ==
                                    InteractionScope.of(context)?.userId
                                ? 'Quản lý yêu cầu ở ghép'
                                : 'Gửi yêu cầu ở ghép',
                          ),
                        ),
                    ],
                    const SizedBox(height: 16),
                  ],
                  if (room.amenities.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _DetailSection(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const _SectionTitle(
                            AppIcons.autoAwesomeOutlined,
                            'Tiện nghi',
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: room.amenities
                                .map(
                                  (a) => Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 13,
                                      vertical: 9,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.softOrange,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      catalogLabel(context, 'amenities', a),
                                      style: const TextStyle(
                                        color: AppColors.text,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  _DetailSection(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _SectionTitle(
                          AppIcons.notesRounded,
                          'Về không gian này',
                        ),
                        const SizedBox(height: 14),
                        Text(
                          room.description,
                          style: const TextStyle(
                            color: AppColors.muted,
                            height: 1.55,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _DetailSection(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _SectionTitle(
                          AppIcons.mapOutlined,
                          'Vị trí trên bản đồ',
                        ),
                        const SizedBox(height: 16),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: SizedBox(
                            height: 190,
                            child: FlutterMap(
                              options: MapOptions(
                                initialCenter: roomPoint(
                                  room.latitude,
                                  room.longitude,
                                ),
                                initialZoom: 15,
                                interactionOptions: const InteractionOptions(
                                  flags: InteractiveFlag.none,
                                ),
                              ),
                              children: [
                                ...osmBaseLayers(),
                                MarkerLayer(
                                  markers: [
                                    Marker(
                                      point: roomPoint(
                                        room.latitude,
                                        room.longitude,
                                      ),
                                      width: 46,
                                      height: 46,
                                      child: Center(
                                        child: mapPin(
                                          selected: true,
                                          warning: room.environmentCount > 0,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        AppTextButton.icon(
                          onPressed: () => Navigator.push(
                            context,
                            CupertinoPageRoute(
                              builder: (_) =>
                                  RoomMapScreen(store: store, focusRoom: room),
                            ),
                          ),
                          icon: const Icon(AppIcons.mapOutlined),
                          label: const Text('Xem bản đồ lớn'),
                        ),
                        Text(
                          room.fromNhaTot
                              ? 'Vị trí do Nhà Tốt cung cấp có thể chỉ gần đúng.'
                              : 'Vị trí tin mẫu chỉ mang tính minh họa.',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _DetailSection(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _SectionTitle(
                          AppIcons.receiptLongOutlined,
                          'Chi phí mỗi tháng',
                        ),
                        const SizedBox(height: 14),
                        _Cost(
                          room.fromNhaTot
                              ? 'Giá trên Nhà Tốt'
                              : room.isShared
                              ? 'Tiền ở ghép'
                              : 'Tiền phòng',
                          room.price,
                        ),
                        _Cost('Điện', room.costs.electricity),
                        _Cost('Nước', room.costs.water),
                        _Cost('Internet', room.costs.internet),
                        _Cost('Gửi xe', room.costs.parking),
                        _Cost('Phí dịch vụ', room.costs.service),
                        const SizedBox(height: 8),
                        const Text(
                          'Khoản tính theo mức sử dụng chưa có tổng cố định.',
                          style: TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _DetailSection(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _SectionTitle(
                          AppIcons.accountBalanceWalletOutlined,
                          'Tiền cọc',
                        ),
                        const SizedBox(height: 14),
                        _Cost('Đặt cọc một lần', room.costs.deposit),
                        const SizedBox(height: 8),
                        const Text(
                          'Tiền cọc không thuộc chi phí mỗi tháng.',
                          style: TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (EnvironmentScope.of(context) case final environment?)
                    _DetailSection(
                      child: PublicEnvironmentSection(
                        store: environment,
                        room: room,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: !store.isAvailable(room)
            ? const SafeArea(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text(
                    'Tin hiện không còn công khai hoặc đã hết phòng.',
                  ),
                ),
              )
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
                  child: room.sourceUrl != null
                      ? _OriginalListingButton(url: room.sourceUrl!)
                      : Row(
                          children: [
                            Expanded(
                              child: SizedBox(
                                child: AppButton(
                                  icon: const Icon(
                                    AppIcons.chatBubbleOutlineRounded,
                                  ),
                                  onPressed: () => AuthScope.run(
                                    context,
                                    () => Navigator.push(
                                      context,
                                      CupertinoPageRoute(
                                        builder: (_) => ChatScreen(
                                          room: room,
                                          store: store,
                                        ),
                                      ),
                                    ),
                                  ),
                                  style: AppOutlineButton.styleFrom(
                                    backgroundColor: AppPalette.white,
                                    foregroundColor: AppColors.accent,
                                    side: const BorderSide(
                                      color: AppColors.softOrange,
                                    ),
                                    shape: AppShape(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  child: const Text('Nhắn tin'),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: SizedBox(
                                child: AppButton(
                                  icon: const Icon(
                                    AppIcons.calendarMonthOutlined,
                                  ),
                                  onPressed: () => AuthScope.run(
                                    context,
                                    () => Navigator.push(
                                      context,
                                      CupertinoPageRoute(
                                        builder: (_) =>
                                            AppointmentBookingScreen(
                                              room: room,
                                              store: store,
                                            ),
                                      ),
                                    ),
                                  ),
                                  style: AppButton.styleFrom(
                                    backgroundColor: AppColors.accent,
                                    foregroundColor: AppPalette.white,
                                    elevation: 0,
                                    shape: AppShape(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  child: const Text('Hẹn xem'),
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
      );
    },
  );
}

class _OriginalListingButton extends StatelessWidget {
  const _OriginalListingButton({required this.url});
  final Uri url;

  Future<void> open(BuildContext context) async {
    try {
      if (await launchUrl(url, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // A browser may be missing on a fresh emulator.
    }
    if (context.mounted) {
      AppMessenger.of(context).showSnackBar(
        const AppNotice(content: Text('Không mở được tin gốc trên Nhà Tốt.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => AppButton.icon(
    onPressed: () => open(context),
    icon: const Icon(CupertinoIcons.arrow_up_right_square),
    label: const Text('Xem tin gốc trên Nhà Tốt'),
  );
}

class _Info extends StatelessWidget {
  const _Info(this.icon, this.text);
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.muted),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: AppColors.muted, height: 1.4),
          ),
        ),
      ],
    ),
  );
}

class _DetailSection extends StatelessWidget {
  const _DetailSection({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadii.card),
      boxShadow: AppShadows.card,
    ),
    child: child,
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.icon, this.title);

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: AppColors.softOrange,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(icon, color: AppColors.accent, size: 20),
      ),
      const SizedBox(width: 11),
      Expanded(
        child: Text(
          title,
          style: const TextStyle(
            color: AppColors.text,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    ],
  );
}

class _Cost extends StatelessWidget {
  const _Cost(this.label, this.value);
  final String label;
  final String? value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              height: 1.35,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value ?? 'Chưa cung cấp',
            textAlign: TextAlign.end,
            style: TextStyle(
              color: value == null ? AppColors.muted : AppColors.text,
              fontSize: 13,
              height: 1.35,
              fontWeight: value == null ? FontWeight.w400 : FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}
