import 'support/phone_viewport.dart';

import 'dart:async';
import 'dart:convert';

import 'package:doan/services/auth_repository.dart';
import 'package:doan/state/account_store.dart';
import 'package:doan/state/auth_store.dart';
import 'package:doan/ui/screens/account_screens.dart';
import 'package:doan/ui/app.dart';
import 'package:doan/state/room_store.dart';
import 'package:doan/ui/kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'interactions_test.dart' show jsonResponse;

Map<String, dynamic> account({
  String id = 'owner',
  String status = 'active',
  bool protected = false,
}) => {
  'id': id,
  'name': 'Tài khoản thử nghiệm',
  'phone': '0912345678',
  'role': protected ? 'admin' : 'user',
  'status': status,
  'lockReason': status == 'locked' ? 'Đã xác minh vi phạm.' : '',
  'revision': status == 'active' ? 0 : 1,
  'canManage': !protected,
  'joinedAt': null,
  'totalListings': 2,
  'publicListings': status == 'active' ? 1 : 0,
  'events': status == 'locked' ? [event()] : [],
};
Map<String, dynamic> event() => {
  'id': 'event',
  'action': 'lock',
  'reason': 'Đã xác minh vi phạm.',
  'adminName': 'Ban quản trị',
  'createdAt': '2026-12-09T12:00:00Z',
};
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

void main() {
  testWidgets('account notification opens own status history', (tester) async {
    usePhoneViewport(tester);
    var read = false;
    final api = BackendApi(
      client: MockClient((r) async {
        if (r.url.path == '/search-preferences') {
          return jsonResponse({
            'preferences': {'skipped': true},
            'revision': 1,
          });
        }
        if (r.url.path == '/account-status') {
          return jsonResponse({
            'status': 'active',
            'events': [event()],
          });
        }
        if (r.url.path == '/notifications') {
          if (r.method == 'POST') {
            read = true;
            return jsonResponse({'ok': true});
          }
          return jsonResponse({
            'notifications': [
              {
                'id': 1,
                'kind': 'account',
                'targetId': 'event',
                'title': 'Cảnh báo từ ban quản trị',
                'body': 'Đã xác minh vi phạm.',
                'created': 1800000000,
                'read': read,
              },
            ],
          });
        }
        return jsonResponse({'listings': [], 'ok': true});
      }),
    )..token = 'session';
    final auth = AuthStore(api)
      ..user = const AuthUser(id: 'owner', name: 'Owner', phone: '0912345678');
    final rooms = RoomStore(initialRooms: const []);
    await tester.pumpWidget(
      TroTotApp(
        api: api,
        authStore: auth,
        roomStore: rooms,
        interactionsEnabled: false,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Thông báo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cảnh báo từ ban quản trị'));
    await tester.pumpAndSettle();
    expect(find.text('Tình trạng tài khoản'), findsOneWidget);
    expect(find.text('Tài khoản đang hoạt động'), findsOneWidget);
    expect(read, isTrue);
    await tester.pumpWidget(const SizedBox());
    auth.dispose();
    api.close();
  });
  testWidgets(
    'admin lock requires reason and confirmation; retry preserves reason and idempotency key',
    (tester) async {
      usePhoneViewport(tester);
      var fail = true, locked = false;
      final bodies = <Map>[];
      final api = BackendApi(
        client: MockClient((r) async {
          if (r.method == 'GET') return jsonResponse({'account': account()});
          bodies.add(jsonDecode(r.body) as Map);
          if (fail) {
            return jsonResponse({'error': 'Lưu quyết định thất bại'}, 500);
          }
          locked = true;
          return jsonResponse({'account': account(status: 'locked')});
        }),
      );
      await tester.pumpWidget(
        CupertinoApp(
          home: AdminAccountDetailScreen(api: api, id: 'owner'),
        ),
      );
      await tester.pumpAndSettle();
      await scrollTo(
        tester,
        find.widgetWithText(AppButton, 'Khóa tài khoản'),
        160,
      );
      await tester.tap(find.widgetWithText(AppButton, 'Khóa tài khoản'));
      await tester.pumpAndSettle();
      expect(find.text('Nhập lý do xử lý tài khoản.'), findsOneWidget);
      expect(bodies, isEmpty);
      await tester.enterText(find.byType(AppFormField), 'Đã xác minh vi phạm.');
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await scrollTo(
        tester,
        find.widgetWithText(AppButton, 'Khóa tài khoản'),
        120,
      );
      await tester.tap(find.widgetWithText(AppButton, 'Khóa tài khoản'));
      await tester.pumpAndSettle();
      expect(bodies, isEmpty);
      expect(
        find.textContaining('Kết thúc tất cả phiên đăng nhập'),
        findsOneWidget,
      );
      await tester.tap(find.text('Xác nhận'));
      await tester.pumpAndSettle();
      expect(find.text('Lưu quyết định thất bại'), findsOneWidget);
      expect(find.text('Đã xác minh vi phạm.'), findsOneWidget);
      fail = false;
      await scrollTo(
        tester,
        find.widgetWithText(AppButton, 'Khóa tài khoản'),
        120,
      );
      await tester.tap(find.widgetWithText(AppButton, 'Khóa tài khoản'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xác nhận'));
      await tester.pumpAndSettle();
      expect(locked, isTrue);
      expect(bodies[0]['clientId'], bodies[1]['clientId']);
      expect(find.text('Mở khóa tài khoản'), findsOneWidget);
      expect(bodies[0]['revision'], 0);
      await tester.pumpWidget(const SizedBox());
      api.close();
    },
  );

  testWidgets('protected admin account offers no warning or lock action', (
    tester,
  ) async {
    final api = BackendApi(
      client: MockClient(
        (r) async => jsonResponse({'account': account(protected: true)}),
      ),
    );
    await tester.pumpWidget(
      CupertinoApp(
        home: AdminAccountDetailScreen(api: api, id: 'admin'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Gửi cảnh báo'), findsNothing);
    expect(find.widgetWithText(AppButton, 'Khóa tài khoản'), findsNothing);
    expect(find.textContaining('được bảo vệ'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    api.close();
  });

  test('account search pagination keeps filters and session changes discard private results', () async {
    final api = BackendApi(
      client: MockClient((r) async {
        expect(r.url.queryParameters['q'], '0912');
        expect(r.url.queryParameters['status'], 'locked');
        final more = r.url.queryParameters['offset'] == '30';
        return jsonResponse({
          'accounts': [
            account(id: more ? 'second' : 'first', status: 'locked'),
          ],
          'total': 2,
          'nextOffset': more ? null : 30,
        });
      }),
    );
    final store = AccountStore(api);
    await store.list(query: '0912', status: 'locked');
    await store.list(more: true);
    expect(store.accounts.map((a) => a.id), ['first', 'second']);
    expect(store.nextOffset, isNull);
    store.dispose();
    api.close();
    final pending = Completer<http.Response>();
    final secondApi = BackendApi(client: MockClient((r) => pending.future))
      ..token = 'old';
    final second = AccountStore(secondApi);
    final load = second.loadDetail('owner');
    secondApi.token = 'new';
    pending.complete(jsonResponse({'account': account()}));
    await load;
    expect(second.detail, isNull);
    expect(second.active, isFalse);
    second.dispose();
    secondApi.close();
  });

  testWidgets(
    'own status screen displays only returned account event history',
    (tester) async {
      usePhoneViewport(tester);
      final api = BackendApi(
        client: MockClient((r) async {
          expect(r.url.path, '/account-status');
          return jsonResponse({
            'status': 'active',
            'events': [event()],
          });
        }),
      );
      await tester.pumpWidget(
        CupertinoApp(home: AccountStatusScreen(api: api)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Tài khoản đang hoạt động'), findsOneWidget);
      expect(find.textContaining('Đã xác minh vi phạm.'), findsOneWidget);
      expect(find.text('Quản trị • Tài khoản'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      api.close();
    },
  );

  test(
    'locked session clears authentication and retains server reason',
    () async {
      final api = BackendApi(
        client: MockClient(
          (r) async => jsonResponse({
            'error': 'Tài khoản đang bị khóa. Lý do: vi phạm.',
          }, 401),
        ),
      );
      final auth = AuthStore(api);
      api.token = 'locked';
      auth.user = const AuthUser(
        id: 'owner',
        name: 'Owner',
        phone: '0912345678',
      );
      await expectLater(
        api.request('GET', '/auth/me'),
        throwsA(isA<ApiException>()),
      );
      expect(auth.signedIn, isFalse);
      expect(api.token, isNull);
      expect(auth.error, contains('đang bị khóa'));
      auth.dispose();
      api.close();
    },
  );
}
