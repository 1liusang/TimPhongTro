import '../kit.dart';

import '../../models/room.dart';
import '../../state/room_store.dart';
import '../auth_scope.dart';

Future<void> toggleRoomSaved(
  BuildContext context,
  RoomStore store,
  Room room,
) async {
  if (!await AuthScope.require(context) || !context.mounted) return;
  final error = await store.toggleSaved(room);
  if (context.mounted) showSaveError(context, error);
}

void showSaveError(BuildContext context, String? error) {
  if (context.mounted && error != null) {
    AppMessenger.of(context).showSnackBar(AppNotice(content: Text(error)));
  }
}
