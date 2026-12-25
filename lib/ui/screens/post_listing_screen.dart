import 'dart:convert';

import '../kit.dart';

import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../../models/listing.dart';
import '../../state/listing_store.dart';
import '../design_system.dart';
import '../widgets/room_type_picker.dart';
import '../widgets/room_photo.dart';
import 'location_picker_screen.dart';

import 'package:flutter_map/flutter_map.dart';

import '../widgets/osm_map.dart';
import '../auth_scope.dart';
import 'viewing_slots_screen.dart';
import '../catalog_scope.dart';

class PostListingScreen extends StatefulWidget {
  const PostListingScreen({super.key, required this.store, this.initial});
  final ListingStore store;
  final Listing? initial;

  @override
  State<PostListingScreen> createState() => _PostListingScreenState();
}

class _PostListingScreenState extends State<PostListingScreen> {
  late final Listing listing;
  final controllers = <String, TextEditingController>{};
  int step = 0;
  bool dirty = false, busy = false, allowPop = false;
  String? error;

  @override
  void initState() {
    super.initState();
    listing =
        widget.initial?.copy() ??
        Listing(id: DateTime.now().microsecondsSinceEpoch.toString());
    listing.fields.putIfAbsent('roomType', () => 'Phòng trọ');
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.initial == null && !dirty) {
      final types = catalogEntries(context, 'roomTypes');
      if (types.isNotEmpty &&
          !types.any((e) => e.value == listing.value('roomType'))) {
        listing.fields['roomType'] = types.first.value;
      }
    }
  }

  @override
  void dispose() {
    for (final controller in controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void change(VoidCallback action) => setState(() {
    action();
    dirty = true;
    error = null;
  });

  Widget field(
    String key,
    String label, {
    bool number = false,
    int lines = 1,
    String? hint,
  }) {
    final controller = controllers.putIfAbsent(
      key,
      () => TextEditingController(text: listing.value(key)),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: AppField(
        controller: controller,
        enabled: !busy,
        maxLines: lines,
        keyboardType: number
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        decoration: AppInput(
          labelText: label,
          hintText: hint,
          border: const AppInputBorder(),
        ),
        onChanged: (value) => change(() => listing.fields[key] = value.trim()),
      ),
    );
  }

  Future<void> pickLocation() async {
    final point = await Navigator.push<LatLng>(
      context,
      CupertinoPageRoute(
        builder: (_) => LocationPickerScreen(
          initialPoint: listing.latitude == null
              ? null
              : LatLng(listing.latitude!, listing.longitude!),
        ),
      ),
    );
    if (point != null && mounted) {
      change(() {
        listing.latitude = point.latitude;
        listing.longitude = point.longitude;
      });
    }
  }

  Future<void> pickDate() async {
    final now = AppDates.dateOnly(DateTime.now());
    final selected = DateTime.tryParse(listing.value('availableDate'));
    final date = await showAppDatePicker(
      context: context,
      initialDate: selected != null && !selected.isBefore(now) ? selected : now,
      firstDate: now,
      lastDate: DateTime(now.year + 3),
    );
    if (date != null && mounted) {
      change(
        () => listing.fields['availableDate'] = date
            .toIso8601String()
            .split('T')
            .first,
      );
    }
  }

  Future<void> pickPhotos() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final files = await ImagePicker().pickMultiImage(
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 65,
      );
      final added = <String>[];
      var size = listing.photos.fold<int>(0, (sum, p) => sum + p.length);
      for (final file in files.take(5 - listing.photos.length)) {
        final encoded = base64Encode(await file.readAsBytes());
        size += encoded.length;
        if (size > 4 * 1024 * 1024) {
          throw StateError('Tổng ảnh quá lớn. Vui lòng chọn ảnh nhỏ hơn.');
        }
        added.add(encoded);
      }
      if (mounted && added.isNotEmpty) {
        change(() => listing.photos.addAll(added));
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Không thêm được ảnh. Thử lại với tối đa 5 ảnh, tổng dung lượng dưới 3 MB.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<bool> save({bool submit = false}) async {
    if (busy) return false;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.store.save(listing, submit: submit);
      if (!mounted) return true;
      setState(() {
        dirty = false;
      });
      AppMessenger.of(context).showSnackBar(
        AppNotice(
          content: Text(
            submit
                ? 'Đã gửi tin tới máy chủ, đang chờ duyệt.'
                : 'Đã lưu bản nháp.',
          ),
        ),
      );
      return true;
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Không lưu được tin. Dữ liệu đang nhập vẫn được giữ, vui lòng thử lại.',
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> leave() async {
    if (busy) return;
    if (dirty) {
      final action = await showAppDialog<String>(
        context: context,
        builder: (ctx) => AppDialog(
          title: const Text('Tin chưa được lưu'),
          content: const Text('Bạn muốn lưu bản nháp để tiếp tục sau?'),
          actions: [
            AppTextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tiếp tục nhập'),
            ),
            AppTextButton(
              onPressed: () => Navigator.pop(ctx, 'discard'),
              child: const Text('Bỏ thay đổi'),
            ),
            AppButton(
              onPressed: () => Navigator.pop(ctx, 'save'),
              child: const Text('Lưu nháp'),
            ),
          ],
        ),
      );
      if (action == null || !mounted) return;
      if (action == 'save' && !await save()) return;
    }
    if (!mounted) return;
    setState(() => allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context);
    });
  }

  Future<void> next() async {
    final problem = step == 3 ? listing.validate() : listing.validateStep(step);
    if (problem != null) {
      setState(() => error = problem);
      AppMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(AppNotice(content: Text(problem)));
      return;
    }
    if (step < 3) {
      setState(() {
        step++;
        error = null;
      });
      return;
    }
    final confirmed = await Navigator.push<bool>(
      context,
      CupertinoPageRoute(
        builder: (_) =>
            ListingPreviewScreen(listing: listing.copy(), canSubmit: true),
      ),
    );
    if (confirmed == true && mounted && await save(submit: true) && mounted) {
      await leave();
    }
  }

  List<Widget> get content {
    switch (step) {
      case 0:
        return [
          AppSegments<bool>(
            segments: const [
              AppSegment(
                value: false,
                label: Text('Cho thuê'),
                icon: Icon(AppIcons.homeOutlined),
              ),
              AppSegment(
                value: true,
                label: Text('Ở ghép'),
                icon: Icon(AppIcons.peopleOutline),
              ),
            ],
            selected: {listing.shared},
            onSelectionChanged: busy
                ? null
                : (v) => change(() => listing.shared = v.first),
          ),
          const SizedBox(height: 20),
          field('title', 'Tiêu đề *'),
          RoomTypePicker(
            value: listing.value('roomType'),
            onChanged: busy
                ? null
                : (v) => change(() => listing.fields['roomType'] = v),
          ),
          const CatalogRefreshAction(),
          const SizedBox(height: 14),
          field('address', 'Địa chỉ phòng *', lines: 2),
          AppOutlineButton.icon(
            onPressed: busy ? null : pickLocation,
            icon: const Icon(AppIcons.addLocationAltOutlined),
            label: Text(
              listing.latitude == null
                  ? 'Chọn vị trí chính xác trên bản đồ'
                  : 'Đã ghim: ${listing.latitude!.toStringAsFixed(5)}, ${listing.longitude!.toStringAsFixed(5)}',
            ),
          ),
          const SizedBox(height: 14),
          field('area', 'Diện tích (m²) *', number: true),
        ];
      case 1:
        return [
          field(
            'price',
            'Giá thuê (đồng/${listing.priceUnit}) *',
            number: true,
          ),
          field('deposit', 'Tiền cọc (đồng)', number: true),
          const Text('Chi phí chưa biết: để trống. Nhập 0 nếu miễn phí.'),
          const SizedBox(height: 14),
          field('electricity', 'Điện (đồng/kWh)', number: true),
          field('water', 'Nước (đồng/người/tháng)', number: true),
          field('internet', 'Internet (đồng/phòng/tháng)', number: true),
          field('parking', 'Gửi xe (đồng/xe/tháng)', number: true),
          field('service', 'Dịch vụ (đồng/phòng/tháng)', number: true),
          const Text(
            'Tiện nghi',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const CatalogRefreshAction(),
          Wrap(
            spacing: 8,
            children:
                {
                      ...catalogEntries(
                        context,
                        'amenities',
                        include: listing.amenities,
                      ).map((e) => e.value),
                      ...listing.amenities,
                    }
                    .map(
                      (item) => AppChip(
                        label: Text(catalogLabel(context, 'amenities', item)),
                        selected: listing.amenities.contains(item),
                        onSelected: busy
                            ? null
                            : (selected) => change(
                                () => selected
                                    ? listing.amenities.add(item)
                                    : listing.amenities.remove(item),
                              ),
                      ),
                    )
                    .toList(),
          ),
          const SizedBox(height: 14),
          field('rules', 'Nội quy', lines: 2),
          if (listing.shared) field('slots', 'Số chỗ trống *', number: true),
          AppOutlineButton.icon(
            onPressed: busy ? null : pickDate,
            icon: const Icon(AppIcons.calendarMonth),
            label: Text(
              listing.value('availableDate').isEmpty
                  ? 'Chọn ngày có thể chuyển vào *'
                  : 'Có thể chuyển vào: ${listing.value('availableDate')}',
            ),
          ),
        ];
      case 2:
        return [
          const Text(
            'Ảnh đầu tiên là ảnh bìa. Tối đa 5 ảnh thực tế của phòng.',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: List.generate(
              listing.photos.length,
              (i) => SizedBox(
                width: 140,
                child: Column(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.memory(
                        base64Decode(listing.photos[i]),
                        width: 140,
                        height: 100,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox(
                          height: 100,
                          child: Center(
                            child: Icon(AppIcons.brokenImageOutlined),
                          ),
                        ),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Expanded(
                          child: AppTextButton(
                            onPressed: busy || i == 0
                                ? null
                                : () => change(() {
                                    final photo = listing.photos.removeAt(i);
                                    listing.photos.insert(0, photo);
                                  }),
                            child: Text(i == 0 ? 'Ảnh bìa' : 'Chọn bìa'),
                          ),
                        ),
                        AppIconButton(
                          tooltip: 'Xóa ảnh',
                          onPressed: busy
                              ? null
                              : () => change(() => listing.photos.removeAt(i)),
                          icon: const Icon(AppIcons.close, size: 18),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (listing.photos.length < 5)
            AppOutlineButton.icon(
              onPressed: busy ? null : pickPhotos,
              icon: const Icon(AppIcons.addPhotoAlternateOutlined),
              label: const Text('Thêm ảnh'),
            ),
          const SizedBox(height: 14),
          field('description', 'Mô tả phòng *', lines: 4),
          if (listing.shared) ...[
            field(
              'roommates',
              'Giới thiệu người đang ở, nếp sinh hoạt *',
              lines: 3,
            ),
            field('preferences', 'Mong muốn với bạn cùng phòng', lines: 2),
            field('sharingCosts', 'Cách chia các khoản chi phí *', lines: 2),
          ],
        ];
      default:
        return [
          field('contactName', 'Tên liên hệ *'),
          field('phone', 'Số điện thoại liên hệ *', number: true),
          AppToggleRow(
            contentPadding: EdgeInsets.zero,
            title: const Text('Công khai số điện thoại'),
            subtitle: const Text('Cho phép người xem tin gọi trực tiếp.'),
            value: listing.publicPhone,
            onChanged: busy
                ? null
                : (v) => change(() => listing.publicPhone = v),
          ),
          field(
            'viewingTimes',
            'Ghi chú thời gian xem phòng',
            lines: 2,
            hint: 'Ví dụ: Thứ 2–6 sau 18h',
          ),
          const Text(
            'Sau khi lưu tin, mở menu Quản lý tin → Khung giờ xem phòng để công bố giờ cụ thể. Khách vẫn có thể đề xuất thời gian khác.',
          ),
          const SizedBox(height: 20),
          const Text(
            'Tin xuất hiện trên bản đồ sau khi được duyệt. Khi bạn sửa và lưu một tin công khai, tin sẽ trở về bản nháp.',
          ),
        ];
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: allowPop || (!dirty && !busy),
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) leave();
    },
    child: AppPage(
      appBar: AppHeader(
        title: Text(
          widget.initial == null ? 'Đăng tin mới' : 'Tiếp tục bản nháp',
        ),
        leading: AppIconButton(
          onPressed: busy ? null : leave,
          icon: const Icon(AppIcons.arrowBack),
        ),
        actions: [
          AppTextButton(
            onPressed: busy ? null : () => save(),
            child: const Text('Lưu nháp'),
          ),
        ],
      ),
      body: ListView(
        key: ValueKey(step),
        padding: const EdgeInsets.all(20),
        children: [
          if (listing.reviewReason.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                'Nội dung cần sửa: ${listing.reviewReason}',
                style: TextStyle(color: AppTheme.of(context).colorScheme.error),
              ),
            ),
          Text(
            'Bước ${step + 1}/4',
            style: const TextStyle(
              color: AppColors.accent,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (int i = 0; i < 4; i++)
                Expanded(
                  child: AnimatedContainer(
                    margin: EdgeInsets.only(right: i < 3 ? 6 : 0),
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 200),
                    height: 5,
                    decoration: BoxDecoration(
                      color: i <= step
                          ? AppColors.accentStrong
                          : AppColors.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            [
              'Thông tin cơ bản',
              'Giá và điều kiện',
              'Ảnh và mô tả',
              'Liên hệ và xem trước',
            ][step],
            style: AppType.sectionTitle,
          ),
          const SizedBox(height: 20),
          ...content,
          if (error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                error!,
                style: TextStyle(color: AppTheme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              if (step > 0) ...[
                Expanded(
                  child: AppOutlineButton(
                    onPressed: busy
                        ? null
                        : () => setState(() {
                            step--;
                            error = null;
                          }),
                    child: const Text('Quay lại'),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: AppButton(
                  onPressed: busy ? null : next,
                  child: Text(
                    busy
                        ? 'Đang xử lý…'
                        : step == 3
                        ? 'Xem trước'
                        : 'Tiếp tục',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class ListingPreviewScreen extends StatelessWidget {
  const ListingPreviewScreen({
    super.key,
    required this.listing,
    this.canSubmit = false,
  });
  final Listing listing;
  final bool canSubmit;
  @override
  Widget build(BuildContext context) {
    Widget detail(String label, String key, [String unit = '']) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        '$label: ${listing.value(key).isEmpty ? 'Chưa cung cấp' : '${listing.value(key)}$unit'}',
        style: AppType.body,
      ),
    );
    return AppPage(
      appBar: const AppHeader(title: Text('Xem trước tin')),
      body: ListView(
        padding: AppLayout.pageInsets(context, top: 16),
        children: [
          if (listing.photos.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.card),
              child: SizedBox(
                height: 250,
                child: PageView(
                  children: listing.photos
                      .map(
                        (photo) => Image.memory(
                          base64Decode(photo),
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Center(
                            child: Icon(AppIcons.brokenImageOutlined),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            ),
            const SizedBox(height: AppLayout.sectionGap),
          ],
          AppScreenTitle(
            listing.title,
            description: listing.shared ? 'Tìm người ở ghép' : 'Phòng cho thuê',
          ),
          const SizedBox(height: AppLayout.sectionGap),
          AppSection(
            title: 'Thông tin phòng',
            children: [
              Text(
                'Loại phòng: ${catalogLabel(context, 'roomTypes', listing.value('roomType'))}',
                style: AppType.body,
              ),
              const SizedBox(height: 12),
              detail('Địa chỉ', 'address'),
              detail('Diện tích', 'area', ' m²'),
              detail('Giá thuê', 'price', ' đồng/${listing.priceUnit}'),
              detail('Ngày chuyển vào', 'availableDate'),
              if (listing.latitude != null)
                Text(
                  'Vị trí: ${listing.latitude!.toStringAsFixed(5)}, ${listing.longitude!.toStringAsFixed(5)}',
                  style: AppType.supporting,
                ),
            ],
          ),
          if (listing.latitude != null && listing.longitude != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.card),
              child: SizedBox(
                height: 220,
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter: LatLng(
                      listing.latitude!,
                      listing.longitude!,
                    ),
                    initialZoom: 15,
                  ),
                  children: [
                    ...osmBaseLayers(),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: LatLng(listing.latitude!, listing.longitude!),
                          width: 48,
                          height: 48,
                          child: const Icon(
                            AppIcons.locationOn,
                            color: AppColors.accent,
                            size: 36,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppLayout.sectionGap),
          ],
          AppSection(
            title: 'Chi phí',
            children: [
              detail('Tiền cọc (riêng)', 'deposit', ' đồng'),
              detail('Điện', 'electricity', ' đồng/kWh'),
              detail('Nước', 'water', ' đồng/người/tháng'),
              detail('Internet', 'internet', ' đồng/phòng/tháng'),
              detail('Gửi xe', 'parking', ' đồng/xe/tháng'),
              detail('Dịch vụ', 'service', ' đồng/phòng/tháng'),
            ],
          ),
          AppSection(
            title: 'Tiện nghi và điều kiện',
            children: [
              Text(
                'Tiện nghi: ${listing.amenities.isEmpty ? 'Chưa cung cấp' : listing.amenities.map((value) => catalogLabel(context, 'amenities', value)).join(', ')}',
                style: AppType.body,
              ),
              const SizedBox(height: 12),
              detail('Nội quy', 'rules'),
              detail('Mô tả', 'description'),
              if (listing.shared) ...[
                detail('Số chỗ trống', 'slots'),
                detail('Người đang ở', 'roommates'),
                detail('Mong muốn', 'preferences'),
                detail('Chia chi phí', 'sharingCosts'),
              ],
            ],
          ),
          AppSection(
            title: 'Liên hệ và xem phòng',
            children: [
              detail('Người liên hệ', 'contactName'),
              if (listing.publicPhone)
                detail('Điện thoại công khai', 'phone')
              else
                const Text(
                  'Số điện thoại được giữ riêng tư.',
                  style: AppType.supporting,
                ),
              const SizedBox(height: 12),
              detail('Thời gian xem phòng', 'viewingTimes'),
            ],
          ),
        ],
      ),
      bottomNavigationBar: canSubmit
          ? SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: AppButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Xác nhận gửi duyệt'),
                ),
              ),
            )
          : null,
    );
  }
}

class MyListingsScreen extends StatelessWidget {
  const MyListingsScreen({super.key, required this.store});
  final ListingStore store;

  @override
  Widget build(BuildContext context) => AppPage(
    appBar: AppHeader(title: const Text('Tin đã đăng')),
    floatingActionButton: AppFloatingButton.extended(
      onPressed: () => openPostListing(context, store),
      icon: const Icon(AppIcons.add),
      label: const Text('Đăng tin'),
    ),
    body: ListingList(store: store),
  );
}

void openPostListing(
  BuildContext context,
  ListingStore store, {
  Listing? initial,
}) {
  Navigator.push(
    context,
    CupertinoPageRoute(
      builder: (_) => PostListingScreen(store: store, initial: initial),
    ),
  );
}

class ListingList extends StatelessWidget {
  const ListingList({super.key, required this.store, this.targetId});
  final ListingStore store;
  final String? targetId;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: store,
    builder: (context, _) {
      if (store.loading) {
        return const Center(child: AppSpinner());
      }
      if (store.error != null) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(store.error!),
              AppTextButton(
                onPressed: store.load,
                child: const Text('Thử lại'),
              ),
            ],
          ),
        );
      }
      final items = store.listings
          .where((item) => targetId == null || item.id == targetId)
          .toList();
      return ListView(
        padding: AppLayout.pageInsets(context),
        children: [
          const AppScreenTitle(
            'Tin của bạn',
            description:
                'Quản lý bản nháp, tin chờ duyệt và phòng đang cho thuê',
          ),
          const SizedBox(height: AppLayout.sectionGap),
          AppButton.icon(
            onPressed: () => openPostListing(context, store),
            icon: const Icon(AppIcons.add),
            label: const Text('Tạo tin mới'),
          ),
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 20),
              child: AppEmptyState(
                icon: CupertinoIcons.house,
                title: 'Chưa có tin đăng. Hãy tạo tin đầu tiên.',
                message: 'Chuẩn bị ảnh, vị trí và thông tin phòng để bắt đầu.',
              ),
            ),
          if (items.isNotEmpty) const SizedBox(height: 20),
          ...items.map(
            (item) => AppCard(
              child: AppListRow(
                contentPadding: const EdgeInsets.all(16),
                leading:
                    item.photos.isEmpty ||
                        MediaQuery.sizeOf(context).width < 370
                    ? null
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                          width: 64,
                          height: 76,
                          child: RoomPhoto(
                            roomId: item.id,
                            photos: item.photos,
                          ),
                        ),
                      ),
                title: Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${item.status.label} · ${item.shared ? 'Ở ghép' : 'Cho thuê'}',
                      style: AppType.label.copyWith(
                        color: switch (item.status) {
                          ListingStatus.approved => AppColors.success,
                          ListingStatus.pending => AppColors.warning,
                          ListingStatus.changesRequested => AppColors.danger,
                          _ => AppColors.muted,
                        },
                      ),
                    ),
                    if (item.value('address').isNotEmpty)
                      Text(
                        item.value('address'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    if (item.reviewReason.isNotEmpty)
                      Text('Lý do cần sửa: ${item.reviewReason}'),
                  ],
                ),
                isThreeLine: true,
                trailing: AppMenu<String>(
                  enabled: !store.saving,
                  tooltip: 'Quản lý tin',
                  onSelected: (action) async {
                    if (action == 'slots') {
                      final api = AuthScope.of(context)?.api;
                      if (api != null) {
                        Navigator.push(
                          context,
                          CupertinoPageRoute(
                            builder: (_) => ViewingSlotsScreen(
                              api: api,
                              listingId: item.id,
                              title: item.title,
                            ),
                          ),
                        );
                      }
                      return;
                    }
                    if (action == 'edit') {
                      openPostListing(context, store, initial: item);
                      return;
                    }
                    final confirmed = await showAppDialog<bool>(
                      context: context,
                      builder: (context) => AppDialog(
                        title: Text(
                          action == 'close'
                              ? 'Đóng tin và ngừng nhận yêu cầu mới?'
                              : action == 'hide'
                              ? 'Tạm ẩn tin khỏi bản đồ?'
                              : 'Hiển thị lại tin đã duyệt?',
                        ),
                        content: Text(item.title),
                        actions: [
                          AppTextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Hủy'),
                          ),
                          AppButton(
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text('Xác nhận'),
                          ),
                        ],
                      ),
                    );
                    if (confirmed != true || !context.mounted) return;
                    try {
                      await store.updateState(item, action);
                    } catch (e) {
                      if (context.mounted) {
                        AppMessenger.of(
                          context,
                        ).showSnackBar(AppNotice(content: Text(e.toString())));
                      }
                    }
                  },
                  itemBuilder: (_) => [
                    if (AuthScope.of(context)?.signedIn == true)
                      const AppMenuItem(
                        value: 'slots',
                        child: Text('Khung giờ xem phòng'),
                      ),
                    const AppMenuItem(
                      value: 'edit',
                      child: Text('Chỉnh sửa / Gửi duyệt lại'),
                    ),
                    if (store.changeState != null &&
                        item.status == ListingStatus.approved)
                      const AppMenuItem(value: 'hide', child: Text('Tạm ẩn')),
                    if (store.changeState != null &&
                        item.status == ListingStatus.hidden)
                      const AppMenuItem(
                        value: 'show',
                        child: Text('Hiển thị lại'),
                      ),
                    if (store.changeState != null &&
                        [
                          ListingStatus.approved,
                          ListingStatus.hidden,
                        ].contains(item.status))
                      AppMenuItem(
                        value: 'close',
                        child: Text(
                          item.shared ? 'Đã đủ người' : 'Đánh dấu hết phòng',
                        ),
                      ),
                  ],
                ),
                onTap: () {
                  if ([
                    ListingStatus.draft,
                    ListingStatus.changesRequested,
                    ListingStatus.closed,
                  ].contains(item.status)) {
                    openPostListing(context, store, initial: item);
                  } else {
                    Navigator.push(
                      context,
                      CupertinoPageRoute(
                        builder: (_) => ListingPreviewScreen(listing: item),
                      ),
                    );
                  }
                },
              ),
            ),
          ),
        ],
      );
    },
  );
}
