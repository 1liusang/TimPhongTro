import 'package:latlong2/latlong.dart';

class SearchPlace {
  const SearchPlace(this.name, this.address, this.point);
  final String name, address;
  final LatLng point;
}

const defaultSearchAreaName = 'Đà Lạt';
const defaultSearchPoint = LatLng(11.9440, 108.4350);
const defaultSearchPlace = SearchPlace(
  defaultSearchAreaName,
  'Mốc mặc định tại Đà Lạt, Lâm Đồng',
  defaultSearchPoint,
);
