import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../models/search_place.dart';

import '../data/mock_rooms.dart';
import '../models/room.dart';
import '../models/appointment.dart';
import '../models/chat_message.dart';
import '../services/public_room_repository.dart';
import '../services/saved_room_repository.dart';

enum RoomSort { newest, priceLow, priceHigh, nearest }

const roomSearchTypes = [
  'Tất cả',
  'Cho thuê',
  'Phòng trọ',
  'Ở ghép',
  'Căn hộ mini',
  'Ký túc xá tư nhân',
];

class MapSearchArea {
  const MapSearchArea({
    required this.south,
    required this.west,
    required this.north,
    required this.east,
  });

  final double south, west, north, east;

  bool contains(Room room) =>
      room.latitude >= south &&
      room.latitude <= north &&
      room.longitude >= west &&
      room.longitude <= east;
}

class MapViewport {
  const MapViewport(this.latitude, this.longitude, this.zoom);
  final double latitude, longitude, zoom;
}

class RoomStore extends ChangeNotifier {
  RoomStore({this.repository, this.savedRepository, List<Room>? initialRooms})
    : _allRooms = List.of(initialRooms ?? mockRooms);
  final PublicRoomRepository? repository;
  final SavedRoomRepository? savedRepository;
  List<Room> _allRooms;
  List<Room> get allRooms => List.unmodifiable(_allRooms);
  bool isAvailable(Room room) =>
      repository == null || _allRooms.any((item) => item.id == room.id);
  bool loading = false;
  String? error;
  bool _disposed = false;
  bool _reloadRequested = false;

  Future<void> loadPublicRooms() async {
    if (repository == null) return;
    if (loading) {
      _reloadRequested = true;
      return;
    }
    loading = true;
    error = null;
    notifyListeners();
    try {
      final rooms = await repository!.load();
      if (!_disposed) _allRooms = rooms;
    } catch (_) {
      if (!_disposed) {
        error = 'Không tải được danh sách phòng. Vui lòng thử lại.';
      }
    } finally {
      loading = false;
      if (!_disposed) notifyListeners();
      if (_reloadRequested && !_disposed) {
        _reloadRequested = false;
        await loadPublicRooms();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void clearPersonalData() {
    _savedSession++;
    _savedLoad = null;
    _savedReady = false;
    savedError = null;
    _savedEntries.clear();
    _pendingSaves.clear();
    _savedIds.clear();
    appointments.clear();
    _roomChats.clear();
    notifyListeners();
  }

  final Set<String> _savedIds = {'p2'};
  final Map<String, SavedRoom> _savedEntries = {};
  final Set<String> _pendingSaves = {};
  int _savedSession = 0;
  Future<void>? _savedLoad;
  bool _savedReady = false;
  bool get savedLoading => _savedLoad != null;
  String? savedError;
  String selectedFilter = 'Tất cả';
  String query = '';
  double? maxPriceMillions;
  double? maxDistanceKm;
  double? minArea;
  DateTime? moveInBy;
  int? minAvailableSlots;
  final Set<String> selectedAmenities = {};
  RoomSort sort = RoomSort.newest;
  MapSearchArea? mapArea;
  MapViewport? mapViewport;
  String? mapSelectedRoomId;
  int mapViewportRevision = 0;
  SearchPlace searchPlace = defaultSearchPlace;
  final List<SearchPlace> recentPlaces = [];

  void resetSearchSession() {
    query = '';
    sort = RoomSort.newest;
    clearFilters();
    setSearchPlace(defaultSearchPlace, 3);
    recentPlaces.clear();
  }

  double distanceKm(Room room, {SearchPlace? origin}) =>
      const Distance(roundResult: false).as(
        LengthUnit.Kilometer,
        (origin ?? searchPlace).point,
        LatLng(room.latitude, room.longitude),
      );

  String distanceLabel(Room room, {bool compact = false}) {
    final km = distanceKm(room).toStringAsFixed(1).replaceAll('.', ',');
    return compact
        ? '$km km tới ${searchPlace.name}'
        : '$km km đường thẳng tới ${searchPlace.name}';
  }

  void setSearchPlace(SearchPlace place, double radiusKm) {
    if (!radiusKm.isFinite ||
        radiusKm <= 0 ||
        !place.point.latitude.isFinite ||
        !place.point.longitude.isFinite ||
        place.point.latitude.abs() > 90 ||
        place.point.longitude.abs() > 180) {
      throw ArgumentError('Vị trí hoặc bán kính không hợp lệ.');
    }
    searchPlace = place;
    maxDistanceKm = radiusKm;
    recentPlaces.removeWhere(
      (entry) =>
          entry.name == place.name &&
          entry.point.latitude == place.point.latitude &&
          entry.point.longitude == place.point.longitude,
    );
    recentPlaces.insert(0, place);
    if (recentPlaces.length > 5) recentPlaces.removeLast();
    mapArea = null;
    mapSelectedRoomId = null;
    mapViewport = MapViewport(
      place.point.latitude,
      place.point.longitude,
      radiusKm <= 1
          ? 15
          : radiusKm <= 5
          ? 13
          : 11,
    );
    mapViewportRevision++;
    notifyListeners();
  }

  bool get hasMapArea => mapArea != null;

  bool get hasFilters =>
      selectedFilter != 'Tất cả' ||
      maxPriceMillions != null ||
      maxDistanceKm != null ||
      minArea != null ||
      moveInBy != null ||
      minAvailableSlots != null ||
      selectedAmenities.isNotEmpty ||
      mapArea != null;

  /// The draft in the filter sheet and the committed feed use one predicate.
  Iterable<Room> matchingRooms({
    required String type,
    required double? maxPrice,
    required double? maxDistance,
    required Set<String> amenities,
    double? minimumArea,
    DateTime? latestMoveIn,
    int? minimumSlots,
    SearchPlace? draftPlace,
  }) {
    final normalizedQuery = normalizeSearchText(query);
    return _allRooms.where((room) {
      if (type == 'Cho thuê' && room.isShared) return false;
      // Committing a new origin clears the viewport filter in setSearchPlace.
      if (draftPlace == null && mapArea != null && !mapArea!.contains(room)) {
        return false;
      }
      if (type != 'Tất cả' && type != 'Cho thuê' && room.type != type) {
        return false;
      }
      if (normalizedQuery.isNotEmpty &&
          !normalizeSearchText(
            [
              room.title,
              room.address,
              room.description,
              room.type,
              ...room.amenities,
            ].join(' '),
          ).contains(normalizedQuery)) {
        return false;
      }
      if (maxPrice != null && _numberIn(room.price) > maxPrice) {
        return false;
      }
      if (maxDistance != null &&
          distanceKm(room, origin: draftPlace) > maxDistance) {
        return false;
      }
      if (minimumArea case final minimum?) {
        final area = _numberIn(room.area);
        if (!area.isFinite || area < minimum) return false;
      }
      if (latestMoveIn case final latest?) {
        final available = DateTime.tryParse(room.availableDate);
        if (available == null || available.isAfter(latest)) return false;
      }
      if (type == 'Ở ghép' && minimumSlots != null) {
        if (!room.isShared || (room.availableSlots ?? 0) < minimumSlots) {
          return false;
        }
      }
      if (amenities.isEmpty) return true;
      final availableAmenities = room.amenities.map(_standardAmenity).toSet();
      return amenities.every(
        (amenity) => availableAmenities.contains(_standardAmenity(amenity)),
      );
    });
  }

  static final _vietnameseLetters = <String, String>{
    for (final group in const [
      'aàáạảãâầấậẩẫăằắặẳẵ',
      'eèéẹẻẽêềếệểễ',
      'iìíịỉĩ',
      'oòóọỏõôồốộổỗơờớợởỡ',
      'uùúụủũưừứựửữ',
      'yỳýỵỷỹ',
      'dđ',
    ])
      for (final letter in group.split('')) letter: group[0],
  };
  static final _nonAscii = RegExp(r'[^\x00-\x7F]');
  static final _spaces = RegExp(r'\s+');
  static String normalizeSearchText(String text) => text
      .trim()
      .toLowerCase()
      .replaceAllMapped(_nonAscii, (m) => _vietnameseLetters[m[0]] ?? m[0]!)
      .replaceAll(_spaces, ' ');

  Iterable<Room> _filteredRooms({SearchPlace? draftPlace, double? radiusKm}) =>
      matchingRooms(
        type: selectedFilter,
        maxPrice: maxPriceMillions,
        maxDistance: radiusKm ?? maxDistanceKm,
        draftPlace: draftPlace,
        amenities: selectedAmenities,
        minimumArea: minArea,
        latestMoveIn: moveInBy,
        minimumSlots: minAvailableSlots,
      );

  int countAt(SearchPlace place, double radiusKm) =>
      _filteredRooms(draftPlace: place, radiusKm: radiusKm).length;

  List<Room> get rooms {
    final results = _filteredRooms().toList();
    switch (sort) {
      case RoomSort.newest:
        break;
      case RoomSort.priceLow:
        results.sort(
          (a, b) => _numberIn(a.price).compareTo(_numberIn(b.price)),
        );
        break;
      case RoomSort.priceHigh:
        results.sort(
          (a, b) => _numberIn(b.price).compareTo(_numberIn(a.price)),
        );
        break;
      case RoomSort.nearest:
        results.sort((a, b) => distanceKm(a).compareTo(distanceKm(b)));
        break;
    }
    return results;
  }

  static double _numberIn(String value) {
    final match = RegExp(r'\d+(?:[.,]\d+)?').firstMatch(value);
    return double.tryParse(match?.group(0)?.replaceAll(',', '.') ?? '') ??
        double.infinity;
  }

  static String _standardAmenity(String value) => switch (value) {
    'WC riêng' => 'Nhà vệ sinh riêng',
    'Bãi xe' => 'Chỗ để xe',
    'Giờ tự do' => 'Giờ giấc tự do',
    _ => value,
  };

  List<Room> get savedRooms =>
      _allRooms.where((room) => _savedIds.contains(room.id)).toList();
  List<SavedRoom> get savedEntries => savedRepository != null
      ? _savedEntries.values.toList()
      : [
          for (final room in savedRooms)
            SavedRoom(
              id: room.id,
              title: room.title,
              shared: room.isShared,
              status: 'approved',
              room: room,
            ),
        ];
  bool isSaved(Room room) => savedRepository != null
      ? _savedEntries.containsKey(room.id)
      : _savedIds.contains(room.id);

  Future<void> loadSavedRooms() {
    if (savedRepository == null || _pendingSaves.isNotEmpty) {
      return Future.value();
    }
    if (_savedLoad != null) return _savedLoad!;
    final load = _loadSavedRooms(_savedSession);
    _savedLoad = load;
    notifyListeners();
    return load;
  }

  Future<void> _loadSavedRooms(int session) async {
    try {
      final entries = await savedRepository!.load();
      if (_disposed || session != _savedSession) return;
      _savedEntries
        ..clear()
        ..addEntries(entries.map((entry) => MapEntry(entry.id, entry)));
      _savedReady = true;
      savedError = null;
    } catch (_) {
      if (!_disposed && session == _savedSession) {
        savedError = 'Không tải được tin đã lưu. Vui lòng thử lại.';
      }
    } finally {
      if (!_disposed && session == _savedSession) {
        _savedLoad = null;
        notifyListeners();
      }
    }
  }

  Future<String?> toggleSaved(Room room) async {
    if (savedRepository == null) {
      if (!_savedIds.add(room.id)) _savedIds.remove(room.id);
      notifyListeners();
      return null;
    }
    return _setSaved(room.id, toggle: true);
  }

  Future<String?> removeSaved(String roomId) =>
      _setSaved(roomId, toggle: false);

  Future<String?> _setSaved(String id, {required bool toggle}) async {
    final session = _savedSession;
    final load = _savedLoad ?? (!_savedReady ? loadSavedRooms() : null);
    if (!_pendingSaves.add(id)) return null;
    try {
      if (load != null) await load;
      if (_disposed || session != _savedSession) return null;
      if (!_savedReady) return savedError;
      final entry = await savedRepository!.setSaved(
        id,
        toggle && !_savedEntries.containsKey(id),
      );
      if (_disposed || session != _savedSession) return null;
      if (entry == null) {
        _savedEntries.remove(id);
      } else {
        _savedEntries[id] = entry;
      }
    } catch (error) {
      if (!_disposed && session == _savedSession) return error.toString();
    } finally {
      if (!_disposed && session == _savedSession) {
        _pendingSaves.remove(id);
        notifyListeners();
      }
    }
    return null;
  }

  void setQuery(String value) {
    query = value;
    notifyListeners();
  }

  void selectFilter(String value) {
    selectedFilter = value;
    if (value != 'Ở ghép') minAvailableSlots = null;
    notifyListeners();
  }

  void applyFilters({
    required String type,
    required double? maxPrice,
    required double? maxDistance,
    required Set<String> amenities,
    double? minimumArea,
    DateTime? latestMoveIn,
    int? minimumSlots,
  }) {
    selectedFilter = type;
    maxPriceMillions = maxPrice;
    maxDistanceKm = maxDistance;
    minArea = minimumArea;
    moveInBy = latestMoveIn;
    minAvailableSlots = type == 'Ở ghép' ? minimumSlots : null;
    selectedAmenities
      ..clear()
      ..addAll(amenities);
    notifyListeners();
  }

  void clearFilters() {
    selectedFilter = 'Tất cả';
    maxPriceMillions = null;
    maxDistanceKm = null;
    minArea = null;
    moveInBy = null;
    minAvailableSlots = null;
    selectedAmenities.clear();
    mapArea = null;
    notifyListeners();
  }

  void setMapArea(MapSearchArea area) {
    mapArea = area;
    notifyListeners();
  }

  void clearMapArea() {
    mapArea = null;
    notifyListeners();
  }

  void rememberViewport(MapViewport viewport) {
    mapViewport = viewport;
  }

  void commitViewport() {
    mapViewportRevision++;
    notifyListeners();
  }

  void setSort(RoomSort value) {
    sort = value;
    notifyListeners();
  }

  final List<Appointment> appointments = [
    Appointment(
      id: 'apt_init',
      roomId: 'p2',
      roomTitle: 'Căn hộ mini gần trường',
      roomAddress: 'Khu gần trường tại Đà Lạt · vị trí minh họa',
      roomPrice: '3.2 tr/th',
      dateTime: DateTime.now().add(const Duration(days: 1)),
      timeSlot: 'Chiều (14:30 - 16:30)',
      phone: '0912 345 678',
      note: 'Xem phòng sau giờ làm',
      status: AppointmentStatus.pending,
    ),
  ];

  void bookAppointment(Appointment appointment) {
    appointments.insert(0, appointment);
    notifyListeners();
  }

  void cancelAppointment(String id) {
    final idx = appointments.indexWhere((a) => a.id == id);
    if (idx != -1) {
      appointments[idx].status = AppointmentStatus.cancelled;
      notifyListeners();
    }
  }

  final Map<String, List<ChatMessage>> _roomChats = {
    'p2': [
      const ChatMessage(
        id: 'c1',
        roomId: 'p2',
        senderName: 'Chị Hương · Chủ trọ',
        text: 'Chào em, phòng 3.2 tr vẫn còn nhé!',
        time: '10:15',
        isMe: false,
      ),
      const ChatMessage(
        id: 'c2',
        roomId: 'p2',
        senderName: 'Tôi',
        text: 'Dạ phòng có gác và máy lạnh không chị?',
        time: '10:20',
        isMe: true,
      ),
      const ChatMessage(
        id: 'c3',
        roomId: 'p2',
        senderName: 'Chị Hương · Chủ trọ',
        text: 'Có đầy đủ em nhé, điện 3.5k/kWh, nước 100k/người.',
        time: '10:22',
        isMe: false,
      ),
    ],
  };

  List<ChatMessage> getMessages(String roomId) {
    return _roomChats.putIfAbsent(
      roomId,
      () => [
        ChatMessage(
          id: 'init_host',
          roomId: roomId,
          senderName: 'Chủ trọ',
          text: 'Xin chào! Bạn quan tâm phòng này cứ nhắn mình nhé.',
          time: 'Hôm nay',
          isMe: false,
        ),
      ],
    );
  }

  void sendMessage(String roomId, String text, {bool isMe = true}) {
    final list = getMessages(roomId);
    final now = DateTime.now();
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    list.add(
      ChatMessage(
        id: 'msg_${DateTime.now().millisecondsSinceEpoch}',
        roomId: roomId,
        senderName: isMe ? 'Tôi' : 'Chủ trọ',
        text: text,
        time: timeStr,
        isMe: isMe,
      ),
    );
    notifyListeners();
  }
}
