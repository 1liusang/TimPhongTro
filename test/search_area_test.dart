import 'dart:convert';

import 'package:doan/ui/kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:doan/models/search_place.dart';
import 'package:doan/services/place_search.dart';
import 'package:doan/state/room_store.dart';
import 'package:doan/ui/screens/search_area_screen.dart';

class TestPlaceSearch extends PlaceSearch {
  @override
  Future<List<SearchPlace>> search(String query, {http.Client? client}) async =>
      [
        const SearchPlace(
          'Trường thử nghiệm',
          'Địa chỉ thử nghiệm',
          LatLng(11.94, 108.44),
        ),
      ];
}

void main() {
  test(
    'place search decodes longitude and latitude in the correct order',
    () async {
      final client = MockClient((request) async {
        expect(request.url.queryParameters['q'], 'trường');
        return http.Response(
          jsonEncode({
            'features': [
              {
                'properties': {'name': 'Trường', 'city': 'Đà Lạt'},
                'geometry': {
                  'coordinates': [108.44, 11.94],
                },
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      final places = await PlaceSearch().search('trường', client: client);
      expect(places.single.point, const LatLng(11.94, 108.44));
      client.close();
    },
  );

  testWidgets('place and custom radius apply only after confirmation', (
    tester,
  ) async {
    final store = RoomStore();
    await tester.pumpWidget(
      CupertinoApp(
        home: Builder(
          builder: (context) => AppPage(
            body: AppTextButton(
              onPressed: () => Navigator.push(
                context,
                CupertinoPageRoute(
                  builder: (_) => SearchAreaScreen(
                    store: store,
                    placeSearch: TestPlaceSearch(),
                  ),
                ),
              ),
              child: const Text('Mở'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Mở'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(AppField).first, 'trường');
    await tester.tap(find.byTooltip('Tìm địa điểm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trường thử nghiệm'));
    await tester.pumpAndSettle();
    expect(store.searchPlace, defaultSearchPlace);
    await tester.tap(find.text('Tùy chỉnh'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(AppFormField), '0');
    await tester.tap(find.text('Xác nhận khu vực'));
    await tester.pumpAndSettle();
    expect(find.text('Nhập bán kính lớn hơn 0.'), findsOneWidget);
    await tester.enterText(find.byType(AppFormField), '2,5');
    await tester.tap(find.text('Xác nhận khu vực'));
    await tester.pumpAndSettle();
    expect(store.searchPlace.name, 'Trường thử nghiệm');
    expect(store.maxDistanceKm, 2.5);
    await tester.tap(find.text('Mở'));
    await tester.pumpAndSettle();
    expect(find.text('Trường thử nghiệm'), findsWidgets);
    await tester.tap(find.byTooltip('Quay lại').first);
    await tester.pumpAndSettle();
    expect(store.maxDistanceKm, 2.5);
    store.dispose();
  });
}
