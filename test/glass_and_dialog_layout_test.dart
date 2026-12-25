import 'package:doan/ui/kit.dart';
import 'package:doan/ui/design_system.dart';
import 'package:doan/ui/widgets/glass_panel.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'frosted overlays are clipped and become opaque for accessibility',
    (tester) async {
      Widget surface({required bool highContrast}) => CupertinoApp(
        home: MediaQuery(
          data: MediaQueryData(highContrast: highContrast),
          child: const Center(
            child: SizedBox(
              width: 240,
              height: 64,
              child: GlassPanel(child: Text('Thanh điều khiển')),
            ),
          ),
        ),
      );
      await tester.pumpWidget(surface(highContrast: false));
      expect(find.byType(BackdropFilter), findsOneWidget);
      final clip = tester.getRect(find.byType(ClipRRect));
      final blur = tester.getRect(find.byType(BackdropFilter));
      expect(blur, clip);
      expect(blur.size, const Size(240, 64));
    final sheen = tester.widgetList<DecoratedBox>(find.byType(DecoratedBox))
        .map((w) => w.decoration).whereType<BoxDecoration>()
        .firstWhere((d) => d.gradient != null).gradient! as LinearGradient;
    expect(sheen.colors.every((color) => color.a >= .83), isTrue);
      await tester.pumpWidget(surface(highContrast: true));
      expect(find.byType(BackdropFilter), findsNothing);
      final paint = tester
          .widgetList<DecoratedBox>(find.byType(DecoratedBox))
          .where((w) => w.decoration is BoxDecoration)
          .map((w) => w.decoration as BoxDecoration);
      expect(paint.any((d) => d.color == AppColors.surface), isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('long confirmation remains scrollable above a compact keyboard', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var confirmed = false;
    await tester.pumpWidget(
      CupertinoApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(2),
            viewInsets: const EdgeInsets.only(bottom: 200),
          ),
          child: child!,
        ),
        home: Builder(
          builder: (context) => AppPage(
            body: Center(
              child: AppButton(
                onPressed: () => showAppDialog<void>(
                  context: context,
                  builder: (ctx) => AppDialog(
                    title: const Text('Xác nhận thông tin trước khi gửi'),
                    content: const Text(
                      'Nội dung dài vẫn cần đọc được khi bàn phím đang mở. '
                      'Bạn có thể cuộn để kiểm tra toàn bộ thông tin và chọn thao tác cuối cùng.',
                    ),
                    actions: [
                      AppButton(
                        onPressed: () {
                          confirmed = true;
                          Navigator.pop(ctx);
                        },
                        child: const Text('Xác nhận gửi'),
                      ),
                    ],
                  ),
                ),
                child: const Text('Mở xác nhận'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Mở xác nhận'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('Xác nhận gửi'),
      100,
      scrollable: find
          .descendant(
            of: find.byType(AppDialog),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await Scrollable.ensureVisible(
      tester.element(find.text('Xác nhận gửi')),
      alignment: .5,
    );
    await tester.pumpAndSettle();
    expect(tester.getRect(find.text('Xác nhận gửi')).bottom, lessThan(280));
    await tester.tap(find.text('Xác nhận gửi'));
    await tester.pumpAndSettle();
    expect(confirmed, isTrue);
    expect(tester.takeException(), isNull);
  });
}
