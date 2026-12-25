import 'kit.dart';

import '../state/notification_store.dart';
import '../state/listing_store.dart';

class NotificationScope extends InheritedNotifier<NotificationStore> {
  const NotificationScope({
    super.key,
    required NotificationStore store,
    required this.listings,
    required super.child,
  }) : super(notifier: store);
  final ListingStore listings;
  static NotificationScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<NotificationScope>();
}
