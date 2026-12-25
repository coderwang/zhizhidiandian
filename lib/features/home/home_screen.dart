import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/gentle_widgets.dart';
import '../../data/models/category_model.dart';
import '../../data/models/review_model.dart';
import '../../providers/app_providers.dart';
import '../categories/categories_screen.dart';
import '../review_detail/review_detail_screen.dart';
import '../review_editor/review_editor_screen.dart';
import 'widgets/filter_bottom_sheet.dart';
import 'widgets/review_card.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openEditor({String? initialCategoryId}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReviewEditorScreen(
          initialCategoryId: initialCategoryId,
        ),
      ),
    );
  }

  Future<void> _openDetail(String reviewId) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReviewDetailScreen(reviewId: reviewId),
      ),
    );
  }

  Future<void> _openCategories() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const CategoriesScreen(),
      ),
    );
  }

  void _openFilterSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const FilterBottomSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);
    final reviewsAsync = ref.watch(reviewsProvider);
    final filter = ref.watch(reviewFilterProvider);
    final isGrid = ref.watch(isGridViewProvider);
    final draftCount = ref.watch(draftCountProvider).asData?.value ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('指指点点'),
            Text(
              filter.draftsOnly ? '正在查看草稿箱' : '记录真实好物与避雷瞬间',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          if (draftCount > 0 || filter.draftsOnly)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: TextButton.icon(
                onPressed: () {
                  ref
                      .read(reviewFilterProvider.notifier)
                      .toggleDraftsOnly(!filter.draftsOnly);
                },
                style: TextButton.styleFrom(
                  backgroundColor:
                      filter.draftsOnly ? AppColors.starBg : AppColors.surfaceSoft,
                  foregroundColor: filter.draftsOnly
                      ? const Color(0xFFB5722B)
                      : AppColors.textSecondary,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.edit_note_rounded, size: 17),
                label: Text(
                  filter.draftsOnly ? '退出草稿' : '草稿 $draftCount',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          IconButton(
            tooltip: isGrid ? '切换简洁清单' : '切换图文瀑布流',
            onPressed: () => ref.read(isGridViewProvider.notifier).toggle(),
            icon: Icon(
              isGrid ? Icons.view_agenda_outlined : Icons.grid_view_rounded,
            ),
          ),
          Stack(
            children: [
              IconButton(
                tooltip: '筛选与排序',
                onPressed: _openFilterSheet,
                icon: const Icon(Icons.tune_rounded),
              ),
              if (filter.hasAdvancedFilter)
                Positioned(
                  right: 10,
                  top: 10,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          // 搜索框
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (val) =>
                  ref.read(reviewFilterProvider.notifier).setQuery(val),
              decoration: InputDecoration(
                hintText: '搜商品、店铺、地点、赞美或吐槽关键词...',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppColors.textHint,
                  size: 20,
                ),
                suffixIcon: filter.query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          ref.read(reviewFilterProvider.notifier).setQuery('');
                        },
                      )
                    : null,
              ),
            ),
          ),

          // 分类横滑胶囊栏
          SizedBox(
            height: 40,
            child: categoriesAsync.when(
              data: (categories) => _CategoryBar(
                categories: categories,
                selectedId: filter.categoryId,
                onSelect: (id) =>
                    ref.read(reviewFilterProvider.notifier).setCategory(id),
                onManage: _openCategories,
              ),
              loading: () => const SizedBox.shrink(),
              error: (_, _) => const SizedBox.shrink(),
            ),
          ),

          const SizedBox(height: 8),

          // 快捷红黑榜 / 心愿单切换条
          SizedBox(
            height: 32,
            child: _QuickVerdictBar(
              filter: filter,
              onSelectVerdicts: (verdicts) => ref
                  .read(reviewFilterProvider.notifier)
                  .setQuickVerdictSet(verdicts),
            ),
          ),

          // 已启用高级筛选提示条
          if (filter.hasAdvancedFilter)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
              child: Row(
                children: [
                  const Icon(
                    Icons.filter_alt_outlined,
                    size: 14,
                    color: AppColors.primaryDark,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      _buildFilterSummary(filter),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.primaryDark,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () =>
                        ref.read(reviewFilterProvider.notifier).resetAdvanced(),
                    child: const Text(
                      '清除筛选',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 6),

          // 点评列表 / 瀑布流
          Expanded(
            child: reviewsAsync.when(
              data: (reviews) {
                if (reviews.isEmpty) {
                  return GentleEmptyState(
                    icon: filter.draftsOnly
                        ? Icons.edit_note_rounded
                        : Icons.spa_outlined,
                    title: filter.draftsOnly
                        ? '草稿箱已经清空啦'
                        : (filter.query.isNotEmpty || filter.hasAdvancedFilter
                            ? '没有找到匹配的点评'
                            : '还没有记下第一笔点评'),
                    subtitle: filter.draftsOnly
                        ? '所有草稿都已发布或清理，返回看看正式点评吧。'
                        : (filter.query.isNotEmpty || filter.hasAdvancedFilter
                            ? '试试放宽筛选条件，或者换个关键词搜搜看。'
                            : '遇到惊艳的好物或忍不住想吐槽的瞬间，随时记下来，建立只属于你的私人红黑榜。'),
                    actionLabel: filter.draftsOnly ? '返回全部点评' : '记下第一条点评',
                    onAction: filter.draftsOnly
                        ? () => ref
                            .read(reviewFilterProvider.notifier)
                            .toggleDraftsOnly(false)
                        : () => _openEditor(initialCategoryId: filter.categoryId),
                  );
                }

                if (isGrid) {
                  return MasonryGridView.count(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    itemCount: reviews.length,
                    itemBuilder: (context, index) {
                      final review = reviews[index];
                      return ReviewGridCard(
                        review: review,
                        onTap: () => _openDetail(review.id),
                      );
                    },
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                  itemCount: reviews.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final review = reviews[index];
                    return ReviewListCard(
                      review: review,
                      onTap: () => _openDetail(review.id),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('加载失败：$err')),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(initialCategoryId: filter.categoryId),
        icon: const Icon(Icons.edit_rounded),
        label: const Text(
          '记一笔',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  String _buildFilterSummary(dynamic filter) {
    final parts = <String>[];
    if (filter.draftsOnly) parts.add('草稿箱');
    if (filter.verdicts.isNotEmpty) {
      parts.add(filter.verdicts.map((v) => v.shortLabel).join('/'));
    }
    if (filter.minRating != null) {
      parts.add('≥${filter.minRating.toStringAsFixed(1)}分');
    }
    if (filter.maxPrice != null) {
      parts.add('≤¥${filter.maxPrice.toStringAsFixed(0)}');
    }
    if (filter.area.isNotEmpty) {
      parts.add(filter.area);
    }
    if (parts.isEmpty) parts.add(filter.sortBy.label);
    return parts.join(' · ');
  }
}

class _CategoryBar extends StatelessWidget {
  const _CategoryBar({
    required this.categories,
    required this.selectedId,
    required this.onSelect,
    required this.onManage,
  });

  final List<CategoryModel> categories;
  final String? selectedId;
  final ValueChanged<String?> onSelect;
  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    return ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        _CategoryPill(
          label: '全部',
          selected: selectedId == null,
          color: AppColors.primary,
          onTap: () => onSelect(null),
        ),
        ...categories.map(
          (cat) => _CategoryPill(
            label: cat.name,
            icon: CategoryIconCatalog.resolve(cat.iconKey),
            selected: selectedId == cat.id,
            color: cat.color,
            onTap: () => onSelect(cat.id),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: ActionChip(
            avatar: const Icon(
              Icons.dashboard_customize_outlined,
              size: 16,
              color: AppColors.textSecondary,
            ),
            label: const Text(
              '管理分类',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            onPressed: onManage,
          ),
        ),
      ],
    );
  }
}

class _CategoryPill extends StatelessWidget {
  const _CategoryPill({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
    this.icon,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: 0.16) : AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? color : AppColors.border,
              width: selected ? 1.3 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 15,
                  color: selected ? color : AppColors.textSecondary,
                ),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? AppColors.textPrimary : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickVerdictBar extends StatelessWidget {
  const _QuickVerdictBar({
    required this.filter,
    required this.onSelectVerdicts,
  });

  final ReviewFilter filter;
  final ValueChanged<Set<ReviewVerdict>> onSelectVerdicts;

  static const _redList = {
    ReviewVerdict.amazing,
    ReviewVerdict.mustBuyAgain,
    ReviewVerdict.worthTrying,
    ReviewVerdict.goodValue,
  };
  static const _avoidList = {ReviewVerdict.avoid};
  static const _wishList = {ReviewVerdict.wishlist};

  bool _sameSet(Set<ReviewVerdict> a, Set<ReviewVerdict> b) {
    return a.length == b.length && a.containsAll(b);
  }

  @override
  Widget build(BuildContext context) {
    final isAll = !filter.draftsOnly && filter.verdicts.isEmpty;
    final isRed = !filter.draftsOnly && _sameSet(filter.verdicts, _redList);
    final isAvoid = !filter.draftsOnly && _sameSet(filter.verdicts, _avoidList);
    final isWish = !filter.draftsOnly && _sameSet(filter.verdicts, _wishList);

    return ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        _QuickVerdictChip(
          label: '全部态度',
          selected: isAll,
          bgColor: AppColors.primarySoft,
          fgColor: AppColors.primaryDark,
          onTap: () => onSelectVerdicts(const {}),
        ),
        _QuickVerdictChip(
          label: '红榜推荐',
          icon: Icons.favorite_rounded,
          selected: isRed,
          bgColor: AppColors.praiseBg,
          fgColor: AppColors.praiseFg,
          onTap: () => onSelectVerdicts(isRed ? const {} : _redList),
        ),
        _QuickVerdictChip(
          label: '拔草避雷',
          icon: Icons.flash_off_rounded,
          selected: isAvoid,
          bgColor: AppColors.complaintBg,
          fgColor: AppColors.complaintFg,
          onTap: () => onSelectVerdicts(isAvoid ? const {} : _avoidList),
        ),
        _QuickVerdictChip(
          label: '心愿想去',
          icon: Icons.bookmark_rounded,
          selected: isWish,
          bgColor: AppColors.wishlistBg,
          fgColor: AppColors.wishlistFg,
          onTap: () => onSelectVerdicts(isWish ? const {} : _wishList),
        ),
      ],
    );
  }
}

class _QuickVerdictChip extends StatelessWidget {
  const _QuickVerdictChip({
    required this.label,
    required this.selected,
    required this.bgColor,
    required this.fgColor,
    required this.onTap,
    this.icon,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final Color bgColor;
  final Color fgColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
          decoration: BoxDecoration(
            color: selected ? bgColor : AppColors.surfaceSoft,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? fgColor.withValues(alpha: 0.45) : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 13,
                  color: selected ? fgColor : AppColors.textSecondary,
                ),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? fgColor : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

