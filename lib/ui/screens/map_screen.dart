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

class RoomMapPreview extends StatefulWidget {
  const RoomMapPreview({
    super.key,
    required this.rooms,
    required this.onRoomTap,
    this.initialViewport,
    this.onViewportChanged,
    required this.onSearchArea,
    required this.store,
  });
  final List<Room> rooms;
  final ValueChanged<Room> onRoomTap;
  final MapViewport? initialViewport;
  final ValueChanged<MapViewport>? onViewportChanged;
  final ValueChanged<MapSearchArea> onSearchArea;
  final RoomStore store;

  @override
  State<RoomMapPreview> createState() => _RoomMapPreviewState();
}

class _RoomMapPreviewState extends State<RoomMapPreview> {
  final MapController _controller = MapController();
  bool _locating = false;
  bool _pendingArea = false;
  double _zoom = 13.2;
  LatLng? _myLocation = MapLocation.lastKnownPoint;

  @override
  void initState() {
    super.initState();
    _zoom = widget.initialViewport?.zoom ?? 13.2;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final point = await MapLocation.current(refresh: true);
      if (!mounted) return;
      setState(() {
        _myLocation = point;
        _pendingArea = true;
      });
      _controller.move(point, 13.8);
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
  Widget build(BuildContext context) => Container(
    height: (MediaQuery.sizeOf(context).height * 0.52).clamp(360.0, 500.0),
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(24),
      boxShadow: AppShadows.card,
    ),
    child: Stack(
      children: [
        FlutterMap(
          mapController: _controller,
          options: MapOptions(
            initialCenter: widget.initialViewport == null
                ? widget.store.searchPlace.point
                : LatLng(
                    widget.initialViewport!.latitude,
                    widget.initialViewport!.longitude,
                  ),
            initialZoom:
                widget.initialViewport?.zoom ??
                (_myLocation == null ? 13.2 : 14.5),
            keepAlive: true,
            onPositionChanged: (camera, hasGesture) {
              widget.onViewportChanged?.call(
                MapViewport(
                  camera.center.latitude,
                  camera.center.longitude,
                  camera.zoom,
                ),
              );
              if (camera.zoom.floor() != _zoom.floor() ||
                  (hasGesture && !_pendingArea)) {
                setState(() {
                  _zoom = camera.zoom;
                  if (hasGesture) _pendingArea = true;
                });
              }
            },
          ),
          children: [
            ...osmBaseLayers(),
            ..._searchOriginLayers(widget.store),
            MarkerLayer(
              markers: [
                for (final group in _groupRooms(widget.rooms, _zoom))
                  Marker(
                    point: _groupCenter(group),
                    width: group.length > 1 ? 46 : 86,
                    height: group.length > 1 ? 46 : 38,
                    child: GestureDetector(
                      onTap: () {
                        if (group.length == 1) {
                          setState(
                            () =>
                                widget.store.mapSelectedRoomId = group.first.id,
                          );
                        } else {
                          _controller.move(_groupCenter(group), _zoom + 2);
                          setState(() => _pendingArea = true);
                        }
                      },
                      child: Center(
                        child: group.length == 1
                            ? mapPin(
                                label: group.first.price.split('/').first,
                                selected:
                                    group.first.id ==
                                    widget.store.mapSelectedRoomId,
                                warning: group.first.environmentCount > 0,
                              )
                            : _clusterPin(
                                group.length,
                                warning: group.any(
                                  (room) => room.environmentCount > 0,
                                ),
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
                      size: 28,
                    ),
                  ),
              ],
            ),
          ],
        ),
        if (_pendingArea)
          Positioned(
            top: 10,
            left: 8,
            right: 58,
            child: Align(
              alignment: Alignment.topCenter,
              child: _SearchMapAreaButton(
                onPressed: () {
                  widget.onSearchArea(
                    _searchArea(_controller.camera.visibleBounds),
                  );
                  setState(() => _pendingArea = false);
                },
              ),
            ),
          ),
        for (final room in widget.rooms.where(
          (room) => room.id == widget.store.mapSelectedRoomId,
        ))
          Positioned(
            bottom: 60,
            left: 10,
            right: 10,
            child: _RoomMapQuickView(
              room: room,
              onOpen: () => widget.onRoomTap(room),
              onClose: () =>
                  setState(() => widget.store.mapSelectedRoomId = null),
            ),
          ),
        Positioned(
          top: 10,
          right: 10,
          child: AppFloatingButton.small(
            heroTag: 'previewLocation',
            onPressed: _locating ? null : () => _locate(),
            child: _locating
                ? const Icon(AppIcons.gpsFixedRounded, color: AppColors.muted)
                : const Icon(
                    AppIcons.myLocationRounded,
                    color: AppColors.accent,
                  ),
          ),
        ),
      ],
    ),
  );
}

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
    this.frosted = true,
  });
  final Room room;
  final VoidCallback onOpen, onClose;
  final bool frosted;

  @override
  Widget build(BuildContext context) {
    final content = AppListRow(
      onTap: onOpen,
      leading: SizedBox(
        width: 54,
        height: 54,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: RoomPhoto(roomId: room.id, photos: room.photos),
        ),
      ),
      title: Text(room.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('${room.price} · ${room.area}\n${room.address}'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (EnvironmentScope.of(context) case final environment?)
            AppIconButton(
              tooltip: 'Gửi phản ánh môi trường',
              onPressed: () =>
                  openEnvironmentReport(context, environment, room),
              icon: const Icon(AppIcons.reportOutlined),
            ),
          AppIconButton(
            tooltip: 'Đóng xem nhanh',
            onPressed: onClose,
            icon: const Icon(AppIcons.close),
          ),
        ],
      ),
    );
    return frosted ? GlassPanel(child: content) : content;
  }
}

List<List<Room>> _groupRooms(List<Room> rooms, double zoom) {
  if (zoom >= 15) return rooms.map((room) => [room]).toList();
  final threshold = .004 * math.pow(2, 13.5 - zoom);
  final groups = <List<Room>>[];
  for (final room in rooms) {
    final nearby = groups.where((group) {
      final center = _groupCenter(group);
      return (room.latitude - center.latitude).abs() < threshold &&
          (room.longitude - center.longitude).abs() < threshold;
    });
    if (nearby.isEmpty) {
      groups.add([room]);
    } else {
      nearby.first.add(room);
    }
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
        color: AppColors.accent,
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
                        if (camera.zoom.floor() != _zoom.floor()) {
                          setState(() => _zoom = camera.zoom);
                        }
                      },
                    ),
                    children: [
                      ...osmBaseLayers(),
                      ..._searchOriginLayers(widget.store),
                      MarkerLayer(
                        markers: [
                          for (final group in _groupRooms(filtered, _zoom))
                            Marker(
                              point: _groupCenter(group),
                              width: group.length > 1 ? 48 : 96,
                              height: group.length > 1 ? 48 : 40,
                              child: GestureDetector(
                                onTap: () {
                                  if (group.length > 1) {
                                    _controller.move(
                                      _groupCenter(group),
                                      _zoom + 2,
                                    );
                                    setState(() {
                                      _pendingArea = true;
                                    });
                                  } else {
                                    setState(
                                      () => widget.store.mapSelectedRoomId =
                                          group.first.id,
                                    );
                                  }
                                },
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
                      onPressed: _locating ? null : () => _locate(),
                      child: _locating
                          ? const Icon(
                              AppIcons.gpsFixedRounded,
                              color: AppColors.muted,
                            )
                          : const Icon(
                              AppIcons.myLocationRounded,
                              color: AppColors.accent,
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
                        color: AppColors.accent,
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
                                  frosted: false,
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
