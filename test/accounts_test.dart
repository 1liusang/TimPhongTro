import 'support/phone_viewport.dart';

import 'package:doan/services/auth_repository.dart';
import 'package:doan/state/auth_store.dart';
import 'package:doan/ui/screens/account_screens.dart';
import 'package:doan/ui/app.dart';
import 'package:doan/state/room_store.dart';
import 'package:doan/ui/kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import 'interactions_test.dart' show jsonResponse;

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
