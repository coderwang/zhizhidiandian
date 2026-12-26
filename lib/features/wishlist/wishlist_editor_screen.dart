import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/price_input_formatter.dart';
import '../../core/widgets/gentle_overlays.dart';
import '../../core/widgets/gentle_toast.dart';
import '../../core/widgets/gentle_widgets.dart';
import '../../data/models/category_model.dart';
import '../../data/models/wishlist_model.dart';
import '../../providers/app_providers.dart';

class WishlistEditorScreen extends ConsumerStatefulWidget {
  const WishlistEditorScreen({
    super.key,
    this.existingItem,
    this.initialType,
  });

  final WishlistItemModel? existingItem;
  final WishlistType? initialType;

  @override
  ConsumerState<WishlistEditorScreen> createState() =>
      _WishlistEditorScreenState();
}

class _WishlistEditorScreenState extends ConsumerState<WishlistEditorScreen> {
  final _titleCtrl = TextEditingController();
  final _shopOrBrandCtrl = TextEditingController();
  final _areaCtrl = TextEditingController();
  final _locationOrChannelCtrl = TextEditingController();
  final _budgetCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _imagePicker = ImagePicker();

  static const int _maxImages = 3;

  late WishlistType _type;
  late WishlistPriority _priority;
  String? _selectedCategoryId;
  List<String> _imagePaths = [];
  bool _saving = false;
  bool _pickingImage = false;
  bool _allowPop = false;
  late String _initialSignature;

  String _computeSignature() {
    return [
      _type.key,
      _priority.key,
      _selectedCategoryId ?? '',
      _titleCtrl.text.trim(),
      _shopOrBrandCtrl.text.trim(),
      _areaCtrl.text.trim(),
      _locationOrChannelCtrl.text.trim(),
      _budgetCtrl.text.trim(),
      _noteCtrl.text.trim(),
      _imagePaths.join(','),
    ].join('§');
  }

  bool get _hasUnsavedChanges => _computeSignature() != _initialSignature;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingItem;
    if (existing != null) {
      _type = existing.type;
      _priority = existing.priority;
      _selectedCategoryId = existing.categoryId;
      _titleCtrl.text = existing.title;
      _shopOrBrandCtrl.text = existing.shopOrBrand;
      _areaCtrl.text = existing.area;
      _locationOrChannelCtrl.text = existing.locationOrChannel;
      if (existing.budget != null) {
        _budgetCtrl.text = existing.budget == existing.budget!.roundToDouble()
            ? existing.budget!.toInt().toString()
            : existing.budget!.toStringAsFixed(2);
      }
      _noteCtrl.text = existing.note;
      _imagePaths = [...existing.images];
    } else {
      _type = widget.initialType ?? WishlistType.place;
      _priority = WishlistPriority.normal;
    }
    _initialSignature = _computeSignature();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _shopOrBrandCtrl.dispose();
    _areaCtrl.dispose();
    _locationOrChannelCtrl.dispose();
    _budgetCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleBackAttempt() async {
    if (!_hasUnsavedChanges) {
      setState(() => _allowPop = true);
      if (mounted) Navigator.of(context).pop();
      return;
    }
    final discard = await showGentleDialog<bool>(
      context: context,
      icon: Icons.bookmark_border_rounded,
      iconBgColor: AppColors.starBg,
      iconColor: const Color(0xFFB5722B),
      title: '还有未保存的心愿内容',
      message: '直接返回会丢失刚才填写的内容，确定要放弃吗？',
      actions: const [
        GentleDialogAction(label: '继续编辑', value: false, isPrimary: true),
        GentleDialogAction(label: '放弃离开', value: true, isDestructive: true),
      ],
    );
    if (discard == true && mounted) {
      setState(() => _allowPop = true);
      Navigator.of(context).pop();
    }
  }

  Future<void> _pickImages(ImageSource source) async {
    if (_pickingImage) return;
    if (_imagePaths.length >= _maxImages) {
      GentleToast.warning(context, '最多添加 $_maxImages 张种草参考图');
      return;
    }
    setState(() => _pickingImage = true);
    try {
      final storage = ref.read(mediaStorageProvider);
      if (source == ImageSource.gallery) {
        final picked = await _imagePicker.pickMultiImage(imageQuality: 88);
        for (final xFile in picked) {
          if (_imagePaths.length >= _maxImages) break;
          final relPath = await storage.saveCompressedImage(xFile.path);
          if (mounted) {
            setState(() => _imagePaths.add(relPath));
          }
        }
      } else {
        final xFile = await _imagePicker.pickImage(
          source: ImageSource.camera,
          imageQuality: 88,
        );
        if (xFile != null) {
          final relPath = await storage.saveCompressedImage(xFile.path);
          if (mounted) {
            setState(() => _imagePaths.add(relPath));
          }
        }
      }
    } catch (e) {
      if (mounted) {
        GentleToast.error(context, '选择图片失败：$e');
      }
    } finally {
      if (mounted) setState(() => _pickingImage = false);
    }
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      GentleToast.warning(context, '请先填写心愿名称');
      return;
    }

    setState(() => _saving = true);
    try {
      final budget = _budgetCtrl.text.trim().isEmpty
          ? null
          : double.tryParse(_budgetCtrl.text.trim());

      await ref.read(reviewRepositoryProvider).saveWishlistItem(
            id: widget.existingItem?.id,
            type: _type,
            title: title,
            categoryId: _selectedCategoryId,
            priority: _priority,
            shopOrBrand: _shopOrBrandCtrl.text.trim(),
            area: _type == WishlistType.place ? _areaCtrl.text.trim() : '',
            locationOrChannel: _locationOrChannelCtrl.text.trim(),
            budget: budget,
            note: _noteCtrl.text.trim(),
            images: _imagePaths,
          );
      ref.read(dataRevisionProvider.notifier).bump();
      if (mounted) {
        _allowPop = true;
        GentleToast.success(
          context,
          widget.existingItem == null ? '已加入心愿单' : '心愿已更新',
        );
        Navigator.of(context).pop(true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final item = widget.existingItem;
    if (item == null) return;
    final ok = await showGentleDialog<bool>(
      context: context,
      icon: Icons.delete_outline_rounded,
      iconBgColor: AppColors.complaintBg,
      iconColor: AppColors.complaintFg,
      title: '删除这条心愿？',
      message: item.linkedReviewId != null
          ? '确定要从心愿单中删除「${item.title}」吗？已发布的关联点评会被完整保留。'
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
        _allowPop = true;
        GentleToast.show(context, '心愿已删除');
        Navigator.of(context).pop(true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider).asData?.value ?? [];
    final isPlace = _type == WishlistType.place;

    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleBackAttempt();
        }
      },
      child: Scaffold(
      appBar: AppBar(
        title: Text(widget.existingItem == null ? '记一个小心愿' : '编辑心愿'),
        actions: [
          if (widget.existingItem != null)
            IconButton(
              tooltip: '删除心愿',
              onPressed: _saving ? null : _delete,
              icon: const Icon(Icons.delete_outline_rounded, size: 21),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          // 1. 心愿核心信息
          GentleSectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '心愿类型',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: WishlistType.values.map((t) {
                    final selected = _type == t;
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: t == WishlistType.place ? 8 : 0,
                          left: t == WishlistType.item ? 4 : 0,
                        ),
                        child: GestureDetector(
                          onTap: () => setState(() => _type = t),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              color: selected ? t.bgColor : AppColors.surfaceSoft,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: selected ? t.fgColor : AppColors.border,
                                width: selected ? 1.3 : 1,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  t.icon,
                                  size: 17,
                                  color: selected
                                      ? t.fgColor
                                      : AppColors.textSecondary,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  t.label,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: selected
                                        ? t.fgColor
                                        : AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),

                TextField(
                  controller: _titleCtrl,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: isPlace ? '想去哪里 / 想吃什么 *' : '想买什么 *',
                    hintText: isPlace
                        ? '例如：山野茶社·桂花冷萃、美术馆特展'
                        : '例如：富士 X100VI、云感防晒霜',
                    prefixIcon: Icon(
                      isPlace
                          ? Icons.explore_outlined
                          : Icons.local_mall_outlined,
                      size: 20,
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                const Text(
                  '种草程度',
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
                  children: WishlistPriority.values.map((p) {
                    final selected = _priority == p;
                    return ChoiceChip(
                      showCheckmark: false,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: const VisualDensity(
                        horizontal: 0,
                        vertical: -1,
                      ),
                      selectedColor: p.bgColor,
                      side: BorderSide(
                        color: selected ? p.fgColor : AppColors.border,
                        width: selected ? 1.3 : 1,
                      ),
                      label: Text(
                        p.labelFor(_type),
                        style: TextStyle(
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected ? p.fgColor : AppColors.textPrimary,
                        ),
                      ),
                      selected: selected,
                      onSelected: (_) => setState(() => _priority = p),
                    );
                  }).toList(),
                ),

                if (categories.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text(
                    '关联分类（可选，转写点评时自动带入）',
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
                    children: categories.map((CategoryModel cat) {
                      final selected = cat.id == _selectedCategoryId;
                      return ChoiceChip(
                        showCheckmark: false,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: const VisualDensity(
                          horizontal: 0,
                          vertical: -1,
                        ),
                        avatar: Icon(
                          CategoryIconCatalog.resolve(cat.iconKey),
                          size: 15,
                          color: selected ? cat.color : AppColors.textSecondary,
                        ),
                        label: Text(
                          cat.name,
                          style: TextStyle(
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                            color: selected
                                ? AppColors.textPrimary
                                : AppColors.textSecondary,
                          ),
                        ),
                        selected: selected,
                        selectedColor: cat.color.withValues(alpha: 0.16),
                        side: BorderSide(
                          color: selected ? cat.color : AppColors.border,
                          width: selected ? 1.3 : 1,
                        ),
                        onSelected: (_) => setState(() {
                          _selectedCategoryId = selected ? null : cat.id;
                        }),
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 2. 地点/渠道与参考预算
          GentleSectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isPlace ? '地点与参考预算（可选）' : '品牌、渠道与预算（可选）',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _shopOrBrandCtrl,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: isPlace ? '店铺 / 场馆名称' : '品牌 / 店铺名称',
                    hintText: isPlace ? '例如：清风咖啡馆' : '例如：MUJI、某独立手作店',
                    prefixIcon: const Icon(Icons.storefront_outlined, size: 19),
                  ),
                ),
                const SizedBox(height: 12),
                if (isPlace) ...[
                  TextField(
                    controller: _areaCtrl,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: '城市 / 商圈',
                      hintText: '例如：上海 · 静安寺',
                      prefixIcon: Icon(Icons.location_city_outlined, size: 19),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: _locationOrChannelCtrl,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: isPlace ? '详细位置 / 交通提示' : '购买渠道 / 蹲价说明',
                    hintText: isPlace
                        ? '例如：地铁 2 号线出口步行 5 分钟'
                        : '例如：官方旗舰店 / 线下专柜 / 等双十一',
                    prefixIcon: Icon(
                      isPlace
                          ? Icons.place_outlined
                          : Icons.shopping_cart_outlined,
                      size: 19,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _budgetCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: const [PriceInputFormatter()],
                  decoration: const InputDecoration(
                    labelText: '参考预算 / 价格',
                    hintText: '最多 7 个数字（小数最多 2 位），如 128',
                    prefixText: '¥ ',
                    prefixIcon: Icon(Icons.payments_outlined, size: 18),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 3. 种草备注与参考图
          GentleSectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '种草参考图（最多 $_maxImages 张，可选）',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 86,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (var i = 0; i < _imagePaths.length; i++)
                        Container(
                          margin: const EdgeInsets.only(right: 10),
                          child: Stack(
                            children: [
                              LocalReviewImage(
                                relativePath: _imagePaths[i],
                                width: 82,
                                height: 82,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              Positioned(
                                top: 4,
                                right: 4,
                                child: GestureDetector(
                                  onTap: () => setState(
                                    () => _imagePaths.removeAt(i),
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.55),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      size: 13,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (_imagePaths.length < _maxImages) ...[
                        _WishPhotoButton(
                          icon: Icons.photo_library_outlined,
                          label: '相册',
                          loading: _pickingImage,
                          onTap: () => _pickImages(ImageSource.gallery),
                        ),
                        const SizedBox(width: 8),
                        _WishPhotoButton(
                          icon: Icons.camera_alt_outlined,
                          label: '拍照',
                          loading: _pickingImage,
                          onTap: () => _pickImages(ImageSource.camera),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _noteCtrl,
                  maxLines: 4,
                  minLines: 3,
                  decoration: InputDecoration(
                    labelText: '种草理由 / 备忘',
                    hintText: isPlace
                        ? '例如：小红书刷到开心果巴斯克很绝，建议工作日下午去不用排队...'
                        : '例如：朋友强推手感很好，准备买浅绿色款...',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_rounded, size: 19),
              label: Text(
                _saving
                    ? '保存中...'
                    : (widget.existingItem == null ? '保存心愿' : '保存修改'),
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }
}

class _WishPhotoButton extends StatelessWidget {
  const _WishPhotoButton({
    required this.icon,
    required this.label,
    required this.loading,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: loading ? null : onTap,
      child: Container(
        width: 82,
        height: 82,
        decoration: BoxDecoration(
          color: AppColors.surfaceSoft,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 22, color: AppColors.primaryDark),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
