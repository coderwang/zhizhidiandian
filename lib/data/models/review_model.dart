import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import '../../core/theme/app_colors.dart';
import 'category_model.dart';
import 'shop_model.dart';

/// 点评态度结论标签（覆盖从惊艳封神到拔草避雷的常见体验）
enum ReviewVerdict {
  amazing(
    key: 'amazing',
    label: '惊艳封神',
    shortLabel: '封神',
    bgColor: Color(0xFFFFF4DF),
    fgColor: Color(0xFFA86B1A),
    icon: Icons.workspace_premium_rounded,
  ),
  mustBuyAgain(
    key: 'must_buy_again',
    label: '无限回购',
    shortLabel: '回购',
    bgColor: AppColors.praiseBg,
    fgColor: AppColors.praiseFg,
    icon: Icons.favorite_rounded,
  ),
  worthTrying(
    key: 'worth_trying',
    label: '值得再试',
    shortLabel: '推荐',
    bgColor: AppColors.starBg,
    fgColor: Color(0xFFB5722B),
    icon: Icons.thumb_up_alt_rounded,
  ),
  goodValue(
    key: 'good_value',
    label: '性价比高',
    shortLabel: '划算',
    bgColor: Color(0xFFE7F4F1),
    fgColor: Color(0xFF2E7468),
    icon: Icons.savings_rounded,
  ),
  occasional(
    key: 'occasional',
    label: '偶尔解馋',
    shortLabel: '解馋',
    bgColor: Color(0xFFF3EFFA),
    fgColor: Color(0xFF6E5A9B),
    icon: Icons.cookie_rounded,
  ),
  casualVisit(
    key: 'casual_visit',
    label: '闲时可逛',
    shortLabel: '可逛',
    bgColor: Color(0xFFEAF3FA),
    fgColor: Color(0xFF477396),
    icon: Icons.directions_walk_rounded,
  ),
  soSo(
    key: 'so_so',
    label: '一般般',
    shortLabel: '一般',
    bgColor: AppColors.neutralBg,
    fgColor: AppColors.neutralFg,
    icon: Icons.sentiment_neutral_rounded,
  ),
  overpriced(
    key: 'overpriced',
    label: '有点小贵',
    shortLabel: '偏贵',
    bgColor: Color(0xFFFBF1EC),
    fgColor: Color(0xFFAD6347),
    icon: Icons.price_change_rounded,
  ),
  avoid(
    key: 'avoid',
    label: '拔草避雷',
    shortLabel: '避雷',
    bgColor: AppColors.complaintBg,
    fgColor: AppColors.complaintFg,
    icon: Icons.flash_off_rounded,
  );

  const ReviewVerdict({
    required this.key,
    required this.label,
    required this.shortLabel,
    required this.bgColor,
    required this.fgColor,
    required this.icon,
  });

  final String key;
  final String label;
  final String shortLabel;
  final Color bgColor;
  final Color fgColor;
  final IconData icon;

  bool get isPositive =>
      this == ReviewVerdict.amazing ||
      this == ReviewVerdict.mustBuyAgain ||
      this == ReviewVerdict.worthTrying ||
      this == ReviewVerdict.goodValue;

  static ReviewVerdict fromKey(String? key) {
    return ReviewVerdict.values.firstWhere(
      (v) => v.key == key,
      orElse: () => ReviewVerdict.worthTrying,
    );
  }
}

class ReviewImageModel {
  const ReviewImageModel({
    required this.id,
    required this.reviewId,
    required this.relativePath,
    required this.sortOrder,
  });

  final String id;
  final String reviewId;
  final String relativePath;
  final int sortOrder;

  Map<String, Object?> toMap() => {
        'id': id,
        'review_id': reviewId,
        'relative_path': relativePath,
        'sort_order': sortOrder,
      };

  factory ReviewImageModel.fromMap(Map<String, Object?> map) {
    return ReviewImageModel(
      id: map['id'] as String,
      reviewId: map['review_id'] as String,
      relativePath: map['relative_path'] as String,
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
    );
  }
}

class ReviewFollowUpModel {
  const ReviewFollowUpModel({
    required this.id,
    required this.reviewId,
    required this.content,
    this.rating,
    required this.createdAt,
  });

  final String id;
  final String reviewId;
  final String content;
  final double? rating;
  final int createdAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'review_id': reviewId,
        'content': content,
        'rating': rating,
        'created_at': createdAt,
      };

  factory ReviewFollowUpModel.fromMap(Map<String, Object?> map) {
    return ReviewFollowUpModel(
      id: map['id'] as String,
      reviewId: map['review_id'] as String,
      content: map['content'] as String,
      rating: (map['rating'] as num?)?.toDouble(),
      createdAt: (map['created_at'] as num?)?.toInt() ?? 0,
    );
  }
}

class ReviewModel {
  const ReviewModel({
    required this.id,
    required this.categoryId,
    required this.shopId,
    required this.productName,
    this.price,
    required this.rating,
    required this.verdict,
    this.praises = const [],
    this.complaints = const [],
    this.subScores = const {},
    this.note = '',
    this.isDraft = false,
    this.sourceReviewId,
    required this.visitedAt,
    required this.createdAt,
    required this.updatedAt,
    this.category,
    this.shop,
    this.images = const [],
    this.followUps = const [],
  });

  final String id;
  final String categoryId;
  final String shopId;
  final String productName;
  final double? price;
  final double rating;
  final ReviewVerdict verdict;
  final List<String> praises;
  final List<String> complaints;
  final Map<String, double> subScores;
  final String note;
  final bool isDraft;
  final String? sourceReviewId;
  final int visitedAt;
  final int createdAt;
  final int updatedAt;

  // 关联对象（查询时装配）
  final CategoryModel? category;
  final ShopModel? shop;
  final List<ReviewImageModel> images;
  final List<ReviewFollowUpModel> followUps;

  ReviewModel copyWith({
    String? id,
    String? categoryId,
    String? shopId,
    String? productName,
    double? price,
    bool clearPrice = false,
    double? rating,
    ReviewVerdict? verdict,
    List<String>? praises,
    List<String>? complaints,
    Map<String, double>? subScores,
    String? note,
    bool? isDraft,
    String? sourceReviewId,
    bool clearSourceReviewId = false,
    int? visitedAt,
    int? createdAt,
    int? updatedAt,
    CategoryModel? category,
    ShopModel? shop,
    List<ReviewImageModel>? images,
    List<ReviewFollowUpModel>? followUps,
  }) {
    return ReviewModel(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      shopId: shopId ?? this.shopId,
      productName: productName ?? this.productName,
      price: clearPrice ? null : (price ?? this.price),
      rating: rating ?? this.rating,
      verdict: verdict ?? this.verdict,
      praises: praises ?? this.praises,
      complaints: complaints ?? this.complaints,
      subScores: subScores ?? this.subScores,
      note: note ?? this.note,
      isDraft: isDraft ?? this.isDraft,
      sourceReviewId:
          clearSourceReviewId ? null : (sourceReviewId ?? this.sourceReviewId),
      visitedAt: visitedAt ?? this.visitedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      category: category ?? this.category,
      shop: shop ?? this.shop,
      images: images ?? this.images,
      followUps: followUps ?? this.followUps,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'category_id': categoryId,
      'shop_id': shopId,
      'product_name': productName,
      'price': price,
      'rating': rating,
      'verdict': verdict.key,
      'praises_json': jsonEncode(praises),
      'complaints_json': jsonEncode(complaints),
      'sub_scores_json': jsonEncode(subScores),
      'note': note,
      'is_draft': isDraft ? 1 : 0,
      'source_review_id': sourceReviewId,
      'visited_at': visitedAt,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }

  factory ReviewModel.fromMap(
    Map<String, Object?> map, {
    CategoryModel? category,
    ShopModel? shop,
    List<ReviewImageModel> images = const [],
    List<ReviewFollowUpModel> followUps = const [],
  }) {
    final praisesRaw = map['praises_json'] as String? ?? '[]';
    final complaintsRaw = map['complaints_json'] as String? ?? '[]';
    final subScoresRaw = map['sub_scores_json'] as String? ?? '{}';

    final praisesList = (jsonDecode(praisesRaw) as List<dynamic>)
        .map((e) => e.toString())
        .toList();
    final complaintsList = (jsonDecode(complaintsRaw) as List<dynamic>)
        .map((e) => e.toString())
        .toList();
    final subScoresMap = (jsonDecode(subScoresRaw) as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, (v as num).toDouble()));

    return ReviewModel(
      id: map['id'] as String,
      categoryId: map['category_id'] as String,
      shopId: map['shop_id'] as String,
      productName: map['product_name'] as String,
      price: (map['price'] as num?)?.toDouble(),
      rating: (map['rating'] as num?)?.toDouble() ?? 4.0,
      verdict: ReviewVerdict.fromKey(map['verdict'] as String?),
      praises: praisesList,
      complaints: complaintsList,
      subScores: subScoresMap,
      note: map['note'] as String? ?? '',
      isDraft: ((map['is_draft'] as num?)?.toInt() ?? 0) == 1,
      sourceReviewId: map['source_review_id'] as String?,
      visitedAt: (map['visited_at'] as num?)?.toInt() ?? 0,
      createdAt: (map['created_at'] as num?)?.toInt() ?? 0,
      updatedAt: (map['updated_at'] as num?)?.toInt() ?? 0,
      category: category,
      shop: shop,
      images: images,
      followUps: followUps,
    );
  }
}

enum ReviewSortBy {
  latest('最新记录'),
  oldest('时间倒序'),
  highestRating('评分最高'),
  lowestRating('评分最低'),
  lowestPrice('价格从低到高'),
  highestPrice('价格从高到低');

  const ReviewSortBy(this.label);
  final String label;
}

class ReviewFilter {
  const ReviewFilter({
    this.categoryId,
    this.query = '',
    this.verdicts = const {},
    this.minRating,
    this.maxPrice,
    this.area = '',
    this.sortBy = ReviewSortBy.latest,
  });

  final String? categoryId;
  final String query;
  final Set<ReviewVerdict> verdicts;
  final double? minRating;
  final double? maxPrice;
  final String area;
  final ReviewSortBy sortBy;

  bool get hasAdvancedFilter =>
      verdicts.isNotEmpty ||
      minRating != null ||
      maxPrice != null ||
      area.trim().isNotEmpty ||
      sortBy != ReviewSortBy.latest;

  ReviewFilter copyWith({
    String? categoryId,
    bool clearCategory = false,
    String? query,
    Set<ReviewVerdict>? verdicts,
    double? minRating,
    bool clearMinRating = false,
    double? maxPrice,
    bool clearMaxPrice = false,
    String? area,
    ReviewSortBy? sortBy,
  }) {
    return ReviewFilter(
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      query: query ?? this.query,
      verdicts: verdicts ?? this.verdicts,
      minRating: clearMinRating ? null : (minRating ?? this.minRating),
      maxPrice: clearMaxPrice ? null : (maxPrice ?? this.maxPrice),
      area: area ?? this.area,
      sortBy: sortBy ?? this.sortBy,
    );
  }
}

class ReviewStats {
  const ReviewStats({
    required this.totalPublished,
    required this.draftCount,
    required this.totalSpent,
    required this.averageRating,
    required this.positiveCount,
    required this.avoidCount,
    required this.categoryCounts,
    required this.verdictCounts,
    required this.topShops,
  });

  final int totalPublished;
  final int draftCount;
  final double totalSpent;
  final double averageRating;
  final int positiveCount;
  final int avoidCount;
  final Map<String, int> categoryCounts;
  final Map<ReviewVerdict, int> verdictCounts;
  final List<ShopSummary> topShops;

  double get positiveRate =>
      totalPublished == 0 ? 0 : (positiveCount / totalPublished) * 100;
}
