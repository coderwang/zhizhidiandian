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

/// 独立草稿箱页面：仅保留搜索，无任何分类或筛选条件，点击草稿直接进入编辑页
class DraftsScreen extends ConsumerStatefulWidget {
  const DraftsScreen({super.key});

  @override
  ConsumerState<DraftsScreen> createState() => _DraftsScreenState();
}

class _DraftsScreenState extends ConsumerState<DraftsScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openEditor({ReviewModel? draft}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReviewEditorScreen(existingReview: draft),
      ),
    );
  }

  Future<void> _deleteDraft(ReviewModel draft) async {
    final isLinked = draft.sourceReviewId != null;
    final ok = await showGentleDialog<bool>(
      context: context,
      icon: Icons.delete_outline_rounded,
      iconBgColor: AppColors.complaintBg,
      iconColor: AppColors.complaintFg,
      title: '删除这条草稿？',
      message: isLinked
          ? '确定要删除「${draft.productName}」的编辑草稿吗？原已发布点评不会被影响。'
          : '确定要删除草稿「${draft.productName}」吗？删除后无法恢复。',
      actions: const [
        GentleDialogAction(label: '取消', value: false),
        GentleDialogAction(label: '确认删除', value: true, isDestructive: true),
      ],
    );
    if (ok == true) {
      await ref.read(reviewRepositoryProvider).deleteReview(draft.id);
      ref.read(dataRevisionProvider.notifier).bump();
      if (mounted) {
        GentleToast.show(context, '草稿已删除');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final draftsAsync = ref.watch(draftsProvider(_query));
    final totalDraftCount = ref.watch(draftCountProvider).asData?.value ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('草稿箱'),
            Text(
              totalDraftCount > 0 ? '共 $totalDraftCount 篇待发布草稿' : '暂无未发布草稿',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // 仅保留一个搜索框，不添加任何分类或筛选项
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (val) => setState(() => _query = val),
              decoration: InputDecoration(
                hintText: '搜索草稿中的商品、店铺或内容...',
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

          Expanded(
            child: draftsAsync.when(
              data: (drafts) {
                if (drafts.isEmpty) {
                  final hasQuery = _query.trim().isNotEmpty;
                  return GentleEmptyState(
                    icon: hasQuery
                        ? Icons.search_off_rounded
                        : Icons.edit_note_rounded,
                    title: hasQuery ? '没有找到匹配的草稿' : '草稿箱还是空的',
                    subtitle: hasQuery
                        ? '换个关键词再试试看吧。'
                        : '写点评时点击「存草稿」，或修改已发布点评时暂存的内容，都会安静躺在这里。',
                    actionLabel: hasQuery ? '清空搜索' : '写一条新点评',
                    onAction: hasQuery
                        ? () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          }
                        : () => _openEditor(),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 32),
                  itemCount: drafts.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final draft = drafts[index];
                    return _DraftListCard(
                      draft: draft,
                      onTap: () => _openEditor(draft: draft),
                      onDelete: () => _deleteDraft(draft),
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
    );
  }
}

class _DraftListCard extends StatelessWidget {
  const _DraftListCard({
    required this.draft,
    required this.onTap,
    required this.onDelete,
  });

  final ReviewModel draft;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final categoryColor = draft.category?.color ?? AppColors.primary;
    final hasImage = draft.images.isNotEmpty;
    final isLinked = draft.sourceReviewId != null;

    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.border, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (hasImage)
                LocalReviewImage(
                  relativePath: draft.images.first.relativePath,
                  width: 76,
                  height: 76,
                  borderRadius: BorderRadius.circular(14),
                )
              else
                Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: categoryColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    CategoryIconCatalog.resolve(
                      draft.category?.iconKey ?? 'star',
                    ),
                    size: 28,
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
                            draft.productName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        InkWell(
                          onTap: onDelete,
                          borderRadius: BorderRadius.circular(10),
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: AppColors.textHint,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            draft.shop?.name ?? '未填写店铺',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        if (draft.category != null) ...[
                          const Text(
                            ' · ',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textHint,
                            ),
                          ),
                          Text(
                            draft.category!.name,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textHint,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (isLinked)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              '关联原点评',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primaryDark,
                              ),
                            ),
                          ),
                        StarRatingDisplay(rating: draft.rating, size: 13),
                        if (draft.price != null)
                          Text(
                            AppFormatters.formatListPrice(draft.price),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryDark,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '保存于 ${AppFormatters.formatMonthDayTime(draft.updatedAt)}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textHint,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
