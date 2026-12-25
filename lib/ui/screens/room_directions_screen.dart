import 'dart:math' as math;

import '../kit.dart';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../models/room.dart';
import '../../services/road_route.dart';
import '../design_system.dart';
import '../map_location.dart';
import '../widgets/osm_map.dart';

void openRoomDirections(BuildContext context, Room room) => Navigator.push(
  context,
  CupertinoPageRoute(builder: (_) => RoomDirectionsScreen(room: room)),
);

class RoomDirectionsScreen extends StatefulWidget {
  const RoomDirectionsScreen({super.key, required this.room});
  final Room room;

  @override
  State<RoomDirectionsScreen> createState() => _RoomDirectionsScreenState();
}

class _RoomDirectionsScreenState extends State<RoomDirectionsScreen> {
  final MapController _controller = MapController();
  RoadRoute? _route;
  LatLng? _start;
  bool _loading = false;
  bool _mapReady = false;
  String? _error;

  LatLng get _destination =>
      roomPoint(widget.room.latitude, widget.room.longitude);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadRoute());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadRoute() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final start = await MapLocation.current(refresh: true);
      final route = await fetchRoadRoute(start, _destination);
      if (!mounted) return;
      setState(() {
        _start = start;
        _route = route;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => _fitRoute());
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _route = null;
        _error = error is FormatException
            ? error.message
            : error is MapLocationFailure
            ? error.message
            : 'Không tải được đường đi. Kiểm tra mạng rồi thử lại.';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _fitRoute() {
    if (!mounted || !_mapReady || _route == null || _start == null) return;
    _controller.fitCamera(
      CameraFit.bounds(
        bounds: LatLngBounds.fromPoints([
          _start!,
          _destination,
          ..._route!.points,
        ]),
        padding: const EdgeInsets.fromLTRB(36, 40, 36, 190),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AppPage(
    backgroundColor: AppColors.background,
    appBar: AppHeader(title: const Text('Chỉ đường trong ứng dụng')),
    body: Stack(
      children: [
        FlutterMap(
          mapController: _controller,
          options: MapOptions(
            initialCenter: _destination,
            initialZoom: 14,
            onMapReady: () {
              _mapReady = true;
              _fitRoute();
            },
          ),
          children: [
            ...osmBaseLayers(),
            if (_route != null)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: _route!.points,
                    color: AppColors.accent,
                    strokeWidth: 6,
                    borderColor: AppPalette.white,
                    borderStrokeWidth: 2,
                  ),
                ],
              ),
            MarkerLayer(
              markers: [
                if (_start != null)
                  Marker(
                    point: _start!,
                    width: 40,
                    height: 40,
                    child: const Icon(
                      AppIcons.myLocationRounded,
                      color: AppPalette.blue,
                      size: 34,
                    ),
                  ),
                Marker(
                  point: _destination,
                  width: 48,
                  height: 48,
                  child: Center(child: mapPin(selected: true)),
                ),
              ],
            ),
          ],
        ),
        Positioned(
          top: 14,
          right: 16,
          child: AppFloatingButton.small(
            heroTag: 'routeFit',
            tooltip: 'Xem toàn tuyến',
            onPressed: _route == null ? null : _fitRoute,
            child: const Icon(
              AppIcons.fitScreenRounded,
              color: AppColors.surface,
            ),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 58,
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * .38,
            ),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadii.card),
              boxShadow: AppShadows.card,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.room.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_loading)
                    const Row(
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: AppSpinner(strokeWidth: 2),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text('Đang tìm đường từ vị trí hiện tại...'),
                        ),
                      ],
                    )
                  else if (_error != null) ...[
                    Text(
                      _error!,
                      style: const TextStyle(color: AppColors.muted),
                    ),
                    AppTextButton.icon(
                      onPressed: _loadRoute,
                      icon: const Icon(AppIcons.refreshRounded),
                      label: const Text('Thử lại'),
                    ),
                  ] else if (_route != null) ...[
                    Text(
                      '${_distanceLabel(_route!.distanceMeters)} · '
                      'khoảng ${math.max(1, (_route!.durationSeconds / 60).ceil())} phút đi ô tô',
                      style: const TextStyle(
                        color: AppColors.accent,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      'Tuyến đường tham khảo · OSRM / OpenStreetMap',
                      style: TextStyle(color: AppColors.muted, fontSize: 11),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: AppTextButton.icon(
                        onPressed: _loadRoute,
                        icon: const Icon(AppIcons.myLocationRounded, size: 18),
                        label: const Text('Cập nhật vị trí'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );

  static String _distanceLabel(double metres) => metres < 1000
      ? '${metres.round()} m'
      : '${(metres / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';
}
