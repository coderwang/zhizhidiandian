import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/price_input_formatter.dart';
import '../../core/widgets/gentle_overlays.dart';
import '../../core/widgets/gentle_toast.dart';
import '../../core/widgets/gentle_widgets.dart';
import '../../data/models/category_model.dart';
import '../../data/models/review_model.dart';
import '../../data/models/shop_model.dart';
import '../../data/models/wishlist_model.dart';
import '../../providers/app_providers.dart';

class ReviewEditorScreen extends ConsumerStatefulWidget {
  const ReviewEditorScreen({
    super.key,
    this.existingReview,
    this.initialCategoryId,
    this.initialShop,
    this.sourceWishlistItem,
  });

  final ReviewModel? existingReview;
  final String? initialCategoryId;
  final ShopModel? initialShop;
  final WishlistItemModel? sourceWishlistItem;

  @override
  ConsumerState<ReviewEditorScreen> createState() => _ReviewEditorScreenState();
}

class _ReviewEditorScreenState extends ConsumerState<ReviewEditorScreen> {
  final _productCtrl = TextEditingController();
  final _shopNameCtrl = TextEditingController();
  final _shopAreaCtrl = TextEditingController();
  final _shopAddressCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _praiseInputCtrl = TextEditingController();
  final _complaintInputCtrl = TextEditingController();

  final _imagePicker = ImagePicker();

  String? _selectedCategoryId;
  String? _linkedShopId;
  double _rating = 4.0;
  ReviewVerdict _verdict = ReviewVerdict.worthTrying;
  DateTime _visitedAt = DateTime.now();
  List<String> _imagePaths = [];
  List<String> _praises = [];
  List<String> _complaints = [];
  Map<String, double> _subScores = {};

  bool _showDetails = true;
  bool _saving = false;
  bool _pickingImage = false;
  bool _allowPop = false;
  late String _initialSignature;

  static const _quickPraises = [
    '用料扎实',
    '无限回购',
    '颜值很高',
    '香气迷人',
    '性价比高',
    '服务温柔',
    '口感惊艳',
  ];

  static const _quickComplaints = [
    '有点偏甜',
    '价格偏高',
    '排队太久',
    '分量偏少',
    '不如预期',
    '略显油腻',
    '出品不稳',
  ];

  String _computeSignature() {
    return [
      _productCtrl.text.trim(),
      _shopNameCtrl.text.trim(),
      _shopAreaCtrl.text.trim(),
      _shopAddressCtrl.text.trim(),
      _priceCtrl.text.trim(),
      _noteCtrl.text.trim(),
      _praiseInputCtrl.text.trim(),
      _complaintInputCtrl.text.trim(),
      _rating.toStringAsFixed(1),
      _verdict.key,
      _visitedAt.millisecondsSinceEpoch.toString(),
      _imagePaths.join(','),
      _praises.join('|'),
      _complaints.join('|'),
      _subScores.entries.map((e) => '${e.key}:${e.value}').join('|'),
    ].join('§');
  }

  bool get _hasUnsavedChanges => _computeSignature() != _initialSignature;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingReview;
    final wish = widget.sourceWishlistItem;
    if (existing != null) {
      _selectedCategoryId = existing.categoryId;
      _linkedShopId = existing.shopId;
      _productCtrl.text = existing.productName;
      _shopNameCtrl.text = existing.shop?.name ?? '';
      _shopAreaCtrl.text = existing.shop?.area ?? '';
      _shopAddressCtrl.text = existing.shop?.address ?? '';
      if (existing.price != null) {
        _priceCtrl.text = existing.price == existing.price!.roundToDouble()
            ? existing.price!.toInt().toString()
            : existing.price!.toStringAsFixed(2);
      }
      _rating = existing.rating;
      _verdict = existing.verdict;
      _visitedAt = DateTime.fromMillisecondsSinceEpoch(existing.visitedAt);
      _imagePaths = existing.images.map((e) => e.relativePath).toList();
      _praises = [...existing.praises];
      _complaints = [...existing.complaints];
      _subScores = {...existing.subScores};
      _noteCtrl.text = existing.note;
    } else if (wish != null) {
      _selectedCategoryId = wish.categoryId ?? widget.initialCategoryId;
      _productCtrl.text = wish.title;
      _shopNameCtrl.text = wish.shopOrBrand;
      _shopAreaCtrl.text = wish.area;
      _shopAddressCtrl.text = wish.locationOrChannel;
      if (wish.budget != null) {
        _priceCtrl.text = wish.budget == wish.budget!.roundToDouble()
            ? wish.budget!.toInt().toString()
            : wish.budget!.toStringAsFixed(2);
      }
      _imagePaths = [...wish.images];
      _noteCtrl.text = wish.note;
    } else {
      _selectedCategoryId = widget.initialCategoryId;
      if (widget.initialShop != null) {
        _linkedShopId = widget.initialShop!.id;
        _shopNameCtrl.text = widget.initialShop!.name;
        _shopAreaCtrl.text = widget.initialShop!.area;
        _shopAddressCtrl.text = widget.initialShop!.address;
      }
    }
    _initialSignature = _computeSignature();
  }

  @override
  void dispose() {
    _productCtrl.dispose();
    _shopNameCtrl.dispose();
    _shopAreaCtrl.dispose();
    _shopAddressCtrl.dispose();
    _priceCtrl.dispose();
    _noteCtrl.dispose();
    _praiseInputCtrl.dispose();
    _complaintInputCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleBackAttempt() async {
    if (!_hasUnsavedChanges) {
      setState(() => _allowPop = true);
      if (mounted) Navigator.of(context).pop();
      return;
    }

    final hasProduct = _productCtrl.text.trim().isNotEmpty;
    final isEditingPublished =
        widget.existingReview != null && !widget.existingReview!.isDraft;
    final choice = await showGentleDialog<String>(
      context: context,
      icon: Icons.edit_note_rounded,
      iconBgColor: AppColors.starBg,
      iconColor: const Color(0xFFB5722B),
      title: '还有未保存的点评内容',
      message: isEditingPublished
          ? '直接返回会丢失刚才的修改，要先把本次修改暂存到草稿箱吗？（原已发布点评会保留不变）'
          : '直接返回会丢失刚才填写的文字和照片，要先把它们存到草稿箱吗？',
      actions: [
        if (hasProduct)
          const GentleDialogAction(
            label: '存为草稿',
            value: 'draft',
            isPrimary: true,
          ),
        const GentleDialogAction(label: '继续编辑', value: 'stay'),
        const GentleDialogAction(
          label: '放弃离开',
          value: 'discard',
          isDestructive: true,
        ),
      ],
    );

    if (choice == 'discard' && mounted) {
      setState(() => _allowPop = true);
      Navigator.of(context).pop();
    } else if (choice == 'draft' && mounted) {
      await _save(asDraft: true);
    }
  }

  Future<void> _deleteCurrentDraft() async {
    final draft = widget.existingReview;
    if (draft == null || !draft.isDraft) return;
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
        _allowPop = true;
        GentleToast.show(context, '草稿已删除');
        Navigator.of(context).pop(true);
      }
    }
  }

  Future<void> _pickImages(ImageSource source) async {
    if (_pickingImage) return;
    setState(() => _pickingImage = true);
    try {
      final storage = ref.read(mediaStorageProvider);
      if (source == ImageSource.gallery) {
        final picked = await _imagePicker.pickMultiImage(imageQuality: 90);
        for (final xFile in picked) {
          final relPath = await storage.saveCompressedImage(xFile.path);
          if (mounted) {
            setState(() => _imagePaths.add(relPath));
          }
        }
      } else {
        final xFile = await _imagePicker.pickImage(
          source: ImageSource.camera,
          imageQuality: 90,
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

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _visitedAt,
      firstDate: DateTime(2015),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _visitedAt = picked);
    }
  }

  void _addTag(List<String> target, TextEditingController ctrl) {
    final text = ctrl.text.trim();
    if (text.isEmpty) return;
    if (!target.contains(text)) {
      setState(() => target.add(text));
    }
    ctrl.clear();
  }

  void _toggleQuickTag(List<String> target, String tag) {
    setState(() {
      if (target.contains(tag)) {
        target.remove(tag);
      } else {
        target.add(tag);
      }
    });
  }

  Future<void> _save({required bool asDraft}) async {
    final productName = _productCtrl.text.trim();
    final shopName = _shopNameCtrl.text.trim();

    if (productName.isEmpty) {
      GentleToast.warning(context, '请先填写具体商品或项目名称');
      return;
    }

    // 自动吸收输入框内尚未点击「添加」的夸夸与吐槽，防止误丢文本
    final pendingPraise = _praiseInputCtrl.text.trim();
    if (pendingPraise.isNotEmpty && !_praises.contains(pendingPraise)) {
      _praises.add(pendingPraise);
      _praiseInputCtrl.clear();
    }
    final pendingComplaint = _complaintInputCtrl.text.trim();
    if (pendingComplaint.isNotEmpty &&
        !_complaints.contains(pendingComplaint)) {
      _complaints.add(pendingComplaint);
      _complaintInputCtrl.clear();
    }

    final categories = ref.read(categoriesProvider).asData?.value ?? [];
    final categoryId = _selectedCategoryId ??
        (categories.isNotEmpty ? categories.first.id : null);
    if (categoryId == null) {
      GentleToast.warning(context, '请先创建一个分类');
      return;
    }

    final repo = ref.read(reviewRepositoryProvider);
    final existing = widget.existingReview;

    // 发布草稿时，如果关联了仍存在的已发布点评，先弹窗让用户选择覆盖或新发布
    String? publishMode;
    ReviewModel? linkedPublished;
    if (!asDraft &&
        existing != null &&
        existing.isDraft &&
        existing.sourceReviewId != null) {
      final candidate = await repo.getReviewById(existing.sourceReviewId!);
      if (candidate != null && !candidate.isDraft) {
        linkedPublished = candidate;
        if (!mounted) return;
        publishMode = await showGentleDialog<String>(
          context: context,
          icon: Icons.publish_rounded,
          iconBgColor: AppColors.primarySoft,
          iconColor: AppColors.primaryDark,
          title: '如何发布这条草稿？',
          message:
              '这条草稿关联了已发布的「${candidate.productName}」，请选择覆盖原点评，还是作为一条新点评发布。',
          actions: const [
            GentleDialogAction(
              label: '覆盖原点评',
              value: 'overwrite',
              isPrimary: true,
            ),
            GentleDialogAction(
              label: '作为新点评发布',
              value: 'publish_new',
            ),
            GentleDialogAction(label: '取消', value: 'cancel'),
          ],
        );
        if (!mounted || publishMode == null || publishMode == 'cancel') {
          return;
        }
      }
    }

    setState(() => _saving = true);
    try {
      final parsedPrice = _priceCtrl.text.trim().isEmpty
          ? null
          : double.tryParse(_priceCtrl.text.trim());

      // 仅保存当前所属分类包含的子维度评分，切换分类时自动清理旧分类维度
      final activeCat = categories.where((c) => c.id == categoryId).firstOrNull;
      final cleanSubScores = <String, double>{};
      if (activeCat != null) {
        for (final dim in activeCat.subDimensions) {
          if (_subScores.containsKey(dim)) {
            cleanSubScores[dim] = _subScores[dim]!;
          }
        }
      }

      final resolvedShopName = shopName.isEmpty ? '未命名店铺' : shopName;
      late final String successMessage;

      if (asDraft) {
        if (existing != null && !existing.isDraft) {
          // 已发布点评存入草稿：保留原已发布点评，另建/更新关联草稿
          await repo.saveDraftForPublishedReview(
            sourceReviewId: existing.id,
            categoryId: categoryId,
            shopName: resolvedShopName,
            shopArea: _shopAreaCtrl.text.trim(),
            shopAddress: _shopAddressCtrl.text.trim(),
            existingShopId: _linkedShopId,
            productName: productName,
            price: parsedPrice,
            rating: _rating,
            verdict: _verdict,
            praises: _praises,
            complaints: _complaints,
            subScores: cleanSubScores,
            note: _noteCtrl.text.trim(),
            visitedAt: _visitedAt,
            imageRelativePaths: _imagePaths,
          );
          successMessage = '已存入草稿箱，原点评保持不变';
        } else {
          // 新建草稿或更新已有草稿（保留原有的 sourceReviewId 关联）
          await repo.saveReview(
            id: existing?.id,
            categoryId: categoryId,
            shopName: resolvedShopName,
            shopArea: _shopAreaCtrl.text.trim(),
            shopAddress: _shopAddressCtrl.text.trim(),
            existingShopId: _linkedShopId,
            productName: productName,
            price: parsedPrice,
            rating: _rating,
            verdict: _verdict,
            praises: _praises,
            complaints: _complaints,
            subScores: cleanSubScores,
            note: _noteCtrl.text.trim(),
            isDraft: true,
            sourceReviewId: existing?.sourceReviewId,
            visitedAt: _visitedAt,
            imageRelativePaths: _imagePaths,
          );
          successMessage = existing != null ? '草稿已更新' : '已保存到草稿箱';
        }
      } else {
        if (existing != null &&
            existing.isDraft &&
            publishMode == 'overwrite' &&
            linkedPublished != null) {
          await repo.publishDraftOverwrite(
            draftId: existing.id,
            targetReviewId: linkedPublished.id,
            categoryId: categoryId,
            shopName: resolvedShopName,
            shopArea: _shopAreaCtrl.text.trim(),
            shopAddress: _shopAddressCtrl.text.trim(),
            existingShopId: _linkedShopId,
            productName: productName,
            price: parsedPrice,
            rating: _rating,
            verdict: _verdict,
            praises: _praises,
            complaints: _complaints,
            subScores: cleanSubScores,
            note: _noteCtrl.text.trim(),
            visitedAt: _visitedAt,
            imageRelativePaths: _imagePaths,
          );
          successMessage = '已覆盖更新原点评';
        } else if (existing != null && existing.isDraft) {
          await repo.publishDraftAsNew(
            draftId: existing.id,
            categoryId: categoryId,
            shopName: resolvedShopName,
            shopArea: _shopAreaCtrl.text.trim(),
            shopAddress: _shopAddressCtrl.text.trim(),
            existingShopId: _linkedShopId,
            productName: productName,
            price: parsedPrice,
            rating: _rating,
            verdict: _verdict,
            praises: _praises,
            complaints: _complaints,
            subScores: cleanSubScores,
            note: _noteCtrl.text.trim(),
            visitedAt: _visitedAt,
            imageRelativePaths: _imagePaths,
          );
          successMessage =
              publishMode == 'publish_new' ? '已作为新点评发布' : '点评已发布到本地';
        } else {
          final saved = await repo.saveReview(
            id: existing?.id,
            categoryId: categoryId,
            shopName: resolvedShopName,
            shopArea: _shopAreaCtrl.text.trim(),
            shopAddress: _shopAddressCtrl.text.trim(),
            existingShopId: _linkedShopId,
            productName: productName,
            price: parsedPrice,
            rating: _rating,
            verdict: _verdict,
            praises: _praises,
            complaints: _complaints,
            subScores: cleanSubScores,
            note: _noteCtrl.text.trim(),
            isDraft: false,
            visitedAt: _visitedAt,
            imageRelativePaths: _imagePaths,
          );
          if (widget.sourceWishlistItem != null) {
            await repo.markWishlistCompleted(
              widget.sourceWishlistItem!.id,
              linkedReviewId: saved.id,
            );
            successMessage = '点评已记录，心愿已标记为实现';
          } else {
            successMessage = '点评已记录到本地';
          }
        }
      }

      ref.read(dataRevisionProvider.notifier).bump();
      if (mounted) {
        _allowPop = true;
        GentleToast.success(context, successMessage);
        Navigator.of(context).pop(true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesProvider).asData?.value ?? [];
    final shops = ref.watch(shopsProvider).asData?.value ?? [];
    final areas = ref.watch(distinctAreasProvider).asData?.value ?? [];
    final isEditingDraft = widget.existingReview?.isDraft == true;
    final isLinkedDraft =
        isEditingDraft && widget.existingReview?.sourceReviewId != null;
    final fromWishlist = widget.sourceWishlistItem;

    if (_selectedCategoryId == null && categories.isNotEmpty) {
      _selectedCategoryId = categories.first.id;
    }

    final activeCategory = categories
        .where((c) => c.id == _selectedCategoryId)
        .firstOrNull;

    final shopQuery = _shopNameCtrl.text.trim().toLowerCase();
    final matchedShops = shopQuery.isEmpty
        ? const <ShopModel>[]
        : shops
            .where((s) =>
                s.name.toLowerCase().contains(shopQuery) &&
                s.name.toLowerCase() != shopQuery)
            .take(4)
            .toList();

    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleBackAttempt();
        }
      },
      child: Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existingReview == null
              ? '写一条新点评'
              : (isEditingDraft ? '编辑草稿' : '编辑点评'),
        ),
        actions: [
          if (isEditingDraft)
            IconButton(
              tooltip: '删除草稿',
              onPressed: _saving ? null : _deleteCurrentDraft,
              icon: const Icon(Icons.delete_outline_rounded, size: 21),
            ),
          TextButton(
            onPressed: _saving ? null : () => _save(asDraft: true),
            child: const Text('存草稿'),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
        children: [
          if (fromWishlist != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.praiseBg.withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.praiseFg.withValues(alpha: 0.28),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.bookmark_added_outlined,
                    size: 16,
                    color: AppColors.praiseFg,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '来自心愿单「${fromWishlist.title}」，发布后自动标记为已实现',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.praiseFg,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ] else if (isLinkedDraft) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.primarySoft.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.3),
                ),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.link_rounded,
                    size: 16,
                    color: AppColors.primaryDark,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '此草稿关联了已发布点评，发布时可选择覆盖原点评或作为新点评发布',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.primaryDark,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // 1. 核心速记区
          GentleSectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SectionHeading(
                  icon: Icons.auto_awesome_rounded,
                  title: '核心记录',
                  subtitle: '必填很少，随手 10 秒就能记完',
                ),
                const SizedBox(height: 12),

                // 分类选择
                if (categories.isNotEmpty) ...[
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
                          size: 16,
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
                        selectedColor: cat.color.withValues(alpha: 0.18),
                        side: BorderSide(
                          color: selected ? cat.color : AppColors.border,
                          width: selected ? 1.3 : 1,
                        ),
                        onSelected: (_) =>
                            setState(() => _selectedCategoryId = cat.id),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                ],

                // 具体商品
                TextField(
                  controller: _productCtrl,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: '具体商品 / 体验项目 *',
                    hintText: '例如：桂花燕麦拿铁、草莓千层、云感防晒霜',
                    prefixIcon: Icon(Icons.local_offer_outlined, size: 20),
                  ),
                ),
                const SizedBox(height: 12),

                // 店铺名称 + 联想
                TextField(
                  controller: _shopNameCtrl,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) {
                    _linkedShopId = null;
                    setState(() {});
                  },
                  decoration: const InputDecoration(
                    labelText: '店铺 / 品牌名称',
                    hintText: '输入已有店铺会自动联想并带出位置',
                    prefixIcon: Icon(Icons.storefront_outlined, size: 20),
                  ),
                ),
                if (matchedShops.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Material(
                      color: AppColors.surfaceSoft,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: const BorderSide(color: AppColors.border),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: matchedShops.map((shop) {
                          return ListTile(
                            dense: true,
                            leading: const Icon(
                              Icons.history_rounded,
                              size: 18,
                              color: AppColors.primaryDark,
                            ),
                            title: Text(
                              shop.name,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: shop.displayLocation.isEmpty
                                ? null
                                : Text(
                                    shop.displayLocation,
                                    style: const TextStyle(fontSize: 11),
                                  ),
                            onTap: () {
                              setState(() {
                                _linkedShopId = shop.id;
                                _shopNameCtrl.text = shop.name;
                                if (shop.area.isNotEmpty) {
                                  _shopAreaCtrl.text = shop.area;
                                }
                                if (shop.address.isNotEmpty) {
                                  _shopAddressCtrl.text = shop.address;
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                const SizedBox(height: 16),

                // 综合评分（0 ~ 5 分，0.5 星步进）
                const Text(
                  '综合评分（可左右滑动或点击选择，支持 0 ~ 5 分）',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                HalfStarRatingPicker(
                  rating: _rating,
                  onChanged: (val) => setState(() => _rating = val),
                ),
                const SizedBox(height: 16),

                // 态度结论标签
                const Text(
                  '一句话态度',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: ReviewVerdict.values.map((v) {
                    final selected = _verdict == v;
                    return ChoiceChip(
                      showCheckmark: false,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: const VisualDensity(
                        horizontal: 0,
                        vertical: -1,
                      ),
                      avatar: Icon(v.icon, size: 15, color: v.fgColor),
                      label: Text(
                        v.label,
                        style: TextStyle(
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected ? v.fgColor : AppColors.textPrimary,
                        ),
                      ),
                      selected: selected,
                      selectedColor: v.bgColor,
                      side: BorderSide(
                        color: selected ? v.fgColor : AppColors.border,
                        width: selected ? 1.3 : 1,
                      ),
                      onSelected: (_) => setState(() => _verdict = v),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 2. 展开/折叠丰富信息区开关
          InkWell(
            onTap: () => setState(() => _showDetails = !_showDetails),
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Row(
                children: [
                  Text(
                    _showDetails ? '收起详细维度（可选）' : '展开详细维度（图片、价格、夸夸、吐槽、子评分）',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryDark,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    _showDetails
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: AppColors.primaryDark,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),

          if (_showDetails) ...[
            const SizedBox(height: 8),

            // 3. 图片与价格/位置信息
            GentleSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _SectionHeading(
                    icon: Icons.photo_camera_outlined,
                    title: '商品信息与地点',
                    subtitle: '长按图片可拖拽排序，首图自动为封面',
                  ),
                  const SizedBox(height: 12),

                  // 图片列表（支持横向长按拖拽排序 + 底部固定相册/拍照按钮）
                  SizedBox(
                    height: 94,
                    child: ReorderableListView.builder(
                      scrollDirection: Axis.horizontal,
                      buildDefaultDragHandles: false,
                      itemCount: _imagePaths.length,
                      onReorderStart: (_) => HapticFeedback.mediumImpact(),
                      onReorderItem: (oldIndex, newIndex) {
                        setState(() {
                          final moved = _imagePaths.removeAt(oldIndex);
                          _imagePaths.insert(newIndex, moved);
                        });
                        HapticFeedback.selectionClick();
                        if (newIndex == 0 && oldIndex != 0) {
                          GentleToast.success(context, '已调整为封面图');
                        }
                      },
                      proxyDecorator: (child, index, animation) {
                        return AnimatedBuilder(
                          animation: animation,
                          builder: (context, child) {
                            final t = Curves.easeOutCubic.transform(
                              animation.value,
                            );
                            return Transform.scale(
                              scale: 1.0 + 0.06 * t,
                              child: Material(
                                color: Colors.transparent,
                                elevation: 6 * t,
                                borderRadius: BorderRadius.circular(14),
                                child: child,
                              ),
                            );
                          },
                          child: child,
                        );
                      },
                      footer: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _AddPhotoTile(
                            icon: Icons.photo_library_outlined,
                            label: '相册',
                            loading: _pickingImage,
                            onTap: () => _pickImages(ImageSource.gallery),
                          ),
                          const SizedBox(width: 8),
                          _AddPhotoTile(
                            icon: Icons.camera_alt_outlined,
                            label: '拍照',
                            loading: _pickingImage,
                            onTap: () => _pickImages(ImageSource.camera),
                          ),
                        ],
                      ),
                      itemBuilder: (context, idx) {
                        final relPath = _imagePaths[idx];
                        return ReorderableDelayedDragStartListener(
                          key: ValueKey(relPath),
                          index: idx,
                          child: Container(
                            margin: const EdgeInsets.only(right: 10),
                            child: Stack(
                              children: [
                                GestureDetector(
                                  onTap: idx == 0
                                      ? null
                                      : () {
                                          setState(() {
                                            final promoted =
                                                _imagePaths.removeAt(idx);
                                            _imagePaths.insert(0, promoted);
                                          });
                                          GentleToast.success(
                                            context,
                                            '已设为封面图',
                                          );
                                        },
                                  child: LocalReviewImage(
                                    relativePath: relPath,
                                    width: 90,
                                    height: 90,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                if (idx == 0)
                                  Positioned(
                                    bottom: 4,
                                    left: 4,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.primary
                                            .withValues(alpha: 0.92),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Text(
                                        '封面',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  )
                                else if (_imagePaths.length > 1)
                                  Positioned(
                                    bottom: 4,
                                    left: 4,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            Colors.black.withValues(alpha: 0.45),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Icon(
                                        Icons.drag_indicator_rounded,
                                        size: 12,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                Positioned(
                                  top: 4,
                                  right: 4,
                                  child: GestureDetector(
                                    onTap: () => setState(
                                      () => _imagePaths.removeAt(idx),
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.all(3),
                                      decoration: BoxDecoration(
                                        color:
                                            Colors.black.withValues(alpha: 0.55),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.close_rounded,
                                        size: 14,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 14),

                  TextField(
                    controller: _priceCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: const [
                      PriceInputFormatter(),
                    ],
                    decoration: const InputDecoration(
                      labelText: '商品价格',
                      hintText: '最多 7 个数字（小数最多 2 位），如 28.5',
                      prefixText: '¥ ',
                      prefixIcon: Icon(Icons.payments_outlined, size: 18),
                    ),
                  ),
                  const SizedBox(height: 12),

                  InkWell(
                    onTap: _pickDate,
                    borderRadius: BorderRadius.circular(14),
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: '体验日期',
                        prefixIcon: Icon(
                          Icons.calendar_today_rounded,
                          size: 18,
                        ),
                      ),
                      child: Text(
                        AppFormatters.formatDate(
                          _visitedAt.millisecondsSinceEpoch,
                        ),
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  TextField(
                    controller: _shopAreaCtrl,
                    decoration: const InputDecoration(
                      labelText: '城市 / 商圈',
                      hintText: '如：深圳南山区、静安寺',
                      prefixIcon: Icon(Icons.location_city_rounded, size: 18),
                    ),
                  ),
                  if (areas.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: areas.take(6).map((area) {
                        return ActionChip(
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          visualDensity: const VisualDensity(
                            horizontal: 0,
                            vertical: -1,
                          ),
                          label: Text(area, style: const TextStyle(fontSize: 11)),
                          onPressed: () =>
                              setState(() => _shopAreaCtrl.text = area),
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: 12),

                  TextField(
                    controller: _shopAddressCtrl,
                    decoration: const InputDecoration(
                      labelText: '店铺位置 / 地址',
                      hintText: '纯文本记录，零流量零费用',
                      prefixIcon: Icon(Icons.place_outlined, size: 18),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // 4. 对商品的赞美（浅嫩绿温柔卡片）
            GentleSectionCard(
              color: AppColors.praiseBg.withValues(alpha: 0.55),
              borderColor: AppColors.praiseFg.withValues(alpha: 0.18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _SectionHeading(
                    icon: Icons.eco_rounded,
                    iconColor: AppColors.praiseFg,
                    title: '夸夸亮点',
                    subtitle: '记下让你心动的小细节',
                  ),
                  const SizedBox(height: 10),
                  if (_praises.isNotEmpty) ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: _praises.map((p) {
                        return InputChip(
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          visualDensity: const VisualDensity(
                            horizontal: 0,
                            vertical: -1,
                          ),
                          backgroundColor: Colors.white,
                          side: BorderSide(
                            color: AppColors.praiseFg.withValues(alpha: 0.3),
                          ),
                          label: Text(
                            p,
                            style: const TextStyle(color: AppColors.praiseFg),
                          ),
                          deleteIconColor: AppColors.praiseFg,
                          onDeleted: () => setState(() => _praises.remove(p)),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _praiseInputCtrl,
                          onSubmitted: (_) =>
                              _addTag(_praises, _praiseInputCtrl),
                          decoration: const InputDecoration(
                            fillColor: Colors.white,
                            hintText: '写一条赞美，回车或点添加...',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.praiseFg,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                        ),
                        onPressed: () => _addTag(_praises, _praiseInputCtrl),
                        child: const Text('添加'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _quickPraises.map((tag) {
                      final added = _praises.contains(tag);
                      return ActionChip(
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: const VisualDensity(
                          horizontal: 0,
                          vertical: -1,
                        ),
                        backgroundColor:
                            added ? AppColors.praiseBg : Colors.white,
                        side: BorderSide(
                          color: added
                              ? AppColors.praiseFg
                              : AppColors.praiseFg.withValues(alpha: 0.2),
                        ),
                        label: Text(
                          added ? '✓ $tag' : '+ $tag',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.praiseFg,
                          ),
                        ),
                        onPressed: () => _toggleQuickTag(_praises, tag),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // 5. 对商品的吐槽（浅珊瑚粉温柔卡片）
            GentleSectionCard(
              color: AppColors.complaintBg.withValues(alpha: 0.65),
              borderColor: AppColors.complaintFg.withValues(alpha: 0.18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _SectionHeading(
                    icon: Icons.cloud_outlined,
                    iconColor: AppColors.complaintFg,
                    title: '小小吐槽',
                    subtitle: '诚实记录槽点，下次绝不踩雷',
                  ),
                  const SizedBox(height: 10),
                  if (_complaints.isNotEmpty) ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: _complaints.map((c) {
                        return InputChip(
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          visualDensity: const VisualDensity(
                            horizontal: 0,
                            vertical: -1,
                          ),
                          backgroundColor: Colors.white,
                          side: BorderSide(
                            color: AppColors.complaintFg.withValues(alpha: 0.3),
                          ),
                          label: Text(
                            c,
                            style:
                                const TextStyle(color: AppColors.complaintFg),
                          ),
                          deleteIconColor: AppColors.complaintFg,
                          onDeleted: () =>
                              setState(() => _complaints.remove(c)),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _complaintInputCtrl,
                          onSubmitted: (_) =>
                              _addTag(_complaints, _complaintInputCtrl),
                          decoration: const InputDecoration(
                            fillColor: Colors.white,
                            hintText: '写一条吐槽，回车或点添加...',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.complaintFg,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                        ),
                        onPressed: () =>
                            _addTag(_complaints, _complaintInputCtrl),
                        child: const Text('添加'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _quickComplaints.map((tag) {
                      final added = _complaints.contains(tag);
                      return ActionChip(
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: const VisualDensity(
                          horizontal: 0,
                          vertical: -1,
                        ),
                        backgroundColor:
                            added ? AppColors.complaintBg : Colors.white,
                        side: BorderSide(
                          color: added
                              ? AppColors.complaintFg
                              : AppColors.complaintFg.withValues(alpha: 0.2),
                        ),
                        label: Text(
                          added ? '✓ $tag' : '+ $tag',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.complaintFg,
                          ),
                        ),
                        onPressed: () => _toggleQuickTag(_complaints, tag),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // 6. 分类专属子维度评分
            if (activeCategory != null &&
                activeCategory.subDimensions.isNotEmpty) ...[
              GentleSectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SectionHeading(
                      icon: Icons.bar_chart_rounded,
                      title: '「${activeCategory.name}」分项评分',
                      subtitle: '轻滑即可打分，最左为未评，向右依次为 0.0 ~ 5.0 分',
                    ),
                    const SizedBox(height: 10),
                    ...activeCategory.subDimensions.map((dim) {
                      final val = _subScores[dim];
                      // 0 = 未评，1 = 0.0 分，2 = 0.5 分 ... 11 = 5.0 分
                      final sliderStep = val == null
                          ? 0.0
                          : ((val * 2).round().clamp(0, 10) + 1).toDouble();
                      final displayLabel =
                          val == null ? '未评' : val.toStringAsFixed(1);
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 70,
                              child: Text(
                                dim,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Slider(
                                value: sliderStep,
                                min: 0,
                                max: 11,
                                divisions: 11,
                                label: displayLabel,
                                activeColor: activeCategory.color,
                                onChanged: (v) {
                                  final step = v.round();
                                  setState(() {
                                    if (step <= 0) {
                                      _subScores.remove(dim);
                                    } else {
                                      _subScores[dim] = (step - 1) * 0.5;
                                    }
                                  });
                                },
                              ),
                            ),
                            SizedBox(
                              width: 44,
                              child: Text(
                                displayLabel,
                                textAlign: TextAlign.end,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: val == null
                                      ? AppColors.textHint
                                      : AppColors.textPrimary,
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
              const SizedBox(height: 14),
            ],

            // 7. 自由随笔
            GentleSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _SectionHeading(
                    icon: Icons.notes_rounded,
                    title: '更多随笔备注',
                    subtitle: '记录当时的心情、点单技巧或避坑提醒',
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _noteCtrl,
                    maxLines: 4,
                    minLines: 3,
                    decoration: const InputDecoration(
                      hintText: '例如：少冰三分糖刚刚好，工作日午休去不用排队...',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: Row(
            children: [
              OutlinedButton(
                onPressed: _saving ? null : () => _save(asDraft: true),
                child: const Text('存草稿'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _saving ? null : () => _save(asDraft: false),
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
                    isEditingDraft
                        ? (_saving ? '发布中...' : '发布点评')
                        : (_saving ? '保存中...' : '完成并保存'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.iconColor = AppColors.primaryDark,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: iconColor),
        const SizedBox(width: 7),
        Text(
          title,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textHint,
            ),
          ),
        ),
      ],
    );
  }
}

class _AddPhotoTile extends StatelessWidget {
  const _AddPhotoTile({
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
    return InkWell(
      onTap: loading ? null : onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 82,
        height: 90,
        decoration: BoxDecoration(
          color: AppColors.surfaceSoft,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: AppColors.primaryDark, size: 22),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
