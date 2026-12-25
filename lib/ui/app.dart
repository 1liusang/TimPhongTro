import 'kit.dart';

import 'package:flutter_localizations/flutter_localizations.dart';

import '../state/room_store.dart';
import '../state/listing_store.dart';
import '../state/auth_store.dart';
import '../services/auth_repository.dart';
import '../services/remote_listing_repository.dart';
import '../services/public_room_repository.dart';
import '../services/saved_room_repository.dart';
import '../state/interaction_store.dart';
import 'interaction_scope.dart';
import 'auth_scope.dart';
import 'design_system.dart';
import 'screens/main_shell.dart';
import '../state/environment_store.dart';
import 'environment_scope.dart';
import '../state/notification_store.dart';
import 'notification_scope.dart';
import '../state/preferences_store.dart';
import 'preferences_scope.dart';
import '../state/catalog_store.dart';
import 'catalog_scope.dart';
import '../models/search_place.dart';

class TroTotApp extends StatefulWidget {
  const TroTotApp({
    super.key,
    this.api,
    this.authStore,
    this.roomStore,
    this.interactionsEnabled = true,
  });
  final BackendApi? api;
  final AuthStore? authStore;
  final RoomStore? roomStore;
  final bool interactionsEnabled;
  @override
  State<TroTotApp> createState() => _TroTotAppState();
}

class _TroTotAppState extends State<TroTotApp> with WidgetsBindingObserver {
  late final RoomStore store;
  late final BackendApi api;
  late final AuthStore auth;
  late final ListingStore listingStore;
  InteractionStore? interactions;
  EnvironmentStore? environment;
  String? userId;
  late final NotificationStore notifications;
  late final PreferencesStore preferences;
  late final CatalogStore catalog;

  @override
  void initState() {
    super.initState();
    api = widget.authStore?.api ?? widget.api ?? BackendApi();
    store =
        widget.roomStore ??
        RoomStore(
          repository: PublicRoomRepository(api),
          savedRepository: SavedRoomRepository(api),
          initialRooms: const [],
        );
    if (widget.roomStore == null) store.setSearchPlace(defaultSearchPlace, 3);
    auth = widget.authStore ?? AuthStore(api);
    catalog = CatalogStore(api);
    catalog.load();
    preferences = PreferencesStore(api, store);
    notifications = NotificationStore(api);
    if (widget.interactionsEnabled) interactions = InteractionStore(api);
    if (widget.interactionsEnabled) {
      environment = EnvironmentStore(api, onChanged: store.loadPublicRooms);
    }
    WidgetsBinding.instance.addObserver(this);
    listingStore = ListingStore(repository: RemoteListingRepository(api));
    listingStore.onChanged = store.loadPublicRooms;
    listingStore.changeState = (listing, action) async {
      await api.request(
        'POST',
        '/listings/${Uri.encodeComponent(listing.id)}/state',
        {'action': action, 'revision': listing.revision},
      );
      await listingStore.load();
      await store.loadPublicRooms();
    };
    listingStore.clearSession();
    store.clearPersonalData();
    auth.addListener(sessionChanged);
    sessionChanged();
    store.loadPublicRooms();
  }

  void sessionChanged() {
    if (auth.user?.id == userId) return;
    if (userId != null) store.resetSearchSession();
    userId = auth.user?.id;
    preferences.setSession(userId);
    notifications.setSession(userId);
    interactions?.setSession(userId);
    environment?.setSession(userId);
    store.clearPersonalData();
    listingStore.clearSession();
    if (userId != null) {
      listingStore.load();
      store.loadSavedRooms();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    interactions?.dispose();
    notifications.dispose();
    preferences.dispose();
    catalog.dispose();
    environment?.dispose();
    store.dispose();
    listingStore.dispose();
    auth.removeListener(sessionChanged);
    if (widget.authStore == null) auth.dispose();
    if (widget.api == null && widget.authStore == null) api.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    interactions?.pause(state != AppLifecycleState.resumed);
    notifications.pause(state != AppLifecycleState.resumed);
    if (state == AppLifecycleState.resumed) notifications.refresh();
    if (state == AppLifecycleState.resumed) catalog.load();
  }

  @override
  Widget build(BuildContext context) => CupertinoApp(
    debugShowCheckedModeBanner: false,
    title: 'Trọ Tốt',
    locale: const Locale('vi'),
    supportedLocales: const [Locale('vi'), Locale('en')],
    localizationsDelegates: const [
      GlobalCupertinoLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
    ],
    builder: (context, child) => CatalogScope(
      store: catalog,
      child: PreferencesScope(
        store: preferences,
        child: NotificationScope(
          store: notifications,
          listings: listingStore,
          child: AuthScope(
            store: auth,
            child: environment == null
                ? child!
                : EnvironmentScope(
                    store: environment!,
                    child: InteractionScope(
                      store: interactions!,
                      child: child!,
                    ),
                  ),
          ),
        ),
      ),
    ),
    theme: const CupertinoThemeData(
      primaryColor: AppColors.accent,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.background,
      barBackgroundColor: AppColors.background,
      textTheme: CupertinoTextThemeData(
        textStyle: TextStyle(
          fontFamily: 'BeVietnam',
          fontSize: 15,
          height: 1.4,
          color: AppColors.text,
        ),
        actionTextStyle: TextStyle(
          fontFamily: 'BeVietnam',
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: AppColors.accent,
        ),
        navTitleTextStyle: TextStyle(
          fontFamily: 'BeVietnam',
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: AppColors.text,
        ),
      ),
    ),
    home: MainShell(store: store, listingStore: listingStore),
  );
}
