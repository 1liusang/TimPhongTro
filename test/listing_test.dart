import 'support/phone_viewport.dart';

import 'dart:async';

import 'package:doan/ui/kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:doan/models/listing.dart';
import 'package:doan/state/listing_store.dart';
import 'package:doan/ui/screens/post_listing_screen.dart';

const photo =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=';

Listing completeListing() => Listing(
  id: 'room-1',
  latitude: 10.8,
  longitude: 106.7,
  photos: [photo],
  fields: {
    'title': 'Phòng thoáng gần trường đại học',
    'address': '12 Nguyễn Văn Bảo',
    'area': '25',
    'price': '2500000',
    'availableDate': '2026-12-01',
    'description': 'Phòng thoáng, có cửa sổ và nhà vệ sinh riêng.',
    'contactName': 'Minh Anh',
    'phone': '0912345678',
  },
);

class FailingRepository implements ListingRepository {
  bool failLoad = false;
  Completer<void>? pending;
  @override
  Future<List<Listing>> load() async {
    if (failLoad) throw StateError('disk error');
    return [];
  }

  @override
  Future<void> save(List<Listing> listings) async {
    if (pending != null) await pending!.future;
    throw StateError('disk full');
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'partial draft and photos survive a new store, editing replaces the draft',
    () async {
      final first = ListingStore();
      await first.load();
      final draft = Listing(
        id: 'draft',
        fields: {'title': 'Đang viết'},
        photos: [photo],
      );
      await first.save(draft);
      draft.fields['title'] = 'Không được tự sửa dữ liệu đã lưu';
      final reopened = ListingStore();
      await reopened.load();
      expect(reopened.listings.single.value('title'), 'Đang viết');
      expect(reopened.listings.single.photos.single, photo);
      final edited = reopened.listings.single
        ..fields['address'] = 'Địa chỉ mới';
      await reopened.save(edited);
      final third = ListingStore();
      await third.load();
      expect(third.listings, hasLength(1));
      expect(third.listings.single.value('address'), 'Địa chỉ mới');
    },
  );

  test(
    'submit validates mandatory data, then persists pending status',
    () async {
      final store = ListingStore();
      await store.load();
      await expectLater(
        store.save(Listing(id: 'empty'), submit: true),
        throwsStateError,
      );
      expect(store.listings, isEmpty);
      await store.save(completeListing(), submit: true);
      final reopened = ListingStore();
      await reopened.load();
      expect(reopened.listings.single.status, ListingStatus.pending);
    },
  );

  test(
    'roommates, invalid numbers and missing map position block submission',
    () {
      final listing = completeListing();
      expect(listing.validate(), isNull);
      listing.shared = true;
      expect(listing.validateStep(1), isNotNull);
      listing.fields['slots'] = '2';
      expect(listing.validateStep(2), isNotNull);
      listing.fields.addAll({
        'roommates': 'Hai sinh viên',
        'sharingCosts': 'Chia đều theo người',
      });
      expect(listing.validate(), isNull);
      listing.fields['price'] = 'Infinity';
      expect(listing.validateStep(1), isNotNull);
      listing.fields['price'] = '2500000';
      listing.fields['deposit'] = 'NaN';
      expect(listing.validateStep(1), isNotNull);
      listing.latitude = null;
      expect(listing.validateStep(0), isNotNull);
    },
  );

  test(
    'failed writes do not claim success and concurrent sends are blocked',
    () async {
      final repo = FailingRepository()..pending = Completer<void>();
      final store = ListingStore(repository: repo);
      await store.load();
      final saving = store.save(completeListing());
      final failure = expectLater(saving, throwsStateError);
      expect(store.saving, isTrue);
      await expectLater(store.save(completeListing()), throwsStateError);
      repo.pending!.complete();
      await failure;
      expect(store.saving, isFalse);
      expect(store.listings, isEmpty);
    },
  );

  test(
    'read failures cannot overwrite existing storage and allow retry',
    () async {
      final repo = FailingRepository()..failLoad = true;
      final store = ListingStore(repository: repo);
      await store.load();
      expect(store.error, isNotNull);
      await expectLater(store.save(completeListing()), throwsStateError);
      repo.failLoad = false;
      await store.load();
      expect(store.error, isNull);
    },
  );

  testWidgets(
    'four steps require preview confirmation before a pending listing is created',
    (tester) async {
      usePhoneViewport(tester);
      final store = ListingStore();
      await store.load();
      await tester.pumpWidget(
        CupertinoApp(
          home: PostListingScreen(store: store, initial: completeListing()),
        ),
      );
      for (var step = 0; step < 3; step++) {
        await tester.tap(find.text('Tiếp tục'));
        await tester.pumpAndSettle();
      }
      expect(find.text('Bước 4/4'), findsOneWidget);
      expect(store.listings, isEmpty);
      await tester.tap(find.text('Xem trước'));
      await tester.pumpAndSettle();
      expect(find.text('Xác nhận gửi duyệt'), findsOneWidget);
      expect(store.listings, isEmpty);
      await tester.tap(find.text('Xác nhận gửi duyệt'));
      await tester.pumpAndSettle();
      expect(store.listings.single.status, ListingStatus.pending);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'invalid first step stays on the form and can still be saved as a draft',
    (tester) async {
      usePhoneViewport(tester);
      final store = ListingStore();
      await store.load();
      await tester.pumpWidget(
        CupertinoApp(home: PostListingScreen(store: store)),
      );
      await tester.tap(find.text('Tiếp tục'));
      await tester.pumpAndSettle();
      expect(find.text('Bước 1/4'), findsOneWidget);
      await tester.enterText(find.byType(AppField).first, 'Bản nháp mới');
      await tester.tap(find.text('Lưu nháp'));
      await tester.pumpAndSettle();
      expect(store.listings.single.title, 'Bản nháp mới');
      expect(store.listings.single.status, ListingStatus.draft);
    },
  );
}
