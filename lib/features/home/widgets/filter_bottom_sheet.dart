import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/price_input_formatter.dart';
import '../../../data/models/review_model.dart';
import '../../../providers/app_providers.dart';

class FilterBottomSheet extends ConsumerStatefulWidget {
  const FilterBottomSheet({super.key});

  @override
  ConsumerState<FilterBottomSheet> createState() => _FilterBottomSheetState();
}

class _FilterBottomSheetState extends ConsumerState<FilterBottomSheet> {
  late Set<ReviewVerdict> _verdicts;
  double? _minRating;
  late TextEditingController _maxPriceCtrl;
  late TextEditingController _areaCtrl;
  late ReviewSortBy _sortBy;

  @override
  void initState() {
    super.initState();
    final f = ref.read(reviewFilterProvider);
    _verdicts = {...f.verdicts};
    _minRating = f.minRating;
    _maxPriceCtrl = TextEditingController(
      text: f.maxPrice != null ? f.maxPrice!.toStringAsFixed(0) : '',
    );
    _areaCtrl = TextEditingController(text: f.area);
    _sortBy = f.sortBy;
  }

  @override
  void dispose() {
    _maxPriceCtrl.dispose();
    _areaCtrl.dispose();
    super.dispose();
  }

  void _apply() {
    final current = ref.read(reviewFilterProvider);
    final parsedPrice = double.tryParse(_maxPriceCtrl.text.trim());
    ref.read(reviewFilterProvider.notifier).update(
          current.copyWith(
            verdicts: _verdicts,
            minRating: _minRating,
            clearMinRating: _minRating == null,
            maxPrice: parsedPrice,
            clearMaxPrice: parsedPrice == null,
            area: _areaCtrl.text.trim(),
            sortBy: _sortBy,
          ),
        );
    Navigator.of(context).pop();
  }

  void _reset() {
    setState(() {
      _verdicts.clear();
      _minRating = null;
      _maxPriceCtrl.clear();
      _areaCtrl.clear();
      _sortBy = ReviewSortBy.latest;
    });
  }

  @override
  Widget build(BuildContext context) {
    final areasAsync = ref.watch(distinctAreasProvider);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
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
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  '筛选与排序',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                TextButton(
                  onPressed: _reset,
                  child: const Text('重置'),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // 排序方式
            const _FilterLabel('排序方式'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: ReviewSortBy.values.map((sort) {
                final selected = _sortBy == sort;
                return ChoiceChip(
                  showCheckmark: false,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: const VisualDensity(horizontal: 0, vertical: -1),
                  selectedColor: AppColors.primarySoft,
                  side: BorderSide(
                    color: selected ? AppColors.primary : AppColors.border,
                    width: selected ? 1.3 : 1,
                  ),
                  label: Text(
                    sort.label,
                    style: TextStyle(
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected
                          ? AppColors.primaryDark
                          : AppColors.textPrimary,
                    ),
                  ),
                  selected: selected,
                  onSelected: (_) => setState(() => _sortBy = sort),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            // 态度标签（红黑榜）
            const _FilterLabel('态度标签（红黑榜）'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: ReviewVerdict.values.map((v) {
                final selected = _verdicts.contains(v);
                return FilterChip(
                  showCheckmark: false,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: const VisualDensity(horizontal: 0, vertical: -1),
                  selectedColor: v.bgColor,
                  side: BorderSide(
                    color: selected ? v.fgColor : AppColors.border,
                    width: selected ? 1.3 : 1,
                  ),
                  label: Text(
                    v.label,
                    style: TextStyle(
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? v.fgColor : AppColors.textPrimary,
                    ),
                  ),
                  selected: selected,
                  onSelected: (val) {
                    setState(() {
                      if (val) {
                        _verdicts.add(v);
                      } else {
                        _verdicts.remove(v);
                      }
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            // 最低评分
            const _FilterLabel('最低评分'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [null, 3.0, 3.5, 4.0, 4.5].map((score) {
                final selected = _minRating == score;
                return ChoiceChip(
                  showCheckmark: false,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: const VisualDensity(horizontal: 0, vertical: -1),
                  selectedColor: AppColors.primarySoft,
                  side: BorderSide(
                    color: selected ? AppColors.primary : AppColors.border,
                    width: selected ? 1.3 : 1,
                  ),
                  label: Text(
                    score == null ? '不限' : '${score.toStringAsFixed(1)}分以上',
                    style: TextStyle(
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected
                          ? AppColors.primaryDark
                          : AppColors.textPrimary,
                    ),
                  ),
                  selected: selected,
                  onSelected: (_) => setState(() => _minRating = score),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            // 价格上限与区域
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _FilterLabel('预算上限 (¥)'),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _maxPriceCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: const [
                          PriceInputFormatter(),
                        ],
                        decoration: const InputDecoration(
                          hintText: '例如 50',
                          prefixText: '¥ ',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _FilterLabel('城市 / 商圈'),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _areaCtrl,
                        decoration: const InputDecoration(
                          hintText: '例如 三里屯',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            areasAsync.maybeWhen(
              data: (areas) {
                if (areas.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: areas.take(8).map((area) {
                      return ActionChip(
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: const VisualDensity(
                          horizontal: 0,
                          vertical: -1,
                        ),
                        label: Text(area, style: const TextStyle(fontSize: 12)),
                        onPressed: () => setState(() => _areaCtrl.text = area),
                      );
                    }).toList(),
                  ),
                );
              },
              orElse: () => const SizedBox.shrink(),
            ),

            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _apply,
                child: const Text('应用筛选'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterLabel extends StatelessWidget {
  const _FilterLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: AppColors.textSecondary,
      ),
    );
  }
}
