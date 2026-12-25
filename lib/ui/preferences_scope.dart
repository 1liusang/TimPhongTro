import 'kit.dart';

import '../state/preferences_store.dart';

class PreferencesScope extends InheritedNotifier<PreferencesStore> {
  const PreferencesScope({
    super.key,
    required PreferencesStore store,
    required super.child,
  }) : super(notifier: store);
  static PreferencesStore? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PreferencesScope>()?.notifier;
}
