import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../models/search_place.dart';

class PlaceSearch {
  Future<List<SearchPlace>> search(String query, {http.Client? client}) async {
    final requestClient = client ?? http.Client();
    try {
      final response = await requestClient
          .get(
            Uri.https('photon.komoot.io', '/api/', {
              'q': query.trim(),
              'limit': '10',
              'bbox': '102.0,8.0,110.0,24.0',
            }),
            headers: kIsWeb
                ? null
                : {'User-Agent': 'TroTot-StudentHousing/1.0'},
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw const FormatException(
          'Không tải được địa điểm. Vui lòng thử lại.',
        );
      }
      final data =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      return (data['features'] as List).map((feature) {
        final properties = feature['properties'] as Map;
        final coordinates = feature['geometry']['coordinates'] as List;
        final address =
            [
                  properties['housenumber'],
                  properties['street'],
                  properties['district'],
                  properties['city'],
                  properties['state'],
                  properties['country'],
                ]
                .whereType<String>()
                .where((text) => text.isNotEmpty)
                .toSet()
                .join(', ');
        return SearchPlace(
          properties['name'] as String? ??
              properties['street'] as String? ??
              address,
          address,
          LatLng(
            (coordinates[1] as num).toDouble(),
            (coordinates[0] as num).toDouble(),
          ),
        );
      }).toList();
    } finally {
      if (client == null) requestClient.close();
    }
  }
}
