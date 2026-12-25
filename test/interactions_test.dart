import 'support/phone_viewport.dart';

import 'dart:async';
import 'dart:convert';

import 'package:doan/models/interactions.dart';
import 'package:doan/services/auth_repository.dart';
import 'package:doan/services/public_room_repository.dart';
import 'package:doan/state/interaction_store.dart';
import 'package:doan/ui/screens/interaction_screens.dart';
import 'package:doan/ui/kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'listing_test.dart' show completeListing;

Map<String, dynamic> thread({int unread = 0}) => {
  'id': 'thread-1',
  'room': completeListing().toJson(),
  'otherName': 'Chủ tin thật',
  'isOwner': false,
  'unread': unread,
  'lastText': '',
  'available': true,
};

Map<String, dynamic> appointment({
  bool owner = true,
  String status = 'pending',
  String? proposedAt,
  bool proposalIsMine = false,
}) => {
  'id': 'appointment-1',
  'room': completeListing().toJson(),
  'otherName': 'Người thuê thật',
  'phone': '0912345678',
  'note': 'Sau giờ học',
  'status': status,
  'isOwner': owner,
  'startsAt': DateTime.now()
      .add(const Duration(days: 1))
      .toUtc()
      .toIso8601String(),
  'revision': 4,
  'proposedAt': proposedAt,
  'proposalIsMine': proposalIsMine,
};

http.Response jsonResponse(Map<String, dynamic> data, [int status = 200]) =>
    http.Response(
      jsonEncode(data),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  testWidgets(
    'booking form sends a proposal only after explicit submit and returns on acknowledgement',
    (tester) async {
      usePhoneViewport(tester);
      var created = false;
      final api = BackendApi(
        client: MockClient((request) async {
          if (request.method == 'POST' && request.url.path == '/appointments') {
            final body = jsonDecode(request.body) as Map;
            expect(body['phone'], '0912345678');
            expect(
              DateTime.parse(body['startsAt'] as String)
                  .isAfter(DateTime.now()),
              isTrue,
            );
            created = true;
            return jsonResponse({'ok': true});
          }
          if (request.url.path.startsWith('/viewing-slots/')) {
            return jsonResponse({'slots': []});
          }
          return jsonResponse({'conversations': [], 'appointments': []});
        }),
      );
      final store = InteractionStore(api, pollInterval: Duration.zero)
        ..setSession('user');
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
                child: const Text('Mở lịch hẹn'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Mở lịch hẹn'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chọn ngày giờ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chọn ngày'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chọn giờ'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(AppFormField, 'Số điện thoại liên hệ'),
        '0912345678',
      );
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      expect(created, isFalse);
      await tester.scrollUntilVisible(
        find.text('Gửi yêu cầu hẹn xem'),
        180,
        scrollable: find
            .descendant(
              of: find.byType(ListView).last,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(find.text('Gửi yêu cầu hẹn xem'));
      await tester.pumpAndSettle();
      expect(created, isTrue);
      expect(find.text('Mở lịch hẹn'), findsOneWidget);
      expect(find.textContaining('Đang chờ chủ tin xác nhận.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      store.dispose();
      api.close();
    },
  );
  testWidgets(
    'quick question fills composer; failed send preserves draft and retry uses same id',
    (tester) async {
      usePhoneViewport(tester);
      final clientIds = <String>[];
      var fail = true;
      final api = BackendApi(
        client: MockClient((request) async {
          if (request.url.path.endsWith('/messages')) {
            if (request.method == 'GET') {
              return jsonResponse({'messages': [], 'conversation': thread()});
            }
            final body = jsonDecode(request.body) as Map;
            clientIds.add(body['clientId'] as String);
            if (fail) {
              return jsonResponse({'error': 'Mất kết nối tạm thời'}, 503);
            }
            return jsonResponse({
              'message': {
                'id': 1,
                'senderName': 'Tôi',
                'text': body['text'],
                'image': '',
                'isMe': true,
                'createdAt': DateTime.now().toUtc().toIso8601String(),
              },
            });
          }
          return jsonResponse({
            'conversations': [thread()],
            'appointments': [],
          });
        }),
      )..token = 'user-token';
      final store = InteractionStore(api, pollInterval: Duration.zero)
        ..setSession('user');
      await tester.pumpWidget(
        CupertinoApp(
          home: DirectChatScreen(
            store: store,
            conversation: Conversation.fromJson(thread()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Chủ tin thật'), findsOneWidget);
      expect(find.text('Đang hoạt động'), findsNothing);
      await tester.tap(find.widgetWithText(AppChip, 'Phòng còn không ạ?'));
      await tester.pump();
      expect(clientIds, isEmpty);
      expect(
        tester.widget<AppField>(find.byType(AppField)).controller!.text,
        'Phòng còn không ạ?',
      );
      await tester.tap(find.byTooltip('Gửi tin nhắn'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Nội dung được giữ để gửi lại.'),
        findsOneWidget,
      );
      expect(
        tester.widget<AppField>(find.byType(AppField)).controller!.text,
        'Phòng còn không ạ?',
      );
      fail = false;
      await tester.tap(find.byTooltip('Gửi tin nhắn'));
      await tester.pumpAndSettle();
      expect(clientIds, hasLength(2));
      expect(clientIds[0], clientIds[1]);
      expect(store.messages['thread-1'], hasLength(1));
      expect(
        tester.widget<AppField>(find.byType(AppField)).controller!.text,
        isEmpty,
      );
      await tester.pumpWidget(const SizedBox());
      store.dispose();
      api.close();
    },
  );

  testWidgets(
    'owner sees received requests and must confirm before accepting',
    (tester) async {
      usePhoneViewport(tester);
      var accepted = false;
      final pending = appointment();
      final api = BackendApi(
        client: MockClient((request) async {
          if (request.method == 'POST' &&
              request.url.path == '/appointments/appointment-1') {
            final body = jsonDecode(request.body) as Map;
            expect(body['revision'], 4);
            expect(body['action'], 'confirm');
            accepted = true;
            return jsonResponse({'ok': true});
          }
          return jsonResponse({
            'conversations': [],
            'appointments': [
              {...pending, if (accepted) 'status': 'confirmed'},
            ],
          });
        }),
      );
      final store = InteractionStore(api, pollInterval: Duration.zero)
        ..setSession('owner');
      await tester.pumpWidget(
        CupertinoApp(home: RemoteAppointmentsScreen(store: store)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Đồng ý'), findsNothing);
      await tester.tap(find.text('Tôi nhận được'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Người thuê thật'), findsOneWidget);
      await tester.ensureVisible(find.text('Đồng ý'));
      await tester.tap(find.text('Đồng ý'));
      await tester.pumpAndSettle();
      expect(accepted, isFalse);
      await tester.tap(find.widgetWithText(AppButton, 'Xác nhận'));
      await tester.pumpAndSettle();
      expect(accepted, isTrue);
      expect(find.text('Đồng ý'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      store.dispose();
      api.close();
    },
  );

  testWidgets(
    'proposal displays current and proposed time; only recipient sees acceptance',
    (tester) async {
      usePhoneViewport(tester);
      final proposed = appointment(
        owner: false,
        status: 'confirmed',
        proposedAt: DateTime.now()
            .add(const Duration(days: 2))
            .toUtc()
            .toIso8601String(),
      );
      final api = BackendApi(
        client: MockClient(
          (_) async => jsonResponse({
            'conversations': [],
            'appointments': [proposed],
          }),
        ),
      );
      final store = InteractionStore(api, pollInterval: Duration.zero)
        ..setSession('seeker');
      await tester.pumpWidget(
        CupertinoApp(home: RemoteAppointmentsScreen(store: store)),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Lịch hiện tại:'), findsOneWidget);
      expect(find.textContaining('Đề xuất đang chờ:'), findsOneWidget);
      expect(find.text('Đồng ý giờ mới'), findsOneWidget);
      expect(find.text('Đề xuất giờ khác'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      store.dispose();
      api.close();
    },
  );

  test('old session responses never restore messages or appointments into new account', () async {
    final old = Completer<http.Response>();
    var calls = 0;
    final api = BackendApi(
      client: MockClient((request) async {
        if (request.url.path == '/conversations' && ++calls == 1) {
          return old.future;
        }
        return jsonResponse({'conversations': [], 'appointments': []});
      }),
    );
    final store = InteractionStore(api, pollInterval: Duration.zero)
      ..setSession('old');
    store.setSession('new');
    await Future<void>.delayed(Duration.zero);
    old.complete(
      jsonResponse({
        'conversations': [thread()],
      }),
    );
    await Future<void>.delayed(Duration.zero);
    expect(store.userId, 'new');
    expect(store.conversations, isEmpty);
    expect(store.appointments, isEmpty);
    expect(store.messages, isEmpty);
    store.dispose();
    api.close();
  });

  test('late unauthorized response from an old token does not sign out new session', () async {
    final delayed = Completer<http.Response>();
    final api = BackendApi(client: MockClient((_) => delayed.future))
      ..token = 'old-token';
    var invalidated = false;
    api.onUnauthorized = () => invalidated = true;
    final result = api.request('GET', '/conversations');
    api.token = 'new-token';
    delayed.complete(jsonResponse({'error': 'Hết phiên cũ'}, 401));
    await expectLater(result, throwsA(isA<ApiException>()));
    expect(invalidated, isFalse);
    expect(api.token, 'new-token');
    api.close();
  });

  test(
    'booking retries reuse client id and retain the requested timestamp',
    () async {
      final ids = <String>[];
      final starts = DateTime.now().add(const Duration(days: 1));
      var fail = true;
      final api = BackendApi(
        client: MockClient((request) async {
          if (request.method == 'POST' && request.url.path == '/appointments') {
            final body = jsonDecode(request.body) as Map;
            ids.add(body['clientId'] as String);
            expect(body['startsAt'], starts.toUtc().toIso8601String());
            return fail
                ? jsonResponse({'error': 'Chưa nhận được phản hồi'}, 503)
                : jsonResponse({'ok': true});
          }
          return jsonResponse({'conversations': [], 'appointments': []});
        }),
      );
      final store = InteractionStore(api, pollInterval: Duration.zero)
        ..setSession('user');
      await expectLater(
        store.book('owner:room', starts, '0912345678', ''),
        throwsA(isA<ApiException>()),
      );
      fail = false;
      await store.book('owner:room', starts, '0912345678', '');
      expect(ids, hasLength(2));
      expect(ids[0], ids[1]);
      store.dispose();
      api.close();
    },
  );
}
