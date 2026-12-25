import 'package:doan/ui/kit.dart';
import 'package:doan/ui/widgets/osm_map.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/phone_viewport.dart';
import 'support/authenticated_app.dart';

void main() {
  testWidgets('extended page keeps its canvas behind floating navigation', (
    tester,
  ) async {
    usePhoneViewport(tester);
    await tester.pumpWidget(
      const CupertinoApp(
        home: AppPage(
          extendBody: true,
          body: ColoredBox(
            key: ValueKey('scroll-canvas'),
            color: Color(0xFFE2F3A8),
          ),
          bottomNavigationBar: SizedBox(
            key: ValueKey('overlay-navigation'),
            height: 72,
            child: ColoredBox(color: Color(0xFFFFFFFF)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final canvas = tester.getRect(find.byKey(const ValueKey('scroll-canvas')));
    final navigation = tester.getRect(
      find.byKey(const ValueKey('overlay-navigation')),
    );
    expect(canvas.bottom, navigation.bottom);
    expect(canvas.overlaps(navigation), isTrue);
  });

  testWidgets(
    'map attribution stays a small footer and cannot wash out the map',
    (tester) async {
      usePhoneViewport(tester);
      await tester.pumpWidget(
        CupertinoApp(
          home: AppPage(
            body: Center(
              child: SizedBox(
                width: 320,
                height: 400,
                child: Stack(children: [osmAttribution()]),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final credit = find.byWidgetPredicate(
        (widget) =>
            widget is AppTap && widget.label == 'Bản quyền OpenStreetMap',
      );
      expect(tester.getSize(credit).height, 48);
      expect(tester.getSize(credit).width, 210);
    },
  );

  testWidgets(
    'navigation floats without an exterior border and content scrolls clear',
    (tester) async {
      usePhoneViewport(tester);
      await tester.pumpWidget(await authenticatedApp());
      await tester.pumpAndSettle();
      final shell = tester.widget<Container>(
        find.byKey(const ValueKey('floating-navigation')),
      );
      final decoration = shell.decoration! as BoxDecoration;
      expect(decoration.border, isNull);
      expect(decoration.boxShadow, isNotEmpty);
      await tester.tap(find.bySemanticsLabel('Cá nhân'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Cài đặt thông báo'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await Scrollable.ensureVisible(
        tester.element(find.text('Cài đặt thông báo')),
        alignment: .4,
      );
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.text('Cài đặt thông báo')).bottom,
        lessThan(
          tester.getRect(find.byKey(const ValueKey('floating-navigation'))).top,
        ),
      );
    },
  );
}
