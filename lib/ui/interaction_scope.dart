import 'package:flutter/widgets.dart';

import '../state/interaction_store.dart';

class InteractionScope extends InheritedNotifier<InteractionStore> {
  const InteractionScope({
    super.key,
    required InteractionStore store,
    required super.child,
  }) : super(notifier: store);
  static InteractionStore? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<InteractionScope>()?.notifier;
}
