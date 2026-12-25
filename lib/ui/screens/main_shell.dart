import '../kit.dart';

import '../../state/room_store.dart';
import '../../state/listing_store.dart';
import 'post_listing_screen.dart';
import '../design_system.dart';
import '../auth_scope.dart';
import 'home_screen.dart';
import 'simple_screens.dart';
import '../interaction_scope.dart';
import '../preferences_scope.dart';
import 'preferences_screens.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.store, required this.listingStore});
  final RoomStore store;
  final ListingStore listingStore;
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int index = 0;
  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final preferences = PreferencesScope.of(context);
    final visibleIndex = auth != null && !auth.signedIn && index != 0
        ? 4
        : index;
    final setup = auth?.signedIn == true && preferences?.needsSetup == true;
    final pages = [
      if (setup)
        SearchPreferencesScreen(store: preferences!, firstTime: true)
      else
        HomeScreen(store: widget.store),
      SavedScreen(
        store: widget.store,
        onExplore: () => setState(() => index = 0),
      ),
      ListingList(store: widget.listingStore),
      MessagesScreen(store: widget.store),
      ProfileScreen(
        store: widget.store,
        listingStore: widget.listingStore,
        onExplore: () => setState(() => index = 0),
      ),
    ];
    return AppPage(
      extendBody: true,
      statusBarBackground: visibleIndex == 0 && !setup
          ? AppColors.header
          : null,
      body: SafeArea(bottom: false, child: pages[visibleIndex]),
      bottomNavigationBar: SafeArea(
        top: false,
        child: _BottomBar(
          index: visibleIndex,
          unread: InteractionScope.of(context)?.unreadCount ?? 0,
          onChanged: (value) async {
            if (value != 0 && value != 4 && !await AuthScope.require(context)) {
              return;
            }
            if (value == 1 && mounted) widget.store.loadSavedRooms();
            if (mounted) setState(() => index = value);
          },
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.index,
    required this.onChanged,
    required this.unread,
  });
  final int index;
  final ValueChanged<int> onChanged;
  final int unread;

  static const _items = [
    (CupertinoIcons.house, CupertinoIcons.house_fill, 'Trang chủ'),
    (CupertinoIcons.heart, CupertinoIcons.heart_fill, 'Đã lưu'),
    (CupertinoIcons.add, CupertinoIcons.add, 'Đăng tin'),
    (CupertinoIcons.chat_bubble, CupertinoIcons.chat_bubble_fill, 'Tin nhắn'),
    (CupertinoIcons.person, CupertinoIcons.person_fill, 'Cá nhân'),
  ];

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final compact = media.size.width < 355 || media.textScaler.scale(11) > 13;
    final duration = media.disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 240);
    return Center(
      heightFactor: 1,
      child: Container(
        key: const ValueKey('floating-navigation'),
        margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        constraints: const BoxConstraints(maxWidth: 540),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadii.navigation),
          boxShadow: AppShadows.floating,
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedAlign(
                duration: duration,
                curve: Curves.easeOutCubic,
                alignment: Alignment(-1 + 2 * index / (_items.length - 1), 0),
                child: FractionallySizedBox(
                  widthFactor: 1 / _items.length,
                  heightFactor: 1,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.selectedSurface,
                      borderRadius: BorderRadius.circular(21),
                    ),
                  ),
                ),
              ),
            ),
            Row(
              children: List.generate(_items.length, (i) {
                final selected = index == i;
                final item = _items[i];
                final color = selected
                    ? AppColors.accentStrong
                    : AppColors.muted;
                void action() => onChanged(i);
                return Expanded(
                  child: Semantics(
                    selected: selected,
                    label: item.$3,
                    value: i == 3 && unread > 0 ? '$unread tin chưa đọc' : null,
                    onTap: action,
                    excludeSemantics: true,
                    button: true,
                    child: AppTap(
                      onTap: action,
                      child: SizedBox(
                        height: compact ? 54 : 58,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AppBadge(
                              isLabelVisible: i == 3 && unread > 0,
                              label: Text(unread > 99 ? '99+' : '$unread'),
                              child: SizedBox.square(
                                dimension: compact ? 30 : 26,
                                child: Center(
                                  child: i == 2
                                      ? Container(
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              9,
                                            ),
                                            color: AppColors.accent,
                                          ),
                                          alignment: Alignment.center,
                                          child: const Icon(
                                            CupertinoIcons.plus,
                                            size: 20,
                                            color: AppColors.surface,
                                          ),
                                        )
                                      : Icon(
                                          selected ? item.$2 : item.$1,
                                          size: 23,
                                          color: color,
                                        ),
                                ),
                              ),
                            ),
                            if (!compact) ...[
                              const SizedBox(height: 4),
                              Text(
                                item.$3,
                                maxLines: 1,
                                style: TextStyle(
                                  height: 1.2,
                                  fontSize: 11,
                                  letterSpacing: -.2,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: color,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}
