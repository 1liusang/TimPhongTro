import 'support/phone_viewport.dart';

import 'dart:convert';

import 'package:doan/ui/kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:doan/services/auth_repository.dart';
import 'package:doan/state/auth_store.dart';
import 'package:doan/state/room_store.dart';
import 'package:doan/ui/app.dart';

void main() {
  testWidgets(
    'bell opens notifications, read persists, missing target shows feedback',
    (tester) async {
      usePhoneViewport(tester);
      var read = false;
      final api = BackendApi(
        client: MockClient((request) async {
          Map<String, dynamic> body = {'ok': true, 'listings': []};
          if (request.url.path == '/auth/login') {
            body = {
              'token': 'token',
              'user': {'id': 'u', 'name': 'Sinh viên', 'phone': '0912345678'},
            };
          }
          if (request.url.path == '/notifications') {
            if (request.method == 'POST') {
              final data = jsonDecode(request.body) as Map;
              expect(
                data['id'] == 1 ||
                    (data['all'] == true && data['throughId'] == 1),
                isTrue,
              );
              read = true;
            } else {
              body = {
                'notifications': [
                  {
                    'id': 1,
                    'kind': 'listing',
                    'targetId': 'gone',
                    'title': 'Tin đăng đã được duyệt',
                    'body': '',
                    'created': 1800000000,
                    'read': read,
                  },
                ],
              };
            }
          }
          return http.Response(
            jsonEncode(body),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
      final auth = AuthStore(api);
      await auth.login('0912345678', 'password123');
      await tester.pumpWidget(
        TroTotApp(
          api: api,
          authStore: auth,
          roomStore: RoomStore(),
          interactionsEnabled: false,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Thông báo'));
      await tester.pumpAndSettle();
      expect(find.text('Tin đăng đã được duyệt'), findsOneWidget);
      expect(find.textContaining('Chưa đọc'), findsOneWidget);
      await tester.tap(find.text('Tin đăng đã được duyệt'));
      await tester.pumpAndSettle();
      expect(read, isTrue);
      expect(find.textContaining('Đã đọc'), findsOneWidget);
      expect(
        find.text('Nội dung liên quan đã bị gỡ hoặc không còn khả dụng.'),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
      auth.dispose();
      api.close();
    },
  );
}
