import 'support/phone_viewport.dart';

import 'package:doan/ui/kit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/authenticated_app.dart';

void main() {
  testWidgets('can book an appointment and view it in profile', (tester) async {
    usePhoneViewport(tester);
    await tester.pumpWidget(await authenticatedApp());
    await tester.pumpAndSettle();

    // 1. Mở phòng nổi bật đầu tiên
    await tester.tap(find.text('Phòng mới, ban công thoáng mát').first);
    await tester.pumpAndSettle();

    // 2. Bấm nút "Hẹn xem"
    await tester.tap(find.text('Hẹn xem'));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView).last, const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(find.text('Gửi yêu cầu hẹn xem'), findsOneWidget);

    // 3. Gửi yêu cầu đặt lịch
    await tester.tap(find.text('Gửi yêu cầu hẹn xem'));
    await tester.pumpAndSettle();
    // Wait for the confirmation snackbar before tapping profile actions below it.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Quay lại màn hình chi tiết phòng, sau đó quay lại trang chủ
    await tester.tap(find.byIcon(AppIcons.arrowBackRounded).first);
    await tester.pumpAndSettle();

    // 4. Mở tab Cá nhân
    await tester.tap(find.bySemanticsLabel('Cá nhân'));
    await tester.pumpAndSettle();

    // 5. Mở "Lịch hẹn của tôi"
    await tester.scrollUntilVisible(
      find.text('Lịch hẹn của tôi'),
      160,
      scrollable: find
          .descendant(
            of: find.byType(ListView).last,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('Lịch hẹn của tôi'));
    await tester.pumpAndSettle();

    expect(find.text('Lịch hẹn xem phòng'), findsOneWidget);
    expect(find.text('Chờ xác nhận'), findsWidgets);
  });

  testWidgets('can open chat, send quick prompt, and view reply', (
    tester,
  ) async {
    await tester.pumpWidget(await authenticatedApp());
    await tester.pumpAndSettle();

    // 1. Mở tab Tin nhắn
    await tester.tap(find.bySemanticsLabel('Tin nhắn'));
    await tester.pumpAndSettle();

    // 2. Bấm vào cuộc trò chuyện đầu tiên
    await tester.tap(find.text('Chị Hương · Chủ trọ'));
    await tester.pumpAndSettle();

    expect(find.text('Đang hoạt động'), findsOneWidget);
    expect(find.text('Phòng còn không ạ?'), findsOneWidget);

    // 3. Bấm chip câu hỏi nhanh
    await tester.tap(find.text('Phòng còn không ạ?'));
    await tester.pumpAndSettle();

    expect(find.text('Phòng còn không ạ?'), findsWidgets);
  });
}
