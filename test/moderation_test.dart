import 'support/phone_viewport.dart';

import 'dart:convert';

import 'package:doan/services/auth_repository.dart';
import 'package:doan/services/public_room_repository.dart';
import 'package:doan/state/auth_store.dart';
import 'package:doan/state/room_store.dart';
import 'package:doan/ui/app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'listing_test.dart' show completeListing;

http.Response response(Map<String, dynamic> data, [int status = 200]) =>
    http.Response(
      jsonEncode(data),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Future<TroTotApp> adminApp({
  required Future<http.Response> Function(http.Request) handler,
  String role = 'admin',
}) async {
  final api = BackendApi(
    client: MockClient((request) async {
      if (request.url.path == '/auth/login') {
        return response({
          'token': 'admin-token',
          'user': {
            'id': 'admin',
            'name': 'Quản trị',
            'phone': '0900000000',
            'role': role,
          },
        });
      }
      return handler(request);
    }),
  );
  final auth = AuthStore(api);
  await auth.login('0900000000', 'password123');
  return TroTotApp(api: api, authStore: auth);
}

void main() {
  for (final role in ['user', 'admin']) {
    testWidgets('mobile shows only personal tools for a $role session', (
      tester,
    ) async {
      usePhoneViewport(tester);
      final paths = <String>[];
      await tester.pumpWidget(
        await adminApp(
          role: role,
          handler: (req) async {
            paths.add(req.url.path);
            return response({'rooms': [], 'listings': []});
          },
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Cá nhân'));
      await tester.pumpAndSettle();
      expect(find.text('Quản trị • Duyệt tin đăng'), findsNothing);
      expect(find.textContaining('Quản trị •'), findsNothing);
      expect(find.text('Đăng xuất'), findsOneWidget);
      expect(paths.where((p) => p.startsWith('/admin/')), isEmpty);
    });
  }

  test('public rooms share one data source for filtering and map coordinates; missing costs stay unknown', () async {
    final listing = completeListing();
    final api = BackendApi(
      client: MockClient(
        (_) async => response({
          'rooms': [listing.toJson()],
        }),
      ),
    );
    final store = RoomStore(
      repository: PublicRoomRepository(api),
      initialRooms: const [],
    );
    await store.loadPublicRooms();
    expect(store.rooms.single.latitude, 10.8);
    expect(store.rooms.single.photos, listing.photos);
    expect(store.rooms.single.costs.electricity, isNull);
    store.setQuery('không tồn tại');
    expect(store.rooms, isEmpty);
    store.setQuery('');
    store.setMapArea(
      const MapSearchArea(south: 10.7, north: 10.9, west: 106.6, east: 106.8),
    );
    expect(store.rooms.single.id, listing.id);
    store.dispose();
    api.close();
  });

  test(
    'failed public refresh keeps the last loaded rooms and exposes retry state',
    () async {
      var fail = false;
      final api = BackendApi(
        client: MockClient(
          (_) async => fail
              ? response({'error': 'offline'}, 503)
              : response({
                  'rooms': [completeListing().toJson()],
                }),
        ),
      );
      final store = RoomStore(
        repository: PublicRoomRepository(api),
        initialRooms: const [],
      );
      await store.loadPublicRooms();
      fail = true;
      await store.loadPublicRooms();
      expect(store.rooms, hasLength(1));
      expect(store.error, isNotNull);
      expect(store.loading, isFalse);
      store.dispose();
      api.close();
    },
  );
}
