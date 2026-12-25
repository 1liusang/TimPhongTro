import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../design_system.dart';
import '../kit.dart';
import 'osm_map.dart';

/// A non-pannable preview. Opening the picker is an explicit action so a
/// vertical drag over the map still scrolls the location form.
class SearchAreaPreview extends StatelessWidget {
  const SearchAreaPreview({
    super.key,
    required this.center,
    required this.radiusKm,
    required this.onPick,
  });

  final LatLng center;
  final double? radiusKm;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    // Keep one scale for the three presets so the radius visibly changes.
    final km = radiusKm ?? 3;
    final metresPerPixel = (math.max(5.0, km) / 64) * 1000;
    final equatorialResolution = 40075016.686 / 256;
    final atLatitude = equatorialResolution * math.cos(center.latitudeInRad);
    final zoom = (math.log(atLatitude / metresPerPixel) / math.ln2).clamp(
      1.0,
      16.0,
    );
    return SizedBox(
      height: 158,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AppTap(
            label: 'Đổi mốc trên bản đồ',
            onTap: onPick,
            child: ExcludeSemantics(
              child: IgnorePointer(
                child: FlutterMap(
                  key: ValueKey((center, zoom)),
                  options: MapOptions(
                    initialCenter: center,
                    initialZoom: zoom,
                    backgroundColor: AppColors.header,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.none,
                    ),
                  ),
                  children: [
                    osmTiles(),
                    if (radiusKm != null && km <= 20000)
                      CircleLayer(
                        circles: [
                          CircleMarker(
                            point: center,
                            radius: km * 1000,
                            useRadiusInMeter: true,
                            color: AppColors.accent.withValues(alpha: .16),
                            borderColor: AppColors.accent,
                            borderStrokeWidth: 2,
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
          const IgnorePointer(
            child: Center(
              child: Padding(
                padding: EdgeInsets.only(bottom: 31),
                child: _Pin(),
              ),
            ),
          ),
          Positioned(
            top: 10,
            left: 10,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.clearSurface,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: AppShadows.control,
                ),
                child: const Padding(
                  padding: EdgeInsets.all(7),
                  child: Icon(
                    CupertinoIcons.arrow_up_left_arrow_down_right,
                    size: 17,
                    color: AppColors.text,
                  ),
                ),
              ),
            ),
          ),
          osmAttribution(compact: true),
        ],
      ),
    );
  }
}

class _Pin extends StatelessWidget {
  const _Pin();

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      Icon(
        CupertinoIcons.placemark_fill,
        size: 48,
        color: AppColors.surface,
        shadows: AppShadows.control,
      ),
      const Icon(
        CupertinoIcons.placemark_fill,
        size: 41,
        color: AppColors.accent,
      ),
    ],
  );
}
