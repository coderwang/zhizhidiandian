import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/gentle_widgets.dart';
import '../../data/models/shop_model.dart';
import '../../providers/app_providers.dart';
import '../home/widgets/review_card.dart';
import '../review_detail/review_detail_screen.dart';
import '../review_editor/review_editor_screen.dart';

class ShopDetailScreen extends ConsumerWidget {
  const ShopDetailScreen({super.key, required this.shopId});

  final String shopId;

  Future<void> _editShop(
    BuildContext context,
    WidgetRef ref,
    ShopModel shop,
  ) async {
    final nameCtrl = TextEditingController(text: shop.name);
    final areaCtrl = TextEditingController(text: shop.area);
    final addressCtrl = TextEditingController(text: shop.address);
    final noteCtrl = TextEditingController(text: shop.note);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final inset = MediaQuery.of(ctx).viewInsets.bottom;
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + inset),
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
                const Text(
                  '编辑店铺档案',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: '店铺名称'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: areaCtrl,
                  decoration: const InputDecoration(labelText: '城市 / 商圈'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: addressCtrl,
                  decoration: const InputDecoration(labelText: '详细位置'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: '店铺备注',
                    hintText: '例如：营业时间、停车信息、招牌必点',
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () async {
                      if (nameCtrl.text.trim().isEmpty) return;
                      await ref.read(reviewRepositoryProvider).updateShop(
                            shop.copyWith(
                              name: nameCtrl.text.trim(),
                              area: areaCtrl.text.trim(),
                              address: addressCtrl.text.trim(),
                              note: noteCtrl.text.trim(),
                            ),
                          );
                      ref.read(dataRevisionProvider.notifier).bump();
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                    child: const Text('保存修改'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    nameCtrl.dispose();
    areaCtrl.dispose();
    addressCtrl.dispose();
    noteCtrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shopAsync = ref.watch(shopDetailProvider(shopId));
    final reviewsAsync = ref.watch(shopReviewsProvider(shopId));

    return shopAsync.when(
      data: (shop) {
        if (shop == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('店铺主页')),
            body: const GentleEmptyState(
              icon: Icons.store_mall_directory_outlined,
              title: '未找到这家店铺',
              subtitle: '可能已被移除。',
            ),
          );
        }

        final reviews = reviewsAsync.asData?.value ?? [];
        final avgRating = reviews.isEmpty
            ? 0.0
            : reviews.fold<double>(0, (s, r) => s + r.rating) / reviews.length;
        final totalSpent =
            reviews.fold<double>(0, (s, r) => s + (r.price ?? 0));

        return Scaffold(
          appBar: AppBar(
            title: Text(shop.name),
            actions: [
              IconButton(
                tooltip: '编辑店铺信息',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => _editShop(context, ref, shop),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              GentleSectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(
                            Icons.storefront_rounded,
                            color: AppColors.primaryDark,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                shop.name,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (shop.displayLocation.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  shop.displayLocation,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (shop.note.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        shop.note,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _ShopMetric(
                            label: '已记录商品',
                            value: '${reviews.length} 项',
                          ),
                        ),
                        Expanded(
                          child: _ShopMetric(
                            label: '综合均分',
                            value: reviews.isEmpty
                                ? '-'
                                : avgRating.toStringAsFixed(1),
                          ),
                        ),
                        Expanded(
                          child: _ShopMetric(
                            label: '累计花费',
                            value: totalSpent == 0
                                ? '-'
                                : AppFormatters.formatPrice(totalSpent),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                '在这家店打卡过的商品',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              if (reviews.isEmpty)
                const GentleEmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: '暂无商品记录',
                  subtitle: '点击右下角，记下你在这家店买过的第一件商品吧。',
                )
              else
                ...reviews.map(
                  (r) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: ReviewListCard(
                      review: r,
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ReviewDetailScreen(reviewId: r.id),
                          ),
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ReviewEditorScreen(initialShop: shop),
                ),
              );
            },
            icon: const Icon(Icons.add_rounded),
            label: const Text('记一件同店商品'),
          ),
        );
      },
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (err, _) => Scaffold(
        appBar: AppBar(title: const Text('店铺主页')),
        body: Center(child: Text('加载失败：$err')),
      ),
    );
  }
}

class _ShopMetric extends StatelessWidget {
  const _ShopMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceSoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
