import 'support/phone_viewport.dart';

import 'dart:async';
import 'dart:convert';

import 'package:doan/services/auth_repository.dart';
import 'package:doan/state/preferences_store.dart';
import 'package:doan/state/room_store.dart';
import 'package:doan/ui/screens/preferences_screens.dart';
import 'package:doan/ui/kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response response(Map<String, dynamic> data, [int status = 200]) =>
    http.Response(
      jsonEncode(data),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Map<String, dynamic> needs() => {
  'name': 'Trường thử nghiệm',
  'address': 'Địa chỉ trường',
  'latitude': 10.8,
  'longitude': 106.7,
  'radiusKm': 5,
  'maxPriceMillions': 2.5,
  'need': 'shared',
  'moveDate': DateTime.now()
      .add(const Duration(days: 30))
      .toIso8601String()
      .substring(0, 10),
  'skipped': false,
};

void main() {
  test('saved needs apply to search; stale session response never changes new account', () async {
    final pending = Completer<http.Response>();
    var count = 0;
    final api = BackendApi(
      client: MockClient((r) async {
        if (++count == 1) return pending.future;
        return response({'preferences': null, 'revision': 0});
      }),
    );
    final rooms = RoomStore();
    final store = PreferencesStore(api, rooms);
    store.setSession('old');
    store.setSession('new');
    await Future<void>.delayed(Duration.zero);
    pending.complete(response({'preferences': needs(), 'revision': 1}));
    await Future<void>.delayed(Duration.zero);
    expect(store.needsSetup, isTrue);
    expect(rooms.maxPriceMillions, isNull);
    store.dispose();
    rooms.dispose();
    api.close();
  });

  test(
    'save applies location budget date and shared type only after success',
    () async {
      var fail = true;
      final api = BackendApi(
        client: MockClient((r) async {
          if (r.method == 'GET') {
            return response({'preferences': null, 'revision': 0});
          }
          if (fail) return response({'error': 'Lưu thất bại'}, 500);
          return response({
            'preferences': (jsonDecode(r.body) as Map)['preferences'],
            'revision': 1,
          });
        }),
      );
      final rooms = RoomStore();
      final store = PreferencesStore(api, rooms);
      await store.load();
      expect(await store.save(needs()), isFalse);
      expect(rooms.maxPriceMillions, isNull);
      fail = false;
      expect(await store.save(needs()), isTrue);
      expect(rooms.searchPlace.name, 'Trường thử nghiệm');
      expect(rooms.maxDistanceKm, 5);
      expect(rooms.maxPriceMillions, 2.5);
      expect(rooms.selectedFilter, 'Ở ghép');
      expect(rooms.moveInBy, isNotNull);
      expect(rooms.rooms.every((r) => r.isShared), isTrue);
      store.dispose();
      rooms.dispose();
      api.close();
    },
  );

  testWidgets(
    'first setup validates budget and skip persists without changing draft location',
    (tester) async {
      usePhoneViewport(tester);
      Map? saved;
      final api = BackendApi(
        client: MockClient((r) async {
          if (r.method == 'GET') {
            return response({'preferences': null, 'revision': 0});
          }
          saved = (jsonDecode(r.body) as Map)['preferences'] as Map;
          return response({'preferences': saved, 'revision': 1});
        }),
      );
      final rooms = RoomStore();
      final store = PreferencesStore(api, rooms);
      await store.load();
      await tester.pumpWidget(
        CupertinoApp(
          home: SearchPreferencesScreen(store: store, firstTime: true),
        ),
      );
      await tester.enterText(find.byType(AppFormField), '0');
      await tester.ensureVisible(find.text('Lưu và xem phòng phù hợp'));
      await tester.tap(find.text('Lưu và xem phòng phù hợp'));
      await tester.pumpAndSettle();
      expect(
        find.text('Nhập ngân sách từ 0,1 đến 1.000 triệu.'),
        findsOneWidget,
      );
      expect(saved, isNull);
      await tester.ensureVisible(find.text('Bỏ qua • tìm quanh Đà Lạt'));
      await tester.tap(find.text('Bỏ qua • tìm quanh Đà Lạt'));
      await tester.pumpAndSettle();
      expect(saved, {'skipped': true});
      expect(store.needsSetup, isFalse);
      expect(rooms.searchPlace.name, 'Đà Lạt');
      await tester.pumpWidget(const SizedBox());
      store.dispose();
      rooms.dispose();
      api.close();
    },
  );

  testWidgets(
    'notification switch failure keeps draft then retry saves each category',
    (tester) async {
      usePhoneViewport(tester);
      var fail = true;
      Map? saved;
      final defaults = {
        for (final key in [
          'listing',
          'appointment',
          'reminder',
          'roommate',
          'environment',
        ])
          key: true,
      };
      final api = BackendApi(
        client: MockClient((r) async {
          if (r.method == 'GET') {
            return response({'preferences': defaults, 'revision': 0});
          }
          saved = (jsonDecode(r.body) as Map)['preferences'] as Map;
          if (fail) return response({'error': 'Lưu thất bại'}, 500);
          return response({'preferences': saved, 'revision': 1});
        }),
      );
      await tester.pumpWidget(
        CupertinoApp(home: NotificationPreferencesScreen(api: api)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kết quả duyệt tin đăng'));
      await tester.pump();
      await tester.tap(find.text('Lưu cài đặt'));
      await tester.pumpAndSettle();
      expect(find.text('Lưu thất bại'), findsOneWidget);
      expect(
        tester.widget<AppToggleRow>(find.byType(AppToggleRow).first).value,
        isFalse,
      );
      fail = false;
      await tester.tap(find.text('Lưu cài đặt'));
      await tester.pumpAndSettle();
      expect(saved!['listing'], isFalse);
      expect(saved!['reminder'], isTrue);
      expect(find.text('Đã lưu cài đặt thông báo.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      api.close();
    },
  );
}
