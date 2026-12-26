import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/gentle_overlays.dart';
import '../../core/widgets/gentle_toast.dart';
import '../../data/models/category_model.dart';
import '../../providers/app_providers.dart';

class CategoriesScreen extends ConsumerStatefulWidget {
  const CategoriesScreen({super.key});

  @override
  ConsumerState<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends ConsumerState<CategoriesScreen> {
  /// 乐观排序缓存：松手瞬间同步生效，避免等待异步写库+Provider刷新期间闪回旧顺序
  List<CategoryModel>? _optimisticCategories;
  int _pendingReorders = 0;
  Future<void> _reorderQueue = Future.value();

  Future<void> _openCategorySheet({CategoryModel? existing}) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CategoryEditorSheet(existing: existing),
    );
  }

  Future<void> _confirmDelete(
    CategoryModel target,
    List<CategoryModel> all,
  ) async {
    if (all.length <= 1) {
      GentleToast.warning(context, '至少需要保留一个分类哦');
      return;
    }

    final others = all.where((c) => c.id != target.id).toList();
    String selectedFallback = others.first.id;

    final confirmed = await showGentleDialog<bool>(
      context: context,
      icon: Icons.drive_file_move_outline,
      iconBgColor: AppColors.complaintBg,
      iconColor: AppColors.complaintFg,
      title: '删除「${target.name}」？',
      message: '如果该分类下已经有点评记录，它们会被安全迁移到你指定的目标分类中，不会丢失。',
      content: StatefulBuilder(
        builder: (ctx, setState) {
          return GentleSelectField<String>(
            label: '迁移目标分类',
            sheetTitle: '选择迁移目标分类',
            value: selectedFallback,
            fillColor: AppColors.surfaceSoft,
            options: others
                .map(
                  (c) => GentleSelectOption<String>(
                    value: c.id,
                    label: c.name,
                    icon: CategoryIconCatalog.resolve(c.iconKey),
                    accentColor: c.color,
                  ),
                )
                .toList(),
            onChanged: (val) => setState(() => selectedFallback = val),
          );
        },
      ),
      actions: const [
        GentleDialogAction(label: '取消', value: false),
        GentleDialogAction(label: '确认删除', value: true, isDestructive: true),
      ],
    );

    if (confirmed == true) {
      final repo = ref.read(reviewRepositoryProvider);
      await repo.deleteCategory(
        target.id,
        fallbackCategoryId: selectedFallback,
      );
      final filter = ref.read(reviewFilterProvider);
      if (filter.categoryId == target.id) {
        ref.read(reviewFilterProvider.notifier).setCategory(null);
      }
      if (mounted) {
        setState(() => _optimisticCategories = null);
      }
      ref.read(dataRevisionProvider.notifier).bump();
      if (mounted) {
        GentleToast.success(context, '已删除分类「${target.name}」');
      }
    }
  }

  void _handleReorder(
    List<CategoryModel> currentList,
    int oldIndex,
    int newIndex,
  ) {
    if (oldIndex == newIndex) return;
    final nextList = [...currentList];
    final moved = nextList.removeAt(oldIndex);
    nextList.insert(newIndex, moved);

    HapticFeedback.selectionClick();
    setState(() {
      _optimisticCategories = nextList;
      _pendingReorders++;
    });

    final snapshot = List<CategoryModel>.unmodifiable(nextList);
    _reorderQueue = _reorderQueue.then((_) async {
      try {
        await ref.read(reviewRepositoryProvider).reorderCategories(snapshot);
        ref.read(dataRevisionProvider.notifier).bump();
      } finally {
        if (mounted) {
          _pendingReorders--;
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<List<CategoryModel>>>(categoriesProvider, (_, next) {
      if (next.hasValue &&
          !next.isLoading &&
          _pendingReorders == 0 &&
          _optimisticCategories != null) {
        setState(() => _optimisticCategories = null);
      }
    });

    final categoriesAsync = ref.watch(categoriesProvider);
    final displayed = _optimisticCategories ?? categoriesAsync.asData?.value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('分类与维度管理'),
        actions: [
          TextButton.icon(
            onPressed: () => _openCategorySheet(),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('新建分类'),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: displayed == null
          ? categoriesAsync.when(
              data: (_) => const SizedBox.shrink(),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('加载分类失败：$err')),
            )
          : Column(
              children: [
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.tips_and_updates_outlined,
                        size: 18,
                        color: AppColors.primaryDark,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '每个分类可定制专属子评分维度（如口味、甜度、质感），按住右侧手柄或长按卡片可拖动排序。',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ReorderableListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
                    buildDefaultDragHandles: false,
                    itemCount: displayed.length,
                    onReorderStart: (_) => HapticFeedback.lightImpact(),
                    onReorderItem: (oldIndex, newIndex) =>
                        _handleReorder(displayed, oldIndex, newIndex),
                    proxyDecorator: (child, index, animation) {
                      return AnimatedBuilder(
                        animation: animation,
                        builder: (context, child) {
                          final t = Curves.easeOutCubic.transform(
                            animation.value,
                          );
                          return Transform.scale(
                            scale: 1.0 + 0.022 * t,
                            child: _DragProgressScope(
                              progress: t,
                              child: Material(
                                color: Colors.transparent,
                                child: child,
                              ),
                            ),
                          );
                        },
                        child: child,
                      );
                    },
                    itemBuilder: (context, index) {
                      final cat = displayed[index];
                      return ReorderableDelayedDragStartListener(
                        key: ValueKey(cat.id),
                        index: index,
                        child: _CategoryCardItem(
                          cat: cat,
                          index: index,
                          onEdit: () => _openCategorySheet(existing: cat),
                          onDelete: () => _confirmDelete(cat, displayed),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

class _DragProgressScope extends InheritedWidget {
  const _DragProgressScope({
    required this.progress,
    required super.child,
  });

  final double progress;

  static double of(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<_DragProgressScope>()
            ?.progress ??
        0.0;
  }

  @override
  bool updateShouldNotify(_DragProgressScope oldWidget) =>
      progress != oldWidget.progress;
}

class _CategoryCardItem extends StatelessWidget {
  const _CategoryCardItem({
    required this.cat,
    required this.index,
    required this.onEdit,
    required this.onDelete,
  });

  final CategoryModel cat;
  final int index;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final dragT = _DragProgressScope.of(context);
    final borderColor = Color.lerp(AppColors.border, AppColors.primary, dragT)!;
    final handleColor =
        Color.lerp(AppColors.textHint, AppColors.primaryDark, dragT)!;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.surface,
        elevation: 8 * dragT,
        shadowColor: const Color(0x282B3832),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: borderColor,
            width: 1 + 0.4 * dragT,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: cat.color.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      CategoryIconCatalog.resolve(cat.iconKey),
                      color: cat.color,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      cat.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '编辑分类',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.edit_outlined,
                      size: 19,
                      color: AppColors.textSecondary,
                    ),
                    onPressed: onEdit,
                  ),
                  IconButton(
                    tooltip: '删除分类',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 19,
                      color: AppColors.complaintFg,
                    ),
                    onPressed: onDelete,
                  ),
                  ReorderableDragStartListener(
                    index: index,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 8,
                      ),
                      child: Icon(
                        Icons.drag_handle_rounded,
                        size: 21,
                        color: handleColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (cat.subDimensions.isEmpty)
                const Text(
                  '未配置子维度',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textHint,
                  ),
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 5,
                  children: cat.subDimensions
                      .map(
                        (d) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            d,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryEditorSheet extends ConsumerStatefulWidget {
  const _CategoryEditorSheet({this.existing});

  final CategoryModel? existing;

  @override
  ConsumerState<_CategoryEditorSheet> createState() =>
      _CategoryEditorSheetState();
}

class _CategoryEditorSheetState extends ConsumerState<_CategoryEditorSheet> {
  late TextEditingController _nameCtrl;
  final _dimCtrl = TextEditingController();
  late String _iconKey;
  late int _colorValue;
  late List<String> _dimensions;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _iconKey = widget.existing?.iconKey ?? 'restaurant';
    _colorValue =
        widget.existing?.colorValue ?? AppColors.categoryPalette.first.toARGB32();
    _dimensions = [...(widget.existing?.subDimensions ?? ['口味', '性价比', '环境'])];
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _dimCtrl.dispose();
    super.dispose();
  }

  void _addDimension() {
    final text = _dimCtrl.text.trim();
    if (text.isEmpty || _dimensions.contains(text)) return;
    setState(() {
      _dimensions.add(text);
      _dimCtrl.clear();
    });
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = '请先填写分类名称');
      GentleToast.warning(context, '请先填写分类名称');
      return;
    }

    final existingCats = ref.read(categoriesProvider).asData?.value ?? [];
    final duplicated = existingCats.any(
      (c) =>
          c.id != widget.existing?.id &&
          c.name.trim().toLowerCase() == name.toLowerCase(),
    );
    if (duplicated) {
      final msg = '已存在同名分类「$name」，请换一个名称';
      setState(() => _nameError = msg);
      GentleToast.warning(context, msg);
      return;
    }

    try {
      await ref.read(reviewRepositoryProvider).saveCategory(
            id: widget.existing?.id,
            name: name,
            iconKey: _iconKey,
            colorValue: _colorValue,
            subDimensions: _dimensions,
            sortOrder: widget.existing?.sortOrder,
          );
      ref.read(dataRevisionProvider.notifier).bump();
      if (mounted) Navigator.of(context).pop();
    } on StateError catch (e) {
      if (mounted) {
        setState(() => _nameError = e.message);
        GentleToast.warning(context, e.message);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(20, 14, 20, 24 + bottomInset),
      child: SingleChildScrollView(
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
            Text(
              widget.existing == null ? '新建分类' : '编辑分类',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),

            TextField(
              controller: _nameCtrl,
              onChanged: (_) {
                if (_nameError != null) {
                  setState(() => _nameError = null);
                }
              },
              decoration: InputDecoration(
                labelText: '分类名称',
                hintText: '例如：奶茶测评、护肤好物、宝藏小馆',
                errorText: _nameError,
              ),
            ),
            const SizedBox(height: 16),

            const Text(
              '选择温柔主题色',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: AppColors.categoryPalette.map((color) {
                final val = color.toARGB32();
                final selected = _colorValue == val;
                return GestureDetector(
                  onTap: () => setState(() => _colorValue = val),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: selected
                          ? Border.all(color: AppColors.textPrimary, width: 2.5)
                          : null,
                    ),
                    child: selected
                        ? const Icon(Icons.check_rounded,
                            color: Colors.white, size: 18)
                        : null,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            const Text(
              '选择图标',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: CategoryIconCatalog.icons.entries.map((entry) {
                final selected = _iconKey == entry.key;
                final activeColor = Color(_colorValue);
                return GestureDetector(
                  onTap: () => setState(() => _iconKey = entry.key),
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: selected
                          ? activeColor.withValues(alpha: 0.18)
                          : AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected ? activeColor : AppColors.border,
                      ),
                    ),
                    child: Icon(
                      entry.value,
                      size: 20,
                      color: selected ? activeColor : AppColors.textSecondary,
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            const Text(
              '专属子评分维度（创建该分类点评时自动带出）',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: _dimensions
                  .map(
                    (dim) => InputChip(
                      label: Text(dim),
                      onDeleted: () => setState(() => _dimensions.remove(dim)),
                    ),
                  )
                  .toList(),
            ),
            if (widget.existing != null &&
                widget.existing!.subDimensions
                    .any((d) => !_dimensions.contains(d))) ...[
              const SizedBox(height: 6),
              const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.only(top: 1.5),
                    child: Icon(
                      Icons.info_outline_rounded,
                      size: 14,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      '保存后，已移除的维度评分也会从该分类下的点评中同步删除',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _dimCtrl,
                    onSubmitted: (_) => _addDimension(),
                    decoration: const InputDecoration(
                      hintText: '输入新维度，如：甜度、出片率、服务',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: _addDimension,
                  child: const Text('添加'),
                ),
              ],
            ),

            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _save,
                child: const Text('保存分类'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
