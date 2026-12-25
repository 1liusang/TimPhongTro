import 'support/phone_viewport.dart';

import 'dart:async';
import 'dart:convert';

import 'package:doan/services/auth_repository.dart';
import 'package:doan/state/interaction_store.dart';
import 'package:doan/state/profile_store.dart';
import 'package:doan/state/room_store.dart';
import 'package:doan/ui/screens/profile_screens.dart';
import 'package:doan/ui/screens/roommate_screens.dart';
import 'package:doan/ui/widgets/profile_avatar.dart';
import 'package:doan/ui/widgets/room_card.dart';
import 'package:doan/ui/kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'interactions_test.dart' show jsonResponse;
import 'listing_test.dart' show completeListing;

const photo =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=';
Map<String, dynamic> profile() => {
  'id': 'owner',
  'name': 'Người đăng thật',
  'school': '',
  'introduction': '',
  'avatar': photo,
  'revision': 3,
  'joinedAt': null,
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
  testWidgets(
    'avatar removal stays a draft until profile save and includes loaded revision',
    (tester) async {
      usePhoneViewport(tester);
      Map? saved;
      final api = BackendApi(
        client: MockClient((r) async {
          if (r.url.path == '/profile') {
            if (r.method == 'PUT') saved = jsonDecode(r.body) as Map;
            return jsonResponse({'profile': profile()});
          }
          return jsonResponse({
            'conversations': [],
            'appointments': [],
            'requests': [],
          });
        }),
      );
      final store = InteractionStore(api, pollInterval: Duration.zero)
        ..setSession('owner');
      await tester.pumpWidget(
        CupertinoApp(
          home: Builder(
            builder: (c) => AppPage(
              body: AppTextButton(
                onPressed: () => Navigator.push(
                  c,
                  CupertinoPageRoute(
                    builder: (_) => EditPublicProfileScreen(store: store),
                  ),
                ),
                child: const Text('Mở'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Mở'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<ProfileAvatar>(find.byType(ProfileAvatar)).data,
        photo,
      );
      await tester.tap(find.text('Xóa ảnh đại diện'));
      await tester.pumpAndSettle();
      expect(saved, isNull);
      expect(tester.widget<ProfileAvatar>(find.byType(ProfileAvatar)).data, '');
      await scrollTo(tester, find.text('Lưu hồ sơ'), 160);
      await tester.tap(find.text('Lưu hồ sơ'));
      await tester.pumpAndSettle();
      expect(saved!['avatar'], '');
      expect(saved!['revision'], 3);
      expect(find.text('Mở'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      store.dispose();
      api.close();
    },
  );

  testWidgets(
    'privacy save failure keeps selection and successful retry persists switches',
    (tester) async {
      usePhoneViewport(tester);
      var fail = true;
      Map? saved;
      final values = {
        for (final k in [
          'showAvatar',
          'showSchool',
          'showIntroduction',
          'allowListingPhone',
        ])
          k: true,
      };
      final api = BackendApi(
        client: MockClient((r) async {
          if (r.method == 'GET') {
            return jsonResponse({'preferences': values, 'revision': 0});
          }
          saved = jsonDecode(r.body) as Map;
          if (fail) return jsonResponse({'error': 'Lưu thất bại'}, 500);
          return jsonResponse({
            'preferences': saved!['preferences'],
            'revision': 1,
          });
        }),
      );
      final rooms = RoomStore(initialRooms: const []);
      await tester.pumpWidget(
        CupertinoApp(
          home: ProfilePrivacyScreen(api: api, rooms: rooms),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Công khai trường học'));
      await tester.pump();
      await scrollTo(tester, find.text('Lưu quyền riêng tư'), 160);
      await tester.tap(find.text('Lưu quyền riêng tư'));
      await tester.pumpAndSettle();
      expect(find.text('Lưu thất bại'), findsOneWidget);
      expect((saved!['preferences'] as Map)['showSchool'], isFalse);
      fail = false;
      await tester.tap(find.text('Lưu quyền riêng tư'));
      await tester.pumpAndSettle();
      expect(find.text('Đã lưu quyền riêng tư.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      rooms.dispose();
      api.close();
    },
  );

  testWidgets(
    'guest can view public poster profile and active listing with no invented verification',
    (tester) async {
      usePhoneViewport(tester);
      final api = BackendApi(
        client: MockClient((r) async {
          expect(r.url.path, '/public-profiles/owner');
          expect(r.headers.containsKey('Authorization'), isFalse);
          return jsonResponse({
            'profile': profile(),
            'rooms': [
              {...completeListing().toJson(), 'ownerId': 'owner'},
            ],
          });
        }),
      );
      final rooms = RoomStore();
      await tester.pumpWidget(
        CupertinoApp(
          home: PublicPosterProfileScreen(
            api: api,
            ownerId: 'owner',
            rooms: rooms,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Người đăng thật'), findsOneWidget);
      expect(find.text('Ngày tham gia chưa được ghi nhận'), findsOneWidget);
      expect(find.text('Tin đang hiển thị (1)'), findsOneWidget);
      expect(find.textContaining('Đã xác minh'), findsNothing);
      expect(find.byType(RoomCard), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      rooms.dispose();
      api.close();
    },
  );

  test('private response from old token is ignored and missing public profile clears prior cached data', () async {
    final pending = Completer<http.Response>();
    final api = BackendApi(client: MockClient((r) => pending.future))
      ..token = 'old';
    final store = ProfilePrivacyStore(api);
    final load = store.load();
    api.token = 'new';
    pending.complete(
      jsonResponse({
        'preferences': {'showAvatar': true},
        'revision': 0,
      }),
    );
    await load;
    expect(store.values, isNull);
    expect(store.active, isFalse);
    store.dispose();
    api.close();
    var removed = false;
    final publicApi = BackendApi(
      client: MockClient(
        (r) async => removed
            ? jsonResponse({'error': 'Hồ sơ không còn công khai'}, 404)
            : jsonResponse({'profile': profile(), 'rooms': []}),
      ),
    );
    final public = PublicProfileStore(publicApi, 'owner');
    await public.load();
    expect(public.profile, isNotNull);
    removed = true;
    await public.load();
    expect(public.profile, isNull);
    expect(public.rooms, isEmpty);
    public.dispose();
    publicApi.close();
  });
}
