import '../kit.dart';
import '../design_system.dart';

import '../../models/search_place.dart';
import '../../services/place_search.dart';
import '../../state/room_store.dart';
import '../map_location.dart';
import 'location_picker_screen.dart';
import '../catalog_scope.dart';

import 'package:latlong2/latlong.dart';

class SearchAreaScreen extends StatefulWidget {
  const SearchAreaScreen({super.key, required this.store, this.placeSearch});
  final RoomStore store;
  final PlaceSearch? placeSearch;
  @override
  State<SearchAreaScreen> createState() => _SearchAreaScreenState();
}

class _SearchAreaScreenState extends State<SearchAreaScreen> {
  final query = TextEditingController();
  final customRadius = TextEditingController();
  final form = GlobalKey<FormState>();
  late SearchPlace selected = widget.store.searchPlace;
  late double radius = widget.store.maxDistanceKm ?? 3;
  late bool custom = ![1, 3, 5].contains(radius);
  List<SearchPlace> results = [];
  bool loading = false, locating = false;
  bool searched = false;
  String? error;
  int requestId = 0;

  @override
  void initState() {
    super.initState();
    customRadius.text = radius.toString();
  }

  @override
  void dispose() {
    query.dispose();
    customRadius.dispose();
    super.dispose();
  }

  Future<void> search([String? text]) async {
    final term = (text ?? query.text).trim();
    if (term.length < 2) {
      setState(() => error = 'Nhập ít nhất 2 ký tự để tìm địa điểm.');
      return;
    }
    FocusScope.of(context).unfocus();
    query.text = term;
    final currentRequest = ++requestId;
    setState(() {
      loading = true;
      searched = true;
      results = [];
      error = null;
    });
    try {
      final places = await (widget.placeSearch ?? PlaceSearch()).search(term);
      if (mounted && currentRequest == requestId) {
        setState(() => results = places);
      }
    } catch (_) {
      if (mounted && currentRequest == requestId) {
        setState(
          () => error =
              'Không tìm được địa điểm. Hãy thử lại hoặc chọn mốc trên bản đồ.',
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
    setState(() => locating = true);
    try {
      final point = await MapLocation.current(refresh: true);
      if (mounted) {
        setState(
          () => selected = SearchPlace(
            'Vị trí hiện tại',
            'Vị trí thiết bị tại thời điểm chọn',
            point,
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        AppMessenger.of(context)
            .showSnackBar(AppNotice(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  Future<void> pickOnMap() async {
    final point = await Navigator.push(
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
      setState(
        () => selected = SearchPlace(
          query.text.trim().isEmpty ? 'Mốc trên bản đồ' : query.text.trim(),
          'Vị trí chọn thủ công trên bản đồ',
          point,
        ),
      );
    }
  }

  Widget placeTile(SearchPlace place) => AppListRow(
    leading: const Icon(CupertinoIcons.placemark),
    title: Text(place.name),
    subtitle: Text(place.address),
    trailing: selected.point == place.point && selected.name == place.name
        ? const Icon(
            CupertinoIcons.check_mark_circled_solid,
            color: AppColors.accentStrong,
          )
        : null,
    onTap: () {
      FocusScope.of(context).unfocus();
      setState(() {
        selected = place;
        results = [];
        searched = false;
        error = null;
        requestId++;
        loading = false;
      });
    },
  );

  @override
  Widget build(BuildContext context) => AppPage(
    appBar: AppHeader(title: const Text('Chọn trường hoặc khu vực')),
    body: Form(
      key: form,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          AppField(
            controller: query,
            textInputAction: TextInputAction.search,
            onChanged: (_) {
              requestId++;
              setState(() {
                loading = false;
                searched = false;
                results = [];
                error = null;
              });
            },
            onSubmitted: (_) => search(),
            decoration: AppInput(
              labelText: 'Tên trường hoặc địa chỉ',
              suffixIcon: AppIconButton(
                tooltip: 'Tìm địa điểm',
                onPressed: () => search(),
                icon: const Icon(AppIcons.search),
              ),
            ),
          ),
          if (loading) const AppLoading(),
          if (error != null) ...[
            Text(error!),
            AppTextButton(
              onPressed: () => search(),
              child: const Text('Thử lại'),
            ),
          ],
          if (searched && !loading && error == null && results.isEmpty)
            const Text(
              'Chưa tìm thấy địa điểm. Thử thêm tên thành phố hoặc chọn trên bản đồ.',
            ),
          ...results.map(placeTile),
          AppListRow(
            leading: locating
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: AppSpinner(strokeWidth: 2),
                  )
                : const Icon(AppIcons.myLocation),
            title: const Text('Dùng vị trí hiện tại'),
            onTap: locating ? null : locate,
          ),
          AppListRow(
            leading: const Icon(AppIcons.mapOutlined),
            title: const Text('Chọn mốc trên bản đồ'),
            onTap: pickOnMap,
          ),
          const SizedBox(height: 16),
          const Text('Mốc đang chọn', style: AppType.itemTitle),
          const SizedBox(height: 10),
          AppPanel(
            color: AppColors.secondarySurface,
            child: placeTile(selected),
          ),
          const SizedBox(height: 20),
          const Text('Bán kính tìm kiếm', style: AppType.itemTitle),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final value in [1.0, 3.0, 5.0])
                AppChip(
                  label: Text('${value.toInt()} km'),
                  selected: !custom && radius == value,
                  onSelected: (_) => setState(() {
                    radius = value;
                    custom = false;
                  }),
                ),
              AppChip(
                label: const Text('Tùy chỉnh'),
                selected: custom,
                onSelected: (_) => setState(() => custom = true),
              ),
            ],
          ),
          if (custom)
            AppFormField(
              controller: customRadius,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const AppInput(labelText: 'Bán kính (km)'),
              validator: (text) {
                final value = double.tryParse(
                  (text ?? '').replaceAll(',', '.'),
                );
                return value == null || !value.isFinite || value <= 0
                    ? 'Nhập bán kính lớn hơn 0.'
                    : null;
              },
            ),
          const SizedBox(height: 16),
          const CatalogRefreshAction(),
          if (catalogEntries(context, 'schools').any(
            (e) => '${e.label} ${e.address}'.toLowerCase().contains(
              query.text.trim().toLowerCase(),
            ),
          )) ...[
            const Text(
              'Trường trong danh mục',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            for (final school
                in catalogEntries(context, 'schools')
                    .where(
                      (e) => '${e.label} ${e.address}'.toLowerCase().contains(
                        query.text.trim().toLowerCase(),
                      ),
                    )
                    .take(15))
              placeTile(
                SearchPlace(
                  school.label,
                  school.address,
                  LatLng(school.latitude!, school.longitude!),
                ),
              ),
          ],
          if (!searched) ...[
            const Text(
              'Tìm trường',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            for (final name in ['Đại học Đà Lạt'])
              AppListRow(
                leading: const Icon(AppIcons.schoolOutlined),
                title: Text(name),
                onTap: () => search(name),
              ),
            if (widget.store.recentPlaces.isNotEmpty) ...[
              const Text(
                'Khu vực gần đây',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              ...widget.store.recentPlaces.map(placeTile),
            ],
          ],
          const SizedBox(height: 16),
          const Text(
            'Khoảng cách tính theo đường thẳng. Dữ liệu địa điểm © OpenStreetMap contributors, Photon.',
          ),
        ],
      ),
    ),
    bottomNavigationBar: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: AppButton(
          onPressed: () {
            if (!form.currentState!.validate()) return;
            final value = custom
                ? double.parse(customRadius.text.replaceAll(',', '.'))
                : radius;
            widget.store.setSearchPlace(selected, value);
            Navigator.pop(context);
          },
          child: const Text('Xác nhận khu vực'),
        ),
      ),
    ),
  );
}
