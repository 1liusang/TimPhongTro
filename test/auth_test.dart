import 'support/phone_viewport.dart';

import 'dart:async';
import 'dart:convert';

import 'package:doan/services/auth_repository.dart';
import 'package:doan/services/remote_listing_repository.dart';
import 'package:doan/state/auth_store.dart';
import 'package:doan/state/listing_store.dart';
import 'package:doan/models/listing.dart';
import 'package:doan/ui/app.dart';
import 'package:doan/ui/kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets(
    'guest can browse but protected tabs require login; cancelling returns home',
    (tester) async {
      usePhoneViewport(tester);
      await tester.pumpWidget(const TroTotApp());
      await tester.pumpAndSettle();
      expect(find.text('Đà Lạt'), findsWidgets);
      await tester.tap(find.bySemanticsLabel('Đăng tin'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppButton, 'Đăng nhập'), findsOneWidget);
      expect(find.text('Tạo tin mới'), findsNothing);
      await tester.ensureVisible(find.text('Tiếp tục khám phá'));
      await tester.tap(find.text('Tiếp tục khám phá'));
      await tester.pumpAndSettle();
      expect(find.text('Đà Lạt'), findsWidgets);
    },
  );

  testWidgets(
    'login resumes posting without creating a listing; profile and logout reflect session',
    (tester) async {
      usePhoneViewport(tester);
      var writes = 0;
      final api = BackendApi(
        client: MockClient((request) async {
          if (request.method == 'PUT') writes++;
          return http.Response(
            jsonEncode(
              request.url.path == '/auth/login'
                  ? {
                      'token': 'session',
                      'user': {
                        'id': 'u1',
                        'name': 'Tài khoản kiểm thử',
                        'phone': '0912345678',
                      },
                    }
                  : {'listings': [], 'ok': true},
            ),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
      await tester.pumpWidget(TroTotApp(api: api));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Đăng tin'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(AppFormField, 'Số điện thoại'),
        '0912345678',
      );
      await tester.enterText(
        find.widgetWithText(AppFormField, 'Mật khẩu'),
        'password123',
      );
      await tester.ensureVisible(find.widgetWithText(AppButton, 'Đăng nhập'));
      await tester.tap(find.widgetWithText(AppButton, 'Đăng nhập'));
      await tester.pumpAndSettle();
      expect(find.text('Tạo tin mới'), findsOneWidget);
      expect(writes, 0);
      await tester.tap(find.bySemanticsLabel('Cá nhân'));
      await tester.pumpAndSettle();
      expect(find.text('Tài khoản kiểm thử'), findsOneWidget);
      expect(find.text('Đã xác minh số điện thoại'), findsNothing);
      await tester.tap(find.text('Đăng xuất'));
      await tester.pumpAndSettle();
      expect(find.text('Tài khoản kiểm thử'), findsNothing);
      expect(find.text('Đăng nhập / Đăng ký'), findsOneWidget);
    },
  );

  test(
    'failed login retains error; session expiration clears account',
    () async {
      var fail = true;
      final api = BackendApi(
        client: MockClient((request) async {
          if (fail) {
            return http.Response(
              jsonEncode({'error': 'Sai mật khẩu'}),
              401,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          if (request.url.path == '/auth/login') {
            return http.Response(
              jsonEncode({
                'token': 'session',
                'user': {'id': 'u1', 'name': 'SV', 'phone': '0912345678'},
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }
          return http.Response(
            jsonEncode({'error': 'Hết phiên'}),
            401,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
      final auth = AuthStore(api);
      expect(await auth.login('0912345678', 'password123'), isFalse);
      expect(auth.error, 'Sai mật khẩu');
      expect(auth.user, isNull);
      fail = false;
      expect(await auth.login('0912345678', 'password123'), isTrue);
      await expectLater(
        api.request('GET', '/listings'),
        throwsA(isA<ApiException>()),
      );
      expect(auth.user, isNull);
      expect(api.token, isNull);
      auth.dispose();
      api.close();
    },
  );

  test(
    'remote listings carry bearer token and preserve server errors',
    () async {
      final api = BackendApi(
        client: MockClient((request) async {
          expect(request.headers['Authorization'], 'Bearer secret');
          return http.Response(
            jsonEncode({'error': 'Không thể tự duyệt tin.'}),
            400,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      )..token = 'secret';
      await expectLater(
        RemoteListingRepository(api).save([Listing(id: 'draft')]),
        throwsA(isA<ApiException>()),
      );
      api.close();
    },
  );

  test(
    'late response from a previous session cannot restore its private listings',
    () async {
      final response = Completer<http.Response>();
      final api = BackendApi(client: MockClient((_) => response.future));
      final store = ListingStore(repository: RemoteListingRepository(api));
      final load = store.load();
      store.clearSession();
      response.complete(
        http.Response(
          jsonEncode({
            'listings': [Listing(id: 'private').toJson()],
          }),
          200,
        ),
      );
      await load;
      expect(store.listings, isEmpty);
      expect(store.loading, isFalse);
      store.dispose();
      api.close();
    },
  );
}
