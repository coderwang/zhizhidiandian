import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/gentle_overlays.dart';
import '../../core/widgets/gentle_widgets.dart';
import '../../data/models/category_model.dart';
import '../../data/models/review_model.dart';
import '../../providers/app_providers.dart';
import '../review_detail/review_detail_screen.dart';
import '../shop_detail/shop_detail_screen.dart';
import '../shop_detail/shops_directory_screen.dart';
import 'bill_screen.dart';

class DiscoverScreen extends ConsumerStatefulWidget {
  const DiscoverScreen({super.key});

  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends ConsumerState<DiscoverScreen> {
  String? _pickerCategoryId;
  double _pickerMinRating = 3.5;
  ReviewModel? _pickedReview;
  bool _pickedEmpty = false;
  int _drawCount = 0;

  Future<void> _drawRandom() async {
    HapticFeedback.lightImpact();
    final repo = ref.read(reviewRepositoryProvider);
    final result = await repo.pickRandomReview(
      categoryId: _pickerCategoryId,
      minRating: _pickerMinRating,
      excludeAvoid: true,
      excludeReviewId: _pickedReview?.id,
    );
    setState(() {
      _pickedReview = result;
      _pickedEmpty = result == null;
      _drawCount++;
    });
  }

  void _openBillScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const BillScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(dataRevisionProvider, (_, _) {
      final picked = _pickedReview;
      if (picked == null) return;
      ref.read(reviewRepositoryProvider).getReviewById(picked.id).then((fresh) {
        if (!mounted) return;
        if (fresh == null || fresh.isDraft) {
          setState(() => _pickedReview = null);
        } else {
          setState(() => _pickedReview = fresh);
        }
      });
    });

    final statsAsync = ref.watch(reviewStatsProvider);
    final categories = ref.watch(categoriesProvider).asData?.value ?? [];
    final catMap = {for (final c in categories) c.id: c};

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('发现与统计'),
            Text(
              '帮我选 + 私人生活口味洞察',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: '消费账单',
            onPressed: _openBillScreen,
            icon: const Icon(Icons.receipt_long_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: statsAsync.when(
        data: (stats) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
            children: [
              // 1. 「帮我选」随机抽签卡
              GentleSectionCard(
                color: AppColors.primarySoft.withValues(alpha: 0.7),
                borderColor: AppColors.primary.withValues(alpha: 0.25),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.casino_outlined,
                          color: AppColors.primaryDark,
                          size: 20,
                        ),
                        SizedBox(width: 8),
                        Text(
                          '帮我选 · 纠结终结器',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      '不知道今天吃什么、喝什么？从你的高分私藏库里温柔抽一个（自动避开避雷项）。',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: GentleSelectField<String?>(
                            label: '分类范围',
                            sheetTitle: '选择抽签分类',
                            value: _pickerCategoryId,
                            options: [
                              const GentleSelectOption<String?>(
                                value: null,
                                label: '全部分类',
                                icon: Icons.apps_rounded,
                                accentColor: AppColors.primary,
                              ),
                              ...categories.map(
                                (c) => GentleSelectOption<String?>(
                                  value: c.id,
                                  label: c.name,
                                  icon: CategoryIconCatalog.resolve(c.iconKey),
                                  accentColor: c.color,
                                ),
                              ),
                            ],
                            onChanged: (v) =>
                                setState(() => _pickerCategoryId = v),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: GentleSelectField<double>(
                            label: '最低评分',
                            sheetTitle: '选择最低评分门槛',
                            value: _pickerMinRating,
                            options: const [
                              GentleSelectOption(
                                value: 3.0,
                                label: '≥ 3.0 分',
                                subtitle: '包含及格及以上体验',
                                icon: Icons.star_half_rounded,
                                accentColor: AppColors.star,
                              ),
                              GentleSelectOption(
                                value: 3.5,
                                label: '≥ 3.5 分',
                                subtitle: '推荐日常好选择',
                                icon: Icons.star_rounded,
                                accentColor: AppColors.star,
                              ),
                              GentleSelectOption(
                                value: 4.0,
                                label: '≥ 4.0 分',
                                subtitle: '只抽高分私藏',
                                icon: Icons.star_rounded,
                                accentColor: AppColors.star,
                              ),
                              GentleSelectOption(
                                value: 4.5,
                                label: '≥ 4.5 分',
                                subtitle: '精选封神级体验',
                                icon: Icons.workspace_premium_rounded,
                                accentColor: AppColors.star,
                              ),
                            ],
                            onChanged: (v) =>
                                setState(() => _pickerMinRating = v),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _drawRandom,
                        icon: Icon(
                          _pickedReview == null
                              ? Icons.auto_awesome_rounded
                              : Icons.refresh_rounded,
                          size: 18,
                        ),
                        label: Text(_pickedReview == null ? '帮我抽一个' : '再换一个'),
                      ),
                    ),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      switchInCurve: Curves.easeOutCubic,
                      transitionBuilder: (child, animation) {
                        return FadeTransition(
                          opacity: animation,
                          child: ScaleTransition(
                            scale: Tween<double>(begin: 0.96, end: 1.0)
                                .animate(animation),
                            child: child,
                          ),
                        );
                      },
                      child: _pickedReview != null
                          ? Padding(
                              key: ValueKey('${_pickedReview!.id}_$_drawCount'),
                              padding: const EdgeInsets.only(top: 12),
                              child: InkWell(
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => ReviewDetailScreen(
                                        reviewId: _pickedReview!.id,
                                      ),
                                    ),
                                  );
                                },
                                borderRadius: BorderRadius.circular(14),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: AppColors.primary
                                          .withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Text(
                                              '今天就选它吧 ✨',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.primaryDark,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              _pickedReview!.productName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              [
                                                _pickedReview!.shop?.name ?? '',
                                                if (_pickedReview!.price != null)
                                                  AppFormatters.formatListPrice(
                                                    _pickedReview!.price,
                                                  ),
                                              ]
                                                  .where((e) => e.isNotEmpty)
                                                  .join(' · '),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: AppColors.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: [
                                          StarRatingDisplay(
                                            rating: _pickedReview!.rating,
                                            size: 14,
                                          ),
                                          const SizedBox(height: 6),
                                          const Text(
                                            '查看详情 →',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: AppColors.primaryDark,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            )
                          : (_pickedEmpty
                              ? const Padding(
                                  key: ValueKey('empty'),
                                  padding: EdgeInsets.only(top: 10),
                                  child: Text(
                                    '当前条件下还没有符合的高分点评，试着放宽分数或去多记几笔吧～',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                )
                              : const SizedBox.shrink(key: ValueKey('idle'))),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // 2. 总览指标卡
              Row(
                children: [
                  Expanded(
                    child: _StatTile(
                      label: '已记录点评',
                      value: '${stats.totalPublished}',
                      unit: '条',
                      color: AppColors.primaryDark,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatTile(
                      label: '好评率',
                      value: stats.totalPublished == 0
                          ? '0'
                          : stats.positiveRate.toStringAsFixed(0),
                      unit: '%',
                      color: AppColors.praiseFg,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _StatTile(
                      label: '累计记录花费',
                      value: stats.totalSpent == 0
                          ? '0'
                          : stats.totalSpent.toStringAsFixed(0),
                      unit: '元',
                      color: const Color(0xFFB5722B),
                      onTap: _openBillScreen,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatTile(
                      label: '已避雷标记',
                      value: '${stats.avoidCount}',
                      unit: '项',
                      color: AppColors.complaintFg,
                    ),
                  ),
                ],
              ),

              // 3. 分类分布
              if (stats.totalPublished > 0) ...[
                const SizedBox(height: 14),
                GentleSectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '分类足迹分布',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ...stats.categoryCounts.entries.map((entry) {
                        final CategoryModel? cat = catMap[entry.key];
                        final ratio = entry.value / stats.totalPublished;
                        final color = cat?.color ?? AppColors.primary;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    cat?.name ?? '其他',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    '${entry.value} 条 (${(ratio * 100).toStringAsFixed(0)}%)',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: ratio,
                                  minHeight: 8,
                                  backgroundColor: AppColors.surfaceSoft,
                                  valueColor: AlwaysStoppedAnimation(color),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),

                // 4. 红黑榜态度分布
                const SizedBox(height: 14),
                GentleSectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '态度分布（红黑榜）',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: ReviewVerdict.values.map((v) {
                          final count = stats.verdictCounts[v] ?? 0;
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: v.bgColor,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(v.icon, size: 15, color: v.fgColor),
                                const SizedBox(width: 6),
                                Text(
                                  '${v.label} $count',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: v.fgColor,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ],

              // 5. 常去店铺排行
              if (stats.topShops.isNotEmpty) ...[
                const SizedBox(height: 14),
                GentleSectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            '常去店铺排行榜',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const ShopsDirectoryScreen(),
                                ),
                              );
                            },
                            child: const Text(
                              '全部店铺 >',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ...stats.topShops.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final summary = entry.value;
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor: idx < 3
                                ? AppColors.primarySoft
                                : AppColors.surfaceSoft,
                            child: Text(
                              '${idx + 1}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: idx < 3
                                    ? AppColors.primaryDark
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                          title: Text(
                            summary.shop.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            '记录 ${summary.reviewCount} 件 · 均分 ${summary.averageRating.toStringAsFixed(1)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          trailing: const Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.textHint,
                          ),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ShopDetailScreen(
                                  shopId: summary.shop.id,
                                ),
                              ),
                            );
                          },
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('加载统计失败：$err')),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.unit,
    required this.color,
    this.onTap,
  });

  final String label;
  final String value;
  final String unit;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = GentleSectionCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              if (onTap != null)
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: AppColors.textHint,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: color,
                      height: 1.1,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  unit,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    if (onTap == null) return content;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: content,
    );
  }
}
