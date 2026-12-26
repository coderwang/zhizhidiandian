import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/gentle_widgets.dart';
import '../../data/models/shop_model.dart';
import '../../providers/app_providers.dart';
import 'shop_detail_screen.dart';

enum _ShopSortMode {
  count('打卡最多'),
  rating('评分最高'),
  spent('花费最多');

  const _ShopSortMode(this.label);
  final String label;
}

class ShopsDirectoryScreen extends ConsumerStatefulWidget {
  const ShopsDirectoryScreen({super.key});

  @override
  ConsumerState<ShopsDirectoryScreen> createState() =>
      _ShopsDirectoryScreenState();
}

class _ShopsDirectoryScreenState extends ConsumerState<ShopsDirectoryScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  _ShopSortMode _sortMode = _ShopSortMode.count;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shopsAsync = ref.watch(allShopSummariesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('我的店铺名录'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: '搜索店名、商圈或地址...',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  size: 20,
                  color: AppColors.textHint,
                ),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: _ShopSortMode.values.map((mode) {
                final selected = _sortMode == mode;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    showCheckmark: false,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: const VisualDensity(
                      horizontal: 0,
                      vertical: -1,
                    ),
                    selectedColor: AppColors.primarySoft,
                    side: BorderSide(
                      color: selected ? AppColors.primary : AppColors.border,
                      width: selected ? 1.3 : 1,
                    ),
                    label: Text(
                      mode.label,
                      style: TextStyle(
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected
                            ? AppColors.primaryDark
                            : AppColors.textPrimary,
                      ),
                    ),
                    selected: selected,
                    onSelected: (_) => setState(() => _sortMode = mode),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: shopsAsync.when(
              data: (summaries) {
                final filtered = summaries.where((s) {
                  if (_query.isEmpty) return true;
                  final text =
                      '${s.shop.name} ${s.shop.area} ${s.shop.address}'
                          .toLowerCase();
                  return text.contains(_query);
                }).toList();

                filtered.sort((a, b) {
                  switch (_sortMode) {
                    case _ShopSortMode.count:
                      final c = b.reviewCount.compareTo(a.reviewCount);
                      return c != 0
                          ? c
                          : b.averageRating.compareTo(a.averageRating);
                    case _ShopSortMode.rating:
                      final c = b.averageRating.compareTo(a.averageRating);
                      return c != 0
                          ? c
                          : b.reviewCount.compareTo(a.reviewCount);
                    case _ShopSortMode.spent:
                      return b.totalSpent.compareTo(a.totalSpent);
                  }
                });

                if (filtered.isEmpty) {
                  return GentleEmptyState(
                    icon: Icons.storefront_outlined,
                    title: _query.isEmpty ? '还没有记录过店铺' : '没有找到匹配的店铺',
                    subtitle: _query.isEmpty
                        ? '写下点评后，所有去过的店铺会自动汇集在这里。'
                        : '试试换个店名或商圈关键词搜索。',
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final ShopSummary item = filtered[index];
                    return InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                ShopDetailScreen(shopId: item.shop.id),
                          ),
                        );
                      },
                      child: GentleSectionCard(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AppColors.primarySoft,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.storefront_rounded,
                                color: AppColors.primaryDark,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.shop.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  if (item.shop.displayLocation.isNotEmpty) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      item.shop.displayLocation,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textHint,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      StarRatingDisplay(
                                        rating: item.averageRating,
                                        size: 13,
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        '${item.reviewCount} 件商品',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                      if (item.totalSpent > 0) ...[
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Text(
                                            AppFormatters.formatListPrice(
                                              item.totalSpent,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.primaryDark,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.textHint,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('加载店铺失败：$err')),
            ),
          ),
        ],
      ),
    );
  }
}
