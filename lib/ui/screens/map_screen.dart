import 'dart:math' as math;

import '../kit.dart';
import '../widgets/glass_panel.dart';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../models/room.dart';
import '../../state/room_store.dart';
import '../design_system.dart';
import '../environment_scope.dart';
import '../map_location.dart';
import '../widgets/osm_map.dart';
import '../widgets/room_photo.dart';
import 'room_detail_screen.dart';
import 'room_filter_sheet.dart';
import 'environment_report_screens.dart';

MapSearchArea _searchArea(LatLngBounds bounds) => MapSearchArea(
  south: bounds.southWest.latitude,
  west: bounds.southWest.longitude,
  north: bounds.northEast.latitude,
  east: bounds.northEast.longitude,
);

List<Widget> _searchOriginLayers(RoomStore store) => [
  if (store.maxDistanceKm case final radius?)
    CircleLayer(
      circles: [
        CircleMarker(
          point: store.searchPlace.point,
          radius: radius * 1000,
          useRadiusInMeter: true,
          color: AppColors.accent.withValues(alpha: .08),
          borderColor: AppColors.accent,
          borderStrokeWidth: 1,
        ),
      ],
    ),
  MarkerLayer(
    markers: [
      Marker(
        point: store.searchPlace.point,
        width: 150,
        height: 96,
        child: IgnorePointer(
          child: Column(
            children: [
              Container(
                color: AppPalette.white,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  store.searchPlace.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Icon(AppIcons.locationOn, color: AppPalette.blue, size: 30),
            ],
          ),
        ),
      ),
    ],
  ),
];

class _SearchMapAreaButton extends StatelessWidget {
  const _SearchMapAreaButton({required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => AppButton.icon(
    onPressed: onPressed,
    icon: const Icon(AppIcons.refreshRounded, size: 17),
    label: const Text('Tìm ở khu vực này'),
  );
}

class _RoomMapQuickView extends StatelessWidget {
  const _RoomMapQuickView({
    required this.room,
    required this.onOpen,
    required this.onClose,
  });
  final Room room;
  final VoidCallback onOpen, onClose;

  @override
  Widget build(BuildContext context) {
    final narrow =
        MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(14) > 20;
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AppDivider(height: 22),
        AppTap(
          onTap: onOpen,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!narrow) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 84,
                    height: 88,
                    child: RoomPhoto(roomId: room.id, photos: room.photos),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      room.title,
                      style: AppType.itemTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${room.price} · ${room.area}',
                      style: AppType.label.copyWith(color: AppColors.accent),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      room.address,
                      style: AppType.supporting,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              AppIconButton(
                tooltip: 'Đóng xem nhanh',
                onPressed: onClose,
                style: const AppButtonStyle(
                  backgroundColor: AppPalette.transparent,
                ),
                icon: const Icon(AppIcons.close, size: 18),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: AppButton(
                onPressed: onOpen,
                child: const Text('Xem chi tiết'),
              ),
            ),
            if (EnvironmentScope.of(context) case final environment?) ...[
              const SizedBox(width: 8),
              AppIconButton(
                tooltip: 'Gửi phản ánh môi trường',
                onPressed: () =>
                    openEnvironmentReport(context, environment, room),
                icon: const Icon(AppIcons.reportOutlined),
              ),
            ],
          ],
        ),
      ],
    );
    return content;
  }
}

// At this zoom compare the footprint of price labels in map pixels.
// Merge until no pair of labels overlaps, including ads sharing the same pin.
List<List<Room>> groupMapRooms(List<Room> rooms, double zoom) {
  final pixelsPerDegree = 256 * math.pow(2, zoom) / 360;
  final groups = <List<Room>>[];
  final centers = <LatLng>[];
  for (final room in rooms) {
    final current = [room];
    var center = _groupCenter(current);
    for (var i = 0; i < groups.length;) {
      final point = centers[i];
      final horizontal =
          (center.longitude - point.longitude).abs() * pixelsPerDegree;
      final vertical =
          (center.latitude - point.latitude).abs() *
          pixelsPerDegree /
          math.cos(center.latitude * math.pi / 180);
      final width =
          (groups[i].length == 1 ? 48 : 24) + (current.length == 1 ? 48 : 24);
      if (horizontal < width + 3 && vertical < 50) {
        current.addAll(groups.removeAt(i));
        centers.removeAt(i);
        center = _groupCenter(current);
        i = 0;
      } else {
        i++;
      }
    }
    groups.add(current);
    centers.add(center);
  }
  return groups;
}

LatLng _groupCenter(List<Room> rooms) => LatLng(
  rooms.map((room) => room.latitude).reduce((a, b) => a + b) / rooms.length,
  rooms.map((room) => room.longitude).reduce((a, b) => a + b) / rooms.length,
);

Widget _clusterPin(int count, {bool warning = false}) => Semantics(
  label: warning
      ? 'Cụm $count phòng có phản ánh môi trường đã duyệt'
      : 'Cụm $count phòng',
  child: AppBadge(
    isLabelVisible: warning,
    label: const Icon(AppIcons.priorityHigh, size: 10, color: AppPalette.white),
    child: Container(
      decoration: BoxDecoration(
        color: AppColors.accentStrong,
        shape: BoxShape.circle,
        border: Border.all(color: AppPalette.white, width: 3),
        boxShadow: AppShadows.card,
      ),
      alignment: Alignment.center,
      child: Text(
        '$count',
        style: const TextStyle(
          color: AppPalette.white,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
  ),
);

class RoomMapScreen extends StatefulWidget {
  const RoomMapScreen({super.key, required this.store, this.focusRoom});
  final RoomStore store;
  final Room? focusRoom;

  @override
  State<RoomMapScreen> createState() => _RoomMapScreenState();
}

class _RoomMapScreenState extends State<RoomMapScreen> {
  final MapController _controller = MapController();
  LatLngBounds? _bounds;
  bool _pendingArea = false;
  double _zoom = 13.5;
  bool _locating = false;
  LatLng? _myLocation = MapLocation.lastKnownPoint;

  @override
  void initState() {
    super.initState();
    _zoom = widget.focusRoom == null
        ? widget.store.mapViewport?.zoom ?? 13.5
        : 16;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _selectGroup(List<Room> rooms) async {
    if (rooms.length == 1) {
      setState(() => widget.store.mapSelectedRoomId = rooms.first.id);
      return;
    }
    final first = rooms.first;
    final samePin = rooms.every(
      (room) =>
          room.latitude == first.latitude && room.longitude == first.longitude,
    );
    if (!samePin && _zoom < 17) {
      _controller.move(_groupCenter(rooms), math.min(18, _zoom + 2));
      if (mounted) {
        setState(() => _pendingArea = true);
      }
      return;
    }
    final room = await showAppSheet<Room>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: rooms.length + 1,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
          itemBuilder: (context, index) {
            if (index == 0) {
              return Row(
                children: [
                  Expanded(
                    child: Text(
                      '${rooms.length} phòng gần nhau',
                      style: AppType.sectionTitle,
                    ),
                  ),
                  AppIconButton(
                    tooltip: 'Đóng',
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(CupertinoIcons.xmark),
                  ),
                ],
              );
            }
            final item = rooms[index - 1];
            return AppListRow(
              title: Text(
                item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text('${item.price} · ${item.area}'),
              trailing: const Icon(CupertinoIcons.chevron_right, size: 15),
              onTap: () => Navigator.pop(ctx, item),
            );
          },
        ),
      ),
    );
    if (room != null && mounted) {
      setState(() => widget.store.mapSelectedRoomId = room.id);
    }
  }

  Future<void> _locate() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final point = await MapLocation.current(refresh: true);
      if (!mounted) return;
      setState(() => _myLocation = point);
      _controller.move(point, 14);
      setState(() => _pendingArea = true);
    } catch (error) {
      if (mounted) {
        AppMessenger.of(context)
            .showSnackBar(AppNotice(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<void>(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) widget.store.commitViewport();
      },
      child: AppPage(
        backgroundColor: AppColors.background,
        appBar: AppHeader(title: const Text('Bản đồ phòng trọ')),
        body: AnimatedBuilder(
          animation: widget.store,
          builder: (context, _) {
            final filtered = widget.store.rooms;
            return LayoutBuilder(
              builder: (context, available) => Stack(
                children: [
                  FlutterMap(
                    mapController: _controller,
                    options: MapOptions(
                      initialCenter: widget.focusRoom == null
                          ? widget.store.mapViewport == null
                                ? widget.store.searchPlace.point
                                : LatLng(
                                    widget.store.mapViewport!.latitude,
                                    widget.store.mapViewport!.longitude,
                                  )
                          : roomPoint(
                              widget.focusRoom!.latitude,
                              widget.focusRoom!.longitude,
                            ),
                      initialZoom: _zoom,
                      onPositionChanged: (camera, hasGesture) {
                        _bounds = camera.visibleBounds;
                        widget.store.rememberViewport(
                          MapViewport(
                            camera.center.latitude,
                            camera.center.longitude,
                            camera.zoom,
                          ),
                        );
                        if (hasGesture && !_pendingArea) {
                          setState(() => _pendingArea = true);
                        }
                        if ((camera.zoom - _zoom).abs() > .1) {
                          setState(() => _zoom = camera.zoom);
                        }
                      },
                    ),
                    children: [
                      ...osmBaseLayers(),
                      ..._searchOriginLayers(widget.store),
                      MarkerLayer(
                        markers: [
                          for (final group in groupMapRooms(filtered, _zoom))
                            Marker(
                              point: _groupCenter(group),
                              width: group.length > 1 ? 48 : 96,
                              height: 48,
                              child: AppTap(
                                label: group.length == 1
                                    ? group.first.title
                                    : null,
                                onTap: () => _selectGroup(group),
                                child: Center(
                                  child: group.length > 1
                                      ? _clusterPin(
                                          group.length,
                                          warning: group.any(
                                            (room) => room.environmentCount > 0,
                                          ),
                                        )
                                      : mapPin(
                                          selected:
                                              group.first.id ==
                                              widget.store.mapSelectedRoomId,
                                          label: group.first.price
                                              .split('/')
                                              .first,
                                          warning:
                                              group.first.environmentCount > 0,
                                        ),
                                ),
                              ),
                            ),
                          if (_myLocation != null)
                            Marker(
                              point: _myLocation!,
                              width: 36,
                              height: 36,
                              child: const Icon(
                                AppIcons.myLocationRounded,
                                color: AppPalette.blue,
                                size: 30,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                  if (_pendingArea)
                    Positioned(
                      top: 14,
                      left: 20,
                      right: 20,
                      child: Center(
                        child: _SearchMapAreaButton(
                          onPressed: () {
                            final bounds =
                                _bounds ?? _controller.camera.visibleBounds;
                            widget.store.setMapArea(_searchArea(bounds));
                            widget.store.loadPublicRooms();
                            setState(() {
                              _pendingArea = false;
                            });
                          },
                        ),
                      ),
                    ),
                  Positioned(
                    top: _pendingArea ? 72 : 14,
                    right: 16,
                    child: AppFloatingButton.small(
                      heroTag: 'mapLocation',
                      tooltip: 'Vị trí của tôi',
                      onPressed: _locating ? null : () => _locate(),
                      child: _locating
                          ? const Icon(
                              AppIcons.gpsFixedRounded,
                              color: AppColors.muted,
                            )
                          : const Icon(
                              AppIcons.myLocationRounded,
                              color: AppColors.surface,
                            ),
                    ),
                  ),
                  Positioned(
                    top: _pendingArea ? 130 : 72,
                    right: 16,
                    child: AppFloatingButton.small(
                      heroTag: 'mapFilters',
                      tooltip: 'Bộ lọc',
                      onPressed: () => showRoomFilters(context, widget.store),
                      child: const Icon(
                        AppIcons.tuneRounded,
                        color: AppColors.surface,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 60,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: math.max(0.0, available.maxHeight - 80),
                      ),
                      child: GlassPanel(
                        key: const ValueKey('map-results-overlay'),
                        padding: const EdgeInsets.all(14),
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _pendingArea
                                    ? 'Vùng đang xem khác vùng kết quả · ${filtered.length} phòng đã tải'
                                    : '${filtered.length} phòng trong kết quả hiện tại',
                                textAlign: TextAlign.center,
                                style: AppType.label,
                              ),
                              if (widget.store.hasMapArea)
                                AppTextButton(
                                  onPressed: widget.store.clearMapArea,
                                  child: const Text('Xóa vùng bản đồ'),
                                ),
                              for (final room in filtered.where(
                                (room) =>
                                    room.id == widget.store.mapSelectedRoomId,
                              ))
                                _RoomMapQuickView(
                                  room: room,
                                  onOpen: () => Navigator.push(
                                    context,
                                    CupertinoPageRoute(
                                      builder: (_) => RoomDetailScreen(
                                        room: room,
                                        store: widget.store,
                                      ),
                                    ),
                                  ),
                                  onClose: () => setState(
                                    () => widget.store.mapSelectedRoomId = null,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
