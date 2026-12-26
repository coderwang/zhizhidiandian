import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import '../../core/theme/app_colors.dart';
import 'category_model.dart';

/// 心愿单类型：想去的地方 / 想买的东西
enum WishlistType {
  place(
    key: 'place',
    label: '想去的地方',
    shortLabel: '想去',
    icon: Icons.place_outlined,
    bgColor: Color(0xFFEAF3F0),
    fgColor: AppColors.primaryDark,
  ),
  item(
    key: 'item',
    label: '想买的东西',
    shortLabel: '想买',
    icon: Icons.shopping_bag_outlined,
    bgColor: Color(0xFFFBF2EA),
    fgColor: Color(0xFFB5722B),
  );

  const WishlistType({
    required this.key,
    required this.label,
    required this.shortLabel,
    required this.icon,
    required this.bgColor,
    required this.fgColor,
  });

  final String key;
  final String label;
  final String shortLabel;
  final IconData icon;
  final Color bgColor;
  final Color fgColor;

  static WishlistType fromKey(String? key) {
    return WishlistType.values.firstWhere(
      (e) => e.key == key,
      orElse: () => WishlistType.place,
    );
  }
}

/// 种草程度（3 档轻量优先级）
enum WishlistPriority {
  high(
    key: 'high',
    placeLabel: '超想去',
    itemLabel: '必入',
    bgColor: Color(0xFFFFF3E0),
    fgColor: Color(0xFFB56B22),
    weight: 3,
  ),
  normal(
    key: 'normal',
    placeLabel: '有空去',
    itemLabel: '观望中',
    bgColor: Color(0xFFEBF4F0),
    fgColor: Color(0xFF477B68),
    weight: 2,
  ),
  casual(
    key: 'casual',
    placeLabel: '随缘种草',
    itemLabel: '随缘种草',
    bgColor: Color(0xFFF2F3F2),
    fgColor: Color(0xFF6B7772),
    weight: 1,
  );

  const WishlistPriority({
    required this.key,
    required this.placeLabel,
    required this.itemLabel,
    required this.bgColor,
    required this.fgColor,
    required this.weight,
  });

  final String key;
  final String placeLabel;
  final String itemLabel;
  final Color bgColor;
  final Color fgColor;
  final int weight;

  String labelFor(WishlistType type) =>
      type == WishlistType.place ? placeLabel : itemLabel;

  static WishlistPriority fromKey(String? key) {
    return WishlistPriority.values.firstWhere(
      (e) => e.key == key,
      orElse: () => WishlistPriority.normal,
    );
  }
}

class WishlistItemModel {
  const WishlistItemModel({
    required this.id,
    required this.type,
    required this.title,
    this.categoryId,
    this.priority = WishlistPriority.normal,
    this.shopOrBrand = '',
    this.area = '',
    this.locationOrChannel = '',
    this.budget,
    this.note = '',
    this.images = const [],
    this.isCompleted = false,
    this.completedAt,
    this.linkedReviewId,
    required this.createdAt,
    required this.updatedAt,
    this.category,
  });

  final String id;
  final WishlistType type;
  final String title;
  final String? categoryId;
  final WishlistPriority priority;
  final String shopOrBrand;
  final String area;
  final String locationOrChannel;
  final double? budget;
  final String note;
  final List<String> images;
  final bool isCompleted;
  final int? completedAt;
  final String? linkedReviewId;
  final int createdAt;
  final int updatedAt;

  final CategoryModel? category;

  String get displaySubtitle {
    final parts = <String>[
      if (shopOrBrand.trim().isNotEmpty) shopOrBrand.trim(),
      if (area.trim().isNotEmpty) area.trim(),
      if (locationOrChannel.trim().isNotEmpty) locationOrChannel.trim(),
    ];
    return parts.join(' · ');
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'type': type.key,
      'title': title,
      'category_id': categoryId,
      'priority': priority.key,
      'shop_or_brand': shopOrBrand,
      'area': area,
      'location_or_channel': locationOrChannel,
      'budget': budget,
      'note': note,
      'images_json': jsonEncode(images),
      'is_completed': isCompleted ? 1 : 0,
      'completed_at': completedAt,
      'linked_review_id': linkedReviewId,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }

  factory WishlistItemModel.fromMap(
    Map<String, Object?> map, {
    CategoryModel? category,
  }) {
    final imagesRaw = map['images_json'] as String? ?? '[]';
    final imagesList = (jsonDecode(imagesRaw) as List<dynamic>)
        .map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList();

    return WishlistItemModel(
      id: map['id'] as String,
      type: WishlistType.fromKey(map['type'] as String?),
      title: map['title'] as String,
      categoryId: map['category_id'] as String?,
      priority: WishlistPriority.fromKey(map['priority'] as String?),
      shopOrBrand: map['shop_or_brand'] as String? ?? '',
      area: map['area'] as String? ?? '',
      locationOrChannel: map['location_or_channel'] as String? ?? '',
      budget: (map['budget'] as num?)?.toDouble(),
      note: map['note'] as String? ?? '',
      images: imagesList,
      isCompleted: ((map['is_completed'] as num?)?.toInt() ?? 0) == 1,
      completedAt: (map['completed_at'] as num?)?.toInt(),
      linkedReviewId: map['linked_review_id'] as String?,
      createdAt: (map['created_at'] as num?)?.toInt() ?? 0,
      updatedAt: (map['updated_at'] as num?)?.toInt() ?? 0,
      category: category,
    );
  }
}
