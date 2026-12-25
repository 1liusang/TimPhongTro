import 'support/phone_viewport.dart';

import 'dart:convert';

import 'package:doan/models/listing.dart';
import 'package:doan/models/search_place.dart';
import 'package:doan/services/auth_repository.dart';
import 'package:doan/services/public_room_repository.dart';
import 'package:doan/state/auth_store.dart';
import 'package:doan/state/room_store.dart';
import 'package:doan/ui/app.dart';
import 'package:doan/ui/kit.dart';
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
  testWidgets(
    'admin confirms approval, queue clears and published room appears on home',
    (tester) async {
      usePhoneViewport(tester);
      var approved = false;
      var reviews = 0;
      final listing = completeListing()
        ..latitude = defaultSearchPoint.latitude
        ..longitude = defaultSearchPoint.longitude
        ..status = ListingStatus.pending
        ..revision = 1;
      await tester.pumpWidget(
        await adminApp(
          handler: (request) async {
            switch (request.url.path) {
              case '/rooms':
                return response({
                  'rooms': approved ? [listing.toJson()] : [],
                });
              case '/listings':
                return response({'listings': []});
              case '/admin/listings':
                return response({
                  'listings': approved
                      ? []
                      : [
                          {
                            'ownerId': 'owner',
                            'ownerName': 'Chủ trọ',
                            'listing': listing.toJson(),
                          },
                        ],
                });
              case '/admin/review':
                final body = jsonDecode(request.body) as Map;
                expect(body['revision'], 1);
                expect(body['action'], 'approve');
                reviews++;
                approved = true;
                return response({'ok': true});
              default:
                return response({'ok': true});
            }
          },
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Cá nhân'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Quản trị • Duyệt tin đăng'));
      await tester.tap(find.text('Quản trị • Duyệt tin đăng'));
      await tester.pumpAndSettle();
      expect(find.text(listing.title), findsOneWidget);
      await tester.tap(find.widgetWithText(AppButton, 'Duyệt tin'));
      await tester.pumpAndSettle();
      expect(reviews, 0);
      await tester.tap(
        find.descendant(
          of: find.byType(AppDialog),
          matching: find.widgetWithText(AppButton, 'Duyệt tin'),
        ),
      );
      await tester.pumpAndSettle();
      expect(reviews, 1);
      expect(find.text('Không có tin chờ duyệt.'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Trang chủ'));
      await tester.pumpAndSettle();
      expect(find.text(listing.title), findsWidgets);
      expect(find.text('2,50 triệu/phòng/tháng'), findsWidgets);
    },
  );

  testWidgets(
    'request changes requires a reason and sends the displayed revision',
    (tester) async {
      usePhoneViewport(tester);
      var sent = false;
      final listing = completeListing()
        ..status = ListingStatus.pending
        ..revision = 7;
      await tester.pumpWidget(
        await adminApp(
          handler: (request) async {
            if (request.url.path == '/rooms') return response({'rooms': []});
            if (request.url.path == '/listings') {
              return response({'listings': []});
            }
            if (request.url.path == '/admin/review') {
              final body = jsonDecode(request.body) as Map;
              expect(body['reason'], 'Cần bổ sung ảnh phòng');
              expect(body['revision'], 7);
              sent = true;
              return response({'ok': true});
            }
            return response({
              'listings': sent
                  ? []
                  : [
                      {
                        'ownerId': 'owner',
                        'ownerName': 'Chủ trọ',
                        'listing': listing.toJson(),
                      },
                    ],
            });
          },
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Cá nhân'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Quản trị • Duyệt tin đăng'));
      await tester.tap(find.text('Quản trị • Duyệt tin đăng'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yêu cầu sửa'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gửi yêu cầu sửa'));
      await tester.pumpAndSettle();
      expect(sent, isFalse);
      expect(find.text('Vui lòng ghi rõ lý do.'), findsOneWidget);
      await tester.enterText(
        find.byType(AppFormField),
        'Cần bổ sung ảnh phòng',
      );
      await tester.tap(find.text('Gửi yêu cầu sửa'));
      await tester.pumpAndSettle();
      expect(sent, isTrue);
    },
  );

  testWidgets('standard accounts do not see moderation entry', (tester) async {
    usePhoneViewport(tester);
    await tester.pumpWidget(
      await adminApp(
        role: 'user',
        handler: (_) async => response({'rooms': [], 'listings': []}),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Cá nhân'));
    await tester.pumpAndSettle();
    expect(find.text('Quản trị • Duyệt tin đăng'), findsNothing);
  });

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
