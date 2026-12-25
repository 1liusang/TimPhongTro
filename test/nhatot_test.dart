import 'package:doan/services/public_room_repository.dart';
import 'package:doan/state/room_store.dart';
import 'package:doan/ui/kit.dart';
import 'package:doan/ui/screens/home_screen.dart';
import 'package:doan/ui/screens/room_detail_screen.dart';
import 'package:doan/ui/widgets/room_card.dart';
import 'package:doan/ui/widgets/room_photo.dart';
import 'package:doan/ui/widgets/room_surface.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/phone_viewport.dart';

const sourceUrl =
    'https://www.nhatot.com/thue-phong-tro-thanh-pho-da-lat-lam-dong/12345.htm';

Map<String, dynamic> sample({String? url = sourceUrl}) => {
  'id': 'nhatot:12345',
  'ownerId': 'nhatot',
  'fields': {
    'title': 'Phòng cho thuê gần trường đại học',
    'price': '2500000',
    'area': '25',
    'address': 'Phường 6, Thành phố Đà Lạt, Lâm Đồng',
    'description': 'Xem thêm thông tin trên Nhà Tốt.',
  },
  'shared': false,
  'latitude': 11.95,
  'longitude': 108.43,
  'amenities': <String>[],
  'photos': <String>[],
  if (url != null) 'source': {'name': 'Nhà Tốt', 'id': '12345', 'url': url},
};

void main() {
  testWidgets('room cards use local areas instead of repeating the source', (
    tester,
  ) async {
    usePhoneViewport(tester);
    final room = PublicRoomRepository.fromJson(sample());
    final store = RoomStore(initialRooms: [room]);
    addTearDown(store.dispose);
    await tester.pumpWidget(
      CupertinoApp(
        home: ListView(
          children: [
            RoomCard(room: room, store: store),
            SizedBox(
              height: 300,
              child: FeaturedRoomCard(room: room, store: store),
            ),
          ],
        ),
      ),
    );
    expect(find.text('Phòng trọ · Phường 6'), findsNWidgets(2));
    final cards = find.byType(RoomSurface);
    expect(cards, findsNWidgets(2));
    for (final (card, compact) in [(cards.first, true), (cards.last, false)]) {
      final bounds = tester.getRect(card);
      for (final content in [
        find.byType(RoomPhoto),
        find.text(room.price),
        find.text(room.area),
        find.text(room.title),
        find.text('Phòng trọ · Phường 6'),
        find.text(store.distanceLabel(room, compact: compact)),
      ]) {
        final item = find.descendant(of: card, matching: content);
        expect(item, findsOneWidget);
        final rect = tester.getRect(item);
        expect(rect.intersect(bounds), rect, reason: 'Outside card: $item');
      }
    }
    expect(find.text('PHÒNG TRỌ · PHƯỜNG 6'), findsNothing);
    expect(find.text('NHÀ TỐT'), findsNothing);
    expect(find.text('Nhà Tốt'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'labels handle long addresses, missing wards and local listings',
    (tester) async {
      await tester.pumpWidget(const CupertinoApp(home: SizedBox()));
      final context = tester.element(find.byType(SizedBox).last);
      for (final entry in {
        'Đường Phan Đình Phùng, Phường 1, Thành phố Đà Lạt':
            'Phòng trọ · Phường 1',
        'Khu nhà ở, Phường Hiệp Bình Phước (Quận Thủ Đức cũ), TP.HCM':
            'Phòng trọ · Phường Hiệp Bình Phước',
        'Đường Lê Lợi, Quận 1, TP.HCM': 'Phòng trọ · Quận 1',
        'Đường Lê Lợi': 'Phòng trọ',
      }.entries) {
        final json = sample();
        json['fields']['address'] = entry.key;
        expect(
          roomCardLabel(context, PublicRoomRepository.fromJson(json)),
          entry.value,
        );
      }
      final local = PublicRoomRepository.fromJson(sample(url: null));
      expect(roomCardLabel(context, local), 'Phòng trọ');
    },
  );

  test('only HTTPS links to the correct room can be used as the source', () {
    final parsed = PublicRoomRepository.fromJson(sample());
    expect(parsed.fromNhaTot, isTrue);
    expect(parsed.sourceUrl.toString(), sourceUrl);
    expect(parsed.phone, isNull);
    expect(parsed.price, '2,50 triệu/tháng');
    expect(parsed.availableDate, isEmpty);
    for (final link in [
      sourceUrl.replaceFirst('https:', 'http:'),
      sourceUrl.replaceFirst('nhatot.com', 'nhatot.com.example.com'),
      sourceUrl.replaceFirst('12345.htm', '45678.htm'),
      'https://www.nhatot.com/other',
      null,
    ]) {
      expect(
        PublicRoomRepository.fromJson(sample(url: link)).sourceUrl,
        isNull,
      );
    }
  });

  testWidgets(
    'guest sees external contact instead of a local chat or booking',
    (tester) async {
      usePhoneViewport(tester);
      final room = PublicRoomRepository.fromJson(sample());
      final store = RoomStore(initialRooms: [room]);
      addTearDown(store.dispose);
      await tester.pumpWidget(
        CupertinoApp(
          home: RoomDetailScreen(room: room, store: store),
        ),
      );
      expect(find.text('Xem tin gốc trên Nhà Tốt'), findsOneWidget);
      expect(find.text('Nhắn tin'), findsNothing);
      expect(find.text('Hẹn xem'), findsNothing);
      expect(find.textContaining('Ngày vào ở:'), findsNothing);
      expect(find.textContaining('Nguồn Nhà Tốt'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
