import 'support/phone_viewport.dart';

import 'package:doan/data/mock_rooms.dart';
import 'package:doan/state/room_store.dart';
import 'package:doan/ui/screens/home_screen.dart';
import 'package:doan/ui/screens/room_detail_screen.dart';
import 'package:doan/ui/screens/room_photo_gallery_screen.dart';
import 'package:doan/ui/widgets/room_photo_strip.dart';
import 'package:doan/ui/kit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'swiping through a listing keeps its photo in detail and gallery',
    (tester) async {
      usePhoneViewport(tester);
      final room = mockRooms.first;
      final store = RoomStore(initialRooms: [room]);
      addTearDown(store.dispose);
      await tester.pumpWidget(
        CupertinoApp(
          home: ListView(
            children: [FeaturedRoomCard(room: room, store: store)],
          ),
        ),
      );
      await tester.pumpAndSettle();
      final strip = find.byType(RoomPhotoStrip);
      await tester.drag(strip, const Offset(-340, 0));
      await tester.pumpAndSettle();
      expect(find.byType(RoomDetailScreen), findsNothing);
      await tester.tap(strip);
      await tester.pumpAndSettle();
      expect(find.byType(RoomDetailScreen), findsOneWidget);
      expect(find.text('2/2'), findsOneWidget);
      await tester.tap(strip);
      await tester.pumpAndSettle();
      expect(find.byType(RoomPhotoGalleryScreen), findsOneWidget);
      expect(find.text('2/2'), findsOneWidget);
      await tester.drag(find.byType(PageView), const Offset(340, 0));
      await tester.pumpAndSettle();
      expect(find.text('1/2'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'gallery opens with two photos and updates its counter on swipe',
    (tester) async {
      usePhoneViewport(tester);
      await tester.pumpWidget(
        CupertinoApp(home: RoomPhotoGalleryScreen(room: mockRooms.first)),
      );

      expect(find.text('1/2'), findsOneWidget);
      await tester.drag(find.byType(PageView), const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(find.text('2/2'), findsOneWidget);
    },
  );
}
