import 'dart:io';

import 'package:doan/ui/kit.dart';
import 'package:doan/ui/auth_scope.dart';
import 'package:doan/ui/notification_scope.dart';
import 'package:doan/state/notification_store.dart';
import 'package:doan/ui/screens/account_screens.dart';
import 'package:doan/ui/screens/admin_review_screen.dart';
import 'package:doan/ui/screens/appointment_booking_screen.dart';
import 'package:doan/ui/screens/appointments_screen.dart';
import 'package:doan/ui/screens/auth_screen.dart';
import 'package:doan/ui/screens/catalog_admin_screens.dart';
import 'package:doan/ui/screens/chat_report_screens.dart';
import 'package:doan/ui/screens/chat_screen.dart';
import 'package:doan/ui/screens/environment_report_form.dart';
import 'package:doan/ui/screens/environment_report_screens.dart';
import 'package:doan/ui/screens/home_screen.dart';
import 'package:doan/ui/screens/main_shell.dart';
import 'package:doan/ui/screens/notifications_screen.dart';
import 'package:doan/ui/screens/room_filter_sheet.dart';
import 'package:doan/ui/screens/interaction_screens.dart';
import 'package:doan/ui/screens/location_picker_screen.dart';
import 'package:doan/ui/screens/map_screen.dart';
import 'package:doan/ui/screens/post_listing_screen.dart';
import 'package:doan/ui/screens/preferences_screens.dart';
import 'package:doan/ui/screens/profile_screens.dart';
import 'package:doan/ui/screens/room_detail_screen.dart';
import 'package:doan/ui/screens/room_directions_screen.dart';
import 'package:doan/ui/screens/room_photo_gallery_screen.dart';
import 'package:doan/ui/screens/room_search_screen.dart';
import 'package:doan/ui/screens/roommate_screens.dart';
import 'package:doan/ui/screens/search_area_screen.dart';
import 'package:doan/ui/screens/simple_screens.dart';
import 'package:doan/ui/screens/statistics_screen.dart';
import 'package:doan/ui/screens/viewing_slots_screen.dart';
import 'package:doan/models/interactions.dart';
import 'package:doan/models/roommate_request.dart';
import 'package:doan/services/auth_repository.dart';
import 'package:doan/services/public_room_repository.dart';
import 'package:doan/state/auth_store.dart';
import 'package:doan/state/catalog_store.dart';
import 'package:doan/state/environment_store.dart';
import 'package:doan/state/interaction_store.dart';
import 'package:doan/state/listing_store.dart';
import 'package:doan/state/preferences_store.dart';
import 'package:doan/state/room_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import 'accounts_test.dart' show account, event;
import 'catalog_statistics_test.dart' show stats;
import 'chat_safety_test.dart' as safety show report;
import 'environment_reports_test.dart' show reportJson, publicJson;
import 'interactions_test.dart' show thread, appointment, jsonResponse;
import 'listing_test.dart' show completeListing;
import 'profile_test.dart' show profile;
import 'roommate_requests_test.dart' show requestData;

/// Reuses realistic existing fixtures, but walks every scroll extent instead of
/// relying on the fixed positions of the functional tests' original viewport.
void main() {
  for (final viewport in [
    (const Size(320, 700), 1.3, 'compact'),
    (const Size(700, 320), 1.3, 'landscape'),
    (const Size(768, 1024), 1.3, 'wide'),
    (const Size(320, 700), 2.0, 'large text'),
  ]) {
    testWidgets('all screen layouts: ${viewport.$3}', (tester) async {
      tester.view.physicalSize = viewport.$1;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = viewport.$2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final listing = completeListing();
      final room = PublicRoomRepository.fromJson(listing.toJson());
      final conversation = Conversation.fromJson(thread());
      final requests = <String>{};
      final api = BackendApi(
        client: MockClient((r) async {
          final p = r.url.path;
          requests.add(p);
          if (p == '/auth/login') {
            return jsonResponse({
              'token': 'layout-fixture',
              'user': {
                'id': 'audit',
                'name': 'Tài khoản kiểm tra bố cục',
                'phone': '0900000000',
                'role': 'admin',
              },
            });
          }
          if (p == '/admin/listings') {
            return jsonResponse({
              'listings': [
                {
                  'listing': listing.toJson(),
                  'ownerName': 'Người đăng kiểm tra',
                },
              ],
            });
          }
          if (p == '/admin/statistics') return jsonResponse(stats(30));
          if (p == '/admin/accounts') {
            return jsonResponse({
              'accounts': [account()],
              'total': 1,
              'nextOffset': null,
            });
          }
          if (p.startsWith('/admin/accounts/')) {
            return jsonResponse({'account': account()});
          }
          if (p == '/account-status') {
            return jsonResponse({
              'status': 'active',
              'events': [event()],
            });
          }
          if (p == '/profile-privacy' || p == '/notification-preferences') {
            return jsonResponse({
              'revision': 1,
              'preferences': {
                'showSchool': true,
                'showIntroduction': true,
                'showContactPhone': false,
                'listing': true,
                'appointment': true,
                'reminder': true,
                'roommate': true,
                'environment': true,
                'appointments': true,
                'messages': true,
                'roommateRequests': true,
              },
            });
          }
          if (p == '/search-preferences') {
            return jsonResponse({'search': null, 'revision': 0});
          }
          if (p.endsWith('/profile') || p == '/profile') {
            return jsonResponse({
              'profile': profile(),
              'rooms': [listing.toJson()],
            });
          }
          if (p.startsWith('/posters/')) {
            return jsonResponse({
              'profile': profile(),
              'rooms': [listing.toJson()],
            });
          }
          if (p.endsWith('/messages')) {
            return jsonResponse({
              'conversation': thread(),
              'messages': [
                {
                  'id': 1,
                  'senderName': 'Người đăng',
                  'text': 'Phòng còn, bạn có thể hẹn xem vào cuối tuần.',
                  'image': '',
                  'isMe': false,
                  'createdAt': '2026-12-09T12:00:00Z',
                },
              ],
            });
          }
          if (p.contains('chat-reports/') && !p.endsWith('chat-reports')) {
            return jsonResponse({'report': safety.report()});
          }
          return jsonResponse({
            'conversations': [thread()],
            'appointments': [appointment()],
            'requests': [requestData()],
            'listings': [listing.toJson()],
            'reports': p.contains('chat-reports')
                ? [safety.report()]
                : p.contains('public')
                ? [publicJson()]
                : [reportJson()],
            'slots': [],
            'groups': {},
            'notifications': [],
            'unread': 0,
          });
        }),
      );
      final auth = AuthStore(api);
      final guest = AuthStore(api);
      await auth.login('0900000000', 'fixture-password');
      final rooms = RoomStore();
      final listings = ListingStore()..listings.add(listing);
      final notifications = NotificationStore(api)
        ..setSession('audit')
        ..pause(true);
      final interactions = InteractionStore(api, pollInterval: Duration.zero)
        ..setSession('audit');
      final environment = EnvironmentStore(api)..setSession('audit');
      final catalog = CatalogStore(api, admin: true);
      final preferences = PreferencesStore(api, rooms)..setSession('audit');
      final pages = <String, Widget Function()>{
        'main navigation': () =>
            MainShell(store: rooms, listingStore: listings),
        'home': () => HomeScreen(store: rooms),
        'filters': () => Builder(
          builder: (context) => AppPage(
            body: AppButton(
              key: const ValueKey('open-filters'),
              onPressed: () => showRoomFilters(context, rooms),
              child: const Text('Bộ lọc phòng'),
            ),
          ),
        ),
        'saved': () => SavedScreen(store: rooms, onExplore: () {}),
        'profile': () => ProfileScreen(
          store: rooms,
          listingStore: listings,
          onExplore: () {},
        ),
        'guest profile': () => AuthScope(
          store: guest,
          child: ProfileScreen(
            store: rooms,
            listingStore: listings,
            onExplore: () {},
          ),
        ),
        'notifications': () => NotificationScope(
          store: notifications,
          listings: listings,
          child: NotificationsScreen(rooms: rooms),
        ),
        'search': () => RoomSearchScreen(store: rooms),
        'search area': () => SearchAreaScreen(store: rooms),
        'map': () => RoomMapScreen(store: rooms),
        'selected map': () {
          rooms.mapSelectedRoomId = rooms.rooms.first.id;
          return RoomMapScreen(store: rooms);
        },
        'location picker': () => const LocationPickerScreen(),
        'room detail': () => RoomDetailScreen(room: room, store: rooms),
        'photo gallery': () => RoomPhotoGalleryScreen(room: room),
        'directions': () => RoomDirectionsScreen(room: room),
        'listing management': () => MyListingsScreen(store: listings),
        'listing wizard': () =>
            PostListingScreen(store: listings, initial: listing),
        'listing preview': () => ListingPreviewScreen(listing: listing),
        'fallback booking': () =>
            AppointmentBookingScreen(room: room, store: rooms),
        'fallback appointments': () => AppointmentsScreen(store: rooms),
        'fallback chat': () => ChatScreen(room: room, store: rooms),
        'conversations': () =>
            ConversationsView(store: interactions, fullPage: true),
        'direct chat': () =>
            DirectChatScreen(store: interactions, conversation: conversation),
        'remote booking': () =>
            RemoteBookingScreen(store: interactions, room: room),
        'remote appointments': () =>
            RemoteAppointmentsScreen(store: interactions),
        'viewing slots': () => ViewingSlotsScreen(
          api: api,
          listingId: listing.id,
          title: listing.title,
        ),
        'roommate application': () =>
            RoommateApplyScreen(store: interactions, room: room),
        'roommate requests': () => RoommateRequestsScreen(store: interactions),
        'applicant profile': () => ApplicantProfileScreen(
          store: interactions,
          request: RoommateRequest.fromJson(requestData()),
        ),
        'edit public profile': () =>
            EditPublicProfileScreen(store: interactions),
        'public poster': () =>
            PublicPosterProfileScreen(api: api, ownerId: 'owner', rooms: rooms),
        'privacy': () => ProfilePrivacyScreen(api: api, rooms: rooms),
        'search preferences': () => SearchPreferencesScreen(store: preferences),
        'notification preferences': () =>
            NotificationPreferencesScreen(api: api),
        'report room picker': () =>
            ChooseReportRoomScreen(environment: environment, rooms: rooms),
        'environment form': () =>
            EnvironmentReportForm(store: environment, room: room),
        'my environment reports': () =>
            MyEnvironmentReportsScreen(store: environment, rooms: rooms),
        'admin environment reports': () =>
            AdminEnvironmentReportsScreen(store: environment),
        'chat report form': () => ChatReportFormScreen(
          api: api,
          conversation: conversation,
          messages: const [],
        ),
        'chat reports': () => ChatReportsScreen(api: api),
        'admin chat reports': () => ChatReportsScreen(api: api, admin: true),
        'chat report detail': () =>
            ChatReportDetailScreen(api: api, id: 'report-1', admin: true),
        'admin review': () =>
            AdminReviewScreen(api: api, onChanged: () async {}),
        'admin accounts': () => AdminAccountsScreen(api: api),
        'admin account detail': () =>
            AdminAccountDetailScreen(api: api, id: 'owner'),
        'account status': () => AccountStatusScreen(api: api),
        'admin catalog': () => AdminCatalogScreen(api: api),
        'school catalog form': () =>
            CatalogEntryFormScreen(store: catalog, kind: 'schools'),
        'admin statistics': () => AdminStatisticsScreen(api: api),
        'authentication': () => AuthScreen(store: auth),
      };
      final failures = <String>[];
      final diagnostics = <String>[];
      final originalErrorHandler = FlutterError.onError;
      var currentPage = '';
      FlutterError.onError = (details) {
        diagnostics.add('$currentPage / ${viewport.$3}\n${details.toString()}');
        failures.add(
          '$currentPage / ${viewport.$3}: ${details.exceptionAsString()}',
        );
      };
      try {
        for (final page in pages.entries) {
          currentPage = page.key;
          await tester.pumpWidget(
            CupertinoApp(
              key: ValueKey(page.key),
              home: AuthScope(store: auth, child: page.value()),
            ),
          );
          for (var frame = 0; frame < 6; frame++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          if (page.key == 'filters') {
            await tester.tap(find.byKey(const ValueKey('open-filters')));
            await tester.pumpAndSettle();
          }
          if (page.key == 'map' || page.key == 'selected map') {
            final overlay = tester.getRect(
              find.byKey(const ValueKey('map-results-overlay')),
            );
            final credit = tester.getRect(
              find.byWidgetPredicate(
                (w) => w is AppTap && w.label == 'Bản quyền OpenStreetMap',
              ),
            );
            expect(
              overlay.bottom,
              lessThanOrEqualTo(credit.top),
              reason: 'Map controls must leave attribution visible',
            );
          }
          final passes = page.key == 'listing wizard'
              ? 4
              : page.key == 'authentication'
              ? 3
              : 1;
          for (var pass = 0; pass < passes; pass++) {
            if (pass > 0) {
              final action = page.key == 'listing wizard'
                  ? find.text('Tiếp tục')
                  : pass == 1
                  ? find.text('Chưa có tài khoản? Đăng ký')
                  : find.text('Quên mật khẩu?');
              await Scrollable.ensureVisible(
                tester.element(action),
                alignment: .5,
              );
              await tester.pumpAndSettle();
              await tester.tap(action);
              await tester.pumpAndSettle();
              currentPage = '${page.key} step $pass';
            }
            for (var step = 0; step < 35; step++) {
              var moved = false;
              for (final element
                  in find.byType(Scrollable).evaluate().toList()) {
                if (!element.mounted) continue;
                final position =
                    (element as StatefulElement).state as ScrollableState;
                if (position.position.axis != Axis.vertical) continue;
                final next = (position.position.pixels + 230).clamp(
                  0.0,
                  position.position.maxScrollExtent,
                );
                if (next > position.position.pixels) {
                  position.position.jumpTo(next);
                  moved = true;
                }
              }
              if (!moved) break;
              for (var frame = 0; frame < 6; frame++) {
                await tester.pump(const Duration(milliseconds: 100));
              }
            }
          }
        }
        debugPrint(
          'Verified ${pages.length} screens with scroll extents and form states / ${viewport.$3}',
        );
      } finally {
        await tester.pumpWidget(const SizedBox());
        auth.dispose();
        guest.dispose();
        rooms.dispose();
        listings.dispose();
        interactions.dispose();
        environment.dispose();
        catalog.dispose();
        preferences.dispose();
        notifications.dispose();
        api.close();
        FlutterError.onError = originalErrorHandler;
        File('tmp/ui-layout-${viewport.$3.replaceAll(' ', '-')}.txt')
            .writeAsStringSync(diagnostics.join('\n\n'));
      }
      expect(failures, isEmpty, reason: failures.join('\n'));
    });
  }
}
