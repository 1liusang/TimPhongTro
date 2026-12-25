import '../kit.dart';
import '../design_system.dart';

import '../../models/search_place.dart';
import '../../services/place_search.dart';
import '../../state/room_store.dart';
import '../map_location.dart';
import '../widgets/search_area_preview.dart';
import 'location_picker_screen.dart';
import '../catalog_scope.dart';

import 'package:latlong2/latlong.dart';

double? _parseRadius(String? text) {
  final value = double.tryParse((text ?? '').trim().replaceAll(',', '.'));
  return value != null && value.isFinite && value > 0 ? value : null;
}

class SearchAreaScreen extends StatefulWidget {
  const SearchAreaScreen({super.key, required this.store, this.placeSearch});
  final RoomStore store;
  final PlaceSearch? placeSearch;
  @override
  State<SearchAreaScreen> createState() => _SearchAreaScreenState();
}

class _SearchAreaScreenState extends State<SearchAreaScreen> {
  final scroll = ScrollController();
  final radiusField = GlobalKey<FormFieldState<String>>();
  final query = TextEditingController();
  final customRadius = TextEditingController();
  final form = GlobalKey<FormState>();
  late SearchPlace selected = widget.store.searchPlace;
  late double radius = widget.store.maxDistanceKm ?? 3;
  late bool custom = ![1, 3, 5].contains(radius);
  List<SearchPlace> results = [];
  bool loading = false, locating = false;
  bool searched = false;
  late bool customEdited;
  String? error;
  int requestId = 0;

  @override
  void initState() {
    super.initState();
    customEdited = custom;
    customRadius.text = radius == radius.roundToDouble()
        ? radius.toInt().toString()
        : radius.toString().replaceAll('.', ',');
  }

  @override
  void dispose() {
    scroll.dispose();
    query.dispose();
    customRadius.dispose();
    super.dispose();
  }

  double? get draftRadius => custom ? _parseRadius(customRadius.text) : radius;

  void _resetResults() {
    requestId++;
    results = [];
    loading = false;
    searched = false;
    error = null;
    locating = false;
  }

  void _showTop() {
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  void selectPlace(SearchPlace place) {
    FocusScope.of(context).unfocus();
    setState(() {
      selected = place;
      query.clear();
      _resetResults();
    });
    _showTop();
  }

  Future<void> search([String? text]) async {
    final term = (text ?? query.text).trim();
    _showTop();
    if (term.length < 2) {
      setState(() {
        _resetResults();
        error = 'Nhập ít nhất 2 ký tự để tìm địa điểm.';
      });
      return;
    }
    FocusScope.of(context).unfocus();
    query.text = term;
    setState(() {
      _resetResults();
      loading = true;
      searched = true;
    });
    final currentRequest = requestId;
    try {
      final places = await (widget.placeSearch ?? PlaceSearch()).search(term);
      if (mounted && currentRequest == requestId) {
        setState(() => results = places);
      }
    } catch (_) {
      if (mounted && currentRequest == requestId) {
        setState(
          () => error =
              'Không tải được địa điểm. Thử lại hoặc chọn mốc trên bản đồ.',
        );
      }
    } finally {
      if (mounted && currentRequest == requestId) {
        setState(() => loading = false);
      }
    }
  }

  Future<void> locate() async {
    if (locating) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _resetResults();
      locating = true;
    });
    final currentRequest = requestId;
    try {
      final point = await MapLocation.current(refresh: true);
      if (mounted && currentRequest == requestId) {
        selectPlace(
          SearchPlace(
            'Vị trí hiện tại',
            'Vị trí thiết bị tại thời điểm chọn',
            point,
          ),
        );
      }
    } catch (error) {
      if (mounted && currentRequest == requestId) {
        AppMessenger.of(context)
            .showSnackBar(AppNotice(content: Text('$error')));
      }
    } finally {
      if (mounted && currentRequest == requestId) {
        setState(() => locating = false);
      }
    }
  }

  Future<void> pickOnMap() async {
    FocusScope.of(context).unfocus();
    if (locating) {
      setState(_resetResults);
    }
    final point = await Navigator.push<LatLng>(
      context,
      CupertinoPageRoute(
        builder: (_) => LocationPickerScreen(
          title: 'Chọn mốc tìm phòng',
          instruction:
              'Chạm bản đồ để chọn trường hoặc khu vực làm mốc tìm phòng.',
          initialPoint: selected.point,
        ),
      ),
    );
    if (point != null && mounted) {
      selectPlace(
        SearchPlace(
          query.text.trim().isEmpty ? 'Mốc trên bản đồ' : query.text.trim(),
          'Vị trí chọn thủ công trên bản đồ',
          point,
        ),
      );
    }
  }

  void confirm() {
    final km = draftRadius;
    if (!form.currentState!.validate() || km == null) {
      final field = radiusField.currentContext;
      if (field != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (field.mounted) Scrollable.ensureVisible(field, alignment: .5);
        });
      }
      return;
    }
    widget.store.setSearchPlace(selected, km);
    Navigator.pop(context);
  }

  Widget _searchField() => AppField(
    controller: query,
    searchBar: true,
    textInputAction: TextInputAction.search,
    onChanged: (_) => setState(_resetResults),
    onSubmitted: (_) => search(),
    decoration: AppInput(
      hintText: 'Tên trường hoặc địa chỉ',
      suffixIcon: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (query.text.isNotEmpty)
            AppIconButton(
              tooltip: 'Xóa tìm kiếm',
              style: const AppButtonStyle(
                backgroundColor: AppPalette.transparent,
              ),
              onPressed: () {
                query.clear();
                setState(_resetResults);
              },
              icon: const Icon(
                CupertinoIcons.xmark_circle_fill,
                color: AppColors.muted,
                size: 19,
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 3),
            child: AppIconButton(
              tooltip: 'Tìm địa điểm',
              style: const AppButtonStyle(
                backgroundColor: AppPalette.transparent,
              ),
              onPressed: loading ? null : () => search(),
              icon: Container(
                width: 42,
                height: 42,
                decoration: const BoxDecoration(
                  color: AppColors.accent,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: loading
                    ? const AppSpinner(color: AppColors.surface)
                    : const Icon(
                        CupertinoIcons.search,
                        color: AppColors.surface,
                        size: 20,
                      ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _placeRow(SearchPlace place, IconData icon) => _PlaceRow(
    title: place.name,
    address: place.address,
    selected: selected.point == place.point && selected.name == place.name,
    icon: icon,
    onTap: () => selectPlace(place),
  );

  @override
  Widget build(BuildContext context) {
    final catalog = CatalogScope.of(context);
    final term = RoomStore.normalizeSearchText(query.text);
    bool matches(String value) =>
        RoomStore.normalizeSearchText(value).contains(term);
    final schools = catalogEntries(context, 'schools')
        .where(
          (school) =>
              school.latitude != null &&
              school.longitude != null &&
              matches('${school.label} ${school.address}'),
        )
        .take(15)
        .toList();
    const suggested = 'Đại học Đà Lạt';
    final suggest =
        !searched &&
        matches(suggested) &&
        !schools.any(
          (school) =>
              school.label.trim().toLowerCase() == suggested.toLowerCase(),
        );
    final recent = widget.store.recentPlaces
        .where(
          (place) =>
              place.point != selected.point &&
              matches('${place.name} ${place.address}'),
        )
        .toList();
    final editing = term.isNotEmpty;
    final km = draftRadius;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final short = MediaQuery.sizeOf(context).height - keyboard < 400;
    final confirmation = _AreaConfirmation(
      store: widget.store,
      selected: selected,
      km: km,
      confirm: locating ? null : confirm,
    );
    final schoolSection = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text('Trường học', style: AppType.sectionTitle),
            ),
            if (catalog != null)
              AppIconButton(
                tooltip: 'Tải lại danh mục',
                style: const AppButtonStyle(
                  backgroundColor: AppPalette.transparent,
                ),
                onPressed: catalog.loading ? null : catalog.load,
                icon: catalog.loading
                    ? const AppSpinner()
                    : const Icon(
                        CupertinoIcons.refresh,
                        size: 21,
                        color: AppColors.accentStrong,
                      ),
              ),
          ],
        ),
        if (catalog?.error != null)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'Chưa tải được danh mục trường. Hãy thử lại.',
              style: AppType.supporting,
            ),
          ),
        if (schools.isNotEmpty || suggest)
          _PlaceGroup(
            children: [
              for (final school in schools)
                _placeRow(
                  SearchPlace(
                    school.label,
                    school.address,
                    LatLng(school.latitude!, school.longitude!),
                  ),
                  AppIcons.schoolOutlined,
                ),
              if (suggest)
                _PlaceRow(
                  title: suggested,
                  icon: AppIcons.schoolOutlined,
                  onTap: () => search(suggested),
                ),
            ],
          )
        else if (catalog?.error == null && catalog?.loading == false)
          const Text(
            'Tìm theo tên trường hoặc chọn mốc trên bản đồ.',
            style: AppType.supporting,
          ),
      ],
    );
    return AppPage(
      statusBarBackground: AppColors.header,
      appBar: const AppHeader(
        backgroundColor: AppColors.header,
        title: Text('Chọn trường hoặc khu vực'),
      ),
      body: SingleChildScrollView(
        controller: scroll,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Form(
          key: form,
          child: Stack(
            children: [
              const Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 174,
                child: DecoratedBox(
                  decoration: BoxDecoration(gradient: AppColors.headerWash),
                ),
              ),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _searchField(),
                        if (error != null ||
                            (searched && !loading && results.isEmpty)) ...[
                          const SizedBox(height: 12),
                          Text(
                            error ?? 'Chưa tìm thấy địa điểm. Thử thêm tên thành phố hoặc chọn trên bản đồ.',
                            style: AppType.supporting.copyWith(
                              color: error == null
                                  ? AppColors.muted
                                  : AppColors.danger,
                            ),
                          ),
                          if (error != null && searched)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: AppTextButton(
                                onPressed: () => search(),
                                child: const Text('Thử lại'),
                              ),
                            ),
                        ],
                        if (editing && (suggest || schools.isNotEmpty)) ...[
                          const SizedBox(height: 8),
                          schoolSection,
                        ],
                        if (results.isNotEmpty) ...[
                          const SizedBox(height: 18),
                          const Text(
                            'Chọn một địa điểm',
                            style: AppType.itemTitle,
                          ),
                          const SizedBox(height: 8),
                          _PlaceGroup(
                            children: [
                              for (final place in results)
                                _placeRow(place, CupertinoIcons.placemark),
                            ],
                          ),
                        ],
                        const SizedBox(height: 14),
                        _AreaActions(
                          locating: locating,
                          locate: locate,
                          pick: pickOnMap,
                        ),
                        if (!editing) ...[
                          const SizedBox(height: 18),
                          _SelectionPanel(
                            place: selected,
                            radiusKm: km,
                            custom: custom,
                            customRadius: customRadius,
                            radiusField: radiusField,
                            onChanged: () =>
                                setState(() => customEdited = true),
                            onPick: pickOnMap,
                            onRadius: (value) {
                              FocusScope.of(context).unfocus();
                              setState(() {
                                custom = value == null;
                                if (value != null) {
                                  radius = value;
                                } else if (!customEdited) {
                                  customRadius.text = radius.toInt().toString();
                                }
                              });
                            },
                          ),
                          if (schools.isNotEmpty ||
                              suggest ||
                              catalog != null) ...[
                            const SizedBox(height: 12),
                            schoolSection,
                          ],
                        ],
                        if (!searched && recent.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          const Text(
                            'Khu vực gần đây',
                            style: AppType.itemTitle,
                          ),
                          const SizedBox(height: 10),
                          _PlaceGroup(
                            children: [
                              for (final place in recent)
                                _placeRow(place, CupertinoIcons.clock),
                            ],
                          ),
                        ],
                        const SizedBox(height: 14),
                        Text(
                          editing
                              ? 'Dữ liệu địa điểm © OpenStreetMap contributors, Photon.'
                              : 'Khoảng cách đường thẳng · Dữ liệu từ Photon',
                          textAlign: TextAlign.center,
                          style: AppType.supporting.copyWith(fontSize: 12),
                        ),
                        if (short && !editing) ...[
                          const SizedBox(height: 16),
                          confirmation,
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: short || editing
          ? null
          : ColoredBox(
              color: AppColors.surface,
              child: SafeArea(
                top: false,
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: confirmation,
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

class _AreaConfirmation extends StatelessWidget {
  const _AreaConfirmation({
    required this.store,
    required this.selected,
    required this.km,
    required this.confirm,
  });
  final RoomStore store;
  final SearchPlace selected;
  final double? km;
  final VoidCallback? confirm;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final count = km == null || store.loading || store.error != null
          ? null
          : store.countAt(selected, km!);
      return SizedBox(
        width: double.infinity,
        child: AppButton(
          onPressed: confirm,
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              const Text('Xác nhận khu vực'),
              if (count != null) ...[
                const Text('·'),
                Text('$count phòng', semanticsLabel: '$count phòng phù hợp'),
              ],
            ],
          ),
        ),
      );
    },
  );
}

class _SelectionPanel extends StatelessWidget {
  const _SelectionPanel({
    required this.place,
    required this.radiusKm,
    required this.custom,
    required this.customRadius,
    required this.radiusField,
    required this.onChanged,
    required this.onPick,
    required this.onRadius,
  });
  final SearchPlace place;
  final double? radiusKm;
  final bool custom;
  final TextEditingController customRadius;
  final GlobalKey<FormFieldState<String>> radiusField;
  final VoidCallback onChanged, onPick;
  final ValueChanged<double?> onRadius;

  @override
  Widget build(BuildContext context) => AppPanel(
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SearchAreaPreview(
          center: place.point,
          radiusKm: radiusKm,
          onPick: onPick,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                label: 'Mốc đang chọn',
                selected: true,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(place.name, style: AppType.sectionTitle),
                          if (place.address.isNotEmpty &&
                              place.address != place.name) ...[
                            const SizedBox(height: 3),
                            Text(place.address, style: AppType.supporting),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Icon(
                      CupertinoIcons.check_mark_circled_solid,
                      color: AppColors.accent,
                      size: 24,
                    ),
                  ],
                ),
              ),
              const AppDivider(height: 28),
              const Text('Bán kính tìm kiếm', style: AppType.itemTitle),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, bounds) {
                  final width = bounds.maxWidth;
                  final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
                  final singleRow = width >= 286 * scale;
                  return Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final value in const <double?>[1, 3, 5, null])
                        SizedBox(
                          width: singleRow
                              ? (width - 18) * (value == null ? .34 : .22)
                              : (width - 6) / 2,
                          child: AppChip(
                            selected: value == null
                                ? custom
                                : !custom && radiusKm == value,
                            selectedColor: AppColors.accent,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 8,
                            ),
                            label: Center(
                              child: Text(
                                value == null
                                    ? 'Tùy chỉnh'
                                    : '${value.toInt()} km',
                                textAlign: TextAlign.center,
                              ),
                            ),
                            onSelected: (_) => onRadius(value),
                          ),
                        ),
                    ],
                  );
                },
              ),
              if (custom) ...[
                const SizedBox(height: 12),
                AppFormField(
                  key: radiusField,
                  controller: customRadius,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.done,
                  decoration: const AppInput(
                    labelText: 'Bán kính (km)',
                    hintText: 'Ví dụ 2,5',
                    suffixText: 'km',
                  ),
                  validator: (text) => _parseRadius(text) == null
                      ? 'Nhập bán kính lớn hơn 0.'
                      : null,
                  onChanged: (_) {
                    if (radiusField.currentState?.hasError == true) {
                      radiusField.currentState!.validate();
                    }
                    onChanged();
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

class _AreaActions extends StatelessWidget {
  const _AreaActions({
    required this.locating,
    required this.locate,
    required this.pick,
  });
  final bool locating;
  final VoidCallback locate, pick;

  @override
  Widget build(BuildContext context) {
    Widget action(
      String title,
      IconData icon,
      Color color,
      VoidCallback? onTap,
    ) => AppTap(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 35,
              height: 35,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: onTap == null
                  ? const AppSpinner()
                  : Icon(icon, size: 20, color: AppColors.accentStrong),
            ),
            const SizedBox(width: 8),
            Flexible(child: Text(title, style: AppType.label)),
          ],
        ),
      ),
    );
    final current = action(
      locating ? 'Đang định vị…' : 'Vị trí hiện tại',
      CupertinoIcons.location_fill,
      AppColors.selectedSurface,
      locating ? null : locate,
    );
    final map = action(
      'Chọn trên bản đồ',
      CupertinoIcons.map,
      AppColors.secondarySurface,
      pick,
    );
    return AppPanel(
      child: LayoutBuilder(
        builder: (context, bounds) {
          final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
          return bounds.maxWidth < 300 * scale
              ? Column(children: [current, const AppDivider(height: 1), map])
              : Row(
                  children: [
                    Expanded(child: current),
                    Container(height: 26, width: 1, color: AppColors.border),
                    Expanded(child: map),
                  ],
                );
        },
      ),
    );
  }
}

class _PlaceGroup extends StatelessWidget {
  const _PlaceGroup({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => AppPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, child) in children.indexed) ...[
          if (i > 0)
            const Padding(
              padding: EdgeInsets.only(left: 60),
              child: AppDivider(height: 1),
            ),
          child,
        ],
      ],
    ),
  );
}

class _PlaceRow extends StatelessWidget {
  const _PlaceRow({
    required this.title,
    required this.icon,
    required this.onTap,
    this.address = '',
    this.selected = false,
  });
  final String title, address;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: AppTap(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: selected
                    ? AppColors.selectedSurface
                    : AppColors.secondarySurface,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: AppColors.accentStrong, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppType.itemTitle.copyWith(fontSize: 15)),
                  if (address.isNotEmpty && address != title) ...[
                    const SizedBox(height: 4),
                    Text(address, style: AppType.supporting),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              selected
                  ? CupertinoIcons.check_mark_circled_solid
                  : CupertinoIcons.chevron_right,
              size: selected ? 21 : 15,
              color: selected ? AppColors.accent : AppColors.muted,
            ),
          ],
        ),
      ),
    ),
  );
}
