class Room {
  const Room({
    required this.id,
    required this.title,
    required this.price,
    required this.address,
    required this.distance,
    required this.area,
    required this.imageColor,
    required this.type,
    required this.description,
    required this.amenities,
    required this.latitude,
    required this.longitude,
    this.costs = const RoomCosts(),
    this.isSponsored = false,
    this.isShared = false,
    this.photos = const [],
    this.contactName = '',
    this.ownerId = '',
    this.phone,
    this.sourceUrl,
    this.rules = '',
    this.availableDate = '',
    this.roommates = '',
    this.sharingCosts = '',
    this.preferences = '',
    this.availableSlots,
    this.environmentCount = 0,
    this.environmentSeverity = '',
    this.environmentCategories = const [],
  });
  final String id, title, price, address, distance, area, type, description;
  final int imageColor;
  final List<String> amenities;
  final double latitude, longitude;
  final RoomCosts costs;
  final bool isSponsored, isShared;
  final List<String> photos;
  final String contactName,
      rules,
      availableDate,
      roommates,
      sharingCosts,
      preferences;
  final String? phone;
  final Uri? sourceUrl;
  bool get fromNhaTot => sourceUrl != null;
  final String ownerId;
  final int? availableSlots;
  final int environmentCount;
  final String environmentSeverity;
  final List<String> environmentCategories;
}

class RoomCosts {
  const RoomCosts({
    this.electricity,
    this.water,
    this.internet,
    this.parking,
    this.service,
    this.deposit,
  });

  final String? electricity, water, internet, parking, service, deposit;
}
