import 'support/phone_viewport.dart';

import 'dart:async';
import 'dart:convert';

import 'package:doan/services/auth_repository.dart';
import 'package:doan/services/public_room_repository.dart';
import 'package:doan/state/interaction_store.dart';
import 'package:doan/ui/screens/roommate_screens.dart';
import 'package:doan/ui/kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'listing_test.dart' show completeListing;

Map<String, dynamic> sharedRoom({int daysUntilAvailable = 0}) {
  final listing = completeListing()..shared = true;
  listing.fields['availableDate'] = DateTime.now()
      .add(Duration(days: daysUntilAvailable))
      .toIso8601String()
      .split('T')
      .first;
  listing.fields['slots'] = '1';
  return {...listing.toJson(), 'id': 'owner:room'};
}

Map<String, dynamic> requestData({
  bool owner = false,
  String status = 'pending',
}) => {
  'id': 'r1',
  'room': sharedRoom(),
  'otherName': owner ? 'Sinh viên đăng ký' : 'Người đăng',
  'applicantId': 'seeker',
  'isOwner': owner,
  'introduction': 'Mình là sinh viên và thích sống gọn gàng, yên tĩnh.',
  'moveDate': DateTime.now()
      .add(const Duration(days: 1))
      .toIso8601String()
      .split('T')
      .first,
  'status': status,
  'revision': 3,
  'available': true,
};

Map<String, dynamic> conversationData() => {
  'id': 'c1',
  'room': sharedRoom(),
  'otherName': 'Sinh viên đăng ký',
  'isOwner': true,
  'unread': 0,
  'lastText': '',
  'available': true,
};

http.Response reply(Map<String, dynamic> data, [int status = 200]) =>
    http.Response(
      jsonEncode(data),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Future<void> openApply(
  WidgetTester tester,
  InteractionStore store, {
  int daysUntilAvailable = 0,
}) async {
  final room = PublicRoomRepository.fromJson(
    sharedRoom(daysUntilAvailable: daysUntilAvailable),
  );
  await tester.pumpWidget(
    CupertinoApp(
      home: Builder(
        builder: (context) => AppPage(
          body: AppTextButton(
            onPressed: () => Navigator.push(
              context,
              CupertinoPageRoute(
                builder: (_) => RoommateApplyScreen(store: store, room: room),
              ),
            ),
            child: const Text('Mở yêu cầu'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Mở yêu cầu'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'roommate form confirms before sending; failure preserves contents and retry id',
    (tester) async {
      usePhoneViewport(tester);
      final ids = <String>[];
      var fail = true;
      final api = BackendApi(
        client: MockClient((request) async {
          if (request.method == 'POST' &&
              request.url.path == '/roommate-requests') {
            final body = jsonDecode(request.body) as Map;
            ids.add(body['clientId'] as String);
            expect(
              body['introduction'],
              'Mình là sinh viên và thích sống gọn gàng, yên tĩnh.',
            );
            return fail
                ? reply({'error': 'Mạng gián đoạn'}, 503)
                : reply({'ok': true});
          }
          return reply({
            'conversations': [],
            'appointments': [],
            'requests': [],
          });
        }),
      );
      final store = InteractionStore(api, pollInterval: Duration.zero)
        ..setSession('seeker');
      // A valid listing may become available more than a year from today.
      await openApply(tester, store, daysUntilAvailable: 900);
      await tester.enterText(
        find.widgetWithText(AppFormField, 'Lời giới thiệu'),
        'Mình là sinh viên và thích sống gọn gàng, yên tĩnh.',
      );
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Chọn ngày chuyển vào'));
      await tester.tap(find.text('Chọn ngày chuyển vào'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Chọn ngày'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Kiểm tra và gửi yêu cầu'));
      await tester.tap(find.text('Kiểm tra và gửi yêu cầu'));
      await tester.pumpAndSettle();
      expect(ids, isEmpty);
      await tester.tap(find.text('Xác nhận gửi'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Nội dung đang nhập vẫn được giữ.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<AppFormField>(
              find.widgetWithText(AppFormField, 'Lời giới thiệu'),
            )
            .controller!
            .text,
        isNotEmpty,
      );
      fail = false;
      await tester.ensureVisible(find.text('Kiểm tra và gửi yêu cầu'));
      await tester.tap(find.text('Kiểm tra và gửi yêu cầu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xác nhận gửi'));
      await tester.pumpAndSettle();
      expect(ids, hasLength(2));
      expect(ids[0], ids[1]);
      expect(find.text('Mở yêu cầu'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      store.dispose();
      api.close();
    },
  );

  testWidgets(
    'owner views public profile and explicitly accepts before chat opens without a message',
    (tester) async {
      usePhoneViewport(tester);
      var accepted = false, messageWrites = 0;
      final api = BackendApi(
        client: MockClient((request) async {
          if (request.url.path == '/roommate-requests/r1/profile') {
            return reply({
              'profile': {
                'id': 'seeker',
                'name': 'Sinh viên đăng ký',
                'school': 'Đại học thử nghiệm',
                'introduction': 'Yêu thích đọc sách',
              },
            });
          }
          if (request.method == 'POST' &&
              request.url.path == '/roommate-requests/r1') {
            final body = jsonDecode(request.body) as Map;
            expect(body['action'], 'accept');
            expect(body['revision'], 3);
            accepted = true;
            return reply({
              'request': requestData(owner: true, status: 'accepted'),
              'conversation': conversationData(),
            });
          }
          if (request.url.path.endsWith('/messages')) {
            if (request.method == 'POST') messageWrites++;
            return reply({'conversation': conversationData(), 'messages': []});
          }
          return reply({
            'conversations': accepted ? [conversationData()] : [],
            'appointments': [],
            'requests': [
              requestData(
                owner: true,
                status: accepted ? 'accepted' : 'pending',
              ),
            ],
          });
        }),
      );
      final store = InteractionStore(api, pollInterval: Duration.zero)
        ..setSession('owner');
      await tester.pumpWidget(
        CupertinoApp(
          home: RoommateRequestsScreen(store: store, initialGroup: 'received'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xem hồ sơ'));
      await tester.pumpAndSettle();
      expect(find.text('Trường: Đại học thử nghiệm'), findsOneWidget);
      expect(find.text('0912345678'), findsNothing);
      await tester.tap(find.byTooltip('Quay lại').first);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(AppButton, 'Đồng ý trao đổi'));
      await tester.pumpAndSettle();
      expect(accepted, isFalse);
      await tester.tap(find.widgetWithText(AppButton, 'Xác nhận'));
      await tester.pumpAndSettle();
      expect(accepted, isTrue);
      expect(find.byTooltip('Gửi tin nhắn'), findsOneWidget);
      expect(messageWrites, 0);
      await tester.pumpWidget(const SizedBox());
      store.dispose();
      api.close();
    },
  );

  testWidgets('applicant can withdraw accepted request with confirmation', (
    tester,
  ) async {
    var withdrawn = false;
    final api = BackendApi(
      client: MockClient((request) async {
        if (request.method == 'POST' &&
            request.url.path == '/roommate-requests/r1') {
          expect((jsonDecode(request.body) as Map)['action'], 'withdraw');
          withdrawn = true;
          return reply({'request': requestData(status: 'withdrawn')});
        }
        return reply({
          'conversations': [conversationData()],
          'appointments': [],
          'requests': [
            requestData(status: withdrawn ? 'withdrawn' : 'accepted'),
          ],
        });
      }),
    );
    final store = InteractionStore(api, pollInterval: Duration.zero)
      ..setSession('seeker');
    await tester.pumpWidget(
      CupertinoApp(home: RoommateRequestsScreen(store: store)),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('chưa xác nhận thuê hay giữ chỗ'),
      findsOneWidget,
    );
    await tester.tap(find.text('Rút yêu cầu'));
    await tester.pumpAndSettle();
    expect(withdrawn, isFalse);
    await tester.tap(find.text('Xác nhận'));
    await tester.pumpAndSettle();
    expect(withdrawn, isTrue);
    expect(find.text('Rút yêu cầu'), findsNothing);
    expect(store.conversations, hasLength(1));
    await tester.pumpWidget(const SizedBox());
    store.dispose();
    api.close();
  });

  testWidgets('leaving a drafted request asks before discarding', (
    tester,
  ) async {
    final api = BackendApi(
      client: MockClient(
        (_) async =>
            reply({'conversations': [], 'appointments': [], 'requests': []}),
      ),
    );
    final store = InteractionStore(api, pollInterval: Duration.zero)
      ..setSession('seeker');
    await openApply(tester, store);
    await tester.enterText(
      find.widgetWithText(AppFormField, 'Lời giới thiệu'),
      'Đang viết lời giới thiệu',
    );
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(AppIcons.arrowBack));
    await tester.pumpAndSettle();
    expect(find.text('Bỏ thay đổi chưa lưu?'), findsOneWidget);
    await tester.tap(find.text('Tiếp tục nhập'));
    await tester.pumpAndSettle();
    expect(find.text('Đang viết lời giới thiệu'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    store.dispose();
    api.close();
  });

  testWidgets('editing public profile sends only the declared public fields', (
    tester,
  ) async {
    Map? saved;
    final api = BackendApi(
      client: MockClient((request) async {
        if (request.url.path == '/profile') {
          if (request.method == 'PUT') saved = jsonDecode(request.body) as Map;
          return reply({
            'profile': {
              'id': 'seeker',
              'name': 'Sinh viên',
              'school': '',
              'introduction': '',
            },
          });
        }
        return reply({'conversations': [], 'appointments': [], 'requests': []});
      }),
    );
    final store = InteractionStore(api, pollInterval: Duration.zero)
      ..setSession('seeker');
    await tester.pumpWidget(
      CupertinoApp(
        home: Builder(
          builder: (context) => AppPage(
            body: AppTextButton(
              onPressed: () => Navigator.push(
                context,
                CupertinoPageRoute(
                  builder: (_) => EditPublicProfileScreen(store: store),
                ),
              ),
              child: const Text('Mở hồ sơ'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Mở hồ sơ'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(AppFormField, 'Trường'),
      'Đại học thử nghiệm',
    );
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Lưu hồ sơ'),
      160,
      scrollable: find
          .descendant(
            of: find.byType(ListView).last,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('Lưu hồ sơ'));
    await tester.pumpAndSettle();
    expect(saved!['school'], 'Đại học thử nghiệm');
    expect(saved!.keys.toSet(), {
      'name',
      'school',
      'introduction',
      'avatar',
      'revision',
    });
    expect(find.text('Mở hồ sơ'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    store.dispose();
    api.close();
  });

  test('a profile response from a previous account is rejected after switching session', () async {
    final delayed = Completer<http.Response>();
    final api = BackendApi(
      client: MockClient((request) async {
        if (request.url.path == '/profile') return delayed.future;
        return reply({'conversations': [], 'appointments': [], 'requests': []});
      }),
    );
    final store = InteractionStore(api, pollInterval: Duration.zero)
      ..setSession('old');
    final profile = store.readProfile();
    store.setSession('new');
    delayed.complete(
      reply({
        'profile': {'id': 'old', 'name': 'Tên riêng của tài khoản cũ'},
      }),
    );
    await expectLater(profile, throwsA(isA<ApiException>()));
    expect(store.roommateRequests, isEmpty);
    store.dispose();
    api.close();
  });
}
