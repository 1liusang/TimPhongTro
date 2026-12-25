import '../kit.dart';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../design_system.dart';
import '../map_location.dart';
import '../widgets/osm_map.dart';

class LocationPickerScreen extends StatefulWidget {
  const LocationPickerScreen({
    super.key,
    this.initialPoint,
    this.title = 'Chọn vị trí phòng',
    this.instruction = 'Chạm vào bản đồ để ghim vị trí phòng. Di chuyển và phóng to để chọn chính xác.',
  });
  final LatLng? initialPoint;
  final String title, instruction;

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  final MapController _controller = MapController();
  LatLng? _point;

  @override
  void initState() {
    super.initState();
    _point = widget.initialPoint;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _locate({bool silent = false, bool select = true}) async {
    try {
      final point = await MapLocation.current(refresh: !silent);
      if (!mounted) return;
      if (select) setState(() => _point = point);
      _controller.move(point, 16);
    } catch (error) {
      if (mounted && !silent) {
        AppMessenger.of(context)
            .showSnackBar(AppNotice(content: Text('$error')));
      }
    }
  }

  @override
  Widget build(BuildContext context) => AppPage(
    appBar: AppHeader(title: Text(widget.title)),
    body: Stack(
      children: [
        FlutterMap(
          mapController: _controller,
          options: MapOptions(
            initialCenter:
                _point ?? MapLocation.lastKnownPoint ?? defaultMapCenter,
            initialZoom: 15,
            onTap: (_, point) => setState(() => _point = point),
          ),
          children: [
            ...osmBaseLayers(),
            if (_point != null)
              MarkerLayer(
                markers: [
                  Marker(
                    point: _point!,
                    width: 45,
                    height: 48,
                    child: Center(child: mapPin(selected: true)),
                  ),
                ],
              ),
          ],
        ),
        Positioned(
          top: 16,
          left: 20,
          right: 20,
          child: Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              boxShadow: AppShadows.card,
            ),
            child: Text(widget.instruction, textAlign: TextAlign.center),
          ),
        ),
        Positioned(
          top: 92,
          right: 16,
          child: AppFloatingButton.small(
            heroTag: 'pickerLocation',
            tooltip: 'Vị trí của tôi',
            onPressed: _locate,
            child: const Icon(
              AppIcons.myLocationRounded,
              color: AppColors.surface,
            ),
          ),
        ),
      ],
    ),
    bottomNavigationBar: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        child: AppButton(
          onPressed: _point == null
              ? null
              : () => Navigator.pop(context, _point),
          style: AppButton.styleFrom(
            backgroundColor: AppColors.accent,
            minimumSize: const Size.fromHeight(50),
          ),
          child: Text(_point == null ? 'Chọn một vị trí' : 'Xác nhận vị trí'),
        ),
      ),
    ),
  );
}
