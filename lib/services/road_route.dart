import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

class RoadRoute {
  const RoadRoute({
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
  });

  final List<LatLng> points;
  final double distanceMeters;
  final double durationSeconds;
}

Uri roadRouteUrl(LatLng start, LatLng destination) => Uri.https(
  'router.project-osrm.org',
  '/route/v1/driving/${start.longitude},${start.latitude};'
      '${destination.longitude},${destination.latitude}',
  const {'overview': 'full', 'geometries': 'geojson', 'steps': 'false'},
);

Future<RoadRoute> fetchRoadRoute(
  LatLng start,
  LatLng destination, {
  http.Client? client,
}) async {
  final requestClient = client ?? http.Client();
  try {
    final response = await requestClient
        .get(
          roadRouteUrl(start, destination),
          headers: kIsWeb
              ? null
              : {'User-Agent': 'TroTot-StudentHousing/1.0 (com.example.doan)'},
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw const FormatException('Không tải được tuyến đường. Hãy thử lại.');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (data['code'] != 'Ok') {
      throw const FormatException('Không tìm thấy đường đi đến vị trí này.');
    }
    final routes = data['routes'] as List<dynamic>;
    if (routes.isEmpty) {
      throw const FormatException('Không tìm thấy đường đi đến vị trí này.');
    }
    final route = routes.first as Map<String, dynamic>;
    final geometry = route['geometry'] as Map<String, dynamic>;
    final coordinates = geometry['coordinates'] as List<dynamic>;
    final points = coordinates.map((value) {
      final pair = value as List<dynamic>;
      return LatLng((pair[1] as num).toDouble(), (pair[0] as num).toDouble());
    }).toList();
    if (points.length < 2) {
      throw const FormatException('Tuyến đường không có đủ dữ liệu.');
    }
    return RoadRoute(
      points: points,
      distanceMeters: (route['distance'] as num).toDouble(),
      durationSeconds: (route['duration'] as num).toDouble(),
    );
  } finally {
    if (client == null) requestClient.close();
  }
}
