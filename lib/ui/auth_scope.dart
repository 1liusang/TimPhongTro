import 'kit.dart';

import '../state/auth_store.dart';
import 'screens/auth_screen.dart';

class AuthScope extends InheritedNotifier<AuthStore> {
  const AuthScope({super.key, required AuthStore store, required super.child})
    : super(notifier: store);

  static AuthStore? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AuthScope>()?.notifier;

  static Future<bool> require(BuildContext context) async {
    final store = of(context);
    // Standalone screens in tests can supply their own stores without an app session.
    if (store == null || store.signedIn) return true;
    return await Navigator.push<bool>(
          context,
          CupertinoPageRoute(builder: (_) => AuthScreen(store: store)),
        ) ??
        false;
  }

  static Future<void> run(BuildContext context, VoidCallback action) async {
    if (await require(context) && context.mounted) action();
  }
}
