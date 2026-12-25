import 'support/phone_viewport.dart';

import 'dart:async';
import 'dart:convert';

import 'package:doan/services/auth_repository.dart';
import 'package:doan/services/public_room_repository.dart';
import 'package:doan/state/interaction_store.dart';
import 'package:doan/state/viewing_slot_store.dart';
import 'package:doan/ui/screens/interaction_screens.dart';
import 'package:doan/ui/screens/viewing_slots_screen.dart';
import 'package:doan/ui/kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'interactions_test.dart' show jsonResponse;
import 'listing_test.dart' show completeListing;

Future<void> scrollTo(WidgetTester tester, Finder target, double delta) =>
    tester.scrollUntilVisible(
      target,
      delta,
      scrollable: find
          .descendant(
            of: find.byType(ListView).last,
            matching: find.byType(Scrollable),
          )
          .first,
    );

final start = DateTime.now()
    .add(const Duration(days: 3))
    .copyWith(second: 0, millisecond: 0, microsecond: 0);
Map<String, dynamic> slot({String status = 'active'}) => {
  'id': 'slot-1',
  'startsAt': start.toUtc().toIso8601String(),
  'endsAt': start.add(const Duration(hours: 1)).toUtc().toIso8601String(),
  'status': status,
  'revision': status == 'active' ? 1 : 2,
  'available': status == 'active',
};

void main() {
  testWidgets('owner publishes and withdraws only after confirmation', (
    tester,
  ) async {
    var published = false, withdrawn = false;
    final api = BackendApi(
      client: MockClient((r) async {
        if (r.method == 'GET') return jsonResponse({'slots': []});
        final data = jsonDecode(r.body) as Map;
        if (r.url.path.endsWith('/slot-1')) {
          expect(data['action'], 'withdraw');
          expect(data['revision'], 1);
          withdrawn = true;
          return jsonResponse({'slot': slot(status: 'withdrawn')});
        }
        published = true;
        return jsonResponse({'slot': slot()});
      }),
    );
    await tester.pumpWidget(
      CupertinoApp(
        home: ViewingSlotsScreen(
          api: api,
          listingId: 'room-1',
          title: 'Phòng thử nghiệm',
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thêm ngày giờ trống'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chọn ngày'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chọn giờ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kiểm tra và công bố'));
    await tester.pumpAndSettle();
    expect(published, isFalse);
    await tester.tap(find.widgetWithText(AppButton, 'Công bố'));
    await tester.pumpAndSettle();
    expect(published, isTrue);
    expect(find.text('Đang công bố'), findsOneWidget);
    await tester.tap(find.byTooltip('Ngừng công bố khung giờ'));
    await tester.pumpAndSettle();
    expect(withdrawn, isFalse);
    expect(
      find.textContaining('Yêu cầu đã gửi và lịch đã xác nhận vẫn được giữ'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(AppButton, 'Ngừng công bố'));
    await tester.pumpAndSettle();
    expect(withdrawn, isTrue);
    expect(find.text('Đã ngừng công bố'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    api.close();
  });

  testWidgets(
    'selected published slot is sent with exact id revision and time only on submit',
    (tester) async {
      usePhoneViewport(tester);
      Map? body;
      final api = BackendApi(
        client: MockClient((r) async {
          if (r.url.path.startsWith('/viewing-slots/')) {
            return jsonResponse({
              'slots': [slot()],
            });
          }
          if (r.url.path == '/appointments' && r.method == 'POST') {
            body = jsonDecode(r.body) as Map;
            return jsonResponse({'ok': true});
          }
          return jsonResponse({
            'conversations': [],
            'appointments': [],
            'requests': [],
          });
        }),
      );
      final store = InteractionStore(api, pollInterval: Duration.zero)
        ..setSession('seeker');
      final room = PublicRoomRepository.fromJson(completeListing().toJson());
      await tester.pumpWidget(
        CupertinoApp(
          home: Builder(
            builder: (context) => AppPage(
              body: AppTextButton(
                onPressed: () => Navigator.push(
                  context,
                  CupertinoPageRoute(
                    builder: (_) =>
                        RemoteBookingScreen(store: store, room: room),
                  ),
                ),
                child: const Text('Mở hẹn xem'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Mở hẹn xem'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(AppChip));
      await tester.pumpAndSettle();
      expect(body, isNull);
      await scrollTo(
        tester,
        find.widgetWithText(AppFormField, 'Số điện thoại liên hệ'),
        160,
      );
      await tester.enterText(
        find.widgetWithText(AppFormField, 'Số điện thoại liên hệ'),
        '0912345678',
      );
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await scrollTo(tester, find.text('Gửi yêu cầu hẹn xem'), 160);
      await tester.tap(find.text('Gửi yêu cầu hẹn xem'));
      await tester.pumpAndSettle();
      expect(body!['slotId'], 'slot-1');
      expect(body!['slotRevision'], 1);
      expect(
        DateTime.parse(body!['startsAt'] as String).toUtc(),
        start.toUtc(),
      );
      expect(find.textContaining('Đang chờ chủ tin xác nhận.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      store.dispose();
      api.close();
    },
  );

  testWidgets(
    'withdrawn slot error preserves contact fields and reload clears stale selection',
    (tester) async {
      usePhoneViewport(tester);
      var withdrawn = false;
      final api = BackendApi(
        client: MockClient((r) async {
          if (r.url.path.startsWith('/viewing-slots/')) {
            return jsonResponse({
              'slots': withdrawn ? [] : [slot()],
            });
          }
          if (r.url.path == '/appointments' && r.method == 'POST') {
            withdrawn = true;
            return jsonResponse({'error': 'Khung giờ không còn trống.'}, 409);
          }
          return jsonResponse({
            'conversations': [],
            'appointments': [],
            'requests': [],
          });
        }),
      );
      final store = InteractionStore(api, pollInterval: Duration.zero)
        ..setSession('seeker');
      final room = PublicRoomRepository.fromJson(completeListing().toJson());
      await tester.pumpWidget(
        CupertinoApp(
          home: RemoteBookingScreen(store: store, room: room),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(AppChip));
      await tester.pumpAndSettle();
      await scrollTo(
        tester,
        find.widgetWithText(AppFormField, 'Số điện thoại liên hệ'),
        150,
      );
      await tester.enterText(
        find.widgetWithText(AppFormField, 'Số điện thoại liên hệ'),
        '0912345678',
      );
      await tester.enterText(
        find.widgetWithText(AppFormField, 'Ghi chú'),
        'Mình đến sau giờ học.',
      );
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await scrollTo(tester, find.text('Gửi yêu cầu hẹn xem'), 150);
      await tester.tap(find.text('Gửi yêu cầu hẹn xem'));
      await tester.pumpAndSettle();
      expect(find.text('Khung giờ không còn trống.'), findsOneWidget);
      expect(find.text('Mình đến sau giờ học.'), findsOneWidget);
      await scrollTo(tester, find.text('Tải lại khung giờ'), -150);
      await tester.tap(find.text('Tải lại khung giờ'));
      await tester.pumpAndSettle();
      expect(find.byType(AppChip), findsNothing);
      expect(find.text('Chọn ngày giờ'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      store.dispose();
      api.close();
    },
  );

  test('slot create retries reuse key and stale account responses stay out of state', () async {
    final clients = <String>[];
    var fail = true;
    final api = BackendApi(
      client: MockClient((r) async {
        clients.add((jsonDecode(r.body) as Map)['clientId'] as String);
        if (fail) return jsonResponse({'error': 'Thử lại'}, 500);
        return jsonResponse({'slot': slot()});
      }),
    );
    final store = ViewingSlotStore(api, 'room-1', owner: true);
    expect(await store.add(start), isFalse);
    fail = false;
    expect(await store.add(start), isTrue);
    expect(clients[0], clients[1]);
    expect(store.slots.single.id, 'slot-1');
    store.dispose();
    api.close();
    final pending = Completer<http.Response>();
    final secondApi = BackendApi(client: MockClient((r) => pending.future))
      ..token = 'old';
    final second = ViewingSlotStore(secondApi, 'room-1', owner: true);
    final load = second.load();
    secondApi.token = 'new';
    pending.complete(
      jsonResponse({
        'slots': [slot()],
      }),
    );
    await load;
    expect(second.slots, isEmpty);
    expect(second.active, isFalse);
    second.dispose();
    secondApi.close();
  });
}
