import '../../data/models/category_model.dart';
import '../../data/models/review_model.dart';

enum BillPeriod {
  month('按月'),
  year('按年'),
  all('全部');

  const BillPeriod(this.label);
  final String label;
}

enum BillDetailSort {
  latest('按时间'),
  amount('按金额');

  const BillDetailSort(this.label);
  final String label;
}

class MonthlySpendPoint {
  const MonthlySpendPoint({
    required this.year,
    required this.month,
    required this.amount,
    required this.count,
  });

  final int year;
  final int month;
  final double amount;
  final int count;
}

class CategorySpendItem {
  const CategorySpendItem({
    required this.categoryId,
    required this.category,
    required this.amount,
    required this.count,
    required this.ratio,
  });

  final String categoryId;
  final CategoryModel? category;
  final double amount;
  final int count;
  final double ratio;
}

class BillSummary {
  const BillSummary({
    required this.period,
    required this.year,
    required this.month,
    required this.totalSpent,
    required this.yearTotalSpent,
    required this.previousMonthSpent,
    required this.previousMonthHasData,
    required this.monthlyAverage,
    required this.coveredMonths,
    required this.count,
    required this.averagePerItem,
    required this.positiveSpent,
    required this.positiveCount,
    required this.avoidSpent,
    required this.avoidCount,
    required this.mostExpensive,
    required this.trendPoints,
    required this.categoryBreakdown,
    required this.items,
  });

  final BillPeriod period;
  final int year;
  final int month;
  final double totalSpent;
  final double yearTotalSpent;
  final double previousMonthSpent;
  final bool previousMonthHasData;
  final double monthlyAverage;
  final int coveredMonths;
  final int count;
  final double averagePerItem;
  final double positiveSpent;
  final int positiveCount;
  final double avoidSpent;
  final int avoidCount;
  final ReviewModel? mostExpensive;
  final List<MonthlySpendPoint> trendPoints;
  final List<CategorySpendItem> categoryBreakdown;
  final List<ReviewModel> items;

  double get positiveSpentRatio =>
      totalSpent <= 0 ? 0 : (positiveSpent / totalSpent).clamp(0.0, 1.0);

  double get monthOverMonthDelta => totalSpent - previousMonthSpent;
}

/// 纯本地账单统计引擎：按体验日期 (visitedAt) 汇总正式发布且填写了价格的点评
class BillAnalytics {
  BillAnalytics._();

  static BillSummary compute({
    required List<ReviewModel> publishedReviews,
    required Map<String, CategoryModel> categoryMap,
    required BillPeriod period,
    required int year,
    required int month,
    BillDetailSort sort = BillDetailSort.latest,
    DateTime? now,
  }) {
    final currentNow = now ?? DateTime.now();

    // 仅纳入已发布且填写了有效价格的记录
    final priced = publishedReviews
        .where((r) => !r.isDraft && r.price != null && r.price! >= 0)
        .toList();

    DateTime visitDate(ReviewModel r) =>
        DateTime.fromMillisecondsSinceEpoch(r.visitedAt);

    final yearItems = priced.where((r) => visitDate(r).year == year).toList();
    final yearTotalSpent =
        yearItems.fold<double>(0, (sum, r) => sum + (r.price ?? 0));

    // 上个月数据（用于月视图环比）
    final prevMonthDate = DateTime(year, month - 1, 1);
    final prevMonthItems = priced.where((r) {
      final dt = visitDate(r);
      return dt.year == prevMonthDate.year && dt.month == prevMonthDate.month;
    }).toList();
    final previousMonthSpent =
        prevMonthItems.fold<double>(0, (sum, r) => sum + (r.price ?? 0));

    // 当前选定周期的记录
    final List<ReviewModel> periodItems;
    switch (period) {
      case BillPeriod.month:
        periodItems = priced.where((r) {
          final dt = visitDate(r);
          return dt.year == year && dt.month == month;
        }).toList();
      case BillPeriod.year:
        periodItems = [...yearItems];
      case BillPeriod.all:
        periodItems = [...priced];
    }

    periodItems.sort((a, b) {
      if (sort == BillDetailSort.amount) {
        final cmp = (b.price ?? 0).compareTo(a.price ?? 0);
        return cmp != 0 ? cmp : b.visitedAt.compareTo(a.visitedAt);
      }
      final cmp = b.visitedAt.compareTo(a.visitedAt);
      return cmp != 0 ? cmp : b.createdAt.compareTo(a.createdAt);
    });

    double totalSpent = 0;
    double positiveSpent = 0;
    int positiveCount = 0;
    double avoidSpent = 0;
    int avoidCount = 0;
    ReviewModel? mostExpensive;

    final catAmountMap = <String, double>{};
    final catCountMap = <String, int>{};
    final monthKeys = <String>{};

    for (final r in periodItems) {
      final p = r.price ?? 0;
      totalSpent += p;

      final dt = visitDate(r);
      monthKeys.add('${dt.year}-${dt.month}');

      if (r.rating >= 4.0 || r.verdict.isPositive) {
        positiveSpent += p;
        positiveCount++;
      }
      if (r.verdict == ReviewVerdict.avoid || r.rating <= 2.0) {
        avoidSpent += p;
        avoidCount++;
      }
      if (mostExpensive == null || p > (mostExpensive.price ?? -1)) {
        mostExpensive = r;
      }

      catAmountMap[r.categoryId] = (catAmountMap[r.categoryId] ?? 0) + p;
      catCountMap[r.categoryId] = (catCountMap[r.categoryId] ?? 0) + 1;
    }

    final categoryBreakdown = catAmountMap.entries.map((entry) {
      final amount = entry.value;
      return CategorySpendItem(
        categoryId: entry.key,
        category: categoryMap[entry.key],
        amount: amount,
        count: catCountMap[entry.key] ?? 0,
        ratio: totalSpent <= 0 ? 0 : (amount / totalSpent).clamp(0.0, 1.0),
      );
    }).toList()
      ..sort((a, b) => b.amount.compareTo(a.amount));

    // 构建月度趋势：按月看近 6 个月，按年看 1~12 月
    final trendPoints = <MonthlySpendPoint>[];
    if (period == BillPeriod.month) {
      for (var offset = 5; offset >= 0; offset--) {
        final target = DateTime(year, month - offset, 1);
        double amt = 0;
        int cnt = 0;
        for (final r in priced) {
          final dt = visitDate(r);
          if (dt.year == target.year && dt.month == target.month) {
            amt += r.price ?? 0;
            cnt++;
          }
        }
        trendPoints.add(
          MonthlySpendPoint(
            year: target.year,
            month: target.month,
            amount: amt,
            count: cnt,
          ),
        );
      }
    } else if (period == BillPeriod.year) {
      for (var m = 1; m <= 12; m++) {
        double amt = 0;
        int cnt = 0;
        for (final r in yearItems) {
          if (visitDate(r).month == m) {
            amt += r.price ?? 0;
            cnt++;
          }
        }
        trendPoints.add(
          MonthlySpendPoint(
            year: year,
            month: m,
            amount: amt,
            count: cnt,
          ),
        );
      }
    }

    // 年视图月均花费：若是今年则按当年已过月数计算，往年按 12 个月计算
    final elapsedMonths = year == currentNow.year ? currentNow.month : 12;
    final monthlyAverage =
        elapsedMonths > 0 ? yearTotalSpent / elapsedMonths : 0.0;

    return BillSummary(
      period: period,
      year: year,
      month: month,
      totalSpent: totalSpent,
      yearTotalSpent: yearTotalSpent,
      previousMonthSpent: previousMonthSpent,
      previousMonthHasData: prevMonthItems.isNotEmpty,
      monthlyAverage: monthlyAverage,
      coveredMonths: monthKeys.length,
      count: periodItems.length,
      averagePerItem: periodItems.isEmpty ? 0 : totalSpent / periodItems.length,
      positiveSpent: positiveSpent,
      positiveCount: positiveCount,
      avoidSpent: avoidSpent,
      avoidCount: avoidCount,
      mostExpensive: mostExpensive,
      trendPoints: trendPoints,
      categoryBreakdown: categoryBreakdown,
      items: periodItems,
    );
  }
}
