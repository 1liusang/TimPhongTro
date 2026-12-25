import 'support/phone_viewport.dart';

import 'package:doan/data/mock_rooms.dart';
import 'package:doan/ui/screens/room_photo_gallery_screen.dart';
import 'package:doan/ui/kit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
