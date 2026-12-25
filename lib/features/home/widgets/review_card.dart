import 'package:material_ui/material_ui.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/gentle_widgets.dart';
import '../../../data/models/review_model.dart';

/// 瀑布流图文点评卡片
class ReviewGridCard extends StatelessWidget {
  const ReviewGridCard({
    super.key,
    required this.review,
    required this.onTap,
  });

  final ReviewModel review;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final categoryColor = review.category?.color ?? AppColors.primary;
    final hasImage = review.images.isNotEmpty;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border, width: 1),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A2B3832),
              blurRadius: 10,
              offset: Offset(0, 3),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasImage)
              Stack(
                children: [
                  AspectRatio(
                    aspectRatio: 1.05,
                    child: LocalReviewImage(
                      relativePath: review.images.first.relativePath,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: VerdictBadge(verdict: review.verdict, compact: true),
                  ),
                  if (review.images.length > 1)
                    Positioned(
                      bottom: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.48),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${review.images.length} 图',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                decoration: BoxDecoration(
                  color: categoryColor.withValues(alpha: 0.11),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Icon(
                      CategoryIconCatalog.resolve(
                        review.category?.iconKey ?? 'star',
                      ),
                      size: 18,
                      color: categoryColor,
                    ),
                    VerdictBadge(verdict: review.verdict, compact: true),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (review.isDraft)
                    Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.starBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        '草稿',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFB5722B),
                        ),
                      ),
                    ),
                  Text(
                    review.productName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        Icons.storefront_outlined,
                        size: 13,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          review.shop?.name ?? '未填写店铺',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      StarRatingDisplay(
                        rating: review.rating,
                        size: 13,
                      ),
                      if (review.price != null) ...[
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            AppFormatters.formatListPrice(review.price),
                            textAlign: TextAlign.end,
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
                  if (review.praises.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _MiniSentimentPill(
                      text: review.praises.first,
                      isPraise: true,
                    ),
                  ],
                  if (review.complaints.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    _MiniSentimentPill(
                      text: review.complaints.first,
                      isPraise: false,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 简洁清单模式点评卡片
class ReviewListCard extends StatelessWidget {
  const ReviewListCard({
    super.key,
    required this.review,
    required this.onTap,
  });

  final ReviewModel review;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final categoryColor = review.category?.color ?? AppColors.primary;
    final hasImage = review.images.isNotEmpty;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border, width: 1),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A2B3832),
              blurRadius: 10,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasImage)
              LocalReviewImage(
                relativePath: review.images.first.relativePath,
                width: 84,
                height: 84,
                borderRadius: BorderRadius.circular(14),
              )
            else
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  color: categoryColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Icon(
                  CategoryIconCatalog.resolve(
                    review.category?.iconKey ?? 'star',
                  ),
                  size: 30,
                  color: categoryColor,
                ),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          review.productName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      VerdictBadge(verdict: review.verdict, compact: true),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          review.shop?.name ?? '未填写店铺',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      if (review.shop?.displayLocation.isNotEmpty == true) ...[
                        const Text(
                          ' · ',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textHint,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            review.shop!.displayLocation,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textHint,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      StarRatingDisplay(rating: review.rating, size: 14),
                      if (review.price != null) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            AppFormatters.formatListPrice(review.price),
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
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          AppFormatters.formatMonthDay(review.visitedAt),
                          textAlign: TextAlign.end,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textHint,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (review.praises.isNotEmpty || review.complaints.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (review.praises.isNotEmpty)
                          _MiniSentimentPill(
                            text: review.praises.first,
                            isPraise: true,
                          ),
                        if (review.complaints.isNotEmpty)
                          _MiniSentimentPill(
                            text: review.complaints.first,
                            isPraise: false,
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniSentimentPill extends StatelessWidget {
  const _MiniSentimentPill({
    required this.text,
    required this.isPraise,
  });

  final String text;
  final bool isPraise;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: isPraise ? AppColors.praiseBg : AppColors.complaintBg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isPraise ? Icons.eco_rounded : Icons.cloud_outlined,
            size: 11,
            color: isPraise ? AppColors.praiseFg : AppColors.complaintFg,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: isPraise ? AppColors.praiseFg : AppColors.complaintFg,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
