import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/gentle_overlays.dart';
import '../../core/widgets/gentle_toast.dart';
import '../../core/widgets/gentle_widgets.dart';
import '../../data/models/wishlist_model.dart';
import '../../providers/app_providers.dart';
import '../review_detail/review_detail_screen.dart';
import '../review_detail/widgets/photo_gallery_screen.dart';
import '../review_editor/review_editor_screen.dart';
import 'wishlist_editor_screen.dart';

class WishlistScreen extends ConsumerStatefulWidget {
  const WishlistScreen({super.key});

  @override
  ConsumerState<WishlistScreen> createState() => _WishlistScreenState();
}

class _WishlistScreenState extends ConsumerState<WishlistScreen> {
  final _searchCtrl = TextEditingController();
  bool _showCompleted = false;
  WishlistType? _typeFilter;
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openEditor({WishlistItemModel? item}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WishlistEditorScreen(
          existingItem: item,
          initialType: _typeFilter,
        ),
      ),
    );
  }

  Future<void> _openReviewForWishlist(WishlistItemModel item) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReviewEditorScreen(sourceWishlistItem: item),
      ),
    );
  }

  Future<void> _openLinkedReview(String reviewId) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReviewDetailScreen(reviewId: reviewId),
      ),
    );
  }

  Future<void> _handleCompleteTap(WishlistItemModel item) async {
    final choice = await showGentleDialog<String>(
      context: context,
      icon: Icons.check_circle_outline_rounded,
      iconBgColor: AppColors.praiseBg,
      iconColor: AppColors.praiseFg,
      title: '完成这条心愿啦？',
      message: '「${item.title}」可以一键带入点评页记录体验，或者直接标记为已实现。',
      actions: const [
        GentleDialogAction(
          label: '去写一条点评',
          value: 'review',
          isPrimary: true,
        ),
        GentleDialogAction(
          label: '仅标记已实现',
          value: 'complete_only',
        ),
        GentleDialogAction(label: '再等等', value: 'cancel'),
      ],
    );

    if (!mounted || choice == null || choice == 'cancel') return;
    if (choice == 'review') {
      await _openReviewForWishlist(item);
    } else if (choice == 'complete_only') {
      await ref.read(reviewRepositoryProvider).markWishlistCompleted(item.id);
      ref.read(dataRevisionProvider.notifier).bump();
      if (mounted) {
        GentleToast.success(context, '心愿已标记为实现');
      }
    }
  }

  Future<void> _reopenItem(WishlistItemModel item) async {
    await ref.read(reviewRepositoryProvider).reopenWishlistItem(item.id);
    ref.read(dataRevisionProvider.notifier).bump();
    if (mounted) {
      GentleToast.show(context, '已移回待实现列表');
    }
  }

  Future<void> _deleteItem(WishlistItemModel item) async {
    final ok = await showGentleDialog<bool>(
      context: context,
      icon: Icons.delete_outline_rounded,
      iconBgColor: AppColors.complaintBg,
      iconColor: AppColors.complaintFg,
      title: '删除这条心愿？',
      message: item.linkedReviewId != null
          ? '确定要删除心愿「${item.title}」吗？已发布的关联点评不会被删除。'
          : '确定要删除心愿「${item.title}」吗？删除后无法恢复。',
      actions: const [
        GentleDialogAction(label: '取消', value: false),
        GentleDialogAction(label: '确认删除', value: true, isDestructive: true),
      ],
    );
    if (ok == true) {
      await ref.read(reviewRepositoryProvider).deleteWishlistItem(item.id);
      ref.read(dataRevisionProvider.notifier).bump();
      if (mounted) {
        GentleToast.show(context, '心愿已删除');
      }
    }
  }

  Future<void> _clearAllCompleted(int completedCount) async {
    final ok = await showGentleDialog<bool>(
      context: context,
      icon: Icons.cleaning_services_outlined,
      iconBgColor: AppColors.complaintBg,
      iconColor: AppColors.complaintFg,
      title: '清空已实现的心愿？',
      message: '将删除全部 $completedCount 条已实现心愿，已发布的关联点评不会被影响。',
      actions: const [
        GentleDialogAction(label: '取消', value: false),
        GentleDialogAction(label: '确认清空', value: true, isDestructive: true),
      ],
    );
    if (ok == true) {
      await ref.read(reviewRepositoryProvider).clearCompletedWishlistItems();
      ref.read(dataRevisionProvider.notifier).bump();
      if (mounted) {
        GentleToast.show(context, '已清空已实现的心愿');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final counts = ref.watch(wishlistCountsProvider).asData?.value ??
        (pending: 0, completed: 0);
    final itemsAsync = ref.watch(
      wishlistItemsProvider((
        completed: _showCompleted,
        type: _typeFilter,
        query: _query,
      )),
    );

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('心愿单'),
            Text(
              counts.pending > 0
                  ? '还有 ${counts.pending} 个小心愿待实现'
                  : '记下想去的地方和想买的好物',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          if (_showCompleted && counts.completed > 0)
            TextButton(
              onPressed: () => _clearAllCompleted(counts.completed),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.complaintFg,
              ),
              child: const Text(
                '清空已实现',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
          const SizedBox(width: 6),
        ],
      ),
      body: Column(
        children: [
          // 搜索框
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (val) => setState(() => _query = val),
              decoration: InputDecoration(
                hintText: '搜想去的地方、想买的好物、地点或备注...',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppColors.textHint,
                  size: 20,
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

          // 待实现 / 已实现 分段切换 + 全部 / 想去 / 想买 轻量过滤
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSoft,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _SegmentTab(
                            label: '待实现 (${counts.pending})',
                            selected: !_showCompleted,
                            onTap: () => setState(() => _showCompleted = false),
                          ),
                        ),
                        Expanded(
                          child: _SegmentTab(
                            label: '已实现 (${counts.completed})',
                            selected: _showCompleted,
                            onTap: () => setState(() => _showCompleted = true),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 全部 / 想去 / 想买 轻量胶囊
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Row(
              children: [
                _TypePill(
                  label: '全部',
                  selected: _typeFilter == null,
                  onTap: () => setState(() => _typeFilter = null),
                ),
                const SizedBox(width: 8),
                _TypePill(
                  label: '想去',
                  icon: WishlistType.place.icon,
                  selected: _typeFilter == WishlistType.place,
                  activeBg: WishlistType.place.bgColor,
                  activeFg: WishlistType.place.fgColor,
                  onTap: () => setState(() => _typeFilter = WishlistType.place),
                ),
                const SizedBox(width: 8),
                _TypePill(
                  label: '想买',
                  icon: WishlistType.item.icon,
                  selected: _typeFilter == WishlistType.item,
                  activeBg: WishlistType.item.bgColor,
                  activeFg: WishlistType.item.fgColor,
                  onTap: () => setState(() => _typeFilter = WishlistType.item),
                ),
              ],
            ),
          ),

          // 心愿列表
          Expanded(
            child: itemsAsync.when(
              data: (items) {
                if (items.isEmpty) {
                  final hasFilter = _query.trim().isNotEmpty || _typeFilter != null;
                  if (hasFilter) {
                    return GentleEmptyState(
                      icon: Icons.search_off_rounded,
                      title: '没有找到匹配的心愿',
                      subtitle: '换个关键词或切换类型看看吧。',
                      actionLabel: '重置筛选',
                      onAction: () {
                        _searchCtrl.clear();
                        setState(() {
                          _query = '';
                          _typeFilter = null;
                        });
                      },
                    );
                  }
                  if (_showCompleted) {
                    return const GentleEmptyState(
                      icon: Icons.emoji_events_outlined,
                      title: '还没有已实现的心愿',
                      subtitle: '完成待实现的心愿后，会安静归档在这里，随时可回看或清理。',
                    );
                  }
                  return GentleEmptyState(
                    icon: Icons.bookmark_border_rounded,
                    title: '心愿单还是空的',
                    subtitle: '刷到想去的宝藏小店或心动好物，先随手存下来，拔草后还能一键转成正式点评。',
                    actionLabel: '记下第一个心愿',
                    onAction: _openEditor,
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 96),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return _WishlistCard(
                      item: item,
                      onTap: () => _openEditor(item: item),
                      onComplete: () => _handleCompleteTap(item),
                      onDelete: () => _deleteItem(item),
                      onReopen: () => _reopenItem(item),
                      onViewLinkedReview: item.linkedReviewId != null
                          ? () => _openLinkedReview(item.linkedReviewId!)
                          : null,
                      onWriteReview: () => _openReviewForWishlist(item),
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
        heroTag: 'wishlist_fab',
        onPressed: _openEditor,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          '记心愿',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class _SegmentTab extends StatelessWidget {
  const _SegmentTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.surface : Colors.transparent,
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
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppColors.textPrimary : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _TypePill extends StatelessWidget {
  const _TypePill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.activeBg = AppColors.primarySoft,
    this.activeFg = AppColors.primaryDark,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final Color activeBg;
  final Color activeFg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? activeBg : AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? activeFg : AppColors.border,
            width: selected ? 1.2 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 14,
                color: selected ? activeFg : AppColors.textSecondary,
              ),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? activeFg : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WishlistCard extends StatelessWidget {
  const _WishlistCard({
    required this.item,
    required this.onTap,
    required this.onComplete,
    required this.onDelete,
    required this.onReopen,
    required this.onWriteReview,
    this.onViewLinkedReview,
  });

  final WishlistItemModel item;
  final VoidCallback onTap;
  final VoidCallback onComplete;
  final VoidCallback onDelete;
  final VoidCallback onReopen;
  final VoidCallback onWriteReview;
  final VoidCallback? onViewLinkedReview;

  @override
  Widget build(BuildContext context) {
    final hasImage = item.images.isNotEmpty;
    final accentColor = item.category?.color ?? item.type.fgColor;

    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: item.isCompleted
              ? AppColors.border.withValues(alpha: 0.75)
              : AppColors.border,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (hasImage)
                    GestureDetector(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => PhotoGalleryScreen(
                              relativePaths: item.images,
                              initialIndex: 0,
                            ),
                          ),
                        );
                      },
                      child: LocalReviewImage(
                        relativePath: item.images.first,
                        width: 72,
                        height: 72,
                        borderRadius: BorderRadius.circular(14),
                      ),
                    )
                  else
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: item.isCompleted
                            ? AppColors.surfaceSoft
                            : item.type.bgColor,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        item.category != null
                            ? CategoryIconCatalog.resolve(item.category!.iconKey)
                            : item.type.icon,
                        size: 26,
                        color: item.isCompleted
                            ? AppColors.textHint
                            : accentColor,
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
                                item.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: item.isCompleted
                                      ? AppColors.textSecondary
                                      : AppColors.textPrimary,
                                  decoration: item.isCompleted
                                      ? TextDecoration.lineThrough
                                      : null,
                                  height: 1.3,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            InkWell(
                              onTap: onDelete,
                              borderRadius: BorderRadius.circular(10),
                              child: const Tooltip(
                                message: '删除心愿',
                                child: Padding(
                                  padding: EdgeInsets.all(4),
                                  child: Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                    color: AppColors.textHint,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            _MiniBadge(
                              label: item.type.shortLabel,
                              bgColor: item.type.bgColor,
                              fgColor: item.type.fgColor,
                            ),
                            if (!item.isCompleted)
                              _MiniBadge(
                                label: item.priority.labelFor(item.type),
                                bgColor: item.priority.bgColor,
                                fgColor: item.priority.fgColor,
                              )
                            else
                              _MiniBadge(
                                label: item.completedAt != null
                                    ? '已实现 · ${AppFormatters.formatMonthDay(item.completedAt!)}'
                                    : '已实现',
                                bgColor: AppColors.praiseBg,
                                fgColor: AppColors.praiseFg,
                              ),
                            if (item.category != null)
                              Text(
                                item.category!.name,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textHint,
                                ),
                              ),
                          ],
                        ),
                        if (item.displaySubtitle.isNotEmpty ||
                            item.budget != null) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              if (item.displaySubtitle.isNotEmpty)
                                Expanded(
                                  child: Text(
                                    item.displaySubtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                )
                              else
                                const Spacer(),
                              if (item.budget != null) ...[
                                const SizedBox(width: 8),
                                Text(
                                  '预算 ${AppFormatters.formatListPrice(item.budget)}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primaryDark,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (item.note.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    item.note,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  if (!item.isCompleted) ...[
                    FilledButton.tonalIcon(
                      onPressed: onComplete,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primarySoft,
                        foregroundColor: AppColors.primaryDark,
                        visualDensity: const VisualDensity(
                          horizontal: -1,
                          vertical: -2,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.check_rounded, size: 15),
                      label: const Text(
                        '完成打卡',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ] else ...[
                    if (onViewLinkedReview != null)
                      FilledButton.tonalIcon(
                        onPressed: onViewLinkedReview,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primarySoft,
                          foregroundColor: AppColors.primaryDark,
                          visualDensity: const VisualDensity(
                            horizontal: -1,
                            vertical: -2,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.article_outlined, size: 15),
                        label: const Text(
                          '查看点评',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                    else
                      FilledButton.tonalIcon(
                        onPressed: onWriteReview,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.surfaceSoft,
                          foregroundColor: AppColors.textPrimary,
                          visualDensity: const VisualDensity(
                            horizontal: -1,
                            vertical: -2,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.rate_review_outlined, size: 15),
                        label: const Text(
                          '补写点评',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: onReopen,
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.textSecondary,
                        visualDensity: const VisualDensity(
                          horizontal: -1,
                          vertical: -2,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                      ),
                      child: const Text(
                        '移回待实现',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                  const Spacer(),
                  Text(
                    AppFormatters.formatMonthDay(item.updatedAt),
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textHint,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  const _MiniBadge({
    required this.label,
    required this.bgColor,
    required this.fgColor,
  });

  final String label;
  final Color bgColor;
  final Color fgColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: fgColor,
        ),
      ),
    );
  }
}
