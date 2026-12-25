enum ListingStatus {
  draft,
  pending,
  approved,
  changesRequested,
  hidden,
  closed,
}

extension ListingStatusLabel on ListingStatus {
  String get label => switch (this) {
    ListingStatus.draft => 'Bản nháp',
    ListingStatus.pending => 'Chờ duyệt',
    ListingStatus.approved => 'Đang hiển thị',
    ListingStatus.changesRequested => 'Cần chỉnh sửa',
    ListingStatus.hidden => 'Tạm ẩn',
    ListingStatus.closed => 'Đã đóng',
  };
}

/// A private listing under preparation. Pending listings are never public rooms.
class Listing {
  Listing({
    required this.id,
    Map<String, String>? fields,
    this.shared = false,
    this.latitude,
    this.longitude,
    List<String>? photos,
    List<String>? amenities,
    this.publicPhone = false,
    this.status = ListingStatus.draft,
    this.revision = 0,
    this.reviewReason = '',
    this.fromNhaTot = false,
  }) : fields = Map.of(fields ?? {}),
       photos = List.of(photos ?? []),
       amenities = List.of(amenities ?? []);

  final String id;
  final bool fromNhaTot;
  final Map<String, String> fields;
  bool shared, publicPhone;
  double? latitude, longitude;
  final List<String> photos, amenities;
  ListingStatus status;
  int revision;
  String reviewReason;

  String value(String key) => fields[key] ?? '';
  String get title =>
      value('title').isEmpty ? 'Tin chưa đặt tên' : value('title');
  String get priceUnit => fromNhaTot
      ? 'tháng'
      : shared
      ? 'người/tháng'
      : 'phòng/tháng';

  String? validateStep(int step) {
    bool missing(String key) => value(key).trim().isEmpty;
    bool positive(String key) {
      final number = double.tryParse(value(key));
      return number != null && number.isFinite && number > 0;
    }

    switch (step) {
      case 0:
        if (value('title').trim().length < 10) {
          return 'Tiêu đề cần ít nhất 10 ký tự.';
        }
        if (missing('address')) return 'Vui lòng nhập địa chỉ phòng.';
        if (latitude == null ||
            longitude == null ||
            !latitude!.isFinite ||
            !longitude!.isFinite ||
            latitude!.abs() > 90 ||
            longitude!.abs() > 180) {
          return 'Vui lòng chọn vị trí chính xác trên bản đồ.';
        }
        if (!positive('area')) return 'Diện tích phải lớn hơn 0 m².';
      case 1:
        if (!positive('price')) return 'Giá thuê phải lớn hơn 0 đồng.';
        for (final key in [
          'deposit',
          'electricity',
          'water',
          'internet',
          'parking',
          'service',
        ]) {
          final number = double.tryParse(value(key));
          if (!missing(key) &&
              (number == null || !number.isFinite || number < 0)) {
            return 'Chi phí phải là số không âm; để trống nếu chưa cung cấp.';
          }
        }
        if (DateTime.tryParse(value('availableDate')) == null) {
          return 'Vui lòng chọn ngày có thể chuyển vào.';
        }
        if (shared && (int.tryParse(value('slots')) ?? 0) < 1) {
          return 'Nhập số chỗ trống từ 1 trở lên.';
        }
      case 2:
        if (photos.isEmpty) return 'Vui lòng thêm ít nhất 1 ảnh phòng.';
        if (value('description').trim().length < 20) {
          return 'Mô tả cần ít nhất 20 ký tự.';
        }
        if (shared && (missing('roommates') || missing('sharingCosts'))) {
          return 'Vui lòng giới thiệu người đang ở và cách chia chi phí.';
        }
      case 3:
        if (missing('contactName')) return 'Vui lòng nhập tên liên hệ.';
        if (!RegExp(r'^0\d{9}$')
            .hasMatch(value('phone').replaceAll(RegExp(r'\s'), ''))) {
          return 'Số điện thoại cần 10 chữ số, bắt đầu bằng 0.';
        }
    }
    return null;
  }

  String? validate() {
    for (var step = 0; step < 4; step++) {
      final error = validateStep(step);
      if (error != null) return error;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'fields': fields,
    'shared': shared,
    'latitude': latitude,
    'longitude': longitude,
    'photos': photos,
    'amenities': amenities,
    'publicPhone': publicPhone,
    'status': status.name,
    'revision': revision,
    'reviewReason': reviewReason,
  };

  factory Listing.fromJson(Map<String, dynamic> json) => Listing(
    fromNhaTot: json['source'] is Map && json['source']['name'] == 'Nhà Tốt',
    id: json['id'] as String,
    fields: Map<String, String>.from(json['fields'] as Map),
    shared: json['shared'] as bool,
    latitude: (json['latitude'] as num?)?.toDouble(),
    longitude: (json['longitude'] as num?)?.toDouble(),
    photos: List<String>.from(json['photos'] as List),
    amenities: List<String>.from(json['amenities'] as List),
    publicPhone: json['publicPhone'] as bool,
    status: ListingStatus.values.byName(json['status'] as String),
    revision: json['revision'] as int? ?? 0,
    reviewReason: json['reviewReason'] as String? ?? '',
  );

  Listing copy() => Listing.fromJson(toJson());
}
