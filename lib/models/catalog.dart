class CatalogEntry {
  CatalogEntry.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      kind = json['kind'] as String,
      value = json['value'] as String,
      label = json['label'] as String,
      description = json['description'] as String? ?? '',
      address = json['address'] as String? ?? '',
      active = json['active'] as bool,
      position = json['position'] as int,
      revision = json['revision'] as int,
      latitude = (json['latitude'] as num?)?.toDouble(),
      longitude = (json['longitude'] as num?)?.toDouble();
  final String id, kind, value, label, description, address;
  final bool active;
  final int position, revision;
  final double? latitude, longitude;
}

const catalogKinds = {
  'roomTypes': 'Loại phòng',
  'amenities': 'Tiện nghi',
  'environment': 'Tiêu chí môi trường',
  'schools': 'Trường học',
};
const defaultCatalogLabels = {
  'roomTypes': {
    'Phòng trọ': 'Phòng trọ',
    'Căn hộ mini': 'Căn hộ mini',
    'Ký túc xá tư nhân': 'Ký túc xá tư nhân',
  },
  'amenities': {
    'Gác': 'Gác',
    'Máy lạnh': 'Máy lạnh',
    'Nội thất': 'Nội thất',
    'Bếp': 'Bếp',
    'Chỗ để xe': 'Chỗ để xe',
    'Nhà vệ sinh riêng': 'Nhà vệ sinh riêng',
    'Giờ giấc tự do': 'Giờ giấc tự do',
    'Không chung chủ': 'Không chung chủ',
    'Cho nuôi thú cưng': 'Cho nuôi thú cưng',
  },
  'environment': {
    'security': 'An ninh - trật tự',
    'flooding': 'Ngập úng - triều cường',
    'sanitation': 'Vệ sinh - môi trường',
    'noise': 'Tiếng ồn - cư dân',
    'infrastructure': 'Hạ tầng - tiện ích',
    'costs': 'Minh bạch chi phí - chủ trọ',
  },
  'schools': <String, String>{},
};
