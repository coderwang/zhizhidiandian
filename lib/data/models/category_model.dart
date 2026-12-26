import 'dart:convert';
import 'package:material_ui/material_ui.dart';

class CategoryModel {
  const CategoryModel({
    required this.id,
    required this.name,
    required this.iconKey,
    required this.colorValue,
    required this.subDimensions,
    required this.sortOrder,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String iconKey;
  final int colorValue;
  final List<String> subDimensions;
  final int sortOrder;
  final int createdAt;

  Color get color => Color(colorValue);

  CategoryModel copyWith({
    String? id,
    String? name,
    String? iconKey,
    int? colorValue,
    List<String>? subDimensions,
    int? sortOrder,
    int? createdAt,
  }) {
    return CategoryModel(
      id: id ?? this.id,
      name: name ?? this.name,
      iconKey: iconKey ?? this.iconKey,
      colorValue: colorValue ?? this.colorValue,
      subDimensions: subDimensions ?? this.subDimensions,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'name': name,
      'icon_key': iconKey,
      'color_value': colorValue,
      'sub_dimensions_json': jsonEncode(subDimensions),
      'sort_order': sortOrder,
      'created_at': createdAt,
    };
  }

  factory CategoryModel.fromMap(Map<String, Object?> map) {
    final rawDims = map['sub_dimensions_json'] as String? ?? '[]';
    final List<dynamic> decoded = jsonDecode(rawDims) as List<dynamic>;
    return CategoryModel(
      id: map['id'] as String,
      name: map['name'] as String,
      iconKey: map['icon_key'] as String? ?? 'star',
      colorValue: (map['color_value'] as num?)?.toInt() ?? 0xFF68A388,
      subDimensions: decoded.map((e) => e.toString()).toList(),
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
      createdAt: (map['created_at'] as num?)?.toInt() ?? 0,
    );
  }

  /// 首次启动预置的 8 个温柔分类
  static List<CategoryModel> defaults() {
    final now = DateTime.now().millisecondsSinceEpoch;
    return [
      CategoryModel(
        id: 'cat_food',
        name: '美食探店',
        iconKey: 'restaurant',
        colorValue: 0xFFE59B78,
        subDimensions: ['口味', '环境', '性价比', '服务'],
        sortOrder: 0,
        createdAt: now,
      ),
      CategoryModel(
        id: 'cat_drink',
        name: '饮品甜点',
        iconKey: 'icecream',
        colorValue: 0xFFC88FA6,
        subDimensions: ['风味', '甜度适配', '颜值', '性价比'],
        sortOrder: 1,
        createdAt: now + 1,
      ),
      CategoryModel(
        id: 'cat_takeout',
        name: '品质外卖',
        iconKey: 'takeout_dining',
        colorValue: 0xFF7BB3A8,
        subDimensions: ['口味', '包装保温', '分量', '性价比'],
        sortOrder: 2,
        createdAt: now + 2,
      ),
      CategoryModel(
        id: 'cat_goods',
        name: '日常好物',
        iconKey: 'shopping_bag',
        colorValue: 0xFF7CA7C4,
        subDimensions: ['实用度', '质感', '颜值', '性价比'],
        sortOrder: 3,
        createdAt: now + 3,
      ),
      CategoryModel(
        id: 'cat_fashion',
        name: '时尚穿搭',
        iconKey: 'checkroom',
        colorValue: 0xFF9C8FC4,
        subDimensions: ['版型剪裁', '面料舒适', '百搭度', '性价比'],
        sortOrder: 4,
        createdAt: now + 4,
      ),
      CategoryModel(
        id: 'cat_big_spend',
        name: '大额消费',
        iconKey: 'wallet',
        colorValue: 0xFFD6AE6B,
        subDimensions: ['实用价值', '品质做工', '值得程度', '售后体验'],
        sortOrder: 5,
        createdAt: now + 5,
      ),
      CategoryModel(
        id: 'cat_place',
        name: '休闲去处',
        iconKey: 'park',
        colorValue: 0xFF8EA87B,
        subDimensions: ['氛围', '交通便利', '舒适度', '值得二刷'],
        sortOrder: 6,
        createdAt: now + 6,
      ),
      CategoryModel(
        id: 'cat_travel',
        name: '旅游景点',
        iconKey: 'landscape',
        colorValue: 0xFF68A388,
        subDimensions: ['风景体验', '交通便利', '人流舒适度', '值得推荐'],
        sortOrder: 7,
        createdAt: now + 7,
      ),
    ];
  }
}
