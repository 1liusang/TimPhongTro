import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class MapLocationFailure implements Exception {
  const MapLocationFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

class MapLocation {
  MapLocation._();

  static LatLng? lastKnownPoint;
  static DateTime? _lastFixAt;

  static Future<LatLng> current({bool refresh = false}) async {
    if (!refresh &&
        lastKnownPoint != null &&
        _lastFixAt != null &&
        DateTime.now().difference(_lastFixAt!) < const Duration(minutes: 1)) {
      return lastKnownPoint!;
    }
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const MapLocationFailure('Hãy bật dịch vụ vị trí trên thiết bị.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw const MapLocationFailure('Chưa được cấp quyền vị trí.');
    }
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    );
    _lastFixAt = DateTime.now();
    return lastKnownPoint = LatLng(position.latitude, position.longitude);
  }
}
