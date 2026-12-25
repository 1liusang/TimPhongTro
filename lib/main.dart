import 'ui/kit.dart';

import 'package:flutter/services.dart';

import 'ui/app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Color(0x00000000),
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Color(0xFFF0F2EA),
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const TroTotApp());
}
