import 'dart:io';

import 'package:doan/ui/kit.dart';
import 'package:doan/ui/design_system.dart';
import 'package:flutter/material.dart' as material;
import 'package:flutter_test/flutter_test.dart';

import 'support/authenticated_app.dart';
import 'support/phone_viewport.dart';

void expectNoMaterial() {
  expect(find.byType(material.Material), findsNothing);
  expect(find.byType(material.Scaffold), findsNothing);
  expect(find.byType(material.AppBar), findsNothing);
  expect(find.byType(material.InkWell), findsNothing);
  expect(find.byType(material.TextField), findsNothing);
  expect(find.byType(material.AlertDialog), findsNothing);
}

void main() {
  testWidgets('compact navigation keeps all five touch targets at least 48dp', (
    tester,
  ) async {
    usePhoneViewport(tester);
    tester.view.physicalSize = const Size(320, 700);
    await tester.pumpWidget(await authenticatedApp());
    await tester.pumpAndSettle();
    for (final label in [
      'Trang chủ',
      'Đã lưu',
      'Đăng tin',
      'Tin nhắn',
      'Cá nhân',
    ]) {
      final size = tester.getSize(find.bySemanticsLabel(label));
      expect(size.width, greaterThanOrEqualTo(48), reason: label);
      expect(size.height, greaterThanOrEqualTo(48), reason: label);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'horizontal edge swipes never trigger refresh; vertical pull does',
    (tester) async {
      usePhoneViewport(tester);
      var refreshes = 0;
      Widget surface(Axis axis) => CupertinoApp(
        home: AppPage(
          body: AppRefresh(
            key: ValueKey(axis),
            onRefresh: () async {
              refreshes++;
            },
            child: ListView(
              scrollDirection: axis,
              physics: const AlwaysScrollableScrollPhysics(
                parent: ClampingScrollPhysics(),
              ),
              children: [
                SizedBox(width: 700, height: 1200, child: Text(axis.name)),
              ],
            ),
          ),
        ),
      );
      await tester.pumpWidget(surface(Axis.horizontal));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(220, 0));
      await tester.pumpAndSettle();
      expect(refreshes, 0);
      await tester.pumpWidget(surface(Axis.vertical));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, 220));
      await tester.pumpAndSettle();
      expect(refreshes, 1);
    },
  );

  test('application source and icon assets do not depend on Material UI', () {
    for (final file
        in Directory('lib')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))) {
      final source = file.readAsStringSync();
      expect(source, isNot(contains('/admin/')), reason: file.path);
      expect(source, isNot(contains('isAdmin')), reason: file.path);
      expect(source, isNot(contains('Quản trị •')), reason: file.path);
      expect(
        source,
        isNot(contains('package:flutter/src/material/')),
        reason: file.path,
      );
      expect(
        source.contains('package:flutter/material.dart'),
        isFalse,
        reason: file.path,
      );
      expect(
        source.contains('package:tdesign_flutter'),
        isFalse,
        reason: file.path,
      );
    }
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('uses-material-design: false'),
    );
  });

  testWidgets(
    'home, filters, saved and profile render without Material widgets',
    (tester) async {
      usePhoneViewport(tester);
      await tester.pumpWidget(await authenticatedApp());
      await tester.pumpAndSettle();
      expectNoMaterial();
      await tester.tap(find.byTooltip('Bộ lọc').first);
      await tester.pumpAndSettle();
      expect(find.text('Bộ lọc phòng'), findsOneWidget);
      expectNoMaterial();
      await tester.tap(find.text('Áp dụng'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Đã lưu'));
      await tester.pumpAndSettle();
      expectNoMaterial();
      await tester.tap(find.bySemanticsLabel('Cá nhân'));
      await tester.pumpAndSettle();
      expectNoMaterial();
    },
  );

  testWidgets(
    'compact phone controls support enlarged text and keyboard insets',
    (tester) async {
      usePhoneViewport(tester);
      tester.view.physicalSize = const Size(320, 700);
      final form = GlobalKey<FormState>();
      var selected = false;
      await tester.pumpWidget(
        CupertinoApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 700),
              textScaler: TextScaler.linear(1.3),
              viewInsets: EdgeInsets.only(bottom: 250),
            ),
            child: StatefulBuilder(
              builder: (context, update) => AppPage(
                appBar: const AppHeader(title: Text('Thông tin liên hệ')),
                body: Form(
                  key: form,
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      AppFormField(
                        decoration: const AppInput(labelText: 'Số điện thoại'),
                        validator: (value) => value == '0912345678'
                            ? null
                            : 'Nhập số điện thoại hợp lệ.',
                      ),
                      const SizedBox(height: 12),
                      AppToggleRow(
                        title: const Text('Nhận thông báo lịch hẹn'),
                        value: selected,
                        onChanged: (value) => update(() => selected = value),
                      ),
                      const SizedBox(height: 12),
                      AppSegments<bool>(
                        segments: const [
                          AppSegment(
                            value: false,
                            label: Text('Phòng cho thuê'),
                          ),
                          AppSegment(value: true, label: Text('Ở ghép')),
                        ],
                        selected: {selected},
                        onSelectionChanged: (v) =>
                            update(() => selected = v.single),
                      ),
                      AppButton(
                        onPressed: () => form.currentState!.validate(),
                        child: const Text('Lưu liên hệ'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.enterText(find.byType(AppFormField), '0912345678');
      expect(form.currentState!.validate(), isTrue);
      await tester.tap(find.text('Nhận thông báo lịch hẹn'));
      await tester.pumpAndSettle();
      expect(selected, isTrue);
      expect(tester.takeException(), isNull);
      expectNoMaterial();
      expect(AppColors.background, const Color(0xFFFAF9F6));
    },
  );
}
