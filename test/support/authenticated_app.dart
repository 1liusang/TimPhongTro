import 'dart:convert';

import 'package:doan/services/auth_repository.dart';
import 'package:doan/state/auth_store.dart';
import 'package:doan/state/room_store.dart';
import 'package:doan/models/catalog.dart';
import 'package:doan/ui/app.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Future<TroTotApp> authenticatedApp() async {
  final api = BackendApi(
    client: MockClient((request) async {
      if (request.url.path == '/catalog') {
        return http.Response(
          jsonEncode({
            'groups': {
              for (final group in defaultCatalogLabels.entries)
                group.key: [
                  for (final entry in group.value.entries)
                    {
                      'id': '${group.key}-${entry.key}',
                      'kind': group.key,
                      'value': entry.key,
                      'label': entry.value,
                      'description': '',
                      'active': true,
                      'position': 0,
                      'revision': 1,
                    },
                ],
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      final body = request.url.path == '/auth/login'
          ? {
              'token': 'test-token',
              'user': {
                'id': 'test-user',
                'name': 'Sinh viên',
                'phone': '0912345678',
              },
            }
          : {'listings': [], 'ok': true};
      return http.Response(
        jsonEncode(body),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }),
  );
  final store = AuthStore(api);
  await store.login('0912345678', 'password123');
  return TroTotApp(
    api: api,
    authStore: store,
    roomStore: RoomStore(),
    interactionsEnabled: false,
  );
}
