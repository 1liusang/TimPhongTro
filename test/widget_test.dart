import 'support/phone_viewport.dart';

import 'package:doan/ui/kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:doan/ui/app.dart';
import 'package:doan/ui/screens/room_search_screen.dart';
import 'package:doan/state/room_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/authenticated_app.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets('room type, search and clear work with the combined search bar', (
    tester,
  ) async {
    usePhoneViewport(tester);
    final store = RoomStore();
    await tester.pumpWidget(TroTotApp(roomStore: store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Căn hộ mini').first);
    await tester.pumpAndSettle();
    expect(store.selectedFilter, 'Căn hộ mini');
    await tester.tap(find.text('Tên đường, khu vực, tiện nghi'));
    await tester.pumpAndSettle();
    expect(find.byType(RoomSearchScreen), findsOneWidget);
    await tester.enterText(find.byType(CupertinoTextField), 'trường');
    await tester.pumpAndSettle();
    expect(store.query, 'trường');
    await tester.tap(find.byTooltip('Xóa từ khóa'));
    await tester.pumpAndSettle();
    expect(store.query, isEmpty);
    expect(store.selectedFilter, 'Căn hộ mini');
    await tester.tap(find.byTooltip('Bộ lọc'));
    await tester.pumpAndSettle();
    expect(find.text('Bộ lọc phòng'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'previewing price filters leaves the list untouched until confirmed',
    (tester) async {
      usePhoneViewport(tester);
      final rooms = RoomStore();
      await tester.pumpWidget(TroTotApp(roomStore: rooms));
      await tester.pumpAndSettle();
      for (final commit in [false, true]) {
        await tester.tap(find.byTooltip('Bộ lọc'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('≤ 2,5 triệu'));
        await tester.pumpAndSettle();
        expect(rooms.maxPriceMillions, isNull);
        final count = rooms
            .matchingRooms(
              type: 'Tất cả',
              maxPrice: 2.5,
              maxDistance: null,
              amenities: {},
            )
            .length;
        expect(
          find.text('$count phòng phù hợp với lựa chọn này'),
          findsOneWidget,
        );
        if (commit) {
          await tester.tap(find.text('Áp dụng'));
        } else {
          await tester.binding.handlePopRoute();
        }
        await tester.pumpAndSettle();
        expect(rooms.maxPriceMillions, commit ? 2.5 : null);
      }
    },
  );

  testWidgets('shows the home map and room list', (tester) async {
    usePhoneViewport(tester);
    await tester.pumpWidget(TroTotApp(roomStore: RoomStore()));
    await tester.pumpAndSettle();

    expect(find.text('Đà Lạt'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Bản đồ khu vực'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Bản đồ khu vực'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Phòng phù hợp'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Phòng phù hợp'), findsOneWidget);
  });

  testWidgets('opens a room from the featured card', (tester) async {
    usePhoneViewport(tester);
    await tester.pumpWidget(TroTotApp(roomStore: RoomStore()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Phòng mới, ban công thoáng mát').first);
    await tester.pumpAndSettle();

    expect(find.text('Tiện nghi'), findsOneWidget);
    expect(find.text('Hẹn xem'), findsOneWidget);
  });

  testWidgets('saves a room and shows it in the saved tab', (tester) async {
    usePhoneViewport(tester);
    await tester.pumpWidget(await authenticatedApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(AppIcons.favoriteBorderRounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Đã lưu'));
    await tester.pumpAndSettle();

    expect(find.text('Phòng mới, ban công thoáng mát'), findsOneWidget);
  });

  testWidgets('opens the full OpenStreetMap screen', (tester) async {
    usePhoneViewport(tester);
    await tester.pumpWidget(TroTotApp(roomStore: RoomStore()));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Bản đồ khu vực'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Bản đồ khu vực'));
    await tester.pumpAndSettle();

    expect(find.text('Bản đồ phòng trọ'), findsOneWidget);
    expect(find.byTooltip('Bộ lọc'), findsOneWidget);
  });

  testWidgets('opens the location picker when posting', (tester) async {
    usePhoneViewport(tester);
    await tester.pumpWidget(await authenticatedApp());
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Đăng tin'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tạo tin mới'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Chọn vị trí chính xác trên bản đồ'),
      160,
      scrollable: find
          .descendant(
            of: find.byType(ListView).last,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await Scrollable.ensureVisible(
      tester.element(find.text('Chọn vị trí chính xác trên bản đồ')),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chọn vị trí chính xác trên bản đồ'));
    await tester.pumpAndSettle();

    expect(find.text('Chọn vị trí phòng'), findsOneWidget);
    expect(find.text('Chọn một vị trí'), findsOneWidget);
  });
}
