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
import '../widgets/glass_panel.dart';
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
    final pages = [
      if (auth?.signedIn == true && preferences?.needsSetup == true)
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
    (AppIcons.homeOutlined, 'Trang chủ'),
    (AppIcons.favoriteBorderRounded, 'Đã lưu'),
    (AppIcons.addRounded, 'Đăng tin'),
    (AppIcons.chatBubbleOutlineRounded, 'Tin nhắn'),
    (AppIcons.personOutlineRounded, 'Cá nhân'),
  ];

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 360;
    return Container(
      key: const ValueKey('floating-navigation'),
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.navigation),
        boxShadow: AppShadows.floating,
      ),
      child: GlassPanel(
        radius: AppRadii.navigation,
        shadows: const [],
        padding: const EdgeInsets.all(6),
        child: Row(
          children: List.generate(_items.length, (i) {
            final selected = index == i;
            final item = _items[i];
            return Expanded(
              flex: selected && !compact ? 2 : 1,
              child: Semantics(
                selected: selected,
                label: item.$2,
                onTap: () => onChanged(i),
                excludeSemantics: true,
                button: true,
                child: AppTap(
                  onTap: () => onChanged(i),
                  child: AnimatedContainer(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    constraints: const BoxConstraints(minHeight: 52),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? AppColors.text : AppPalette.transparent,
                      borderRadius: BorderRadius.circular(32),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AppBadge(
                          isLabelVisible: i == 3 && unread > 0,
                          label: Text(unread > 99 ? '99+' : '$unread'),
                          child: Icon(
                            item.$1,
                            size: 22,
                            color: selected
                                ? AppColors.softGreen
                                : AppColors.text,
                          ),
                        ),
                        if (selected && !compact) ...[
                          const SizedBox(width: 7),
                          Flexible(
                            child: Text(
                              item.$2,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.softGreen,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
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
      ),
    );
  }
}
