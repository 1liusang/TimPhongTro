import 'support/phone_viewport.dart';

import 'package:doan/models/catalog.dart';
import 'package:doan/services/auth_repository.dart';
import 'package:doan/services/public_room_repository.dart';
import 'package:doan/state/catalog_store.dart';
import 'package:doan/state/room_store.dart';
import 'package:doan/ui/catalog_scope.dart';
import 'package:doan/ui/widgets/room_type_picker.dart';
import 'package:doan/ui/kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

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
void main() {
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
}
