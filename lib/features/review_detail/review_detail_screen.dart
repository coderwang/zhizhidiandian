import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/gentle_overlays.dart';
import '../../core/widgets/gentle_toast.dart';
import '../../core/widgets/gentle_widgets.dart';
import '../../data/models/review_model.dart';
import '../../providers/app_providers.dart';
import '../review_editor/review_editor_screen.dart';
import '../shop_detail/shop_detail_screen.dart';
import 'widgets/photo_gallery_screen.dart';
import 'widgets/share_card_sheet.dart';

class ReviewDetailScreen extends ConsumerStatefulWidget {
  const ReviewDetailScreen({super.key, required this.reviewId});

  final String reviewId;

  @override
  ConsumerState<ReviewDetailScreen> createState() => _ReviewDetailScreenState();
}

class _ReviewDetailScreenState extends ConsumerState<ReviewDetailScreen> {
  int _currentImageIdx = 0;

  Future<void> _openEdit(ReviewModel review) async {
    ReviewModel target = review;
    if (!review.isDraft) {
      final repo = ref.read(reviewRepositoryProvider);
      final linkedDraft = await repo.getDraftBySourceReviewId(review.id);
      if (linkedDraft != null) {
        if (!mounted) return;
        final choice = await showGentleDialog<String>(
          context: context,
          icon: Icons.edit_note_rounded,
          iconBgColor: AppColors.starBg,
          iconColor: const Color(0xFFB5722B),
          title: '发现未发布的编辑草稿',
          message:
              '这条点评在草稿箱里已有暂存记录（${AppFormatters.formatMonthDayTime(linkedDraft.updatedAt)}），要继续上次编辑，还是放弃原有编辑重新开始？',
          actions: const [
            GentleDialogAction(
              label: '继续编辑',
              value: 'continue',
              isPrimary: true,
            ),
            GentleDialogAction(
              label: '放弃原有编辑，重新编辑',
              value: 'restart',
              isDestructive: true,
            ),
            GentleDialogAction(label: '取消', value: 'cancel'),
          ],
        );
        if (!mounted || choice == null || choice == 'cancel') return;
        if (choice == 'continue') {
          target = linkedDraft;
        } else if (choice == 'restart') {
          await repo.deleteReview(linkedDraft.id);
          ref.read(dataRevisionProvider.notifier).bump();
        }
      }
    }

    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReviewEditorScreen(existingReview: target),
      ),
    );
    if (mounted) {
      setState(() => _currentImageIdx = 0);
    }
  }

  Future<void> _copyReviewText(ReviewModel review) async {
    final lines = <String>[
      '【${review.productName}】${review.rating.toStringAsFixed(1)}分 · ${review.verdict.label}',
      if (review.shop != null)
        '店铺：${review.shop!.name}${review.shop!.displayLocation.isNotEmpty ? '（${review.shop!.displayLocation}）' : ''}',
      if (review.price != null) '价格：${AppFormatters.formatPrice(review.price)}',
      if (review.praises.isNotEmpty) '🌿 夸夸：${review.praises.join('、')}',
      if (review.complaints.isNotEmpty) '☁️ 吐槽：${review.complaints.join('、')}',
      if (review.note.isNotEmpty) '📝 备注：${review.note}',
    ];
    await Clipboard.setData(ClipboardData(text: lines.join('\n')));
    if (mounted) {
      GentleToast.success(context, '点评文案已复制到剪贴板');
    }
  }

  Future<void> _deleteReview(ReviewModel review) async {
    final ok = await showGentleDialog<bool>(
      context: context,
      icon: Icons.delete_outline_rounded,
      iconBgColor: AppColors.complaintBg,
      iconColor: AppColors.complaintFg,
      title: '删除这条点评？',
      message: '确定要删除「${review.productName}」吗？删除后无法撤销。',
      actions: const [
        GentleDialogAction(label: '取消', value: false),
        GentleDialogAction(label: '确认删除', value: true, isDestructive: true),
      ],
    );
    if (ok == true) {
      await ref.read(reviewRepositoryProvider).deleteReview(review.id);
      ref.read(dataRevisionProvider.notifier).bump();
      if (mounted) {
        Navigator.of(context).pop();
        GentleToast.show(context, '点评已删除');
      }
    }
  }

  Future<void> _confirmDeleteFollowUp(ReviewFollowUpModel fu) async {
    final ok = await showGentleDialog<bool>(
      context: context,
      icon: Icons.delete_outline_rounded,
      iconBgColor: AppColors.complaintBg,
      iconColor: AppColors.complaintFg,
      title: '删除这条追评？',
      message: '删除后无法恢复，确定要移除这条追评记录吗？',
      actions: const [
        GentleDialogAction(label: '取消', value: false),
        GentleDialogAction(label: '删除', value: true, isDestructive: true),
      ],
    );
    if (ok == true) {
      await ref.read(reviewRepositoryProvider).deleteFollowUp(fu.id);
      ref.read(dataRevisionProvider.notifier).bump();
      if (mounted) {
        GentleToast.show(context, '已删除该条追评');
      }
    }
  }

  Future<void> _openFollowUpDialog(ReviewModel review) async {
    final ctrl = TextEditingController();
    double? nextRating;
    String? errorText;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final inset = MediaQuery.of(ctx).viewInsets.bottom;
            return Container(
              decoration: const BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
              ),
              padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + inset),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    '写一条追评',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    '二刷之后品质变好还是翻车了？记在时间线里吧。',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: ctrl,
                    maxLines: 3,
                    onChanged: (_) {
                      if (errorText != null) {
                        setModalState(() => errorText = null);
                      }
                    },
                    decoration: InputDecoration(
                      hintText: '写下这次的新感受...',
                      errorText: errorText,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Text(
                        '本次新评分（可选）：',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      if (nextRating != null)
                        TextButton(
                          onPressed: () =>
                              setModalState(() => nextRating = null),
                          child: const Text('清除'),
                        ),
                    ],
                  ),
                  HalfStarRatingPicker(
                    rating: nextRating ?? review.rating,
                    starSize: 28,
                    onChanged: (v) => setModalState(() => nextRating = v),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () async {
                        if (ctrl.text.trim().isEmpty) {
                          setModalState(() => errorText = '请先写一点追评内容哦');
                          return;
                        }
                        await ref.read(reviewRepositoryProvider).addFollowUp(
                              reviewId: review.id,
                              content: ctrl.text.trim(),
                              rating: nextRating,
                            );
                        ref.read(dataRevisionProvider.notifier).bump();
                        if (ctx.mounted) Navigator.of(ctx).pop(true);
                      },
                      child: const Text('添加追评'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    ctrl.dispose();
    if (saved == true && mounted) {
      GentleToast.success(context, '追评已添加到时间线');
    }
  }

  void _openShareCard(ReviewModel review) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ShareCardSheet(review: review),
    );
  }

  void _openPhotoGallery(ReviewModel review, int index) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PhotoGalleryScreen(
          relativePaths: review.images.map((e) => e.relativePath).toList(),
          initialIndex: index,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reviewAsync = ref.watch(reviewDetailProvider(widget.reviewId));

    return reviewAsync.when(
      data: (review) {
        if (review == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('点评详情')),
            body: const GentleEmptyState(
              icon: Icons.search_off_rounded,
              title: '点评不存在或已被删除',
              subtitle: '返回首页看看其他记录吧。',
            ),
          );
        }

        final categoryColor = review.category?.color ?? AppColors.primary;
        final safeImageIdx = review.images.isEmpty
            ? 0
            : _currentImageIdx.clamp(0, review.images.length - 1);

        return Scaffold(
          appBar: AppBar(
            title: Text(review.category?.name ?? '点评详情'),
            actions: [
              IconButton(
                tooltip: '复制点评文案',
                icon: const Icon(Icons.copy_rounded, size: 20),
                onPressed: () => _copyReviewText(review),
              ),
              IconButton(
                tooltip: '生成分享卡片',
                icon: const Icon(Icons.ios_share_rounded),
                onPressed: () => _openShareCard(review),
              ),
              IconButton(
                tooltip: '编辑',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => _openEdit(review),
              ),
              IconButton(
                tooltip: '删除',
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.complaintFg,
                ),
                onPressed: () => _deleteReview(review),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 40),
            children: [
              // 多图轮播（点击支持全屏双指缩放查看）
              if (review.images.isNotEmpty) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: SizedBox(
                    height: 250,
                    child: Stack(
                      children: [
                        PageView.builder(
                          itemCount: review.images.length,
                          onPageChanged: (idx) =>
                              setState(() => _currentImageIdx = idx),
                          itemBuilder: (context, index) {
                            return GestureDetector(
                              onTap: () => _openPhotoGallery(review, index),
                              child: LocalReviewImage(
                                relativePath: review.images[index].relativePath,
                                width: double.infinity,
                                height: 250,
                                fit: BoxFit.cover,
                              ),
                            );
                          },
                        ),
                        Positioned(
                          bottom: 10,
                          left: 12,
                          child: IgnorePointer(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.42),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.zoom_in_rounded,
                                    color: Colors.white,
                                    size: 13,
                                  ),
                                  SizedBox(width: 3),
                                  Text(
                                    '点击大图',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (review.images.length > 1) ...[
                          Positioned(
                            bottom: 12,
                            left: 0,
                            right: 0,
                            child: IgnorePointer(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: List.generate(
                                  review.images.length,
                                  (dotIdx) => AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 3,
                                    ),
                                    width: dotIdx == safeImageIdx ? 16 : 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: dotIdx == safeImageIdx
                                          ? Colors.white
                                          : Colors.white.withValues(alpha: 0.5),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            bottom: 10,
                            right: 12,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.5),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                '${safeImageIdx + 1} / ${review.images.length}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // 商品主信息卡
              GentleSectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: categoryColor.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                CategoryIconCatalog.resolve(
                                  review.category?.iconKey ?? 'star',
                                ),
                                size: 14,
                                color: categoryColor,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                review.category?.name ?? '未分类',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: categoryColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        VerdictBadge(verdict: review.verdict),
                        if (review.isDraft) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.starBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              '草稿',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFB5722B),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      review.productName,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        StarRatingDisplay(rating: review.rating, size: 20),
                        if (review.price != null) ...[
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              AppFormatters.formatPrice(review.price),
                              textAlign: TextAlign.end,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primaryDark,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '体验日期：${AppFormatters.formatDate(review.visitedAt)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textHint,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // 店铺聚合入口卡片
              if (review.shop != null)
                InkWell(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            ShopDetailScreen(shopId: review.shop!.id),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(18),
                  child: GentleSectionCard(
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
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                review.shop!.name,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                review.shop!.displayLocation.isEmpty
                                    ? '点击查看这家店的全部点评'
                                    : review.shop!.displayLocation,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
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
                ),

              // 夸夸亮点
              if (review.praises.isNotEmpty) ...[
                const SizedBox(height: 12),
                GentleSectionCard(
                  color: AppColors.praiseBg,
                  borderColor: AppColors.praiseFg.withValues(alpha: 0.16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.eco_rounded,
                            size: 18,
                            color: AppColors.praiseFg,
                          ),
                          SizedBox(width: 6),
                          Text(
                            '夸夸亮点',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.praiseFg,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ...review.praises.map(
                        (p) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '• ',
                                style: TextStyle(
                                  color: AppColors.praiseFg,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  p,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: AppColors.praiseFg,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // 小小吐槽
              if (review.complaints.isNotEmpty) ...[
                const SizedBox(height: 12),
                GentleSectionCard(
                  color: AppColors.complaintBg,
                  borderColor: AppColors.complaintFg.withValues(alpha: 0.16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.cloud_outlined,
                            size: 18,
                            color: AppColors.complaintFg,
                          ),
                          SizedBox(width: 6),
                          Text(
                            '小小吐槽',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.complaintFg,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ...review.complaints.map(
                        (c) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '• ',
                                style: TextStyle(
                                  color: AppColors.complaintFg,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  c,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: AppColors.complaintFg,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // 分项子维度评分
              if (review.subScores.isNotEmpty) ...[
                const SizedBox(height: 12),
                GentleSectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '分项维度评分',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ...review.subScores.entries.map((entry) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 72,
                                child: Text(
                                  entry.key,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    value: (entry.value / 5.0).clamp(0, 1),
                                    minHeight: 8,
                                    backgroundColor: AppColors.surfaceSoft,
                                    valueColor: AlwaysStoppedAnimation(
                                      categoryColor,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              SizedBox(
                                width: 32,
                                child: Text(
                                  entry.value.toStringAsFixed(1),
                                  textAlign: TextAlign.end,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],

              // 自由随笔
              if (review.note.isNotEmpty) ...[
                const SizedBox(height: 12),
                GentleSectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '随笔备注',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        review.note,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.6,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // 追评时间线
              const SizedBox(height: 12),
              GentleSectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '追评时间线 (${review.followUps.length})',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => _openFollowUpDialog(review),
                          icon: const Icon(Icons.add_comment_outlined, size: 16),
                          label: const Text('写追评'),
                        ),
                      ],
                    ),
                    if (review.followUps.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 4),
                        child: Text(
                          '隔一段时间再次体验，可以在这里补充口碑变化。',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textHint,
                          ),
                        ),
                      )
                    else
                      ...review.followUps.map((fu) {
                        return Container(
                          margin: const EdgeInsets.only(top: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceSoft,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    AppFormatters.formatDate(fu.createdAt),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textHint,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  if (fu.rating != null)
                                    StarRatingDisplay(
                                      rating: fu.rating!,
                                      size: 13,
                                    ),
                                  const Spacer(),
                                  InkWell(
                                    onTap: () => _confirmDeleteFollowUp(fu),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      size: 16,
                                      color: AppColors.textHint,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                fu.content,
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.5,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ],
          ),
        );
      },
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (err, _) => Scaffold(
        appBar: AppBar(title: const Text('点评详情')),
        body: Center(child: Text('加载失败：$err')),
      ),
    );
  }
}
