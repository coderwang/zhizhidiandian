import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/category_model.dart';
import '../../providers/app_providers.dart';

class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  Future<void> _openCategorySheet(
    BuildContext context,
    WidgetRef ref, {
    CategoryModel? existing,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CategoryEditorSheet(existing: existing),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    CategoryModel target,
    List<CategoryModel> all,
  ) async {
    if (all.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('至少需要保留一个分类哦')),
      );
      return;
    }

    final others = all.where((c) => c.id != target.id).toList();
    String selectedFallback = others.first.id;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setState) {
            return AlertDialog(
              title: Text('删除「${target.name}」？'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '如果该分类下已经有点评记录，它们会被安全迁移到你指定的目标分类中，不会丢失。',
                    style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    '迁移目标分类：',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: selectedFallback,
                    items: others
                        .map(
                          (c) => DropdownMenuItem(
                            value: c.id,
                            child: Text(c.name),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => selectedFallback = val);
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('取消'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.complaintFg,
                  ),
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('确认删除'),
                ),
              ],
            );
          },
        );
      },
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
      ref.read(dataRevisionProvider.notifier).bump();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已删除分类「${target.name}」')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(categoriesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('分类与维度管理'),
        actions: [
          TextButton.icon(
            onPressed: () => _openCategorySheet(context, ref),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('新建分类'),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: categoriesAsync.when(
        data: (categories) {
          return Column(
            children: [
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                        '每个分类可定制专属子评分维度（如口味、甜度、质感），长按右侧手柄可调整排序。',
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
                  itemCount: categories.length,
                  onReorderItem: (oldIndex, newIndex) async {
                    final list = [...categories];
                    final moved = list.removeAt(oldIndex);
                    list.insert(newIndex, moved);
                    await ref
                        .read(reviewRepositoryProvider)
                        .reorderCategories(list);
                    ref.read(dataRevisionProvider.notifier).bump();
                  },
                  itemBuilder: (context, index) {
                    final cat = categories[index];
                    return Padding(
                      key: ValueKey(cat.id),
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Material(
                        color: AppColors.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: const BorderSide(color: AppColors.border),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        leading: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: cat.color.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            CategoryIconCatalog.resolve(cat.iconKey),
                            color: cat.color,
                          ),
                        ),
                        title: Text(
                          cat.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: cat.subDimensions.isEmpty
                              ? const Text(
                                  '未配置子维度',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textHint,
                                  ),
                                )
                              : Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: cat.subDimensions
                                      .map(
                                        (d) => Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.surfaceSoft,
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          child: Text(
                                            d,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ),
                                      )
                                      .toList(),
                                ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: '编辑分类',
                              icon: const Icon(
                                Icons.edit_outlined,
                                size: 20,
                                color: AppColors.textSecondary,
                              ),
                              onPressed: () => _openCategorySheet(
                                context,
                                ref,
                                existing: cat,
                              ),
                            ),
                            IconButton(
                              tooltip: '删除分类',
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 20,
                                color: AppColors.complaintFg,
                              ),
                              onPressed: () =>
                                  _confirmDelete(context, ref, cat, categories),
                            ),
                            const Icon(
                              Icons.drag_handle_rounded,
                              color: AppColors.textHint,
                            ),
                          ],
                        ),
                      ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('加载分类失败：$err')),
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先填写分类名称')),
      );
      return;
    }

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
              decoration: const InputDecoration(
                labelText: '分类名称',
                hintText: '例如：奶茶测评、护肤好物、宝藏小馆',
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
