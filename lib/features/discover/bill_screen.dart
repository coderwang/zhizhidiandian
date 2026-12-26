import 'dart:math';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/gentle_widgets.dart';
import '../../data/models/review_model.dart';
import '../../providers/app_providers.dart';
import '../review_detail/review_detail_screen.dart';
import 'bill_analytics.dart';

class BillScreen extends ConsumerStatefulWidget {
  const BillScreen({super.key});

  @override
  ConsumerState<BillScreen> createState() => _BillScreenState();
}

class _BillScreenState extends ConsumerState<BillScreen> {
  static final _currencyFmt = NumberFormat('#,##0.##');

  late int _year;
  late int _month;
  BillPeriod _period = BillPeriod.month;
  BillDetailSort _sort = BillDetailSort.latest;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _year = now.year;
    _month = now.month;
  }

  String _formatYuan(double amount) => '¥${_currencyFmt.format(amount)}';

  String _formatBarTop(double amount) {
    if (amount <= 0) return '';
    if (amount < 1000) return amount.round().toString();
    if (amount < 10000) {
      return '${(amount / 1000).toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '')}k';
    }
    return '${(amount / 10000).toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '')}w';
  }

  void _stepPeriod(int delta) {
    final now = DateTime.now();
    setState(() {
      if (_period == BillPeriod.month) {
        final next = DateTime(_year, _month + delta, 1);
        final maxMonth = DateTime(now.year, now.month, 1);
        if (next.isAfter(maxMonth)) return;
        _year = next.year;
        _month = next.month;
      } else if (_period == BillPeriod.year) {
        final nextYear = _year + delta;
        if (nextYear > now.year) return;
        _year = nextYear;
      }
    });
  }

  bool get _canGoNext {
    final now = DateTime.now();
    if (_period == BillPeriod.month) {
      return _year < now.year || (_year == now.year && _month < now.month);
    }
    if (_period == BillPeriod.year) {
      return _year < now.year;
    }
    return false;
  }

  void _jumpToCurrent() {
    final now = DateTime.now();
    setState(() {
      _year = now.year;
      _month = now.month;
    });
  }

  void _openDetail(String reviewId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReviewDetailScreen(reviewId: reviewId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reviewsAsync = ref.watch(publishedReviewsProvider);
    final categories = ref.watch(categoriesProvider).asData?.value ?? [];
    final catMap = {for (final c in categories) c.id: c};

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('消费账单'),
            Text(
              '按体验日期统计的私人花费洞察',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
      body: reviewsAsync.when(
        data: (published) {
          final summary = BillAnalytics.compute(
            publishedReviews: published,
            categoryMap: catMap,
            period: _period,
            year: _year,
            month: _month,
            sort: _sort,
          );

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 36),
            children: [
              // 1. 顶部时间维度切换：按月 / 按年 / 全部
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: AppColors.surfaceSoft,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: BillPeriod.values.map((p) {
                    final selected = _period == p;
                    return Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _period = p),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: selected
                                ? AppColors.surface
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(11),
                            boxShadow: selected
                                ? const [
                                    BoxShadow(
                                      color: Color(0x0F2B3832),
                                      blurRadius: 6,
                                      offset: Offset(0, 2),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Text(
                            p.label,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w500,
                              color: selected
                                  ? AppColors.textPrimary
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),

              // 日期翻页条（按月 / 按年）
              if (_period != BillPeriod.all) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    IconButton(
                      tooltip: _period == BillPeriod.month ? '上一个月' : '上一年',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _stepPeriod(-1),
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    Expanded(
                      child: Center(
                        child: Text(
                          _period == BillPeriod.month
                              ? '$_year年$_month月'
                              : '$_year年',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                    if (_canGoNext)
                      TextButton(
                        onPressed: _jumpToCurrent,
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        child: Text(
                          _period == BillPeriod.month ? '回本月' : '回今年',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    IconButton(
                      tooltip: _period == BillPeriod.month ? '下一个月' : '下一年',
                      visualDensity: VisualDensity.compact,
                      onPressed: _canGoNext ? () => _stepPeriod(1) : null,
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
              ] else
                const SizedBox(height: 14),

              // 2. 核心花费总览卡
              _HeroSpendCard(
                summary: summary,
                formatYuan: _formatYuan,
              ),
              const SizedBox(height: 14),

              // 3. 月度趋势柱状图（按月看近 6 个月，按年看全年 12 个月）
              if (summary.trendPoints.isNotEmpty) ...[
                _TrendChartCard(
                  period: _period,
                  selectedYear: _year,
                  selectedMonth: _month,
                  points: summary.trendPoints,
                  formatBarTop: _formatBarTop,
                  onSelectPoint: (pt) {
                    setState(() {
                      _year = pt.year;
                      _month = pt.month;
                      _period = BillPeriod.month;
                    });
                  },
                ),
                const SizedBox(height: 14),
              ],

              if (summary.count == 0) ...[
                GentleEmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: _period == BillPeriod.month
                      ? '$_year年$_month月暂无记价消费'
                      : (_period == BillPeriod.year
                          ? '$_year年暂无记价消费'
                          : '还没有带价格的点评记录'),
                  subtitle: '在写点评时填写商品价格，账单页就会自动汇总你的月度与年度花费（草稿不计入统计）。',
                ),
              ] else ...[
                // 4. 钱花得值不值洞察卡
                _ValueInsightCard(
                  summary: summary,
                  formatYuan: _formatYuan,
                  onTapMostExpensive: summary.mostExpensive != null
                      ? () => _openDetail(summary.mostExpensive!.id)
                      : null,
                ),
                const SizedBox(height: 14),

                // 5. 分类花费占比
                _CategorySpendCard(
                  items: summary.categoryBreakdown,
                  formatYuan: _formatYuan,
                ),
                const SizedBox(height: 14),

                // 6. 本期消费明细
                _BillDetailListCard(
                  items: summary.items,
                  sort: _sort,
                  onSortChanged: (next) => setState(() => _sort = next),
                  onTapReview: _openDetail,
                ),
              ],
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('账单加载失败：$err')),
      ),
    );
  }
}

class _HeroSpendCard extends StatelessWidget {
  const _HeroSpendCard({
    required this.summary,
    required this.formatYuan,
  });

  final BillSummary summary;
  final String Function(double) formatYuan;

  @override
  Widget build(BuildContext context) {
    final title = switch (summary.period) {
      BillPeriod.month => '${summary.month}月共花费',
      BillPeriod.year => '${summary.year}年共花费',
      BillPeriod.all => '累计总花费',
    };

    final delta = summary.monthOverMonthDelta;
    final String momText;
    final Color momBg;
    final Color momFg;
    if (!summary.previousMonthHasData) {
      momText = '上月暂无消费记录';
      momBg = AppColors.surface.withValues(alpha: 0.72);
      momFg = AppColors.textSecondary;
    } else if (delta.abs() < 0.01) {
      momText = '与上月花费持平';
      momBg = AppColors.surface.withValues(alpha: 0.72);
      momFg = AppColors.textSecondary;
    } else if (delta < 0) {
      momText = '比上月少花 ${formatYuan(delta.abs())}';
      momBg = AppColors.praiseBg;
      momFg = AppColors.praiseFg;
    } else {
      momText = '比上月多花 ${formatYuan(delta)}';
      momBg = AppColors.complaintBg;
      momFg = AppColors.complaintFg;
    }

    return GentleSectionCard(
      color: AppColors.primarySoft.withValues(alpha: 0.75),
      borderColor: AppColors.primary.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryDark,
                ),
              ),
              const Spacer(),
              if (summary.period == BillPeriod.month)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: momBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    momText,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: momFg,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatYuan(summary.totalSpent),
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: -0.5,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.surface.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                if (summary.period == BillPeriod.month)
                  _HeroSubMetric(
                    label: '${summary.year}年累计',
                    value: formatYuan(summary.yearTotalSpent),
                  )
                else if (summary.period == BillPeriod.year)
                  _HeroSubMetric(
                    label: '月均花费',
                    value: formatYuan(summary.monthlyAverage),
                  )
                else
                  _HeroSubMetric(
                    label: '覆盖月份',
                    value: '${summary.coveredMonths} 个月',
                  ),
                const _MetricDivider(),
                _HeroSubMetric(
                  label: '记价笔数',
                  value: '${summary.count} 笔',
                ),
                const _MetricDivider(),
                _HeroSubMetric(
                  label: '单笔均价',
                  value: formatYuan(summary.averagePerItem),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroSubMetric extends StatelessWidget {
  const _HeroSubMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricDivider extends StatelessWidget {
  const _MetricDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 26,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      color: AppColors.border,
    );
  }
}

class _TrendChartCard extends StatelessWidget {
  const _TrendChartCard({
    required this.period,
    required this.selectedYear,
    required this.selectedMonth,
    required this.points,
    required this.formatBarTop,
    required this.onSelectPoint,
  });

  final BillPeriod period;
  final int selectedYear;
  final int selectedMonth;
  final List<MonthlySpendPoint> points;
  final String Function(double) formatBarTop;
  final ValueChanged<MonthlySpendPoint> onSelectPoint;

  @override
  Widget build(BuildContext context) {
    final maxAmount = points.fold<double>(0, (m, p) => max(m, p.amount));
    final isYearly = period == BillPeriod.year;

    return GentleSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                isYearly ? '$selectedYear年各月花费趋势' : '近 6 个月花费趋势',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              const Text(
                '点柱子看该月',
                style: TextStyle(fontSize: 11, color: AppColors.textHint),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 132,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: points.map((pt) {
                final isSelected = period == BillPeriod.month &&
                    pt.year == selectedYear &&
                    pt.month == selectedMonth;
                final ratio = maxAmount <= 0 ? 0.0 : (pt.amount / maxAmount);
                final barHeight = pt.amount <= 0 ? 4.0 : max(10.0, 74 * ratio);
                final topLabel = formatBarTop(pt.amount);

                return Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSelectPoint(pt),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        SizedBox(
                          height: 16,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              topLabel,
                              maxLines: 1,
                              softWrap: false,
                              style: TextStyle(
                                fontSize: isYearly ? 9.5 : 10.5,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isSelected
                                    ? AppColors.primaryDark
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          width: isYearly ? 14 : 24,
                          height: barHeight,
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.primary
                                : (pt.amount > 0
                                    ? AppColors.primary.withValues(alpha: 0.34)
                                    : AppColors.surfaceSoft),
                            borderRadius: BorderRadius.circular(7),
                          ),
                        ),
                        const SizedBox(height: 6),
                        SizedBox(
                          height: 16,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${pt.month}月',
                              maxLines: 1,
                              softWrap: false,
                              style: TextStyle(
                                fontSize: isYearly ? 10 : 11,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isSelected
                                    ? AppColors.primaryDark
                                    : AppColors.textHint,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _ValueInsightCard extends StatelessWidget {
  const _ValueInsightCard({
    required this.summary,
    required this.formatYuan,
    this.onTapMostExpensive,
  });

  final BillSummary summary;
  final String Function(double) formatYuan;
  final VoidCallback? onTapMostExpensive;

  @override
  Widget build(BuildContext context) {
    final pct = (summary.positiveSpentRatio * 100).round();
    final top = summary.mostExpensive;

    return GentleSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '钱花得值不值',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.praiseBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.favorite_rounded,
                            size: 14,
                            color: AppColors.praiseFg,
                          ),
                          SizedBox(width: 5),
                          Text(
                            '满意花费',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.praiseFg,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formatYuan(summary.positiveSpent),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.praiseFg,
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '占本期 $pct% · ${summary.positiveCount} 笔',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.praiseFg.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.complaintBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.flash_off_rounded,
                            size: 14,
                            color: AppColors.complaintFg,
                          ),
                          SizedBox(width: 5),
                          Text(
                            '避雷学费',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.complaintFg,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formatYuan(summary.avoidSpent),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.complaintFg,
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        summary.avoidCount == 0
                            ? '本期零踩雷，很稳'
                            : '共 ${summary.avoidCount} 笔踩雷',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.complaintFg.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (top != null) ...[
            const SizedBox(height: 10),
            InkWell(
              onTap: onTapMostExpensive,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.starBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        '最贵一笔',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFB5722B),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        top.productName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatYuan(top.price ?? 0),
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: AppColors.textHint,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CategorySpendCard extends StatelessWidget {
  const _CategorySpendCard({
    required this.items,
    required this.formatYuan,
  });

  final List<CategorySpendItem> items;
  final String Function(double) formatYuan;

  @override
  Widget build(BuildContext context) {
    return GentleSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '分类花费分布',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          ...items.map((item) {
            final color = item.category?.color ?? AppColors.primary;
            final pct = (item.ratio * 100).round();
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          CategoryIconCatalog.resolve(
                            item.category?.iconKey ?? 'star',
                          ),
                          size: 14,
                          color: color,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${item.category?.name ?? '其他'} · ${item.count} 笔',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${formatYuan(item.amount)}  $pct%',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: item.ratio,
                      minHeight: 7,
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
    );
  }
}

class _BillDetailListCard extends StatelessWidget {
  const _BillDetailListCard({
    required this.items,
    required this.sort,
    required this.onSortChanged,
    required this.onTapReview,
  });

  final List<ReviewModel> items;
  final BillDetailSort sort;
  final ValueChanged<BillDetailSort> onSortChanged;
  final ValueChanged<String> onTapReview;

  @override
  Widget build(BuildContext context) {
    return GentleSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '消费明细 (${items.length} 笔)',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: AppColors.surfaceSoft,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: BillDetailSort.values.map((s) {
                    final selected = sort == s;
                    return GestureDetector(
                      onTap: () => onSortChanged(s),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color:
                              selected ? AppColors.surface : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          s.label,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                            color: selected
                                ? AppColors.primaryDark
                                : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              const Divider(height: 1, thickness: 0.8, color: AppColors.border),
            _BillDetailRow(
              review: items[i],
              onTap: () => onTapReview(items[i].id),
            ),
          ],
        ],
      ),
    );
  }
}

class _BillDetailRow extends StatelessWidget {
  const _BillDetailRow({
    required this.review,
    required this.onTap,
  });

  final ReviewModel review;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final catColor = review.category?.color ?? AppColors.primary;
    final hasImage = review.images.isNotEmpty;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            if (hasImage)
              LocalReviewImage(
                relativePath: review.images.first.relativePath,
                width: 44,
                height: 44,
                borderRadius: BorderRadius.circular(12),
              )
            else
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: catColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  CategoryIconCatalog.resolve(
                    review.category?.iconKey ?? 'star',
                  ),
                  size: 20,
                  color: catColor,
                ),
              ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          review.productName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      VerdictBadge(verdict: review.verdict, compact: true),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${review.shop?.name ?? '未填写店铺'} · ${AppFormatters.formatMonthDay(review.visitedAt)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              AppFormatters.formatPrice(review.price),
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: AppColors.primaryDark,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
