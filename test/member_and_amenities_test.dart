import 'package:doan/models/catalog.dart';
import 'package:doan/services/auth_repository.dart';
import 'package:doan/state/auth_store.dart';
import 'package:doan/state/interaction_store.dart';
import 'package:doan/state/listing_store.dart';
import 'package:doan/state/room_store.dart';
import 'package:doan/ui/auth_scope.dart';
import 'package:doan/ui/interaction_scope.dart';
import 'package:doan/ui/kit.dart';
import 'package:doan/ui/screens/roommate_screens.dart';
import 'package:doan/ui/screens/simple_screens.dart';
import 'package:doan/ui/widgets/amenity_grid.dart';
import 'package:doan/ui/widgets/member_header.dart';
import 'package:doan/ui/widgets/profile_avatar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/phone_viewport.dart';

void main() {
  test('avatar initials respect Vietnamese letters and extra spaces', () {
    expect(ProfileAvatar.initials('  Nguyễn  Thị   Ánh  '), 'NÁ');
    expect(ProfileAvatar.initials('Đức'), 'Đ');
    expect(ProfileAvatar.initials('  '), isEmpty);
  });

  testWidgets(
    'profile shows the account and opens the existing public profile editor',
    (tester) async {
      usePhoneViewport(tester);
      final api = BackendApi(
        client: MockClient((request) async {
          return http.Response(
            '{"profile":{"id":"fixture","name":"Profile","revision":1,"avatar":"","school":"","introduction":""}}',
            200,
          );
        }),
      );
      final auth = AuthStore(api)
        ..user = const AuthUser(
          id: 'fixture',
          name: 'Trần Minh Anh',
          phone: '0900000000',
          avatar: 'invalid!',
        );
      final rooms = RoomStore(initialRooms: []);
      final listings = ListingStore();
      final remote = InteractionStore(api, pollInterval: Duration.zero)
        ..userId = 'fixture';
      addTearDown(() {
        remote.dispose();
        rooms.dispose();
        listings.dispose();
        auth.dispose();
        api.close();
      });
      await tester.pumpWidget(
        CupertinoApp(
          home: AuthScope(
            store: auth,
            child: InteractionScope(
              store: remote,
              child: AppPage(
                body: ProfileScreen(store: rooms, listingStore: listings),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('TA'), findsOneWidget);
      expect(find.text('Trần Minh Anh'), findsOneWidget);
      expect(find.text('0900000000'), findsOneWidget);
      expect(find.text('Đăng xuất'), findsOneWidget);
      await tester.tap(find.text('Sửa hồ sơ'));
      await tester.pumpAndSettle();
      expect(find.byType(EditPublicProfileScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('profile card supports a long name at double text size', (
    tester,
  ) async {
    usePhoneViewport(tester);
    tester.view.physicalSize = const Size(320, 700);
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    const name = 'Nguyễn Hoàng Phương Anh';
    await tester.pumpWidget(
      CupertinoApp(
        home: AppPage(
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              MemberHeader(
                name: name,
                phone: '0900000000',
                avatar: '',
                onEdit: () {},
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.text(name)).bottom,
      lessThan(tester.getRect(find.text('0900000000')).top),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('nine amenities form three stable columns with matching gaps', (
    tester,
  ) async {
    usePhoneViewport(tester);
    tester.view.physicalSize = const Size(393, 835);
    final selected = <String>{};
    await tester.pumpWidget(
      CupertinoApp(
        home: AppPage(
          body: StatefulBuilder(
            builder: (context, update) => ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                AmenityGrid(
                  selected: selected,
                  onChanged: (key, checked) => update(() {
                    if (checked) {
                      selected.add(key);
                    } else {
                      selected.remove(key);
                    }
                  }),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Finder tile(String value) => find.byKey(ValueKey('amenity:$value'));
    List<Rect> cells() => defaultCatalogLabels['amenities']!.keys
        .map((key) => tester.getRect(tile(key)))
        .toList();
    final initial = cells();
    expect(initial, hasLength(9));
    for (final (i, cell) in initial.indexed) {
      expect(cell.width, closeTo(initial.first.width, .01));
      expect(cell.height, initial.first.height);
      expect(cell.height, greaterThanOrEqualTo(48));
      expect(cell.left, closeTo(initial[i % 3].left, .01));
      expect(cell.top, initial[(i ~/ 3) * 3].top);
      if (i % 3 > 0) expect(cell.left - initial[i - 1].right, closeTo(10, .01));
      if (i >= 3) expect(cell.top - initial[i - 3].bottom, closeTo(10, .01));
    }
    for (final label in [
      'Máy lạnh',
      'Cho nuôi thú cưng',
      'Nội thất',
      'Máy lạnh',
    ]) {
      await tester.tap(tile(label));
      await tester.pumpAndSettle();
      expect(cells(), orderedEquals(initial));
    }
    expect(selected, {'Nội thất', 'Cho nuôi thú cưng'});
    expect(find.text('2/9'), findsOneWidget);
    expect(
      find.byIcon(CupertinoIcons.check_mark_circled_solid),
      findsNWidgets(2),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'room-specific amenities remain visible with large text and locked selection',
    (tester) async {
      usePhoneViewport(tester);
      tester.view.physicalSize = const Size(320, 700);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      const extra = 'Ban công riêng có sân phơi đồ';
      await tester.pumpWidget(
        const CupertinoApp(
          home: AppPage(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(20),
              child: AmenityGrid(selected: {extra}, onChanged: null),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final cell = find.byKey(const ValueKey('amenity:$extra'));
      expect(find.text(extra), findsOneWidget);
      expect(
        tester.getRect(find.text(extra)).height,
        lessThan(tester.getRect(cell).height),
      );
      expect(tester.getSize(cell).width, 280);
      expect(tester.takeException(), isNull);
    },
  );
}
