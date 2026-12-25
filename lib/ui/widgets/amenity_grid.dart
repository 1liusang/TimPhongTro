import '../catalog_scope.dart';
import '../design_system.dart';
import '../kit.dart';

/// The same catalogue and selection feedback in posting and search.
class AmenityGrid extends StatelessWidget {
  const AmenityGrid({
    super.key,
    required this.selected,
    required this.onChanged,
    this.showRefresh = false,
  });

  final Set<String> selected;
  final void Function(String value, bool selected)? onChanged;
  final bool showRefresh;

  static IconData _icon(String value) => switch (value) {
    'Gác' => CupertinoIcons.layers,
    'Máy lạnh' => CupertinoIcons.snow,
    'Nội thất' => CupertinoIcons.bed_double,
    'Bếp' => CupertinoIcons.flame,
    'Bãi xe' || 'Chỗ để xe' => CupertinoIcons.car,
    'WC riêng' || 'Nhà vệ sinh riêng' => CupertinoIcons.drop,
    'Giờ tự do' || 'Giờ giấc tự do' => CupertinoIcons.clock,
    'Không chung chủ' => CupertinoIcons.house,
    'Cho nuôi thú cưng' => CupertinoIcons.paw,
    _ => CupertinoIcons.square_grid_2x2,
  };

  @override
  Widget build(BuildContext context) {
    final catalog = CatalogScope.of(context);
    final labels = {
      for (final entry in catalogEntries(
        context,
        'amenities',
        include: selected,
      ))
        entry.value: entry.label,
      for (final value in selected)
        value: catalogLabel(context, 'amenities', value),
    };
    if (labels.isEmpty && (!showRefresh || catalog == null)) {
      return const SizedBox.shrink();
    }
    final entries = labels.entries.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(child: Text('Tiện nghi', style: AppType.itemTitle)),
            if (selected.isNotEmpty)
              Text(
                '${selected.length}/${labels.length}',
                semanticsLabel:
                    'Đã chọn ${selected.length} trên ${labels.length} tiện nghi',
                style: AppType.label.copyWith(color: AppColors.accentStrong),
              ),
            if (showRefresh && catalog != null)
              AppIconButton(
                tooltip: 'Tải lại danh mục',
                style: const AppButtonStyle(
                  backgroundColor: AppPalette.transparent,
                ),
                onPressed: catalog.loading || onChanged == null
                    ? null
                    : catalog.load,
                icon: catalog.loading
                    ? const AppSpinner()
                    : const Icon(
                        CupertinoIcons.refresh,
                        size: 20,
                        color: AppColors.accentStrong,
                      ),
              ),
          ],
        ),
        if (showRefresh && catalog?.error != null)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'Chưa cập nhật được danh mục. Hãy thử lại.',
              style: AppType.supporting,
            ),
          ),
        if (entries.isNotEmpty) ...[
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, bounds) {
              const gap = 10.0;
              final scaler = MediaQuery.textScalerOf(context);
              final columns =
                  ((bounds.maxWidth + gap) / (scaler.scale(13) * 7.6 + gap))
                      .floor()
                      .clamp(1, 3);
              final width = (bounds.maxWidth - (columns - 1) * gap) / columns;
              final style = DefaultTextStyle.of(context).style
                  .merge(AppType.label.copyWith(letterSpacing: -.15));
              // Reserve a label block shared by every option. A longer custom
              // label can grow the grid without clipping or shifting its peers.
              final painter = TextPainter(
                textDirection: Directionality.of(context),
                textScaler: scaler,
              );
              var labelHeight = scaler.scale(13) * 1.35 * 2;
              for (final label in labels.values) {
                painter.text = TextSpan(text: label, style: style);
                painter.layout(maxWidth: width - 18);
                if (painter.height > labelHeight) labelHeight = painter.height;
              }
              painter.dispose();
              final height = labelHeight.ceilToDouble() + 54;
              return Column(
                children: [
                  for (
                    int start = 0;
                    start < entries.length;
                    start += columns
                  ) ...[
                    if (start > 0) const SizedBox(height: gap),
                    Row(
                      children: [
                        for (
                          int col = 0;
                          col < columns && start + col < entries.length;
                          col++
                        ) ...[
                          if (col > 0) const SizedBox(width: gap),
                          SizedBox(
                            width: width,
                            height: height,
                            child: _option(entries[start + col], style),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ],
    );
  }

  Widget _option(MapEntry<String, String> item, TextStyle style) {
    final active = selected.contains(item.key);
    final toggle = onChanged;
    final radius = BorderRadius.circular(14);
    return Semantics(
      key: ValueKey('amenity:${item.key}'),
      selected: active,
      enabled: toggle != null,
      child: AppTap(
        borderRadius: radius,
        onTap: toggle == null ? null : () => toggle(item.key, !active),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: active ? AppColors.selectedSurface : AppColors.surface,
            borderRadius: radius,
            border: Border.all(
              color: active ? AppColors.accent : AppColors.border,
              width: active ? 1.6 : 1,
            ),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(9, 13, 9, 10),
                  child: Column(
                    children: [
                      Icon(
                        _icon(item.key),
                        size: 23,
                        color: active
                            ? AppColors.accentStrong
                            : AppColors.muted,
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: Center(
                          child: Text(
                            item.value,
                            textAlign: TextAlign.center,
                            style: style.copyWith(
                              color: active
                                  ? AppColors.accentStrong
                                  : AppColors.text,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (active)
                const Positioned(
                  top: 6,
                  right: 6,
                  child: Icon(
                    CupertinoIcons.check_mark_circled_solid,
                    color: AppColors.accent,
                    size: 16,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
