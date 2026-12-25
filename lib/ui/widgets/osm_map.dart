import 'package:flutter/foundation.dart';

import '../kit.dart';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../design_system.dart';
import '../../models/search_place.dart';

const defaultMapCenter = defaultSearchPoint;
const osmTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

LatLng roomPoint(double latitude, double longitude) =>
    LatLng(latitude, longitude);

/// OSM's public tile service requires an identifiable app, caching and visible credit.
TileLayer osmTiles() => TileLayer(
  urlTemplate: osmTileUrl,
  userAgentPackageName: 'com.example.doan',
  tileProvider: NetworkTileProvider(
    headers: kIsWeb
        ? null
        : {'User-Agent': 'TroTot-StudentHousing/1.0 (com.example.doan)'},
  ),
);

List<Widget> osmBaseLayers() => [osmTiles(), osmAttribution()];

Widget osmAttribution({bool compact = false}) => Align(
  alignment: Alignment.bottomRight,
  child: SafeArea(
    top: false,
    bottom: false,
    child: AppTap(
      label: 'Bản quyền OpenStreetMap',
      onTap: () => launchUrl(
        Uri.parse('https://www.openstreetmap.org/copyright'),
        mode: LaunchMode.externalApplication,
      ),
      child: compact
          ? ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Align(
                widthFactor: 1,
                heightFactor: 1,
                alignment: Alignment.bottomRight,
                child: Container(
                  color: AppColors.clearSurface,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  child: const Text(
                    '© OpenStreetMap contributors',
                    style: TextStyle(fontSize: 10, color: AppColors.text),
                  ),
                ),
              ),
            )
          : Container(
              constraints: const BoxConstraints(minHeight: 48),
              height: 48,
              padding: const EdgeInsets.all(8),
              color: const Color(0xEFFFFFFF),
              alignment: Alignment.centerRight,
              width: 210,
              child: const Text(
                '© OpenStreetMap contributors',
                style: TextStyle(fontSize: 12, color: AppColors.text),
              ),
            ),
    ),
  ),
);

Widget mapPin({
  String? label,
  bool selected = false,
  bool warning = false,
}) => Semantics(
  label: warning ? 'Có phản ánh môi trường đã duyệt' : null,
  child: Container(
    padding: label == null
        ? const EdgeInsets.all(9)
        : const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: selected ? AppColors.accent : AppColors.surface,
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: AppColors.accent, width: selected ? 2 : 1),
      boxShadow: AppShadows.card,
    ),
    child: label == null
        ? Icon(
            warning ? AppIcons.warningAmberRounded : AppIcons.locationOnRounded,
            color: selected ? AppPalette.white : AppColors.accent,
            size: 22,
          )
        : FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (warning)
                  Padding(
                    padding: const EdgeInsets.only(right: 3),
                    child: Icon(
                      AppIcons.warningAmberRounded,
                      size: 14,
                      color: selected ? AppColors.surface : AppColors.warning,
                    ),
                  ),
                Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    color: selected ? AppPalette.white : AppColors.accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
  ),
);
