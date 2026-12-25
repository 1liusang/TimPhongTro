import 'support/phone_viewport.dart';

import 'dart:async';
import 'dart:convert';

import 'package:doan/services/auth_repository.dart';
import 'package:doan/services/public_room_repository.dart';
import 'package:doan/state/auth_store.dart';
import 'package:doan/state/environment_store.dart';
import 'package:doan/state/room_store.dart';
import 'package:doan/ui/auth_scope.dart';
import 'package:doan/ui/screens/environment_report_form.dart';
import 'package:doan/ui/screens/environment_report_screens.dart';
import 'package:doan/ui/widgets/osm_map.dart';
import 'package:doan/ui/kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'listing_test.dart' show completeListing;

Map<String, dynamic> reportJson({String status = 'pending'}) => {
  'id': 'e1',
  'room': completeListing().toJson(),
  'categories': ['noise'],
  'severity': 'noticeable',
  'description': 'Khu vực thường xuyên có tiếng ồn sau 23 giờ.',
  'observedAt': 'Sau 23h',
  'anonymous': true,
  'status': status,
  'feedback': status == 'needsEvidence' ? 'Bổ sung thời gian ghi nhận.' : '',
  'revision': 2,
  'evidence': [],
  'reporterName': 'Tên riêng người gửi',
  'reporterId': 'reporter',
};
Map<String, dynamic> publicJson() => {
  'id': 'e1',
  'categories': ['noise'],
  'severity': 'noticeable',
  'description': 'Khu vực thường xuyên có tiếng ồn sau 23 giờ.',
  'observedAt': 'Sau 23h',
  'authorName': 'Người gửi ẩn danh',
};
http.Response reply(Map<String, dynamic> data, [int status = 200]) =>
    http.Response(
      jsonEncode(data),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Future<void> openForm(WidgetTester tester, EnvironmentStore store) async {
  final room = PublicRoomRepository.fromJson(completeListing().toJson());
  await tester.pumpWidget(
    CupertinoApp(
      home: Builder(
        builder: (context) => AppPage(
          body: AppTextButton(
            onPressed: () => Navigator.push(
              context,
              CupertinoPageRoute(
                builder: (_) => EnvironmentReportForm(store: store, room: room),
              ),
            ),
            child: const Text('Mở phản ánh'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Mở phản ánh'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'report form requires categories and severity, confirms anonymity, and retains failed submission',
    (tester) async {
      usePhoneViewport(tester);
      final ids = <String>[];
      var fail = true;
      final api = BackendApi(
        client: MockClient((request) async {
          if (request.method == 'POST' &&
              request.url.path == '/environment-reports') {
            final body = jsonDecode(request.body) as Map;
            expect(body['anonymous'], true);
            expect(body['categories'], ['security']);
            expect(body['severity'], 'noticeable');
            ids.add(body['clientId'] as String);
            return fail
                ? reply({'error': 'Mất kết nối'}, 503)
                : reply({'report': reportJson()});
          }
          return reply({'reports': []});
        }),
      );
      final store = EnvironmentStore(api)..setSession('reporter');
      await openForm(tester, store);
      await tester.tap(find.text('An ninh - trật tự'));
      await tester.scrollUntilVisible(
        find.widgetWithText(AppChip, 'Đáng lưu ý'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.widgetWithText(AppChip, 'Đáng lưu ý'));
      await tester.scrollUntilVisible(
        find.widgetWithText(AppFormField, 'Mô tả thực tế'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(
        find.widgetWithText(AppFormField, 'Mô tả thực tế'),
        'Khu vực thường xuyên có tiếng ồn sau 23 giờ.',
      );
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Ẩn danh với cộng đồng'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Ẩn danh với cộng đồng'));
      await tester.tap(find.widgetWithText(AppButton, 'Gửi phản ánh'));
      await tester.pumpAndSettle();
      expect(ids, isEmpty);
      expect(
        find.textContaining('Minh chứng chỉ bạn và quản trị viên xem.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Xác nhận gửi'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Nội dung đang nhập vẫn được giữ.'),
        findsOneWidget,
      );
      fail = false;
      await tester.tap(find.widgetWithText(AppButton, 'Gửi phản ánh'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xác nhận gửi'));
      await tester.pumpAndSettle();
      expect(ids, hasLength(2));
      expect(ids[0], ids[1]);
      expect(find.text('Mở phản ánh'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      store.dispose();
      api.close();
    },
  );

  testWidgets(
    'moderator approval requires confirmation and refreshes public reports and map data',
    (tester) async {
      usePhoneViewport(tester);
      var approved = false, refreshes = 0;
      final api = BackendApi(
        client: MockClient((request) async {
          if (request.url.path == '/auth/login') {
            return reply({
              'token': 'admin-token',
              'user': {
                'id': 'admin',
                'name': 'Quản trị',
                'phone': '0900000000',
                'role': 'admin',
              },
            });
          }
          if (request.url.path == '/admin/environment-review') {
            approved = true;
            expect((jsonDecode(request.body) as Map)['revision'], 2);
            return reply({'ok': true});
          }
          if (request.url.path.startsWith('/environment/public/')) {
            return reply({
              'reports': approved ? [publicJson()] : [],
            });
          }
          if (request.url.path == '/admin/environment-reports') {
            return reply({
              'reports': [
                reportJson(status: approved ? 'approved' : 'pending'),
              ],
            });
          }
          return reply({'reports': []});
        }),
      );
      final auth = AuthStore(api);
      await auth.login('0900000000', 'password123');
      final store = EnvironmentStore(
        api,
        onChanged: () async {
          refreshes++;
        },
      )..setSession('admin');
      await tester.pumpWidget(
        CupertinoApp(
          builder: (_, child) => AuthScope(store: auth, child: child!),
          home: AdminEnvironmentReportsScreen(store: store),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Tên riêng người gửi'), findsWidgets);
      await tester.tap(find.text('Duyệt phản ánh'));
      await tester.pumpAndSettle();
      expect(approved, false);
      await tester.tap(find.text('Xác nhận'));
      await tester.pumpAndSettle();
      expect(approved, true);
      expect(refreshes, 1);
      expect(
        store.publicReports.values.single.single.authorName,
        'Người gửi ẩn danh',
      );
      expect(find.text('Duyệt phản ánh'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      store.dispose();
      auth.dispose();
      api.close();
    },
  );

  testWidgets('moderator must explain requests for more evidence', (
    tester,
  ) async {
    String? feedback;
    final api = BackendApi(
      client: MockClient((request) async {
        if (request.url.path == '/auth/login') {
          return reply({
            'token': 'admin',
            'user': {
              'id': 'admin',
              'name': 'Quản trị',
              'phone': '0900000000',
              'role': 'admin',
            },
          });
        }
        if (request.url.path == '/admin/environment-review') {
          final body = jsonDecode(request.body) as Map;
          feedback = body['feedback'] as String;
          expect(body['action'], 'needsEvidence');
          return reply({'ok': true});
        }
        if (request.url.path == '/admin/environment-reports') {
          return reply({
            'reports': [
              reportJson(
                status: feedback == null ? 'pending' : 'needsEvidence',
              ),
            ],
          });
        }
        return reply({'reports': []});
      }),
    );
    final auth = AuthStore(api);
    await auth.login('0900000000', 'password123');
    final store = EnvironmentStore(api)..setSession('admin');
    await tester.pumpWidget(
      CupertinoApp(
        builder: (_, child) => AuthScope(store: auth, child: child!),
        home: AdminEnvironmentReportsScreen(store: store),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yêu cầu bổ sung'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xác nhận'));
    await tester.pumpAndSettle();
    expect(feedback, isNull);
    expect(find.text('Vui lòng ghi rõ lý do.'), findsOneWidget);
    await tester.enterText(find.byType(AppFormField), 'Bổ sung ảnh thực tế');
    await tester.tap(find.text('Xác nhận'));
    await tester.pumpAndSettle();
    expect(feedback, 'Bổ sung ảnh thực tế');
    await tester.pumpWidget(const SizedBox());
    store.dispose();
    auth.dispose();
    api.close();
  });

  testWidgets(
    'public section shows approved text and anonymous name without private evidence',
    (tester) async {
      usePhoneViewport(tester);
      final api = BackendApi(
        client: MockClient(
          (_) async => reply({
            'reports': [publicJson()],
          }),
        ),
      );
      final store = EnvironmentStore(api);
      final room = PublicRoomRepository.fromJson(completeListing().toJson());
      await tester.pumpWidget(
        CupertinoApp(
          home: AppPage(
            body: SingleChildScrollView(
              child: PublicEnvironmentSection(store: store, room: room),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Người gửi ẩn danh'), findsOneWidget);
      expect(find.textContaining('Tên riêng người gửi'), findsNothing);
      expect(find.textContaining('Minh chứng'), findsNothing);
      expect(
        find.text('Khu vực thường xuyên có tiếng ồn sau 23 giờ.'),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
      store.dispose();
      api.close();
    },
  );

  testWidgets(
    'map warning appears only when public summary includes approved reports',
    (tester) async {
      usePhoneViewport(tester);
      final room = PublicRoomRepository.fromJson({
        ...completeListing().toJson(),
        'environment': {
          'count': 2,
          'severity': 'serious',
          'categories': ['noise'],
        },
      });
      expect(room.environmentCount, 2);
      expect(room.environmentSeverity, 'serious');
      await tester.pumpWidget(
        CupertinoApp(
          home: AppPage(
            body: SizedBox(
              width: 86,
              height: 40,
              child: mapPin(
                label: room.price.split('/').first,
                warning: room.environmentCount > 0,
              ),
            ),
          ),
        ),
      );
      expect(find.byIcon(AppIcons.warningAmberRounded), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(
        CupertinoApp(
          home: AppPage(
            body: SizedBox(
              width: 86,
              height: 40,
              child: mapPin(label: '2,5 triệu'),
            ),
          ),
        ),
      );
      expect(find.byIcon(AppIcons.warningAmberRounded), findsNothing);
    },
  );

  testWidgets(
    'author sees moderation feedback and can reopen a report for resubmission',
    (tester) async {
      usePhoneViewport(tester);
      final api = BackendApi(
        client: MockClient(
          (_) async => reply({
            'reports': [reportJson(status: 'needsEvidence')],
          }),
        ),
      );
      final store = EnvironmentStore(api)..setSession('reporter');
      await tester.pumpWidget(
        CupertinoApp(
          home: MyEnvironmentReportsScreen(store: store, rooms: RoomStore()),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Bổ sung thời gian ghi nhận.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Bổ sung và gửi lại'));
      await tester.pumpAndSettle();
      expect(find.text('Bổ sung phản ánh'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      store.dispose();
      api.close();
    },
  );

  test('private report responses from an older session do not leak into a new account', () async {
    final old = Completer<http.Response>();
    var first = true;
    final api = BackendApi(
      client: MockClient((_) async {
        if (first) {
          first = false;
          return old.future;
        }
        return reply({'reports': []});
      }),
    );
    final store = EnvironmentStore(api)..setSession('old');
    store.setSession('new');
    await Future<void>.delayed(Duration.zero);
    old.complete(
      reply({
        'reports': [reportJson()],
      }),
    );
    await Future<void>.delayed(Duration.zero);
    expect(store.userId, 'new');
    expect(store.mine, isEmpty);
    expect(store.evidenceUrl('e1', 0).query, isEmpty);
    store.dispose();
    api.close();
  });
}
