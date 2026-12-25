import 'package:flutter_test/flutter_test.dart';
import 'package:doan/state/room_store.dart';
import 'package:doan/ui/screens/map_screen.dart' show groupMapRooms;
import 'package:doan/data/mock_rooms.dart';
import 'package:doan/models/room.dart';
import 'package:doan/models/search_place.dart';
import 'package:latlong2/latlong.dart';

void main() {
  test('search accepts Vietnamese queries with or without accents', () {
    final store = RoomStore();
    store.setQuery('ĐÀ LẠT');
    final matching = store.rooms;
    expect(matching, isNotEmpty);
    store.setQuery(' da   lat ');
    expect(store.rooms, matching);
    store.setQuery('may lanh');
    expect(store.rooms.map((r) => r.id), contains('p1'));
  });

  test(
    'draft result counts and committed filters agree without side effects',
    () {
      final store = RoomStore()..setQuery('Da Lat');
      final before = store.rooms;
      final preview = store
          .matchingRooms(
            type: 'Phòng trọ',
            maxPrice: 3,
            maxDistance: null,
            amenities: {'Gác'},
          )
          .toList();
      expect(store.rooms, before);
      expect(store.selectedFilter, 'Tất cả');
      store.applyFilters(
        type: 'Phòng trọ',
        maxPrice: 3,
        maxDistance: null,
        amenities: {'Gác'},
      );
      expect(store.rooms, preview);
      expect(preview.map((room) => room.id), ['p1', 'p4', 'p8']);
    },
  );

  test('map clusters retain every listing including identical positions', () {
    final rooms = [...mockRooms, mockRooms.first];
    for (final zoom in [5.0, 13.0, 15.0, 18.0]) {
      final groups = groupMapRooms(rooms, zoom);
      expect(groups.expand((items) => items), unorderedEquals(rooms));
      expect(
        groups.where((items) => items.contains(mockRooms.first)),
        hasLength(1),
      );
    }
  });

  test('search combines with type and amenity filters', () {
    final store = RoomStore();
    store.setQuery('Đà Lạt');
    store.applyFilters(
      type: 'Phòng trọ',
      maxPrice: 3,
      maxDistance: null,
      amenities: {'Gác'},
    );
    expect(store.rooms.map((room) => room.id), ['p1', 'p4', 'p8']);
  });

  test('distance filter uses coordinates relative to default origin', () {
    final store = RoomStore();
    store.applyFilters(
      type: 'Tất cả',
      maxPrice: null,
      maxDistance: 1,
      amenities: {},
    );
    expect(store.rooms.map((room) => room.id), [
      'p1',
      'p2',
      'p3',
      'p4',
      'p5',
      'p9',
    ]);
  });

  test(
    'area preview matches confirmation without changing the active search',
    () {
      final store = RoomStore()..setQuery('Da Lat');
      addTearDown(store.dispose);
      store.applyFilters(
        type: 'Phòng trọ',
        maxPrice: 3,
        maxDistance: 5,
        amenities: {'Gác'},
      );
      const previous = MapSearchArea(
        south: 10,
        west: 106,
        north: 11,
        east: 107,
      );
      store.mapArea = previous;
      final room = mockRooms.first;
      final place = SearchPlace(
        room.title,
        room.address,
        LatLng(room.latitude, room.longitude),
      );
      final original = store.searchPlace;
      final count = store.countAt(place, .05);
      expect(count, greaterThan(0));
      expect(store.rooms, isEmpty);
      expect(store.mapArea, same(previous));
      expect(store.searchPlace, same(original));
      expect(store.recentPlaces, isEmpty);
      expect(store.maxDistanceKm, 5);
      store.setSearchPlace(place, .05);
      expect(store.rooms.length, count);
      expect(store.mapArea, isNull);
    },
  );

  test(
    'changing origin updates radius and sorting and retains other filters',
    () {
      final store = RoomStore();
      final target = mockRooms.firstWhere((room) => room.id == 'p5');
      store.query = 'Đà Lạt';
      store.mapArea = const MapSearchArea(
        south: 10,
        west: 106,
        north: 11,
        east: 107,
      );
      store.setSearchPlace(
        SearchPlace(
          'Trường mới',
          'Đà Lạt',
          LatLng(target.latitude, target.longitude),
        ),
        1.25,
      );
      expect(store.query, 'Đà Lạt');
      expect(store.mapArea, isNull);
      expect(store.maxDistanceKm, 1.25);
      expect(store.rooms.map((room) => room.id), contains('p5'));
      expect(store.rooms.map((room) => room.id), isNot(contains('p7')));
      expect(store.distanceKm(target), closeTo(0, 0.001));
      expect(
        store.distanceLabel(target),
        contains('đường thẳng tới Trường mới'),
      );
      store.setSort(RoomSort.nearest);
      final distances = store.rooms.map(store.distanceKm).toList();
      expect(distances, orderedEquals([...distances]..sort()));
      store.clearFilters();
      expect(store.searchPlace.name, 'Trường mới');
      expect(store.recentPlaces.single.name, 'Trường mới');
    },
  );

  test(
    'advanced filters combine area, availability, slots and legacy amenities',
    () {
      Room room(String id, String area, String date, int slots) => Room(
        id: id,
        title: id,
        price: '2 triệu/người/tháng',
        address: '',
        distance: '1 km',
        area: area,
        imageColor: 0,
        type: 'Ở ghép',
        description: '',
        amenities: const ['WC riêng', 'Cho nuôi thú cưng'],
        latitude: 0,
        longitude: 0,
        isShared: true,
        availableDate: date,
        availableSlots: slots,
      );
      final store = RoomStore(
        initialRooms: [
          room('phù hợp', '20 m²', '2026-12-31', 2),
          room('nhỏ', '19,5 m²', '2026-12-31', 2),
          room('muộn', '20 m²', '2027-01-02', 2),
          room('thiếu chỗ', '20 m²', '2026-12-31', 1),
          room('chưa rõ', '20 m²', '', 2),
        ],
      );
      store.applyFilters(
        type: 'Ở ghép',
        maxPrice: null,
        maxDistance: null,
        amenities: {'Nhà vệ sinh riêng', 'Cho nuôi thú cưng'},
        minimumArea: 20,
        latestMoveIn: DateTime(2026, 12, 31),
        minimumSlots: 2,
      );
      expect(store.rooms.map((room) => room.id), ['phù hợp']);
      store.clearFilters();
      expect(store.rooms.length, 5);
    },
  );

  test('clearing filters restores results while keeping the query', () {
    final store = RoomStore();
    store.setQuery('Đà Lạt');
    store.applyFilters(
      type: 'Ở ghép',
      maxPrice: .5,
      maxDistance: null,
      amenities: {},
    );
    expect(store.rooms, isEmpty);
    store.clearFilters();
    expect(store.query, 'Đà Lạt');
    expect(store.rooms.length, mockRooms.length);
  });

  test('map area applies to the same room results and clears on reset', () {
    final store = RoomStore();
    store.setMapArea(
      const MapSearchArea(
        south: 11.945,
        west: 108.4335,
        north: 11.947,
        east: 108.4375,
      ),
    );
    expect(store.rooms.map((room) => room.id), ['p2', 'p3']);
    store.selectFilter('Ở ghép');
    expect(store.rooms.map((room) => room.id), ['p3']);
    store.clearFilters();
    expect(store.rooms.length, mockRooms.length);
  });

  test('Da Lat test area contains every sample pin', () {
    final store = RoomStore();
    store.setMapArea(
      const MapSearchArea(
        south: 11.925,
        west: 108.420,
        north: 11.955,
        east: 108.455,
      ),
    );
    expect(
      store.rooms.map((room) => room.id),
      mockRooms.map((room) => room.id),
    );
  });
}
