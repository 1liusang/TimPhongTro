import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:doan/services/road_route.dart';

void main() {
  const start = LatLng(11.9402, 108.4376);
  const destination = LatLng(11.9440, 108.4350);

  test('OSRM request uses longitude then latitude', () {
    final url = roadRouteUrl(start, destination);
    expect(url.host, 'router.project-osrm.org');
    expect(url.path, contains('108.4376,11.9402;108.435,11.944'));
    expect(url.queryParameters['geometries'], 'geojson');
  });

  test(
    'route response becomes map points in latitude-longitude order',
    () async {
      final client = MockClient(
        (request) async => http.Response(
          '{"code":"Ok","routes":[{"distance":750.0,"duration":180.0,'
          '"geometry":{"coordinates":[[108.4376,11.9402],'
          '[108.4360,11.9420],[108.4350,11.9440]]}}]}',
          200,
        ),
      );
      final route = await fetchRoadRoute(start, destination, client: client);
      expect(route.distanceMeters, 750);
      expect(route.durationSeconds, 180);
      expect(route.points.first, start);
      expect(route.points.last, destination);
      client.close();
    },
  );
}
