import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void usePhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = Size(
    const int.fromEnvironment('UI_AUDIT_WIDTH', defaultValue: 430).toDouble(),
    const int.fromEnvironment('UI_AUDIT_HEIGHT', defaultValue: 932).toDouble(),
  );
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = double.parse(
    const String.fromEnvironment('UI_AUDIT_TEXT_SCALE', defaultValue: '1'),
  );
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}
