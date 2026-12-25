import 'support/phone_viewport.dart';

import 'dart:async';
import 'dart:convert';

import 'package:doan/models/interactions.dart';
import 'package:doan/services/auth_repository.dart';
import 'package:doan/state/chat_safety_store.dart';
import 'package:doan/state/interaction_store.dart';
import 'package:doan/ui/screens/chat_report_screens.dart';
import 'package:doan/ui/screens/interaction_screens.dart';
import 'package:doan/ui/kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'interactions_test.dart' show thread, jsonResponse;

Map<String, dynamic> report({
  String status = 'pending',
  String feedback = '',
}) => {
  'id': 'report-1',
  'category': 'harassment',
  'description': 'Người này gửi nội dung quấy rối nhiều lần.',
  'status': status,
  'feedback': feedback,
  'revision': status == 'pending' ? 1 : 2,
  'reporterName': 'Người gửi',
  'targetName': 'Người được báo cáo',
  'roomTitle': 'Phòng thử nghiệm',
  'createdAt': '2026-12-09T10:00:00Z',
  'evidence': [
    {
      'id': 7,
      'senderName': 'Người được báo cáo',
      'text': 'Nội dung bằng chứng được chọn',
      'image': '',
      'createdAt': '2026-12-09T09:00:00Z',
    },
  ],
};

void main() {
  testWidgets(
    'blocking requires confirmation, disables composer and can be reversed',
    (tester) async {
      usePhoneViewport(tester);
      var blocked = false;
      var calls = 0;
      Map<String, dynamic> conversation() => {
        ...thread(),
        'blockedByMe': blocked,
        'canMessage': !blocked,
      };
      final api = BackendApi(
        client: MockClient((r) async {
          if (r.url.path.endsWith('/block')) {
            calls++;
            blocked = (jsonDecode(r.body) as Map)['blocked'] as bool;
            return jsonResponse({'conversation': conversation()});
          }
          if (r.url.path.endsWith('/messages')) {
            return jsonResponse({
              'messages': [],
              'conversation': conversation(),
            });
          }
          return jsonResponse({
            'conversations': [conversation()],
            'appointments': [],
            'requests': [],
          });
        }),
      );
      final store = InteractionStore(api, pollInterval: Duration.zero)
        ..setSession('seeker');
      await tester.pumpWidget(
        CupertinoApp(
          home: DirectChatScreen(
            store: store,
            conversation: Conversation.fromJson(conversation()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Tùy chọn hội thoại'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chặn người dùng'));
      await tester.pumpAndSettle();
      expect(calls, 0);
      await tester.tap(find.text('Quay lại'));
      await tester.pumpAndSettle();
      expect(calls, 0);
      await tester.tap(find.byTooltip('Tùy chọn hội thoại'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chặn người dùng'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(AppButton, 'Chặn người dùng'));
      await tester.pumpAndSettle();
      expect(blocked, isTrue);
      expect(tester.widget<AppField>(find.byType(AppField)).enabled, isFalse);
      expect(
        tester
            .widget<AppIconButton>(
              find.byWidgetPredicate(
                (w) => w is AppIconButton && w.tooltip == 'Gửi tin nhắn',
              ),
            )
            .onPressed,
        isNull,
      );
      await tester.tap(find.byTooltip('Tùy chọn hội thoại'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bỏ chặn người dùng'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(AppButton, 'Bỏ chặn'));
      await tester.pumpAndSettle();
      expect(blocked, isFalse);
      expect(tester.widget<AppField>(find.byType(AppField)).enabled, isTrue);
      await tester.pumpWidget(const SizedBox());
      store.dispose();
      api.close();
    },
  );

  testWidgets(
    'report sends only selected evidence after confirmation; retry keeps client id and draft',
    (tester) async {
      usePhoneViewport(tester);
      var fail = true;
      final bodies = <Map>[];
      final api = BackendApi(
        client: MockClient((r) async {
          bodies.add(jsonDecode(r.body) as Map);
          if (fail) return jsonResponse({'error': 'Lưu báo cáo thất bại'}, 500);
          return jsonResponse({'report': report()});
        }),
      );
      final message = DirectMessage.fromJson({
        'id': 7,
        'senderName': 'Chủ tin thật',
        'isMe': false,
        'text': 'Nội dung bằng chứng được chọn',
        'image': '',
        'createdAt': '2026-12-09T09:00:00Z',
      });
      await tester.pumpWidget(
        CupertinoApp(
          home: Builder(
            builder: (context) => AppPage(
              body: AppTextButton(
                onPressed: () => Navigator.push(
                  context,
                  CupertinoPageRoute(
                    builder: (_) => ChatReportFormScreen(
                      api: api,
                      conversation: Conversation.fromJson(thread()),
                      messages: [message],
                    ),
                  ),
                ),
                child: const Text('Mở báo cáo'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Mở báo cáo'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(AppFormField),
        'Người này gửi nội dung quấy rối nhiều lần.',
      );
      await tester.tap(find.byType(AppCheckRow));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Kiểm tra và gửi báo cáo'));
      await tester.tap(find.text('Kiểm tra và gửi báo cáo'));
      await tester.pumpAndSettle();
      expect(bodies, isEmpty);
      expect(find.textContaining('1 tin nhắn bạn chọn'), findsOneWidget);
      await tester.tap(find.text('Xác nhận gửi'));
      await tester.pumpAndSettle();
      expect(find.text('Lưu báo cáo thất bại'), findsOneWidget);
      expect(bodies.single['messageIds'], [7]);
      expect(bodies.single.containsKey('messages'), isFalse);
      fail = false;
      await tester.ensureVisible(find.text('Kiểm tra và gửi báo cáo'));
      await tester.tap(find.text('Kiểm tra và gửi báo cáo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xác nhận gửi'));
      await tester.pumpAndSettle();
      expect(bodies, hasLength(2));
      expect(bodies[0]['clientId'], bodies[1]['clientId']);
      expect(find.text('Mở báo cáo'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      api.close();
    },
  );

  testWidgets(
    'admin review requires reason and explicit confirmation before recording result',
    (tester) async {
      usePhoneViewport(tester);
      var reviewed = false;
      final api = BackendApi(
        client: MockClient((r) async {
          if (r.method == 'POST') {
            final data = jsonDecode(r.body) as Map;
            expect(data['revision'], 1);
            expect(data['action'], 'resolved');
            reviewed = true;
          }
          return jsonResponse({
            'report': report(
              status: reviewed ? 'resolved' : 'pending',
              feedback: reviewed ? 'Đã ghi nhận vi phạm.' : '',
            ),
          });
        }),
      );
      await tester.pumpWidget(
        CupertinoApp(
          home: ChatReportDetailScreen(api: api, id: 'report-1', admin: true),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Nội dung bằng chứng được chọn'), findsOneWidget);
      await tester.ensureVisible(find.text('Ghi nhận đã xử lý'));
      await tester.tap(find.text('Ghi nhận đã xử lý'));
      await tester.pumpAndSettle();
      expect(reviewed, isFalse);
      expect(find.text('Nhập kết quả hoặc lý do xử lý.'), findsOneWidget);
      await tester.enterText(find.byType(AppFormField), 'Đã ghi nhận vi phạm.');
      await tester.ensureVisible(find.text('Ghi nhận đã xử lý'));
      await tester.tap(find.text('Ghi nhận đã xử lý'));
      await tester.pumpAndSettle();
      expect(reviewed, isFalse);
      await tester.tap(find.text('Xác nhận'));
      await tester.pumpAndSettle();
      expect(reviewed, isTrue);
      expect(find.text('Đã ghi nhận và xử lý'), findsOneWidget);
      expect(find.text('Ghi nhận đã xử lý'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      api.close();
    },
  );

  test('late report response from previous account never restores private evidence', () async {
    final pending = Completer<http.Response>();
    final api = BackendApi(client: MockClient((r) => pending.future))
      ..token = 'old';
    final store = ChatSafetyStore(api);
    final loading = store.load(id: 'report-1');
    api.token = 'new';
    pending.complete(jsonResponse({'report': report()}));
    await loading;
    expect(store.active, isFalse);
    expect(store.detail, isNull);
    expect(
      await store.submit(
        'thread',
        'spam',
        'A valid description here for report.',
        [7],
      ),
      isFalse,
    );
    store.dispose();
    api.close();
  });
}
