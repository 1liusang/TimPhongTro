import 'support/phone_viewport.dart';

import 'dart:async';
import 'dart:convert';

import 'package:doan/models/catalog.dart';
import 'package:doan/services/auth_repository.dart';
import 'package:doan/services/public_room_repository.dart';
import 'package:doan/state/catalog_store.dart';
import 'package:doan/state/room_store.dart';
import 'package:doan/state/statistics_store.dart';
import 'package:doan/ui/catalog_scope.dart';
import 'package:doan/ui/screens/catalog_admin_screens.dart';
import 'package:doan/ui/screens/search_area_screen.dart';
import 'package:doan/ui/screens/statistics_screen.dart';
import 'package:doan/ui/widgets/room_type_picker.dart';
import 'package:doan/ui/kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';

import 'interactions_test.dart' show jsonResponse;
import 'listing_test.dart' show completeListing;

Map<String, dynamic> entry(
  String kind,
  String value,
  String label, {
  bool active = true,
}) => {
  'id': value,
  'kind': kind,
  'value': value,
  'label': label,
  'active': active,
  'description': '',
  'address': kind == 'schools' ? 'Địa chỉ thử nghiệm' : '',
  'latitude': kind == 'schools' ? 10.9 : null,
  'longitude': kind == 'schools' ? 106.8 : null,
  'position': 0,
  'revision': 1,
};
Map<String, dynamic> groups(String kind, List<Map<String, dynamic>> entries) =>
    {
      'groups': {
        for (final key in catalogKinds.keys) key: key == kind ? entries : [],
      },
    };
Future<void> scrollTo(WidgetTester tester, Finder target, double delta) async {
  await tester.scrollUntilVisible(
    target,
    delta,
    scrollable: find
        .descendant(
          of: find.byType(ListView).last,
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await Scrollable.ensureVisible(tester.element(target), alignment: 0.5);
  await tester.pumpAndSettle();
}

Map<String, dynamic> stats(int days, {bool empty = false}) => {
  'generatedAt': '2026-12-09T12:00:00Z',
  'timezone': 'UTC',
  'days': days,
  'totals': {
    'users': 3,
    'activeUsers': 2,
    'lockedUsers': 1,
    'administrators': 1,
    'listings': 2,
    'publicListings': 1,
    'conversations': 2,
    'messages': 3,
    'appointments': 1,
    'roommateRequests': 0,
    'environmentReports': 0,
    'chatReports': 0,
    'savedRooms': 1,
  },
  'activity': {
    'users': empty ? 0 : 1,
    'messages': empty ? 0 : 3,
    'appointments': empty ? 0 : 1,
    'environmentReports': 0,
    'roommateRequests': 0,
  },
  'listingStatuses': {'approved': 1, 'draft': 1},
  'appointmentStatuses': {'pending': 1},
  'environmentStatuses': {},
  'usersWithoutJoinDate': 2,
  'daily': [
    for (var i = 0; i < days; i++)
      {
        'date': DateTime.utc(2026, 12, 9)
            .subtract(Duration(days: days - 1 - i))
            .toIso8601String()
            .substring(0, 10),
        'users': !empty && i == days - 1 ? 1 : 0,
        'messages': !empty && i == days - 1 ? 3 : 0,
        'appointments': !empty && i == days - 1 ? 1 : 0,
        'environmentReports': 0,
      },
  ],
};

void main() {
  testWidgets(
    'school form validates coordinates confirms save and reuses retry id',
    (tester) async {
      usePhoneViewport(tester);
      var fail = true;
      final requests = <Map>[];
      final api = BackendApi(
        client: MockClient((r) async {
          final data = jsonDecode(r.body) as Map;
          requests.add(data);
          if (fail) {
            return jsonResponse({'error': 'Lưu danh mục thất bại'}, 500);
          }
          return jsonResponse({
            'entry': {
              ...Map<String, dynamic>.from(data),
              'id': 'school',
              'value': 'school-stable',
              'revision': 1,
            },
          });
        }),
      );
      final store = CatalogStore(api, admin: true);
      await tester.pumpWidget(
        CupertinoApp(
          home: Builder(
            builder: (context) => AppPage(
              body: AppTextButton(
                onPressed: () => Navigator.push(
                  context,
                  CupertinoPageRoute(
                    builder: (_) =>
                        CatalogEntryFormScreen(store: store, kind: 'schools'),
                  ),
                ),
                child: const Text('Mở danh mục'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Mở danh mục'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(AppFormField, 'Tên hiển thị'),
        'Trường thử nghiệm',
      );
      await scrollTo(
        tester,
        find.widgetWithText(AppFormField, 'Địa chỉ trường'),
        180,
      );
      await tester.enterText(
        find.widgetWithText(AppFormField, 'Địa chỉ trường'),
        'Địa chỉ thử nghiệm',
      );
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await scrollTo(tester, find.text('Lưu danh mục'), 180);
      await tester.tap(find.text('Lưu danh mục'));
      await tester.pumpAndSettle();
      expect(requests, isEmpty);
      expect(find.text('Nhập tọa độ hợp lệ.'), findsNWidgets(2));
      await scrollTo(tester, find.widgetWithText(AppFormField, 'Vĩ độ'), -120);
      await tester.enterText(
        find.widgetWithText(AppFormField, 'Vĩ độ'),
        '10,9',
      );
      await tester.enterText(
        find.widgetWithText(AppFormField, 'Kinh độ'),
        '106,8',
      );
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await scrollTo(tester, find.text('Lưu danh mục'), 160);
      await tester.tap(find.text('Lưu danh mục'));
      await tester.pumpAndSettle();
      expect(requests, isEmpty);
      await tester.tap(find.text('Xác nhận lưu'));
      await tester.pumpAndSettle();
      expect(find.text('Lưu danh mục thất bại'), findsOneWidget);
      fail = false;
      await scrollTo(tester, find.text('Lưu danh mục'), 100);
      await tester.tap(find.text('Lưu danh mục'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xác nhận lưu'));
      await tester.pumpAndSettle();
      expect(requests[0]['clientId'], requests[1]['clientId']);
      expect(requests[1]['latitude'], 10.9);
      expect(requests[1]['longitude'], 106.8);
      expect(find.text('Mở danh mục'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      store.dispose();
      api.close();
    },
  );

  testWidgets(
    'dynamic room type labels can change without changing selected value or filtering',
    (tester) async {
      usePhoneViewport(tester);
      var label = 'Studio sinh viên';
      final api = BackendApi(
        client: MockClient(
          (r) async => jsonResponse(
            groups('roomTypes', [
              entry('roomTypes', 'stable-studio', label),
              entry('roomTypes', 'retired', 'Loại ngừng dùng', active: false),
            ]),
          ),
        ),
      );
      final catalog = CatalogStore(api);
      await catalog.load();
      var value = 'Phòng trọ';
      await tester.pumpWidget(
        CupertinoApp(
          builder: (_, child) => CatalogScope(store: catalog, child: child!),
          home: StatefulBuilder(
            builder: (context, update) => AppPage(
              body: RoomTypePicker(
                value: value,
                onChanged: (v) => update(() => value = v),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(RoomTypePicker));
      await tester.pumpAndSettle();
      expect(find.text('Loại ngừng dùng'), findsNothing);
      await tester.tap(find.text('Studio sinh viên'));
      await tester.pumpAndSettle();
      expect(value, 'stable-studio');
      label = 'Studio đổi tên';
      await catalog.load();
      await tester.pumpAndSettle();
      expect(find.text('Studio đổi tên'), findsOneWidget);
      final json = completeListing().toJson();
      (json['fields'] as Map)['roomType'] = value;
      final rooms = RoomStore(
        initialRooms: [PublicRoomRepository.fromJson(json)],
      )..selectFilter(value);
      expect(rooms.rooms, hasLength(1));
      await tester.pumpWidget(const SizedBox());
      rooms.dispose();
      catalog.dispose();
      api.close();
    },
  );

  testWidgets(
    'catalog school chooses exact coordinates only after area confirmation',
    (tester) async {
      usePhoneViewport(tester);
      final api = BackendApi(
        client: MockClient(
          (r) async => jsonResponse(
            groups('schools', [
              entry('schools', 'school', 'Trường trong danh mục thử'),
            ]),
          ),
        ),
      );
      final catalog = CatalogStore(api);
      await catalog.load();
      final rooms = RoomStore();
      final original = rooms.searchPlace;
      await tester.pumpWidget(
        CupertinoApp(
          builder: (_, child) => CatalogScope(store: catalog, child: child!),
          home: Builder(
            builder: (context) => AppPage(
              body: AppTextButton(
                onPressed: () => Navigator.push(
                  context,
                  CupertinoPageRoute(
                    builder: (_) => SearchAreaScreen(store: rooms),
                  ),
                ),
                child: const Text('Mở khu vực'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Mở khu vực'));
      await tester.pumpAndSettle();
      await scrollTo(tester, find.text('Trường trong danh mục thử'), 180);
      await tester.tap(find.text('Trường trong danh mục thử'));
      await tester.pumpAndSettle();
      expect(rooms.searchPlace, original);
      await tester.tap(find.text('Xác nhận khu vực'));
      await tester.pumpAndSettle();
      expect(rooms.searchPlace.point, const LatLng(10.9, 106.8));
      expect(rooms.searchPlace.name, 'Trường trong danh mục thử');
      await tester.pumpWidget(const SizedBox());
      rooms.dispose();
      catalog.dispose();
      api.close();
    },
  );

  testWidgets(
    'statistics period and chart metric use returned data with honest empty state',
    (tester) async {
      usePhoneViewport(tester);
      var empty = false;
      final periods = <int>[];
      final api = BackendApi(
        client: MockClient((r) async {
          final days = int.parse(r.url.queryParameters['days']!);
          periods.add(days);
          return jsonResponse(stats(days, empty: empty));
        }),
      );
      await tester.pumpWidget(
        CupertinoApp(home: AdminStatisticsScreen(api: api)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Số liệu hiện tại'), findsOneWidget);
      await scrollTo(tester, find.widgetWithText(AppChip, '7 ngày'), 300);
      await tester.tap(find.widgetWithText(AppChip, '7 ngày'));
      await tester.pumpAndSettle();
      expect(periods, [30, 7]);
      await scrollTo(tester, find.widgetWithText(AppChip, 'Lịch hẹn'), 150);
      await tester.tap(find.widgetWithText(AppChip, 'Lịch hẹn'));
      await tester.pumpAndSettle();
      await scrollTo(tester, find.text('Cao nhất: 1 / ngày'), 120);
      expect(find.text('Cao nhất: 1 / ngày'), findsOneWidget);
      empty = true;
      await tester.tap(find.byTooltip('Tải lại thống kê'));
      await tester.pumpAndSettle();
      await scrollTo(
        tester,
        find.text('Chưa có hoạt động trong khoảng thời gian này.'),
        120,
      );
      expect(
        find.text('Chưa có hoạt động trong khoảng thời gian này.'),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
      api.close();
    },
  );

  test('late privileged catalog and statistics responses cannot restore old-session data', () async {
    final pendingCatalog = Completer<http.Response>();
    final api = BackendApi(client: MockClient((r) => pendingCatalog.future))
      ..token = 'old';
    final catalog = CatalogStore(api, admin: true);
    final loading = catalog.load();
    api.token = 'new';
    pendingCatalog.complete(
      jsonResponse(
        groups('roomTypes', [entry('roomTypes', 'private', 'Loại thử')]),
      ),
    );
    await loading;
    expect(catalog.groups, isEmpty);
    expect(catalog.active, isFalse);
    catalog.dispose();
    api.close();
    final pendingStats = Completer<http.Response>();
    final secondApi = BackendApi(client: MockClient((r) => pendingStats.future))
      ..token = 'old';
    final store = StatisticsStore(secondApi);
    final load = store.load();
    secondApi.token = 'new';
    pendingStats.complete(jsonResponse(stats(30)));
    await load;
    expect(store.statistics, isNull);
    expect(store.active, isFalse);
    store.dispose();
    secondApi.close();
  });
}
