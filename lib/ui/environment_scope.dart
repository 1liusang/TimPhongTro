import 'package:flutter/widgets.dart';

import '../state/environment_store.dart';

class EnvironmentScope extends InheritedNotifier<EnvironmentStore> {
  const EnvironmentScope({
    super.key,
    required EnvironmentStore store,
    required super.child,
  }) : super(notifier: store);
  static EnvironmentStore? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<EnvironmentScope>()?.notifier;
}
