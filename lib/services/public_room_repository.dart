import '../models/room.dart';
import 'auth_repository.dart';

class PublicRoomRepository {
  PublicRoomRepository(this.api);
  final BackendApi api;

  Future<List<Room>> load() async {
    final data = await api.request('GET', '/rooms');
    return (data['rooms'] as List)
        .map((item) => fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  static Room fromJson(Map<String, dynamic> item) {
    final fields = Map<String, String>.from(item['fields'] as Map);
    final environment = Map<String, dynamic>.from(
      item['environment'] as Map? ?? {},
    );
    final shared = item['shared'] as bool;
    final latitude = (item['latitude'] as num).toDouble();
    final longitude = (item['longitude'] as num).toDouble();
    String? cost(String key, String unit) {
      final value = fields[key];
      if (value == null || value.isEmpty) return null;
      return value == '0' ? 'Miễn phí' : '$value đồng/$unit';
    }

    final millions = double.parse(fields['price']!) / 1000000;
    final source = item['source'];
    final link = source is Map && source['url'] is String
        ? Uri.tryParse(source['url'] as String)
        : null;
    final isNhaTot =
        link != null &&
        source is Map &&
        source['name'] == 'Nhà Tốt' &&
        item['ownerId'] == 'nhatot' &&
        item['id'] == 'nhatot:${source['id']}' &&
        link.pathSegments.lastOrNull == '${source['id']}.htm' &&
        link.scheme == 'https' &&
        link.authority == 'www.nhatot.com' &&
        !link.hasQuery &&
        !link.hasFragment &&
        RegExp(r'^/thue-phong-tro-[a-z0-9-]+/[0-9]+\.htm$').hasMatch(link.path);
    // Nhà Tốt supplies a monthly amount, including some dormitory ads
    // without a reliable distinction between a bed and a whole room.
    final unit = isNhaTot ? 'tháng' : (shared ? 'người/tháng' : 'phòng/tháng');
    return Room(
      id: item['id'] as String,
      ownerId: item['ownerId'] as String? ?? '',
      sourceUrl: isNhaTot ? link : null,
      title: fields['title']!,
      price: '${millions.toStringAsFixed(2).replaceAll('.', ',')} triệu/$unit',
      address: fields['address']!,
      distance: '',
      area: '${fields['area']} m²',
      imageColor: 0xFFFFF7D6,
      type: shared ? 'Ở ghép' : fields['roomType'] ?? 'Phòng trọ',
      description: fields['description']!,
      amenities: List<String>.from(item['amenities'] as List),
      latitude: latitude,
      longitude: longitude,
      isShared: shared,
      photos: List<String>.from(item['photos'] as List),
      contactName: fields['contactName'] ?? '',
      phone: fields['phone'],
      rules: fields['rules'] ?? '',
      availableDate: fields['availableDate'] ?? '',
      roommates: fields['roommates'] ?? '',
      sharingCosts: fields['sharingCosts'] ?? '',
      preferences: fields['preferences'] ?? '',
      availableSlots: int.tryParse(fields['slots'] ?? ''),
      environmentCount: environment['count'] as int? ?? 0,
      environmentSeverity: environment['severity'] as String? ?? '',
      environmentCategories: List<String>.from(
        environment['categories'] as List? ?? [],
      ),
      costs: RoomCosts(
        electricity: cost('electricity', 'kWh'),
        water: cost('water', 'người/tháng'),
        internet: cost('internet', 'phòng/tháng'),
        parking: cost('parking', 'xe/tháng'),
        service: cost('service', 'phòng/tháng'),
        deposit: fields['deposit']?.isNotEmpty == true
            ? '${fields['deposit']} đồng'
            : null,
      ),
    );
  }
}
